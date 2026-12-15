import Foundation
import Network
import os

private enum WireMessage {
    static let legacyVideoFrame: UInt8 = 0
    static let displayConfig: UInt8 = 1
    static let touchEvent: UInt8 = 2
    static let ping: UInt8 = 4
    static let pong: UInt8 = 5
    static let videoFrameWithMetadata: UInt8 = 6
    static let keyframeRequest: UInt8 = 7
    static let clientSupportsFrameMetadata: UInt8 = 8
    /// Client→server, payload-free (old hosts consume 1 byte safely):
    /// "this device has no HEVC decoder".
    static let clientAvcOnly: UInt8 = 9
    /// Server→client, 1-byte payload (StreamCodec.wireId). Sent ONLY to
    /// clients that sent clientAvcOnly — old clients disconnect on unknown
    /// message types, so this must never be sent unsolicited.
    static let codecSelected: UInt8 = 10
    /// Client→server, 4-byte payload: the client's max decode size (issue
    /// #41). Every payload byte has the high bit set, so old hosts that
    /// consume unknown types byte-by-byte skip the payload harmlessly.
    static let clientDecoderLimits: UInt8 = 11
    /// Client→server, payload-free: "I understand desktopGeometry, and I read
    /// displayConfig as the encoded stream size."
    static let clientSupportsDesktopGeometry: UInt8 = 12
    /// Server→client, 8-byte payload: the logical desktop size, for display
    /// only. Sent ONLY to clients that sent clientSupportsDesktopGeometry —
    /// older clients disconnect on unknown message types.
    static let desktopGeometry: UInt8 = 13
    /// Client→server, 12-byte payload: the client's sustainable decode size
    /// at each CodecLimits.tableFps rate (three 4-byte sizes in the type-11
    /// encoding, every byte high-bit set). Sent after type 11, which older
    /// hosts still read; hosts that know this type prefer it (issue #78).
    static let clientDecoderLimitTable: UInt8 = 14
    // 15–17 are reserved.
    /// Client→server, variable payload (DeviceIdentityCodec, every byte
    /// high-bit set): the tablet's stable per-install UUID and name. Sent
    /// BEFORE type 8, so the host knows which profile to apply before the
    /// display config goes out.
    static let clientIdentity: UInt8 = 18
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

private extension NWEndpoint.Host {
    /// "192.168.0.95", without the "%en0" scope Network.framework may append.
    var addressString: String {
        let text: String
        switch self {
        case .ipv4(let v4): text = "\(v4)"
        case .ipv6(let v6): text = "\(v6)"
        case .name(let name, _): text = name
        @unknown default: text = "\(self)"
        }
        return text.split(separator: "%").first.map(String.init) ?? text
    }
}

extension NWEndpoint {
    var isLoopback: Bool {
        switch self {
        case .hostPort(let host, _):
            switch host {
            case .ipv4(let v4): return v4.isLoopback
            case .ipv6(let v6): return v6.isLoopback
            case .name(let name, _): return name == "localhost"
            @unknown default: return false
            }
        default:
            return false
        }
    }
}

enum StreamingServerStartError: LocalizedError {
    case listenerFailed(port: UInt16, underlying: Error)
    case cancelledBeforeReady(port: UInt16)
    case startupTimedOut(port: UInt16, lastWaitingError: Error?)

    var errorDescription: String? {
        switch self {
        case .listenerFailed(let port, let underlying):
            return "Could not listen on port \(port): \(underlying.localizedDescription)"
        case .cancelledBeforeReady(let port):
            return "Server startup on port \(port) was cancelled before the listener became ready."
        case .startupTimedOut(let port, let lastWaitingError):
            let detail = lastWaitingError.map { " Last listener error: \($0.localizedDescription)" } ?? ""
            return "Timed out while waiting for the server to listen on port \(port).\(detail)"
        }
    }
}

/// Bridges NWListener's state callback to async startup without risking a
/// leaked or double-resumed continuation. The listener may publish a state
/// before `wait()` installs its continuation, so the first result is cached.
final class ListenerStartupGate: @unchecked Sendable {
    private enum State {
        case pending
        case waiting(CheckedContinuation<Void, Error>)
        case completed(Result<Void, Error>)
    }

    private let lock = NSLock()
    private var state: State = .pending
    private var lastWaitingError: Error?

    func wait() async throws {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let completedResult: Result<Void, Error>?
                lock.lock()
                switch state {
                case .pending:
                    state = .waiting(continuation)
                    completedResult = nil
                case .completed(let result):
                    completedResult = result
                case .waiting:
                    // A StreamingServer has exactly one startup waiter.
                    completedResult = .failure(
                        NSError(
                            domain: "StreamingServer",
                            code: 1,
                            userInfo: [NSLocalizedDescriptionKey: "Server startup was awaited more than once."]
                        )
                    )
                }
                lock.unlock()

                if let completedResult {
                    continuation.resume(with: completedResult)
                }
            }
        } onCancel: {
            resolve(.failure(CancellationError()))
        }
    }

    func noteWaitingError(_ error: Error) {
        lock.lock()
        lastWaitingError = error
        lock.unlock()
    }

    func resolveTimeout(port: UInt16) {
        lock.lock()
        let waitingError = lastWaitingError
        lock.unlock()
        resolve(.failure(StreamingServerStartError.startupTimedOut(port: port, lastWaitingError: waitingError)))
    }

    func resolve(_ result: Result<Void, Error>) {
        let continuation: CheckedContinuation<Void, Error>?
        lock.lock()
        switch state {
        case .pending:
            state = .completed(result)
            continuation = nil
        case .waiting(let waiter):
            state = .completed(result)
            continuation = waiter
        case .completed:
            continuation = nil
        }
        lock.unlock()

        continuation?.resume(with: result)
    }
}

class StreamingServer {
    private let port: UInt16
    private var listener: NWListener?
    /// The admitted client, the only one frames go to and input is read from.
    /// Set on networkQueue, read from the capture and main threads as well.
    private var connection: NWConnection? {
        get { connectionLock.withLockUnchecked { $0 } }
        set { connectionLock.withLockUnchecked { $0 = newValue } }
    }

    private let connectionLock = OSAllocatedUnfairLock<NWConnection?>(uncheckedState: nil)
    /// Accepted sockets that have not been admitted yet. They never touch the
    /// running session: a port scan, a wrong token, a pairing exchange or the
    /// tablet's reachability probe must not end someone's stream (#69, #70).
    /// Oldest first; networkQueue only.
    private var pendingConnections: [NWConnection] = []
    /// A handshake takes milliseconds, so closing the oldest sockets past this
    /// many stops idle ones from piling up without shutting a tablet out.
    static let maxPendingNetworkConnections = 8
    private static let admissionTimeout: DispatchTimeInterval = .seconds(10)
    /// How long a USB peer may stay silent before it counts as an app too old
    /// to announce itself. The tablet's reachability probe hangs up well before.
    private static let silentClientGrace: DispatchTimeInterval = .seconds(1)
    var onClientConnected: (() -> Void)?
    var onClientDisconnected: (() -> Void)?
    /// Fired once per connection during protocol startup, BEFORE the display
    /// config is sent, for every outcome (.hevc or .h264) — so the capture
    /// pipeline can also revert to HEVC after an AVC-only client goes away.
    var onCodecNegotiated: ((StreamCodec) -> Void)?
    // Touch callback: (x1, y1, action, pointerCount, x2, y2)
    var onTouchEvent: ((Float, Float, Int, Int, Float, Float) -> Void)?
    var onStats: ((Double, Double) -> Void)?
    var onKeyframeRequested: ((Bool) -> Void)?
    // Whether host wants to receive touch events from client. Ping/pong is
    // handled regardless. When false, incoming touch frames are dropped
    // immediately without parsing or dispatching to main queue.
    var touchEnabled: Bool = true

    // Wireless auth: when non-nil, non-loopback connections must present this
    // 32-byte token before being allowed to proceed. nil means Wi-Fi is
    // switched off — non-loopback connections are rejected immediately.
    // May change while running, and applies to handshakes already under way.
    var expectedAuthToken: Data? {
        get { authTokenLock.withLock { $0 } }
        set { authTokenLock.withLock { $0 = newValue } }
    }

    private let authTokenLock = OSAllocatedUnfairLock<Data?>(initialState: nil)
    var onWirelessClientPaired: ((String) -> Void)?

    /// Asked once per connection, on the network queue, right before the
    /// display config would go out: `key` is the tablet's profile key (type 18
    /// UUID, or `name:<handshake name>` for wireless apps that predate it;
    /// nil for older USB apps). Return true to start streaming now. Return
    /// false to hold the startup while the owner rebuilds the display for
    /// this tablet's profile, then call `resumeProtocolStartup()`.
    var onPrepareForClient: ((_ key: String?, _ name: String) -> Bool)?

    // Code pairing (issue #35): when non-nil, a pre-auth "SSPC" request
    // carrying this one-time code is answered with the real auth token, and
    // the client reconnects through the normal SSWA handshake. Only honored
    // while Wi-Fi connections are accepted (expectedAuthToken != nil).
    //
    // The code is written from the main thread (rotation) and read on
    // networkQueue (validation), so state lives behind a lock — and
    // validate-and-consume is a single critical section, so a code can never
    // be redeemed twice and pipelined guesses can never exceed the attempt
    // budget before the invalidation lands.
    private struct PairingState {
        var code: String?
        var failedAttempts = 0
    }

    private let pairingStateLock = OSAllocatedUnfairLock(initialState: PairingState())
    private static let maxPairingAttempts = 5

    var expectedPairingCode: String? {
        get { pairingStateLock.withLock { $0.code } }
        set {
            pairingStateLock.withLock { state in
                state.code = newValue
                state.failedAttempts = 0
            }
        }
    }

    var pairingMacName: String = "Mac"
    /// Fired with the device name after a code was accepted and the token
    /// issued. The code is already consumed (nil); the owner should install a
    /// fresh one.
    var onPairingSuccess: ((String) -> Void)?
    /// Fired when the attempt budget is exhausted. The code is already
    /// invalidated (nil); the owner should install a fresh one.
    var onPairingCodeExhausted: (() -> Void)?

    private let frameQueue = DispatchQueue(label: "frameQueue", qos: .userInteractive)
    private let receiveQueue = DispatchQueue(label: "receiveQueue", qos: .userInteractive)
    private let networkQueue = DispatchQueue(label: "networkQueue", qos: .userInteractive)
    private var bytesSent: UInt64 = 0
    private var frameCount: UInt64 = 0
    private var droppedFrames: UInt64 = 0
    private var lastStatsTime = DispatchTime.now()
    private var displayWidth = 1920
    private var displayHeight = 1080
    private var rotation = 0
    private var flipHorizontal = false
    private var flipVertical = false
    private var isReceiving = false
    private var isStopped = false
    private var connectionReady = false
    private var waitingForSyncFrame = false
    private var clientSupportsFrameMetadata = false
    private var clientIsAvcOnly = false
    /// Max decode size reported by the connected client (issue #41).
    private(set) var clientDecodeLimits: (width: Int, height: Int)?
    /// Sustainable decode size per frame rate (type 14), keyed by fps.
    private(set) var clientDecodeLimitTable: [Int: (width: Int, height: Int)]?
    /// Set when the client opts in via type 12. Gates desktopGeometry sends.
    private var clientSupportsDesktopGeometry = false
    /// Type 18 identity of the connected client, if it sent one.
    private var clientIdentity: DeviceIdentity?
    /// Name from the wireless auth handshake (nil over USB).
    private var handshakeDeviceName: String?
    /// onPrepareForClient already ran for this connection.
    private var startupPrepared = false
    /// Startup is waiting for the owner's resumeProtocolStartup().
    private var startupHeld = false
    /// Logical desktop size, reported alongside the encoded size for display.
    private var desktopWidth = 0
    private var desktopHeight = 0
    private var inputBuffer = Data()

    init(port: UInt16) {
        self.port = port
    }

    var boundPort: UInt16? {
        listener?.port?.rawValue
    }

    func start(startupTimeout: TimeInterval = 10) async throws {
        isStopped = false
        let startupGate = ListenerStartupGate()
        let startupPort = port

        let newListener: NWListener
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true

            // Optimize TCP for low-latency streaming
            if let tcpOptions = params.defaultProtocolStack.transportProtocol as? NWProtocolTCP.Options {
                tcpOptions.noDelay = true  // Disable Nagle's algorithm
            }

            newListener = try NWListener(using: params, on: NWEndpoint.Port(integerLiteral: port))
        } catch {
            debugLog("Failed to start server: \(error)")
            throw StreamingServerStartError.listenerFailed(port: port, underlying: error)
        }

        listener = newListener
        newListener.newConnectionHandler = { [weak self] newConnection in
            self?.handleConnection(newConnection)
        }

        newListener.stateUpdateHandler = { [weak self, startupGate] state in
            guard let self else {
                startupGate.resolve(.failure(CancellationError()))
                return
            }
            switch state {
            case .ready:
                debugLog("TCP Server listening on port \(self.port)")
                startupGate.resolve(.success(()))
            case .waiting(let error):
                debugLog("Server waiting to listen: \(error)")
                if case .posix(.EADDRINUSE) = error {
                    startupGate.resolve(
                        .failure(StreamingServerStartError.listenerFailed(port: self.port, underlying: error))
                    )
                } else {
                    startupGate.noteWaitingError(error)
                }
            case .failed(let error):
                debugLog("Server failed: \(error)")
                startupGate.resolve(
                    .failure(StreamingServerStartError.listenerFailed(port: self.port, underlying: error))
                )
            case .cancelled:
                startupGate.resolve(
                    .failure(StreamingServerStartError.cancelledBeforeReady(port: self.port))
                )
            default:
                break
            }
        }

        let timeoutWorkItem = DispatchWorkItem { [startupGate] in
            startupGate.resolveTimeout(port: startupPort)
        }
        networkQueue.asyncAfter(
            deadline: .now() + max(0, startupTimeout),
            execute: timeoutWorkItem
        )
        newListener.start(queue: networkQueue)

        defer { timeoutWorkItem.cancel() }
        do {
            try await startupGate.wait()
            try Task.checkCancellation()
        } catch {
            newListener.cancel()
            if listener === newListener {
                listener = nil
            }
            debugLog("Failed to start server: \(error)")
            throw error
        }
    }

    private func handleConnection(_ newConnection: NWConnection) {
        guard !isStopped else {
            newConnection.cancel()
            return
        }
        debugLog("New connection incoming...")
        pendingConnections.append(newConnection)
        let fromNetwork = pendingConnections.filter { !$0.endpoint.isLoopback }
        for oldest in fromNetwork.dropLast(Self.maxPendingNetworkConnections) {
            removePending(oldest)
            oldest.cancel()
        }

        newConnection.stateUpdateHandler = { [weak self] state in
            debugLog("Connection state: \(state)")
            switch state {
            case .ready:
                self?.onConnectionReady(newConnection)
            case .failed(let error):
                debugLog("Connection failed: \(error)")
                self?.connectionEnded(newConnection)
                newConnection.cancel()
            case .cancelled:
                debugLog("Connection cancelled")
                self?.connectionEnded(newConnection)
            default:
                break
            }
        }
        newConnection.start(queue: networkQueue)

        networkQueue.asyncAfter(deadline: .now() + Self.admissionTimeout) { [weak self, weak newConnection] in
            guard let self = self, let conn = newConnection, self.isPending(conn) else { return }
            debugLog("Connection was never admitted — closing")
            conn.cancel()
        }
    }

    /// Switch to a new token (nil while Wi-Fi is closed) and drop every
    /// network client let in with the old one. USB clients are untouched.
    func revokeAuthToken(replacement: Data?) {
        expectedAuthToken = replacement
        networkQueue.async { [weak self] in
            guard let self = self else { return }
            self.pendingConnections.filter { !$0.endpoint.isLoopback }.forEach { $0.cancel() }
            if let current = self.connection, !current.endpoint.isLoopback {
                debugLog("Token reset — disconnecting the Wi-Fi client")
                self.connectionEnded(current)
                current.cancel()
            }
        }
    }

    private func connectionEnded(_ conn: NWConnection) {
        removePending(conn)
        guard connection === conn else { return }
        isReceiving = false
        connectionReady = false
        connection = nil
        onClientDisconnected?()
    }

    /// Make `conn` the streaming client, replacing the current one if any.
    /// Runs on networkQueue once the peer is known to be a tablet that may
    /// stream; `initialInput` is what was read from it while finding out.
    private func admit(_ conn: NWConnection, deviceName: String? = nil, initialInput: Data = Data()) {
        guard !isStopped, removePending(conn) else { return }

        if let oldConnection = connection {
            debugLog("New client admitted — replacing the current one")
            connectionEnded(oldConnection)
            oldConnection.cancel()
        }

        connectionReady = false
        clientSupportsFrameMetadata = false
        clientIsAvcOnly = false
        clientDecodeLimits = nil
        clientDecodeLimitTable = nil
        clientSupportsDesktopGeometry = false
        clientIdentity = nil
        handshakeDeviceName = deviceName
        startupPrepared = false
        startupHeld = false
        waitingForSyncFrame = true
        inputBuffer = initialInput
        droppedFrames = 0
        connection = conn

        if let deviceName = deviceName {
            onWirelessClientPaired?(deviceName)
        }
        beginExistingProtocol(on: conn)
    }

    /// A loopback peer is either the tablet's app, which announces itself as
    /// soon as it connects, or its "is the Mac running?" probe, which waits
    /// for a byte and hangs up. Only the first may take over a stream; a peer
    /// that stays silent gets one only while nobody else is streaming.
    private func awaitUSBClient(on conn: NWConnection) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 256) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty {
                if self.connection === conn {
                    // Admitted as a silent client in the meantime.
                    self.inputBuffer.append(data)
                    self.processInputBuffer(connection: conn)
                } else {
                    self.admit(conn, initialInput: data)
                }
            } else if isComplete || error != nil {
                conn.cancel()
            }
        }

        // What the probe waits for. Harmless to a slow client: the display
        // config is sent again whenever it changes.
        networkQueue.asyncAfter(deadline: .now() + .milliseconds(100)) { [weak self, weak conn] in
            guard let self = self, let conn = conn, self.isPending(conn) else { return }
            conn.send(content: self.displayConfigMessage(), completion: .contentProcessed { _ in })
        }
        networkQueue.asyncAfter(deadline: .now() + Self.silentClientGrace) { [weak self, weak conn] in
            guard let self = self, let conn = conn, self.isPending(conn), self.connection == nil else { return }
            debugLog("USB client sent nothing — treating it as a legacy app")
            self.admit(conn)
        }
    }

    private func isPending(_ conn: NWConnection) -> Bool {
        pendingConnections.contains { $0 === conn }
    }

    @discardableResult
    private func removePending(_ conn: NWConnection) -> Bool {
        guard let index = pendingConnections.firstIndex(where: { $0 === conn }) else { return false }
        pendingConnections.remove(at: index)
        return true
    }

    /// True when the client came in on one of the Mac's VPN tunnel addresses.
    private static func isOverVPN(_ conn: NWConnection) -> Bool {
        guard case .hostPort(let host, _)? = conn.currentPath?.localEndpoint else { return false }
        return LANAddressResolver.vpnIPv4s().contains(host.addressString)
    }

    private func onConnectionReady(_ conn: NWConnection) {
        if conn.endpoint.isLoopback {
            debugLog("Client connected via loopback (USB) — skipping auth")
            awaitUSBClient(on: conn)
            return
        }
        guard expectedAuthToken != nil else {
            debugLog("Rejecting non-loopback client: wireless mode not active")
            conn.cancel()
            return
        }
        debugLog("Client connected via \(Self.isOverVPN(conn) ? "VPN" : "LAN") — running auth handshake")
        runAuthHandshake(connection: conn)
    }

    private func beginExistingProtocol(on conn: NWConnection) {
        startReceivingTouch(on: conn)
        processInputBuffer(connection: conn)

        // Give new clients a short chance to opt in before the first frame.
        // Legacy clients send no capability message, so we continue shortly
        // after this window with the old frame type.
        networkQueue.asyncAfter(deadline: .now() + .milliseconds(100)) { [weak self, weak conn] in
            guard let self = self, let conn = conn else { return }
            self.finishProtocolStartup(on: conn)
        }
    }

    private func finishProtocolStartup(on conn: NWConnection) {
        guard connection === conn, !isStopped, !connectionReady, !startupHeld else { return }

        if !startupPrepared, let prepare = onPrepareForClient {
            startupPrepared = true
            let key = clientIdentity?.id ?? DeviceProfileStore.fallbackKey(deviceName: handshakeDeviceName)
            let name = clientIdentity?.name.nilIfEmpty ?? handshakeDeviceName ?? ""
            if !prepare(key, name) {
                startupHeld = true
                debugLog("Startup held — applying this tablet's profile first")
                return
            }
        }

        let codec: StreamCodec = clientIsAvcOnly ? .h264 : .hevc
        if clientIsAvcOnly {
            // Safe to send: this client opted in via type 9. Must precede the
            // display config so the client knows the codec before it sizes
            // and configures its decoder.
            let msg = Data([WireMessage.codecSelected, codec.wireId])
            conn.send(content: msg, completion: .contentProcessed { _ in })
            debugLog("Sent codecSelected: H.264")
        }
        // Synchronous, before sendDisplaySize(): the handler switches the
        // encoder AND updates displayWidth/Height (clamped for H.264) so the
        // display config below carries decoder-safe dimensions.
        onCodecNegotiated?(codec)

        debugLog("Client connected - sending display config first")
        sendDisplaySize()
        connectionReady = true
        debugLog("Connection ready for frames (metadata=\(clientSupportsFrameMetadata ? "on" : "off"), codec=\(codec))")
        onClientConnected?()
    }

    private func runAuthHandshake(connection conn: NWConnection) {
        // Read fixed prefix [magic 4][token 32][name_len 1] = 37 bytes.
        conn.receive(minimumIncompleteLength: HandshakeCodec.fixedPrefixLen,
                     maximumLength: HandshakeCodec.fixedPrefixLen) { [weak self] prefixData, _, _, error in
            guard let self = self else { return }
            if let error = error {
                debugLog("Auth read error: \(error)")
                conn.cancel()
                return
            }
            guard let prefix = prefixData, prefix.count == HandshakeCodec.fixedPrefixLen else {
                self.sendAuthResponse(conn, status: .invalidMagic, thenClose: true)
                return
            }
            let prefixBytes = Array(prefix)
            if Array(prefixBytes[0..<4]) == HandshakeCodec.pairingRequestMagic {
                self.runPairingExchange(connection: conn, prefix: prefix)
                return
            }
            guard Array(prefixBytes[0..<4]) == HandshakeCodec.requestMagic else {
                self.sendAuthResponse(conn, status: .invalidMagic, thenClose: true)
                return
            }
            self.receiveNameSuffix(on: conn, prefix: prefix, onInvalid: {
                self.sendAuthResponse(conn, status: .invalidName, thenClose: true)
            }) { full in
                do {
                    let parsed = try HandshakeCodec.parseRequest(full)
                    if let expected = self.expectedAuthToken, WirelessAuth.validate(parsed.token, expected: expected) {
                        debugLog("Wireless auth OK — device: \(parsed.deviceName)")
                        self.sendAuthResponse(conn, status: .ok, thenClose: false)
                        self.admit(conn, deviceName: parsed.deviceName)
                    } else {
                        debugLog("Wireless auth rejected: token mismatch")
                        self.sendAuthResponse(conn, status: .invalidToken, thenClose: true)
                    }
                } catch HandshakeError.invalidMagic {
                    self.sendAuthResponse(conn, status: .invalidMagic, thenClose: true)
                } catch HandshakeError.invalidName {
                    self.sendAuthResponse(conn, status: .invalidName, thenClose: true)
                } catch {
                    self.sendAuthResponse(conn, status: .invalidMagic, thenClose: true)
                }
            }
        }
    }

    /// Reads the variable `[name N]` tail shared by SSWA and SSPC requests and
    /// hands back the full request bytes. `onInvalid` fires for a bad name
    /// length or a short read; read errors cancel the connection.
    private func receiveNameSuffix(
        on conn: NWConnection,
        prefix: Data,
        onInvalid: @escaping () -> Void,
        completion: @escaping (Data) -> Void
    ) {
        let nameLen = Int(Array(prefix)[36])
        guard (1...64).contains(nameLen) else {
            onInvalid()
            return
        }
        conn.receive(minimumIncompleteLength: nameLen, maximumLength: nameLen) { nameData, _, _, error in
            if let error = error {
                debugLog("Handshake name read error: \(error)")
                conn.cancel()
                return
            }
            guard let nameData = nameData, nameData.count == nameLen else {
                onInvalid()
                return
            }
            completion(prefix + nameData)
        }
    }

    /// Handles a pre-auth "SSPC" code-pairing request (issue #35). On a valid
    /// one-time code, answers with the real 32-byte token + Mac name and closes;
    /// the client then reconnects through the normal SSWA handshake.
    private func runPairingExchange(connection conn: NWConnection, prefix: Data) {
        receiveNameSuffix(on: conn, prefix: prefix, onInvalid: { [weak self] in
            self?.sendPairingResponse(conn, status: .invalidCode)
        }) { [weak self] full in
            guard let self = self else { return }
            do {
                let parsed = try HandshakeCodec.parsePairingRequest(full)
                switch self.consumePairingCode(candidate: parsed.code) {
                case .issued(let token):
                    debugLog("Pairing code accepted — issuing token to \(parsed.deviceName)")
                    self.sendPairingResponse(conn, status: .ok, token: token)
                    self.onPairingSuccess?(parsed.deviceName)
                case .rejected:
                    debugLog("Pairing code rejected")
                    self.sendPairingResponse(conn, status: .invalidCode)
                case .exhausted:
                    debugLog("Pairing code rejected — attempt budget exhausted, invalidating code")
                    self.sendPairingResponse(conn, status: .invalidCode)
                    self.onPairingCodeExhausted?()
                }
            } catch {
                // Malformed requests carry no code guess, so they don't touch
                // the attempt budget.
                debugLog("Malformed pairing request: \(error)")
                self.sendPairingResponse(conn, status: .invalidCode)
            }
        }
    }

    private enum PairingOutcome {
        case issued(Data)
        case rejected
        case exhausted
    }

    /// Single critical section for validate-and-consume: a correct guess nils
    /// the code before the token leaves the lock, and the attempt counter is
    /// bumped under the same lock — so neither double redemption nor
    /// budget-overrun is possible however requests are pipelined.
    private func consumePairingCode(candidate: String) -> PairingOutcome {
        pairingStateLock.withLock { state in
            guard let expected = state.code,
                  let token = self.expectedAuthToken,
                  PairingCode.validate(candidate, expected: expected) else {
                guard state.code != nil else { return .rejected }
                state.failedAttempts += 1
                if state.failedAttempts >= Self.maxPairingAttempts {
                    state.code = nil
                    state.failedAttempts = 0
                    return .exhausted
                }
                return .rejected
            }
            state.code = nil
            state.failedAttempts = 0
            return .issued(token)
        }
    }

    private func sendPairingResponse(_ conn: NWConnection, status: PairingStatus, token: Data? = nil) {
        let bytes = HandshakeCodec.encodePairingResponse(status: status, token: token, macName: pairingMacName)
        conn.send(content: bytes, completion: .contentProcessed { _ in
            // Pairing connections never stream: close after the reply either
            // way. On success the client reconnects with the issued token.
            conn.cancel()
        })
    }

    private func sendAuthResponse(_ conn: NWConnection, status: HandshakeStatus, thenClose: Bool) {
        let bytes = HandshakeCodec.encodeResponse(status: status)
        conn.send(content: bytes, completion: .contentProcessed { _ in
            if thenClose {
                debugLog("Auth rejected (\(status)), closing connection")
                conn.cancel()
            }
        })
    }

    /// The logical desktop the user picked. Purely informational: the client
    /// must size its decoder from displayConfig, never from this.
    func setDesktopSize(width: Int, height: Int) {
        desktopWidth = width
        desktopHeight = height
    }

    func setDisplaySize(width: Int, height: Int, rotation: Int = 0, flipHorizontal: Bool = false, flipVertical: Bool = false) {
        displayWidth = width
        displayHeight = height
        self.rotation = rotation
        self.flipHorizontal = flipHorizontal
        self.flipVertical = flipVertical
    }

    func updateDisplayTransform(rotation: Int, flipHorizontal: Bool, flipVertical: Bool) {
        self.rotation = rotation
        self.flipHorizontal = flipHorizontal
        self.flipVertical = flipVertical
        sendDisplaySize()
    }

    private func displayConfigMessage() -> Data {
        let transform = rotation + (flipHorizontal ? 1000 : 0) + (flipVertical ? 2000 : 0)
        var data = Data()
        data.append(WireMessage.displayConfig)
        data.append(contentsOf: withUnsafeBytes(of: Int32(displayWidth).bigEndian) { Data($0) })
        data.append(contentsOf: withUnsafeBytes(of: Int32(displayHeight).bigEndian) { Data($0) })
        data.append(contentsOf: withUnsafeBytes(of: Int32(transform).bigEndian) { Data($0) })
        return data
    }

    func sendDisplaySize() {
        guard let connection = connection else { return }

        connection.send(content: displayConfigMessage(), completion: .contentProcessed { _ in })
        debugLog("Sent display config: \(displayWidth)x\(displayHeight) @ \(rotation)°, h=\(flipHorizontal), v=\(flipVertical)")
        sendDesktopGeometry()
    }

    /// Follows every display config so the two can never disagree on screen.
    private func sendDesktopGeometry() {
        guard clientSupportsDesktopGeometry, let connection = connection else { return }
        guard desktopWidth > 0, desktopHeight > 0 else { return }

        var data = Data()
        data.append(WireMessage.desktopGeometry)
        data.append(contentsOf: withUnsafeBytes(of: Int32(desktopWidth).bigEndian) { Data($0) })
        data.append(contentsOf: withUnsafeBytes(of: Int32(desktopHeight).bigEndian) { Data($0) })
        connection.send(content: data, completion: .contentProcessed { _ in })
        debugLog("Sent desktop geometry: \(desktopWidth)x\(desktopHeight)")
    }

    private func startReceivingTouch(on conn: NWConnection) {
        isReceiving = true
        debugLog("Starting input receive loop... (touch=\(touchEnabled ? "on" : "off"))")

        // Use loop-based pattern instead of recursion to prevent stack overflow
        receiveQueue.async { [weak self] in
            self?.touchReceiveLoop(on: conn)
        }
    }

    /// Bound to one client: once another replaces it, the loop ends without
    /// touching the new client's state.
    private func touchReceiveLoop(on connection: NWConnection) {
        guard self.connection === connection, isReceiving, !isStopped else { return }

        connection.receive(minimumIncompleteLength: 1, maximumLength: 256) { [weak self] data, _, isComplete, error in
            guard let self = self, self.connection === connection, self.isReceiving, !self.isStopped else { return }

            if error != nil || isComplete {
                // The tablet hung up. Cancelling reports it now instead of
                // whenever the next frame fails to send.
                self.isReceiving = false
                self.inputBuffer.removeAll(keepingCapacity: true)
                connection.cancel()
                return
            }

            if let data = data, !data.isEmpty {
                self.inputBuffer.append(data)
                self.processInputBuffer(connection: connection)
            }

            self.receiveQueue.async {
                self.touchReceiveLoop(on: connection)
            }
        }
    }

    private func processInputBuffer(connection: NWConnection) {
        while let msgType = inputBuffer.first {
            switch msgType {
            case WireMessage.touchEvent:
                // Touch event: 1 type + 1 pointerCount + N*(4x+4y) + 4 action.
                // 1 finger: 14 bytes, 2 fingers: 22 bytes.
                guard inputBuffer.count >= 2 else { return }

                let pointerCount = Int(inputByte(at: 1))
                guard pointerCount == 1 || pointerCount == 2 else {
                    debugLog("Invalid touch pointer count: \(pointerCount)")
                    consumeInputBytes(1)
                    continue
                }

                let expectedSize = 2 + pointerCount * 8 + 4
                guard inputBuffer.count >= expectedSize else { return }

                let message = Data(inputBuffer.prefix(expectedSize))
                consumeInputBytes(expectedSize)

                // Drop early if host has touch disabled, after consuming exactly
                // this touch frame so coalesced ping/keyframe messages survive.
                if touchEnabled {
                    handleTouchMessage(message, pointerCount: pointerCount)
                }

            case WireMessage.ping:
                // Ping from client: echo back as pong (type=5) with client's timestamp.
                guard inputBuffer.count >= 9 else { return }

                let clientTimestamp = Data(inputBuffer.dropFirst().prefix(8))
                consumeInputBytes(9)

                var pong = Data(capacity: 9)
                pong.append(WireMessage.pong) // Type: Pong
                pong.append(clientTimestamp)
                connection.send(content: pong, completion: .contentProcessed { _ in })

            case WireMessage.keyframeRequest:
                // Keyframe request from Android decoder. The client sends a
                // two-byte message: type + flags.
                guard inputBuffer.count >= 2 else { return }

                let flags = inputByte(at: 1)
                consumeInputBytes(2)
                onKeyframeRequested?((flags & 1) != 0)

            case WireMessage.clientSupportsFrameMetadata:
                // One-byte opt-in from newer clients. Keeping this payload-free
                // lets older hosts safely ignore it without misaligning input.
                consumeInputBytes(1)
                if !clientSupportsFrameMetadata {
                    clientSupportsFrameMetadata = true
                    debugLog("Client supports video frame metadata")
                }
                finishProtocolStartup(on: connection)

            case WireMessage.clientAvcOnly:
                // Payload-free opt-in (same convention as type 8): the client
                // has no HEVC decoder, stream H.264 instead. Clients send this
                // BEFORE type 8, so it lands before finishProtocolStartup runs.
                consumeInputBytes(1)
                if !clientIsAvcOnly {
                    clientIsAvcOnly = true
                    debugLog("Client is AVC-only — will negotiate H.264")
                }

            case WireMessage.clientDecoderLimits:
                // Type + 4 payload bytes: [w-hi][w-lo][h-hi][h-lo], 7 data
                // bits each with the high bit always set (old hosts skip the
                // payload harmlessly). Sent BEFORE type 8, like type 9.
                guard inputBuffer.count >= 5 else { return }

                let payload = (1...4).map { inputByte(at: $0) }
                consumeInputBytes(5)
                guard payload.allSatisfy({ $0 & 0x80 != 0 }) else {
                    debugLog("Malformed decoder-limits payload — ignoring")
                    continue
                }
                let w = (Int(payload[0] & 0x7F) << 7) | Int(payload[1] & 0x7F)
                let h = (Int(payload[2] & 0x7F) << 7) | Int(payload[3] & 0x7F)
                // Anything below QVGA-ish is a nonsense report — ignore it.
                if w >= 256 && h >= 256 {
                    clientDecodeLimits = (w, h)
                    debugLog("Client decoder limit: \(w)x\(h)")
                    // Arrived after the 100 ms legacy grace already finished
                    // startup (slow link, slow device): re-negotiate now so the
                    // limit still takes effect instead of waiting for the next
                    // restart. The handler re-sends the display config itself
                    // when the encode size changes.
                    if connectionReady {
                        debugLog("Decoder limit arrived late — re-negotiating")
                        let before = (displayWidth, displayHeight)
                        onCodecNegotiated?(clientIsAvcOnly ? .h264 : .hevc)
                        if (displayWidth, displayHeight) != before {
                            sendDisplaySize()
                        }
                    }
                }

            case WireMessage.clientDecoderLimitTable:
                // Type + 12 payload bytes: one (w, h) pair per
                // CodecLimits.tableFps entry, in order, each in the type-11
                // encoding. Sent BEFORE type 8, like type 11.
                let payloadCount = 4 * CodecLimits.tableFps.count
                guard inputBuffer.count >= 1 + payloadCount else { return }

                let payload = (1...payloadCount).map { inputByte(at: $0) }
                consumeInputBytes(1 + payloadCount)
                guard payload.allSatisfy({ $0 & 0x80 != 0 }) else {
                    debugLog("Malformed decoder-limit-table payload — ignoring")
                    continue
                }
                var table: [Int: (width: Int, height: Int)] = [:]
                for (i, fps) in CodecLimits.tableFps.enumerated() {
                    let w = (Int(payload[4 * i] & 0x7F) << 7) | Int(payload[4 * i + 1] & 0x7F)
                    let h = (Int(payload[4 * i + 2] & 0x7F) << 7) | Int(payload[4 * i + 3] & 0x7F)
                    // Anything below QVGA-ish is a nonsense report — drop the whole table.
                    guard w >= 256, h >= 256 else {
                        table.removeAll()
                        break
                    }
                    table[fps] = (w, h)
                }
                guard !table.isEmpty else {
                    debugLog("Decoder limit table has a nonsense entry — ignoring")
                    continue
                }
                clientDecodeLimitTable = table
                let desc = CodecLimits.tableFps.compactMap { fps in table[fps].map { "\(fps)fps=\($0.width)x\($0.height)" } }
                debugLog("Client decoder limit table: \(desc.joined(separator: ", "))")
                if connectionReady {
                    // Same late-arrival handling as type 11.
                    debugLog("Decoder limit table arrived late — re-negotiating")
                    let before = (displayWidth, displayHeight)
                    onCodecNegotiated?(clientIsAvcOnly ? .h264 : .hevc)
                    if (displayWidth, displayHeight) != before {
                        sendDisplaySize()
                    }
                }

            case WireMessage.clientSupportsDesktopGeometry:
                // Payload-free opt-in (same convention as types 8 and 9), sent
                // BEFORE type 8 so it lands before finishProtocolStartup runs.
                consumeInputBytes(1)
                if !clientSupportsDesktopGeometry {
                    clientSupportsDesktopGeometry = true
                    debugLog("Client reads displayConfig as the encoded size")
                    // Late opt-in (after startup): the display config already
                    // went out without geometry, so send it on its own.
                    if connectionReady { sendDesktopGeometry() }
                }

            case WireMessage.clientIdentity:
                // Type + DeviceIdentityCodec payload (32-byte UUID, count
                // byte, 2×count name bytes; all high-bit). Sent BEFORE type 8
                // so the identity is known when the profile is chosen.
                guard inputBuffer.count >= 1 + DeviceIdentityCodec.headerLength else { return }
                let countByte = inputByte(at: DeviceIdentityCodec.encodedUUIDLength + 1)
                guard let payloadLength = DeviceIdentityCodec.payloadLength(countByte: countByte) else {
                    debugLog("Malformed identity count byte — ignoring")
                    consumeInputBytes(1)
                    continue
                }
                guard inputBuffer.count >= 1 + payloadLength else { return }

                let payload = Data(inputBuffer.dropFirst().prefix(payloadLength))
                consumeInputBytes(1 + payloadLength)
                guard let parsed = DeviceIdentityCodec.decode(payload) else {
                    debugLog("Malformed identity payload — ignoring")
                    continue
                }
                if clientIdentity == nil {
                    clientIdentity = parsed
                    debugLog("Client identity: \(parsed.id) (\(parsed.name.isEmpty ? "unnamed" : parsed.name))")
                    if startupPrepared {
                        // Landed after the legacy grace already started the
                        // stream: this session keeps its settings, the
                        // tablet's profile applies on its next connection.
                        debugLog("Identity arrived after startup — profile applies on next connect")
                    }
                }

            default:
                debugLog("Unknown client input type: \(msgType)")
                consumeInputBytes(1)
            }
        }
    }

    /// Finish a startup that onPrepareForClient held. Safe to call from any
    /// thread, and a no-op if that client has gone in the meantime.
    func resumeProtocolStartup() {
        networkQueue.async { [weak self] in
            guard let self = self, self.startupHeld, let conn = self.connection else { return }
            self.startupHeld = false
            self.finishProtocolStartup(on: conn)
        }
    }

    private func handleTouchMessage(_ data: Data, pointerCount: Int) {
        let x1 = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 2, as: Float.self) }
        let y1 = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 6, as: Float.self) }

        var x2: Float = 0
        var y2: Float = 0
        if pointerCount >= 2 {
            x2 = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 10, as: Float.self) }
            y2 = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 14, as: Float.self) }
        }

        let actionOffset = 2 + pointerCount * 8
        let action = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: actionOffset, as: Int32.self) }

        DispatchQueue.main.async {
            self.onTouchEvent?(x1, y1, Int(action), pointerCount, x2, y2)
        }
    }

    private func inputByte(at offset: Int) -> UInt8 {
        inputBuffer[inputBuffer.index(inputBuffer.startIndex, offsetBy: offset)]
    }

    private func consumeInputBytes(_ count: Int) {
        let endIndex = inputBuffer.index(inputBuffer.startIndex, offsetBy: count)
        inputBuffer.removeSubrange(inputBuffer.startIndex..<endIndex)
    }

    func sendFrame(_ data: Data, timestamp: UInt64, isKeyframe: Bool = false) {
        guard let connection = connection, !isStopped, connectionReady else { return }

        // With short-GOP encoding, a fresh client must start on a keyframe —
        // sending P-frames before the first IDR would feed garbage to its decoder.
        if waitingForSyncFrame {
            guard isKeyframe else {
                droppedFrames += 1
                return
            }
            waitingForSyncFrame = false
            debugLog("First keyframe sent to new client")
        }

        // No frame-age dropping or backpressure — send everything immediately.
        // The encode queue depth limit (2 pending) in ScreenCapture handles flow control.
        frameQueue.async { [weak self] in
            guard let self = self else { return }

            let packet = self.makeFramePacket(data, timestamp: timestamp, isKeyframe: isKeyframe)

            connection.send(content: packet, completion: .contentProcessed { error in
                if error != nil {
                    self.droppedFrames += 1
                }
            })

            // Track frame age at send time for pipeline profiling
            let sendAge = DispatchTime.now().uptimeNanoseconds - timestamp
            self.updateStats(bytes: data.count, frameAgeNs: sendAge)
        }
    }

    private func makeFramePacket(_ data: Data, timestamp: UInt64, isKeyframe: Bool) -> Data {
        if clientSupportsFrameMetadata {
            var packet = Data(capacity: data.count + 14)
            packet.append(WireMessage.videoFrameWithMetadata)
            appendFrameSize(data.count, to: &packet)
            packet.append(isKeyframe ? 1 : 0)
            var captureTimestamp = timestamp.bigEndian
            withUnsafeBytes(of: &captureTimestamp) { packet.append(contentsOf: $0) }
            packet.append(data)
            return packet
        }

        // Keep legacy frame type 0 for clients that do not advertise
        // metadata support; remove after legacy clients age out.
        var packet = Data(capacity: data.count + 5)
        packet.append(WireMessage.legacyVideoFrame)
        appendFrameSize(data.count, to: &packet)
        packet.append(data)
        return packet
    }

    private func appendFrameSize(_ size: Int, to packet: inout Data) {
        var frameSize = Int32(size).bigEndian
        withUnsafeBytes(of: &frameSize) { packet.append(contentsOf: $0) }
    }

    // Pipeline profiling: track frame age at send time
    private var totalFrameAgeNs: UInt64 = 0
    private var profiledFrameCount: UInt64 = 0

    private func updateStats(bytes: Int, frameAgeNs: UInt64 = 0) {
        bytesSent += UInt64(bytes)
        frameCount += 1
        if frameAgeNs > 0 {
            totalFrameAgeNs += frameAgeNs
            profiledFrameCount += 1
        }

        let now = DispatchTime.now()
        let elapsed = Double(now.uptimeNanoseconds - lastStatsTime.uptimeNanoseconds) / 1_000_000_000

        if elapsed >= 1.0 {
            let mbps = Double(bytesSent * 8) / elapsed / 1_000_000
            let fps = Double(frameCount) / elapsed
            onStats?(fps, mbps)

            // Log pipeline latency profile
            if profiledFrameCount > 0 {
                let avgAgeMs = Double(totalFrameAgeNs) / Double(profiledFrameCount) / 1_000_000.0
                debugLog("Pipeline: \(String(format: "%.1f", fps))fps, \(String(format: "%.1f", mbps))Mbps, avg frame age: \(String(format: "%.1f", avgAgeMs))ms, dropped: \(droppedFrames)")
            }

            bytesSent = 0
            frameCount = 0
            droppedFrames = 0
            totalFrameAgeNs = 0
            profiledFrameCount = 0
            lastStatsTime = now
        }
    }

    func stop() {
        isStopped = true
        isReceiving = false

        // Wait for pending operations before cancelling
        frameQueue.sync {}
        receiveQueue.sync {}

        connection?.cancel()
        listener?.cancel()
        connection = nil
        listener = nil
        networkQueue.async { [self] in
            pendingConnections.forEach { $0.cancel() }
            pendingConnections.removeAll()
            // One that was being admitted while stop() ran.
            connection?.cancel()
            connection = nil
        }
    }
}

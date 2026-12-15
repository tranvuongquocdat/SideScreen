import Foundation
import Network
import XCTest
@testable import SideScreen

/// USB and Wi-Fi share one listener, and the stream only changes hands once
/// the newcomer has been let in (#69, #70).
final class StreamingServerAdmissionTests: XCTestCase {
    private let token = Data(repeating: 7, count: 32)

    /// A raw TCP client that collects everything the server sends.
    private final class Client {
        let conn: NWConnection
        private let lock = NSLock()
        private var bytes = Data()
        private var ended = false

        init(host: String, port: UInt16) {
            conn = NWConnection(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
            conn.start(queue: DispatchQueue(label: "StreamingServerAdmissionTests.client"))
            read()
        }

        private func read() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, isComplete, error in
                guard let self = self else { return }
                let done = isComplete || error != nil
                self.lock.withLock {
                    self.bytes.append(data ?? Data())
                    self.ended = self.ended || done
                }
                if !done { self.read() }
            }
        }

        func send(_ data: Data) { conn.send(content: data, completion: .contentProcessed { _ in }) }
        var received: Data { lock.withLock { bytes } }
        var isClosed: Bool { lock.withLock { ended } }
    }

    private func eventually(_ what: String, _ condition: () -> Bool) async throws {
        for _ in 0..<150 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail("Timed out: \(what)")
    }

    private func settle() async throws { try await Task.sleep(nanoseconds: 400_000_000) }

    private func makeServer(wifi: Bool = true) async throws -> (StreamingServer, UInt16) {
        let server = StreamingServer(port: 0)
        server.expectedAuthToken = wifi ? token : nil
        try await server.start()
        return (server, try XCTUnwrap(server.boundPort))
    }

    private func lanHost() throws -> String {
        guard let host = LANAddressResolver.primaryIPv4() else { throw XCTSkip("no LAN address on this machine") }
        return host
    }

    private func wifiHello(_ token: Data) -> Data {
        Data(HandshakeCodec.requestMagic) + token + Data([3]) + Data("Tab".utf8)
    }

    func testUSBThenWiFiThenUSBOnOneServer() async throws {
        let host = try lanHost()
        let (server, port) = try await makeServer()
        defer { server.stop() }

        let usb = Client(host: "127.0.0.1", port: port)
        usb.send(Data([8]))
        try await eventually("USB streams") { usb.received.first == 1 }

        let wifi = Client(host: host, port: port)
        wifi.send(wifiHello(token))
        try await eventually("Wi-Fi streams") { wifi.received.count >= 5 + 13 }
        try await eventually("USB was replaced") { usb.isClosed }

        let usbAgain = Client(host: "127.0.0.1", port: port)
        usbAgain.send(Data([8]))
        try await eventually("USB streams again") { usbAgain.received.first == 1 }
        try await eventually("Wi-Fi was replaced") { wifi.isClosed }
    }

    func testRejectedAndSilentPeersLeaveTheStreamAlone() async throws {
        let host = try lanHost()
        let (server, port) = try await makeServer()
        defer { server.stop() }
        var disconnects = 0
        server.onClientDisconnected = { disconnects += 1 }

        let usb = Client(host: "127.0.0.1", port: port)
        usb.send(Data([8]))
        try await eventually("USB streams") { usb.received.first == 1 }

        let scan = Client(host: host, port: port)
        let stranger = Client(host: host, port: port)
        stranger.send(wifiHello(Data(repeating: 9, count: 32)))
        try await eventually("wrong token is closed") { stranger.isClosed }

        // The tablet's checklist: wait for one byte, then hang up.
        let probe = Client(host: "127.0.0.1", port: port)
        try await eventually("probe is answered") { probe.received.first == 1 }
        probe.conn.cancel()
        scan.conn.cancel()
        try await Task.sleep(nanoseconds: 1_300_000_000)

        XCTAssertFalse(usb.isClosed)
        XCTAssertEqual(disconnects, 0)
        let before = usb.received.count
        usb.send(Data([4]) + Data(repeating: 0, count: 8))
        try await eventually("stream still answers pings") { usb.received.count == before + 9 }
    }

    func testWiFiIsRefusedWhenSwitchedOff() async throws {
        let host = try lanHost()
        let (server, port) = try await makeServer(wifi: false)
        defer { server.stop() }

        let wifi = Client(host: host, port: port)
        wifi.send(wifiHello(token))
        try await eventually("Wi-Fi refused") { wifi.isClosed }
        XCTAssertTrue(wifi.received.isEmpty)
    }

    func testSilentLegacyUSBClientIsAdmittedAfterGrace() async throws {
        let (server, port) = try await makeServer()
        defer { server.stop() }
        var connects = 0
        server.onClientConnected = { connects += 1 }

        let legacy = Client(host: "127.0.0.1", port: port)
        try await settle()
        XCTAssertEqual(connects, 0)
        try await eventually("legacy app admitted") { connects == 1 }
        XCTAssertFalse(legacy.isClosed)
    }

    /// The no-monitor fallback: Wi-Fi opens and closes on a running server.
    func testWiFiOpensAndClosesWithoutARestart() async throws {
        let host = try lanHost()
        let (server, port) = try await makeServer(wifi: false)
        defer { server.stop() }

        server.expectedAuthToken = token
        let first = Client(host: host, port: port)
        first.send(wifiHello(token))
        try await eventually("Wi-Fi streams once opened") { first.received.count >= 5 + 13 }

        // Fallback never installs a code, so pairing must fail.
        let pairing = Client(host: host, port: port)
        pairing.send(Data(HandshakeCodec.pairingRequestMagic) + Data("12345678".utf8)
            + Data(repeating: 0, count: 24) + Data([3]) + Data("New".utf8))
        try await eventually("pairing refused") { pairing.isClosed }
        XCTAssertEqual(Array(pairing.received), HandshakeCodec.pairingResponseMagic + [PairingStatus.invalidCode.rawValue])

        server.expectedAuthToken = nil
        let second = Client(host: host, port: port)
        second.send(wifiHello(token))
        try await eventually("new Wi-Fi client refused once closed") { second.isClosed }
        XCTAssertTrue(second.received.isEmpty)
        XCTAssertFalse(first.isClosed, "the running stream stays")
    }

    func testTokenResetDropsWiFiAndRefusesTheOldToken() async throws {
        let host = try lanHost()
        let (server, port) = try await makeServer()
        defer { server.stop() }
        let fresh = Data(repeating: 8, count: 32)

        let wifi = Client(host: host, port: port)
        wifi.send(wifiHello(token))
        try await eventually("Wi-Fi streams") { wifi.received.count >= 5 + 13 }
        server.revokeAuthToken(replacement: fresh)
        try await eventually("Wi-Fi dropped") { wifi.isClosed }

        let old = Client(host: host, port: port)
        old.send(wifiHello(token))
        try await eventually("old token refused") { old.isClosed }
        XCTAssertEqual(old.received.last, HandshakeStatus.invalidToken.rawValue)

        let usb = Client(host: "127.0.0.1", port: port)
        usb.send(Data([8]))
        try await eventually("USB streams") { usb.received.first == 1 }
        server.revokeAuthToken(replacement: token)
        try await settle()
        XCTAssertFalse(usb.isClosed, "a reset leaves USB alone")
    }

    /// A probe whose app was frozen half way looks like a silent old client.
    func testSilentUSBPeerDoesNotReplaceAStream() async throws {
        let (server, port) = try await makeServer()
        defer { server.stop() }
        let usb = Client(host: "127.0.0.1", port: port)
        usb.send(Data([8]))
        try await eventually("USB streams") { usb.received.first == 1 }

        let silent = Client(host: "127.0.0.1", port: port)
        try await Task.sleep(nanoseconds: 1_500_000_000)
        XCTAssertFalse(usb.isClosed)
        silent.conn.cancel()
    }

    func testIdleNetworkConnectionsAreCappedAndDoNotShutATabletOut() async throws {
        let host = try lanHost()
        let (server, port) = try await makeServer()
        defer { server.stop() }
        let cap = StreamingServer.maxPendingNetworkConnections

        var idle: [Client] = []
        for _ in 0..<(cap + 4) { idle.append(Client(host: host, port: port)) }
        try await eventually("idle ones past the cap are closed") { idle.filter(\.isClosed).count == 4 }

        let wifi = Client(host: host, port: port)
        wifi.send(wifiHello(token))
        try await eventually("a paired tablet still gets in") { wifi.received.count >= 5 + 13 }
    }

    /// No frame is sent here, so only the hang-up itself can end the session.
    func testHangUpIsReportedWithoutAFrameBeingSent() async throws {
        let (server, port) = try await makeServer()
        defer { server.stop() }
        var disconnects = 0
        server.onClientDisconnected = { disconnects += 1 }
        let usb = Client(host: "127.0.0.1", port: port)
        usb.send(Data([8]))
        try await eventually("USB streams") { usb.received.first == 1 }
        usb.conn.send(content: nil, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in })
        try await eventually("disconnect reported") { disconnects == 1 }
        try await settle()
        XCTAssertEqual(disconnects, 1)
    }
}

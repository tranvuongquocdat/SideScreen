import Foundation

enum PairingURL {
    /// `altHosts`: other addresses of this Mac (its VPN address, for one) on
    /// the same port. The tablet tries them next to `host` and keeps whichever
    /// answers; a tablet app that predates the parameter ignores it.
    static func build(host: String, port: UInt16, token: Data, name: String, altHosts: [String] = []) -> String {
        let tokenStr = base64URLEncode(token)
        var nameAllowed = CharacterSet.urlQueryAllowed
        nameAllowed.remove(charactersIn: "&=?#")
        let nameEncoded = name.addingPercentEncoding(withAllowedCharacters: nameAllowed) ?? ""
        let alt = altHosts.isEmpty ? "" : "&alt=\(altHosts.joined(separator: ","))"
        return "sidescreen://\(host):\(port)?t=\(tokenStr)&name=\(nameEncoded)\(alt)"
    }

    static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

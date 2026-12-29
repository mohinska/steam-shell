import Foundation

/// The cookie that says who is signed in to the store: "<account>||<token>"; the token knows when it ends.
struct SessionCookie: Equatable {
    let account: String
    let ends: Date

    init?(_ value: String) {
        let parts = (value.removingPercentEncoding ?? value).components(separatedBy: "||")
        guard parts.count == 2, parts[0].count == 17, parts[0].allSatisfy(\.isNumber) else { return nil }
        let token = parts[1].split(separator: ".")
        guard token.count == 3 else { return nil }
        var body = token[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while body.count % 4 != 0 { body += "=" }
        struct Claims: Decodable { let exp: Double }
        guard let data = Data(base64Encoded: body), let claims = try? JSONDecoder().decode(Claims.self, from: data) else { return nil }
        account = parts[0]
        ends = Date(timeIntervalSince1970: claims.exp)
    }

    func works(now: Date = .now) -> Bool { ends.timeIntervalSince(now) > 60 }
}

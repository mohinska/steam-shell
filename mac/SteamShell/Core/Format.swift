import Foundation

enum Format {
    private static let symbols = ["USD": "$", "GBP": "£", "EUR": "€", "UAH": "₴", "PLN": "zł", "JPY": "¥", "CNY": "¥", "KRW": "₩", "INR": "₹",
                                  "ILS": "₪", "KZT": "₸", "VND": "₫", "THB": "฿", "PHP": "₱", "CRC": "₡", "NOK": "kr", "BRL": "R$"]

    /// The sign of a currency, or its three letters: many dollars and pesos share one sign.
    static func symbol(_ currency: String) -> String { symbols[currency] ?? currency }

    /// 12345 UAH -> "123.45 ₴", 129900 UAH -> "1 299 ₴"
    static func price(_ hundredths: Int, _ currency: String) -> String {
        let first = currency == "USD" || currency == "GBP"
        var whole = String(hundredths / 100), groups: [String] = []
        while whole.count > 3 {
            groups.insert(String(whole.suffix(3)), at: 0)
            whole = String(whole.dropLast(3))
        }
        let rest = hundredths % 100
        let number = ([whole] + groups).joined(separator: first ? "," : "\u{A0}") + (rest == 0 ? "" : rest < 10 ? ".0\(rest)" : ".\(rest)")
        return first ? symbol(currency) + number : number + " " + symbol(currency)
    }

    static func price(_ price: Price?, free: Bool = false) -> String {
        if let price { return price.final == 0 ? "Free" : self.price(price.final, price.currency) }
        return free ? "Free" : "No price"
    }

    /// 2480 minutes -> "41:20"
    static func hours(_ minutes: Int) -> String {
        let rest = minutes % 60
        return "\(minutes / 60):" + (rest < 10 ? "0\(rest)" : "\(rest)")
    }

    static func played(_ date: Date?, now: Date = .now) -> String {
        guard let date else { return "Not played yet" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateTimeStyle = .named
        return "Played " + formatter.localizedString(for: min(date, now), relativeTo: now)
    }

    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "en_GB")))
    }

    static func size(_ bytes: Int) -> String {
        bytes >= 1_000_000_000 ? String(format: "%.1f GB", Double(bytes) / 1_000_000_000) : "\(max(bytes / 1_000_000, 1)) MB"
    }

    static func moment(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year().hour().minute().locale(Locale(identifier: "en_GB")))
    }

    /// 80 for a price cut to a fifth, 0 without a discount
    static func discount(_ price: Price?) -> Int {
        guard let price, price.initial > price.final, price.initial > 0 else { return 0 }
        return Int((Double(price.initial - price.final) * 100 / Double(price.initial)).rounded())
    }

    static func share(_ percent: Double?) -> String {
        guard let percent else { return "" }
        return percent < 10 ? String(format: "%.1f%%", percent) : String(format: "%.0f%%", percent)
    }

    /// Descriptions in the store come with HTML entities.
    static func plain(_ text: String) -> String {
        let entities = ["&quot;": "\"", "&#39;": "'", "&lt;": "<", "&gt;": ">", "&nbsp;": " ", "&reg;": "®", "&trade;": "™", "&amp;": "&"]
        var out = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (entity, sign) in entities where entity != "&amp;" { out = out.replacingOccurrences(of: entity, with: sign) }
        return out.replacingOccurrences(of: "&amp;", with: "&")
    }
}

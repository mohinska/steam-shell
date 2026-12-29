import Foundation

enum Format {
    /// 12345 UAH -> "123.45 ₴", 3300 UAH -> "33 ₴"
    static func price(_ hundredths: Int, _ currency: String) -> String {
        let whole = hundredths / 100, rest = hundredths % 100
        let number = rest == 0 ? "\(whole)" : "\(whole)." + (rest < 10 ? "0\(rest)" : "\(rest)")
        switch currency {
        case "USD": return "$" + number
        case "GBP": return "£" + number
        case "EUR": return number + " €"
        case "UAH": return number + " ₴"
        case "PLN": return number + " zł"
        default: return number + " " + currency
        }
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

    static func share(_ percent: Double?) -> String {
        guard let percent else { return "" }
        return percent < 10 ? String(format: "%.1f%%", percent) : String(format: "%.0f%%", percent)
    }

    /// Descriptions in the store come with HTML entities.
    static func plain(_ text: String) -> String {
        let entities = ["&quot;": "\"", "&#39;": "'", "&lt;": "<", "&gt;": ">", "&nbsp;": " ", "&amp;": "&"]
        var out = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (entity, sign) in entities where entity != "&amp;" { out = out.replacingOccurrences(of: entity, with: sign) }
        return out.replacingOccurrences(of: "&amp;", with: "&")
    }
}

import Foundation

/// A country whose prices the store can show. One for every currency of Steam, and one for every group of countries
/// that pays in dollars at its own prices.
/// The list: https://partner.steamgames.com/doc/store/pricing/currencies
struct StoreRegion: Identifiable, Hashable, Sendable {
    /// two letters, as the store wants them
    let id: String
    let name: String
    let currency: String

    var label: String { "\(name), \(Format.symbol(currency))" }

    static func currency(of id: String) -> String { all.first { $0.id == id }?.currency ?? "USD" }

    static let all: [StoreRegion] = [
        ("AU", "Australia", "AUD"), ("BR", "Brazil", "BRL"), ("CA", "Canada", "CAD"), ("CL", "Chile", "CLP"), ("CN", "China", "CNY"),
        ("CO", "Colombia", "COP"), ("CR", "Costa Rica", "CRC"), ("DE", "Eurozone", "EUR"), ("HK", "Hong Kong", "HKD"), ("IN", "India", "INR"),
        ("ID", "Indonesia", "IDR"), ("IL", "Israel", "ILS"), ("JP", "Japan", "JPY"), ("KZ", "Kazakhstan", "KZT"), ("KW", "Kuwait", "KWD"),
        ("MY", "Malaysia", "MYR"), ("MX", "Mexico", "MXN"), ("NZ", "New Zealand", "NZD"), ("NO", "Norway", "NOK"), ("PE", "Peru", "PEN"),
        ("PH", "Philippines", "PHP"), ("PL", "Poland", "PLN"), ("QA", "Qatar", "QAR"), ("RU", "Russia", "RUB"), ("SA", "Saudi Arabia", "SAR"),
        ("SG", "Singapore", "SGD"), ("ZA", "South Africa", "ZAR"), ("KR", "South Korea", "KRW"), ("CH", "Switzerland", "CHF"),
        ("TW", "Taiwan", "TWD"), ("TH", "Thailand", "THB"), ("UA", "Ukraine", "UAH"), ("AE", "United Arab Emirates", "AED"),
        ("GB", "United Kingdom", "GBP"), ("US", "United States", "USD"), ("UY", "Uruguay", "UYU"), ("VN", "Vietnam", "VND"),
        ("GE", "Caucasus, Central Asia, Moldova", "USD"), ("AR", "Latin America, other countries", "USD"),
        ("TR", "Turkey, Middle East, North Africa", "USD"), ("PK", "South Asia, other countries", "USD"),
    ].map { StoreRegion(id: $0.0, name: $0.1, currency: $0.2) }
}

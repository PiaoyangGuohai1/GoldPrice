import Foundation

// A one-shot JSON entry point using the same feeds as the menu bar app.
@main
struct Quotes {
    static let markets = [
        ["id": "minsheng", "provider": "JD", "unit": "CNY/g"],
        ["id": "icbc", "provider": "JD", "unit": "CNY/g"],
        ["id": "zheshang", "provider": "JD", "unit": "CNY/g"],
        ["id": "london", "provider": "Sina XAU", "unit": "USD/troy oz"],
        ["id": "newyork", "provider": "Sina GC", "unit": "USD/troy oz"],
    ]

    static func emit(_ object: [String: Any], code: Int32 = 0) throws -> Never {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        FileHandle.standardOutput.write(data + Data([10]))
        exit(code)
    }

    static func main() async throws {
        let args = Array(CommandLine.arguments.dropFirst())
        if args == ["--describe"] {
            try emit(["name": "jdgold", "markets": markets])
        }
        guard args == ["--json"] else {
            try emit(["status": "error", "error": "Use --describe or --json"], code: 2)
        }
        let prices = await GoldPriceService.shared.fetchAllPrices()
        var available = [[String: String]]()
        var missing = [String]()
        for var row in markets {
            guard let name = row["id"] else { continue }
            let raw = prices.priceInfo(for: name).price
            guard let value = Double(raw), value.isFinite, value > 0 else {
                missing.append(name)
                continue
            }
            row["price"] = raw
            available.append(row)
        }
        let status = available.isEmpty ? "error" : (missing.isEmpty ? "ok" : "partial")
        try emit(["status": status, "quotes": available, "unavailable": missing,
                  "retrieved_at": ISO8601DateFormatter().string(from: Date())], code: available.isEmpty ? 1 : 0)
    }
}

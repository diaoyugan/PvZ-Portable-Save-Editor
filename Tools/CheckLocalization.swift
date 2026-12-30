import Foundation

// Read the resources packaged by Xcode, including strings used outside SwiftUI.
@main
struct CheckLocalization {
    static func main() throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        guard let root = Bundle(url: url) else { fatalError("Missing app bundle") }
        precondition(AppLanguage.system.resources(in: root) == root)
        var keys: Set<String>?
        for language in [AppLanguage.english, .chinese] {
            let bundle = language.resources(in: root)
            let file = url.appendingPathComponent("\(language.rawValue).lproj/Localizable.strings")
            let values = try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: file))
            if let keys { precondition(keys == Set(values.keys)) }
            keys = Set(values.keys)
            for (key, value) in values {
                precondition(!value.isEmpty && bundle.localizedString(forKey: key, value: nil, table: nil) == value, key)
            }
            let id: UInt32 = 42
            let label = String(localized: "playerNumber \(id)", bundle: bundle, locale: language.locale)
            precondition(label == (language == .english ? "Player 42" : "玩家 42"))
            print("\(language.rawValue) verified \(values.count) packaged strings")
        }
    }
}

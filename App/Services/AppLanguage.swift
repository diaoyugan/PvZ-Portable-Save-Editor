import Foundation

enum AppLanguage: String {
    case system
    case english = "en"
    case chinese = "zh-Hans"

    static let key = "editorLanguage"

    static var current: Self {
        Self(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system
    }

    var locale: Locale {
        self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue)
    }

    // SwiftUI's locale does not affect Foundation lookups for computed strings.
    var bundle: Bundle { resources(in: .main) }

    func resources(in root: Bundle) -> Bundle {
        guard self != .system,
              let url = root.url(forResource: rawValue, withExtension: "lproj"),
              let localized = Bundle(url: url) else { return root }
        return localized
    }
}

func appText(_ key: String.LocalizationValue) -> String {
    let language = AppLanguage.current
    return String(localized: key, bundle: language.bundle, locale: language.locale)
}

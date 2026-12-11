import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case system, italian, english

    /// The language actually used: `.system` follows the Mac's preferred languages.
    public var resolvedIsEnglish: Bool {
        switch self {
        case .italian: return false
        case .english: return true
        case .system: return !(Locale.preferredLanguages.first ?? "en").lowercased().hasPrefix("it")
        }
    }
}

/// Process-wide UI language. Set from the settings on the main thread.
public enum L10n {
    public static var isEnglish = AppLanguage.system.resolvedIsEnglish
    public static func apply(_ l: AppLanguage) { isEnglish = l.resolvedIsEnglish }
    public static var locale: Locale { Locale(identifier: isEnglish ? "en_US" : "it_IT") }
}

/// Picks the Italian or English string for the current UI language.
public func tr(_ it: String, _ en: String) -> String { L10n.isEnglish ? en : it }

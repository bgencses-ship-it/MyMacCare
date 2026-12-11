import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case tr = "tr"
    case en = "en"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .tr: return "TR"
        case .en: return "EN"
        }
    }

    var fullName: String {
        switch self {
        case .tr: return "Türkçe"
        case .en: return "English"
        }
    }
}

enum L10n {
    static func t(_ tr: String, _ en: String, lang: AppLanguage) -> String {
        lang == .tr ? tr : en
    }
}

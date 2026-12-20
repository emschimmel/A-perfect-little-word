import Foundation
@testable import APerfectLittleWorld

/// Test shorthands only. Production code resolves languages from the bundled locales.
extension Preferences.Language {
    static let nl = Preferences.Language("nl")
    static let en = Preferences.Language("en")
}

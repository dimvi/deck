import Foundation

/// Returns the user-facing text for `key` in the current language.
/// The key is the English text itself; translations live in `Resources/<lang>.lproj/Localizable.strings`.
/// A missing translation falls back to the English key.
func L(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: key, table: nil)
}

/// Same as `L(_:)`, then fills printf-style placeholders (`%@`, `%d`, `%lld`, positional `%1$@`).
func L(_ key: String, _ args: CVarArg...) -> String {
    String(format: L(key), arguments: args)
}

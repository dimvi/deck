import Foundation
import Observation

/// What to allow a site
enum PermissionDecision: String, Codable {
    case ask, allow, block

    var label: String {
        switch self { case .ask: L("Ask"); case .allow: L("Allow"); case .block: L("Block") }
    }
}

/// Kinds of permissions remembered per site. External apps are remembered per URL scheme (`app:zoommtg`).
enum PermissionKey: Hashable {
    case camera, microphone, location, notifications, popups, downloads
    case externalApp(scheme: String)

    var raw: String {
        switch self {
        case .camera: "camera"
        case .microphone: "microphone"
        case .location: "location"
        case .notifications: "notifications"
        case .popups: "popups"
        case .downloads: "downloads"
        case .externalApp(let s): "app:\(s.lowercased())"
        }
    }

    /// Order shown in the site info popover
    static let listed: [PermissionKey] = [.camera, .microphone, .location, .notifications, .popups, .downloads]
}

/// Single source of truth for per-site permission decisions. Saved to permissions.json.
/// With no decision it is `ask`, except that popups are allowed by default only when opened by a user gesture, and multiple downloads ask.
@MainActor @Observable
final class SitePermissions {
    /// host → permission key → decision
    private(set) var table: [String: [String: PermissionDecision]] = [:]

    init() {
        table = Store.load([String: [String: PermissionDecision]].self, "permissions.json") ?? [:]
    }

    func decision(_ key: PermissionKey, host: String) -> PermissionDecision {
        table[Self.normalize(host)]?[key.raw] ?? .ask
    }

    func set(_ key: PermissionKey, host: String, _ d: PermissionDecision) {
        let h = Self.normalize(host)
        var row = table[h] ?? [:]
        row[key.raw] = d == .ask ? nil : d
        table[h] = row.isEmpty ? nil : row
        Store.save(table, "permissions.json")
    }

    /// Decisions stored for this site, including keys not in the list, such as external apps
    func decisions(host: String) -> [String: PermissionDecision] { table[Self.normalize(host)] ?? [:] }

    func clear(host: String) {
        table[Self.normalize(host)] = nil
        Store.save(table, "permissions.json")
    }

    /// www. counts as the same site
    nonisolated static func normalize(_ host: String) -> String {
        let h = host.lowercased()
        return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
    }
}

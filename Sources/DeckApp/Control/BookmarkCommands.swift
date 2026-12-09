import Foundation

/// Bookmark, history, and download commands
@MainActor
enum BookmarkCommands {
    static func register(in r: CommandRegistry, browser b: Browser) {
        r.register(Command(name: "bookmarks", group: "Bookmarks", usage: "bookmarks", summary: "Lists the bookmarks.") { _ in
            b.bookmarks.isEmpty ? "No bookmarks." : b.bookmarks.map { "\($0.id)\t\($0.title) · \($0.url.absoluteString)" }.joined(separator: "\n")
        })

        r.register(Command(name: "bookmark", group: "Bookmarks",
                           usage: "bookmark add [<tab>|<url>] [--title title]  /  bookmark remove <bookmark>  /  bookmark rename <bookmark> <title>  /  bookmark move <bookmark> [--before <bookmark>]",
                           summary: "Adds, removes, renames, or reorders bookmarks. add with no target adds the current tab.",
                           details: ["<bookmark> is the number shown by deck bookmarks, or text contained in its title or URL (must match exactly one).",
                                     "add shortens the page title. A site's home page keeps only the site name (\"GitHub · Change is …\" → \"GitHub\"); a subpage keeps only the first part of the title (\"SwiftUI | Apple …\" → \"SwiftUI\"). With --title, that title is used as is.",
                                     "move without --before moves the bookmark to the end."],
                           examples: ["deck bookmark add current", "deck bookmark add https://tripo3d.ai --title Tripo",
                                      "deck bookmark rename 2 \"Team Wiki\"", "deck bookmark move 3 --before 1", "deck bookmark remove 2"],
                           valueFlags: ["title", "before"]) { inv in
            @MainActor func find(_ q: String) throws -> Bookmark {
                let hits = Int(q).map { id in b.bookmarks.filter { $0.id == id } }
                    ?? b.bookmarks.filter { $0.title.lowercased().contains(q.lowercased()) || $0.url.absoluteString.contains(q) }
                guard hits.count == 1 else {
                    throw CommandError(hits.isEmpty ? "No bookmark matches '\(q)'." : "More than one bookmark matches. Specify it by number:\n" + hits.map { "\($0.id)\t\($0.title)" }.joined(separator: "\n"))
                }
                return hits[0]
            }
            let action = try inv.arg(0, "one of add, remove, rename, move")
            switch action {
            case "add":
                let target = inv.positional.count > 1 ? inv.positional[1] : "current"
                let title = inv.flags["title"]
                if let t = try? b.resolveTab(target), let url = t.url {
                    let bm = b.addBookmark(url: url, title: title ?? t.title, faviconURL: t.faviconURL, shorten: title == nil)
                    return "Added: \(bm.id)\t\(bm.title) · \(bm.url.absoluteString)"
                }
                guard let url = Browser.resolve(target), url.host() != "www.google.com" || target.contains("google") else {
                    throw CommandError("Could not interpret '\(target)' as a tab or URL.")
                }
                let bm = b.addBookmark(url: url, title: title ?? "", faviconURL: nil, shorten: title == nil)
                return "Added: \(bm.id)\t\(bm.title) · \(bm.url.absoluteString)"
            case "remove":
                let bm = try find(try inv.arg(1, "bookmark"))
                b.removeBookmark(id: bm.id)
                return "Removed: \(bm.title)"
            case "rename":
                let bm = try find(try inv.arg(1, "bookmark"))
                let title = inv.positional.dropFirst(2).joined(separator: " ")
                guard !title.isEmpty else { throw CommandError("Missing a new title.") }
                b.renameBookmark(id: bm.id, title: title)
                return "Renamed: \(bm.id)\t\(title)"
            case "move":
                let bm = try find(try inv.arg(1, "bookmark"))
                let before = try inv.flags["before"].map(find)
                b.moveBookmark(id: bm.id, before: before?.id)
                return b.bookmarks.map { "\($0.id)\t\($0.title)" }.joined(separator: "\n")
            default:
                throw CommandError("Use one of add, remove, rename, move.")
            }
        })

        r.register(Command(name: "history", group: "History & downloads", usage: "history [query] [--limit count]", summary: "Shows browsing history, most recent first (30 entries by default).",
                           valueFlags: ["limit"]) { inv in
            let visits = b.searchHistory(inv.positional.joined(separator: " "), limit: inv.int("limit", 30))
            if visits.isEmpty { return "No matching history." }
            let f = DateFormatter()
            f.dateFormat = "MM-dd HH:mm"
            return visits.map { "\(f.string(from: $0.date))\t\($0.title) · \($0.url.absoluteString)" }.joined(separator: "\n")
        })

        r.register(Command(name: "downloads", group: "History & downloads", usage: "downloads", summary: "Shows downloads from this session and where they were saved.") { _ in
            if b.downloads.isEmpty { return "No downloads." }
            return b.downloads.map { d in
                let state: String
                switch d.state {
                case .running: state = "downloading \(Int(d.fraction * 100))%"
                case .done: state = "done"
                case .failed(let m): state = "failed: \(m)"
                }
                return "\(state)\t\(d.filename)\(d.destination.map { " → \($0.path)" } ?? "")"
            }.joined(separator: "\n")
        })
    }
}

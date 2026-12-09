import AppKit
import Foundation
import WebKit

/// Commands for reading pages (find, read, shot, wait) and acting on them (click, type, select, press, scroll, upload, dialog, eval)
@MainActor
enum PageCommands {
    static func register(in r: CommandRegistry, browser b: Browser) {
        // MARK: Reading

        r.register(Command(name: "find", group: "Reading pages", usage: "find <query>", summary: "Searches the title, URL, and page text of every tab, and the bookmarks.",
                           details: ["Live tabs are searched including page text; asleep tabs only by title and URL."],
                           examples: ["deck find tripo", "deck find \"meeting schedule\""]) { inv in
            let q = inv.positional.joined(separator: " ").trimmingCharacters(in: .whitespaces)
            guard !q.isEmpty else { throw CommandError("Missing a search query.") }
            let s = q.lowercased()
            var out: [String] = []
            for t in b.tabs {
                var hits: [String] = []
                if t.title.lowercased().contains(s) { hits.append("title") }
                if t.url?.absoluteString.lowercased().contains(s) == true { hits.append("URL") }
                var snippets: [String] = []
                if !t.isSleeping, t.webView != nil, t.pendingDialog == nil,
                   let res = try? await b.js(t, "return __deck.count(q)", ["q": q]) as? [String: Any],
                   let n = res["count"] as? Int, n > 0 {
                    hits.append("page text ×\(n)")
                    snippets = (res["snippets"] as? [String]) ?? []
                }
                guard !hits.isEmpty else { continue }
                out.append(b.line(t) + "\n\tmatches: " + hits.joined(separator: ", ") + snippets.map { "\n\t… \($0)" }.joined())
            }
            for bm in b.bookmarks where bm.title.lowercased().contains(s) || bm.url.absoluteString.lowercased().contains(s) {
                out.append("bookmark \(bm.id)\t\(bm.title) · \(bm.url.absoluteString)")
            }
            return out.isEmpty ? "No tab or bookmark matches '\(q)'. To search history, use `deck history \(q)`." : out.joined(separator: "\n")
        })

        r.register(Command(name: "read", group: "Reading pages", usage: "read <tab> [--max chars] [--all] [--text] [--elements] [--max-elements count]",
                           summary: "Reads the page text and its clickable and typeable elements (@ref). Asleep tabs are woken up to read.",
                           details: ["By default: the first 6000 characters of text and 300 elements. --all for the full text, --text for text only, --elements for elements only.",
                                     "Element line: @ref role \"name\" value=… → link URL. (offscreen) marks an element you must scroll to see."],
                           examples: ["deck read current", "deck read 3 --elements"], valueFlags: ["max", "max-elements"]) { inv in
            let t = try b.resolveTab(inv.positional.first)
            let maxEl = inv.int("max-elements", 300)
            guard let snap = try await b.js(t, "return __deck.snapshot({maxElements: m})", ["m": maxEl]) as? [String: Any] else {
                throw CommandError("Could not read the page.")
            }
            var out = "\(b.summary(t))\n"
            if let sc = snap["scroll"] as? [String: Any] {
                out += "scroll \(sc["y"] ?? 0) / document height \(sc["height"] ?? 0) (viewport height \(sc["viewport"] ?? 0))\n"
            }
            if !inv.has("elements") {
                let text = snap["text"] as? String ?? ""
                let limit = inv.has("all") ? Int.max : inv.int("max", 6000)
                let shown = text.count > limit ? String(text.prefix(limit)) : text
                out += "\n--- text (\(shown.count) of \(text.count) chars) ---\n\(shown)\n"
                if shown.count < text.count { out += "… (use --all or --max to see more)\n" }
            }
            if !inv.has("text") {
                let els = snap["elements"] as? [[String: Any]] ?? []
                out += "\n--- elements (\(els.count)) ---\n"
                for e in els {
                    var l = "\(e["ref"] ?? "") \(e["role"] ?? "")"
                    if let n = e["name"] as? String, !n.isEmpty { l += " \"\(n)\"" }
                    if let v = e["value"] as? String { l += " value=\"\(v)\"" }
                    if let c = e["checked"] as? Bool { l += c ? " [checked]" : " [unchecked]" }
                    if let o = e["options"] as? [String] { l += " options: " + o.joined(separator: " | ") }
                    if let h = e["href"] as? String, !h.isEmpty, !h.hasPrefix("javascript:") { l += " → \(h)" }
                    if e["disabled"] as? Bool == true { l += " (disabled)" }
                    if e["inView"] as? Bool == false { l += " (offscreen)" }
                    out += l + "\n"
                }
            }
            return out
        })

        r.register(Command(name: "shot", group: "Reading pages", usage: "shot <tab> [--out path]", summary: "Saves the visible part of the tab as a PNG and prints its path.",
                           details: ["Without --out it is saved to a temporary folder. Background tabs are captured too, without changing the user's screen."],
                           examples: ["deck shot current", "deck shot 3 --out ./page.png"], valueFlags: ["out"]) { inv in
            let t = try b.resolveTab(inv.positional.first)
            let img = try await b.snapshot(t)
            guard let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else {
                throw CommandError("Could not create the image.")
            }
            let dest: URL
            if let o = inv.flags["out"] { dest = inv.path(o) } else {
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("deck", isDirectory: true)
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                dest = dir.appendingPathComponent("shot-\(t.id)-\(Int(Date().timeIntervalSince1970)).png")
            }
            try png.write(to: dest)
            return "\(dest.path)\n\(b.summary(t)) · \(rep.pixelsWide)×\(rep.pixelsHigh)"
        })

        r.register(Command(name: "wait", group: "Reading pages", usage: "wait <tab> [--text text] [--gone text] [--timeout seconds]",
                           summary: "Waits until loading finishes, or until text appears (--text) or disappears (--gone). Default 10 seconds.",
                           examples: ["deck wait 3 --text \"Saved\""], valueFlags: ["text", "gone", "timeout"]) { inv in
            let t = try b.resolveTab(inv.positional.first)
            let timeout = inv.double("timeout", 10)
            _ = try await b.ensureLive(t, timeout: timeout)
            let end = Date().addingTimeInterval(timeout)
            if let want = inv.flags["text"] ?? inv.flags["gone"] {
                let gone = inv.flags["gone"] != nil
                while Date() < end {
                    let n = ((try? await b.js(t, "return __deck.count(q).count", ["q": want])) as? Int) ?? 0
                    if gone ? n == 0 : n > 0 { return "\(gone ? "Disappeared" : "Appeared"): \"\(want)\" · \(b.summary(t))" }
                    try await Task.sleep(for: .milliseconds(250))
                }
                throw CommandError("\"\(want)\" did not \(gone ? "disappear" : "appear") within \(Int(timeout))s.")
            }
            return "Loaded: \(b.summary(t))"
        })

        // MARK: Acting

        r.register(Command(name: "click", group: "Acting on pages", usage: "click <tab> <@ref>", summary: "Clicks an element. If the page navigates, waits for it to load.",
                           examples: ["deck click 3 @e12"], mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let ref = try inv.arg(1, "@ref")
            b.markAgent(t, L("Click · %@", ref), agent: inv.agent)
            _ = try await b.js(t, "return __deck.click(r, l)", ["r": ref, "l": L("Click · %@", ref)])
            try await Task.sleep(for: .milliseconds(350))
            await b.waitLoad(t, timeout: 15)
            return "Clicked: \(ref)\nCurrent page: \(b.summary(t))" + dialogNote(t)
        })

        r.register(Command(name: "type", group: "Acting on pages", usage: "type <tab> <@ref> <text> [--clear] [--enter]",
                           summary: "Types text into an input. --clear erases the existing content first; --enter sends Enter after typing.",
                           examples: ["deck type 3 @e4 \"meeting schedule\" --clear --enter"], mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let ref = try inv.arg(1, "@ref")
            let text = inv.positional.dropFirst(2).joined(separator: " ")
            b.markAgent(t, L("Type · %@", ref), agent: inv.agent)
            _ = try await b.js(t, "return __deck.type(r, s, c, e, l)", ["r": ref, "s": text, "c": inv.has("clear"), "e": inv.has("enter"), "l": L("Type · %@", ref)])
            if inv.has("enter") { try await Task.sleep(for: .milliseconds(350)); await b.waitLoad(t, timeout: 15) }
            return "Typed: \(ref) ← \"\(text)\"\(inv.has("enter") ? " + Enter" : "")\nCurrent page: \(b.summary(t))" + dialogNote(t)
        })

        r.register(Command(name: "select", group: "Acting on pages", usage: "select <tab> <@ref> <option>", summary: "Picks an option in a select element (by value or visible text).", mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let ref = try inv.arg(1, "@ref")
            let v = inv.positional.dropFirst(2).joined(separator: " ")
            b.markAgent(t, L("Select · %@", ref), agent: inv.agent)
            let picked = try await b.js(t, "return __deck.select(r, v, l)", ["r": ref, "v": v, "l": L("Select · %@", ref)]) as? String ?? v
            return "Selected: \(ref) = \"\(picked)\""
        })

        r.register(Command(name: "press", group: "Acting on pages", usage: "press <tab> <key> [@ref]",
                           summary: "Sends a key press. Keys: Enter, Escape, Tab, Backspace, Space, ArrowUp/Down/Left/Right, PageUp/Down, Home, End, or a single character.",
                           details: ["With @ref it goes to that element; otherwise to the currently focused element."], mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let key = try inv.arg(1, "key")
            let ref = inv.positional.count > 2 ? inv.positional[2] : nil
            b.markAgent(t, L("Key · %@", key), agent: inv.agent)
            _ = try await b.js(t, "return __deck.press(k, r)", ["k": key, "r": ref as Any])
            try await Task.sleep(for: .milliseconds(200))
            await b.waitLoad(t, timeout: 10)
            return "Pressed: \(key)\(ref.map { " → \($0)" } ?? "")" + dialogNote(t)
        })

        r.register(Command(name: "scroll", group: "Acting on pages", usage: "scroll <tab> <down|up|top|bottom|pixels|@ref>", summary: "Scrolls the page. With @ref, scrolls that element into view.",
                           examples: ["deck scroll 3 down", "deck scroll 3 @e40"], mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let arg = inv.positional.count > 1 ? inv.positional[1] : "down"
            b.markAgent(t, L("Scroll"), agent: inv.agent)
            let r = try await b.js(t, "return __deck.scroll(a)", ["a": arg]) as? [String: Any]
            return "scroll \(r?["y"] ?? 0) / document height \(r?["height"] ?? 0)"
        })

        r.register(Command(name: "upload", group: "Acting on pages", usage: "upload <tab> <@ref> <file> [<file> …]",
                           summary: "Clicks a file input (@ref) and supplies the given files instead of showing the file picker.", mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let ref = try inv.arg(1, "@ref")
            let files = inv.positional.dropFirst(2).map(inv.path)
            guard !files.isEmpty else { throw CommandError("Missing files to upload.") }
            for f in files where !FileManager.default.fileExists(atPath: f.path) { throw CommandError("File not found: \(f.path)") }
            t.pendingUploads = files
            b.markAgent(t, L("Upload · %@", ref), agent: inv.agent)
            _ = try await b.js(t, "return __deck.click(r, l)", ["r": ref, "l": L("Upload · %@", ref)])
            try await Task.sleep(for: .milliseconds(500))
            if t.pendingUploads != nil { t.pendingUploads = nil; throw CommandError("Clicking \(ref) did not request a file. Check that it is an input[type=file] element.") }
            return "Uploaded: \(files.map(\.lastPathComponent).joined(separator: ", ")) → \(ref)"
        })

        r.register(Command(name: "dialog", group: "Acting on pages", usage: "dialog <tab> [accept|dismiss] [--text text] [--user username --password password]",
                           summary: "Answers a dialog shown by the web page (alert/confirm/prompt, leave confirmation, HTTP login, permission request). Without an action, only shows what it says.",
                           examples: ["deck dialog 3", "deck dialog 3 accept --text \"New Folder\"", "deck dialog 3 accept --user admin --password 1234"],
                           valueFlags: ["text", "user", "password"], mutates: true) { inv in
            let t = try b.resolveTab(inv.positional.first)
            guard let d = t.pendingDialog else { return "Tab #\(t.id) has no open dialog." }
            guard inv.positional.count > 1 else { return describe(d) }
            let accept = inv.positional[1] == "accept"
            t.answer(PendingDialog.Answer(accept: accept, text: inv.flags["text"] ?? d.defaultText,
                                          user: inv.flags["user"] ?? d.defaultText, password: inv.flags["password"]))
            let next = t.pendingDialog.map { "\nNext dialog: " + describe($0) } ?? ""
            return "\(accept ? "Accepted" : "Dismissed"): \(d.kind.rawValue) \"\(d.message)\"" + next
        })

        r.register(Command(name: "eval", group: "Acting on pages", usage: "eval <tab> <javascript>",
                           summary: "Runs JavaScript in the page and returns the result as JSON. Takes a single expression or a body with a return statement.",
                           examples: ["deck eval 3 document.title", "deck eval 3 \"return [...document.links].length\""], mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let code = inv.positional.dropFirst().joined(separator: " ")
            let wv = try await b.ensureLive(t)
            try b.checkDialog(t)
            b.markAgent(t, L("Script"), agent: inv.agent)
            let body = code.contains("return") ? code : "return (\(code));"
            do {
                let v = try await wv.callAsyncJavaScript(body, arguments: [:], in: nil, contentWorld: .page)
                return json(v)
            } catch {
                throw CommandError((error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String ?? error.localizedDescription)
            }
        })
    }

    /// Appends a note if the web page showed a dialog after the action
    static func dialogNote(_ t: Tab) -> String {
        guard let d = t.pendingDialog else { return "" }
        return "\nA dialog appeared: \(describe(d)) → `deck dialog \(t.id) accept|dismiss`"
    }

    /// One-line description of a dialog for the CLI
    static func describe(_ d: PendingDialog) -> String {
        var s = "\(d.kind.rawValue) · \(d.origin): \"\(d.message)\""
        if d.kind == .prompt { s += " (default \"\(d.defaultText)\")" }
        if d.kind == .login { s += " (answer with --user and --password)" }
        if d.kind == .unresponsive { s += " (accept: reload, dismiss: keep waiting)" }
        return s
    }

    static func json(_ v: Any?) -> String {
        guard let v, !(v is NSNull) else { return "null" }
        if let s = v as? String { return s }
        if JSONSerialization.isValidJSONObject(v), let d = try? JSONSerialization.data(withJSONObject: v, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) {
            return String(decoding: d, as: UTF8.self)
        }
        return String(describing: v)
    }
}

import Foundation
import DeckProtocol

/// A single command. Feature modules register their commands with the registry, and `deck help` is generated from the registered commands.
struct Command {
    let name: String
    let group: String
    let usage: String
    let summary: String
    var details: [String] = []
    var examples: [String] = []
    /// Names of options that take a value (e.g. "max" → --max 100)
    var valueFlags: Set<String> = []
    /// A command that changes the page. Blocked when the user presses the Stop button.
    var mutates = false
    let run: @MainActor (Invocation) async throws -> String
}

struct CommandError: Error, CustomStringConvertible {
    let description: String
    init(_ s: String) { description = s }
}

struct Invocation {
    var positional: [String] = []
    var flags: [String: String] = [:]
    var switches: Set<String> = []
    let cwd: String
    let agent: String?

    func arg(_ i: Int, _ what: String) throws -> String {
        guard positional.indices.contains(i) else { throw CommandError("Missing \(what).") }
        return positional[i]
    }
    func has(_ s: String) -> Bool { switches.contains(s) }
    func int(_ f: String, _ d: Int) -> Int { flags[f].flatMap(Int.init) ?? d }
    func double(_ f: String, _ d: Double) -> Double { flags[f].flatMap(Double.init) ?? d }
    func path(_ p: String) -> URL {
        let expanded = (p as NSString).expandingTildeInPath
        return expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded) : URL(fileURLWithPath: cwd).appendingPathComponent(expanded)
    }
}

@MainActor
final class CommandRegistry {
    private(set) var commands: [Command] = []
    private let groupOrder: [String]
    private unowned let browser: Browser

    init(browser: Browser, groups: [String]) {
        self.browser = browser
        self.groupOrder = groups
    }

    func register(_ c: Command) { commands.append(c) }

    /// The default registry with the commands of every feature module
    static func standard(browser: Browser) -> CommandRegistry {
        let r = CommandRegistry(browser: browser, groups: ["Basics", "Tabs", "Reading pages", "Acting on pages", "Bookmarks", "History & downloads"])
        r.register(Command(name: "help", group: "Basics", usage: "help [command]", summary: "Shows every command and how to use it. Given a command name, shows only that command.") { [unowned r] inv in
            r.help(inv.positional.first)
        })
        TabCommands.register(in: r, browser: browser)
        PageCommands.register(in: r, browser: browser)
        BookmarkCommands.register(in: r, browser: browser)
        return r
    }

    func run(_ req: DeckProtocol.Request) async -> DeckProtocol.Response {
        guard let name = req.args.first else { return .init(ok: true, output: help(nil)) }
        guard let cmd = commands.first(where: { $0.name == name }) else {
            return .init(ok: false, output: "No command named '\(name)'. Run `deck help` to see all commands.")
        }
        if cmd.mutates && browser.agentPaused {
            return .init(ok: false, output: "The user has stopped agent actions in deck. Check with the user before acting on pages again. (Read commands still work.)")
        }
        var inv = Invocation(cwd: req.cwd, agent: req.agent)
        var rest = Array(req.args.dropFirst())[...]
        while let a = rest.popFirst() {
            if a == "--" { inv.positional += rest; break }
            if a.hasPrefix("--"), a.count > 2 {
                let body = String(a.dropFirst(2))
                if let eq = body.firstIndex(of: "=") {
                    inv.flags[String(body[..<eq])] = String(body[body.index(after: eq)...])
                } else if cmd.valueFlags.contains(body) {
                    guard let v = rest.popFirst() else { return .init(ok: false, output: "Option --\(body) needs a value.") }
                    inv.flags[body] = v
                } else {
                    inv.switches.insert(body)
                }
            } else {
                inv.positional.append(a)
            }
        }
        do {
            return .init(ok: true, output: try await cmd.run(inv))
        } catch {
            return .init(ok: false, output: String(describing: error))
        }
    }

    func help(_ only: String?) -> String {
        if let only {
            guard let c = commands.first(where: { $0.name == only }) else { return "No command named '\(only)'." }
            return describe(c)
        }
        var out = """
        deck — query and control the browser the user is using right now (same tabs, same logins) from the CLI.

        Tab argument <tab>
          #3 or 3       tab number (as listed by deck tabs)
          current       the tab the user is looking at right now
          other text    the tab whose title or URL contains that text (must match exactly one tab)

        Element argument <@ref>
          deck read tags the clickable and typeable elements on the page as @e1, @e2 ….
          Action commands take these refs. If the page changes, run deck read again.

        Typical flow
          1. Find the tab the user means with deck tabs or deck find <query>.
          2. Read its content and elements with deck read <tab>. If you need to see it, deck shot <tab>.
          3. Act with deck click / type / select / press / scroll.
          While you act, a yellow marker appears on the user's screen, and the user can stop you at any time.

        Checks and tests unrelated to the user's screen
          deck open <url> --headless opens a headless tab. It is not shown on the user's screen and,
          by default, uses an empty store separate from the user's logins. All other commands work the same with its tab number.


        """
        for g in groupOrder {
            let cs = commands.filter { $0.group == g }
            guard !cs.isEmpty else { continue }
            out += "■ \(g)\n\n"
            for c in cs { out += describe(c) + "\n" }
        }
        return out
    }

    private func describe(_ c: Command) -> String {
        var s = "deck \(c.usage)\n    \(c.summary)\n"
        for d in c.details { s += "    \(d)\n" }
        for e in c.examples { s += "    e.g. \(e)\n" }
        return s
    }
}

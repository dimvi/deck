import Foundation
import DeckProtocol

/// Reads and writes JSON files under ~/Library/Application Support/deck
enum Store {
    static func url(_ name: String) -> URL {
        try? FileManager.default.createDirectory(at: DeckProtocol.supportDirectory, withIntermediateDirectories: true)
        return DeckProtocol.supportDirectory.appendingPathComponent(name)
    }

    static func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(T.self, from: data)
    }

    static func save<T: Encodable>(_ value: T, _ name: String) {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(value) else { return }
        try? data.write(to: url(name), options: .atomic)
    }
}

/// Tab list restored when the app is relaunched
struct SessionFile: Codable {
    struct Entry: Codable { var url: URL?; var title: String; var faviconURL: URL?; var keepAwake: Bool?; var settings: Bool? }
    var tabs: [Entry]
    var activeIndex: Int?
}

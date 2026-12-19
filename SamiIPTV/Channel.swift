import Foundation

struct Channel: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let group: String
    let logoURL: URL?
    let streamURL: URL
}

enum PlaylistParser {
    static func parse(_ text: String) -> [Channel] {
        var channels: [Channel] = []
        var pendingName: String?
        var pendingGroup = "عام"
        var pendingLogo: URL?

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }

            if line.hasPrefix("#EXTINF") {
                pendingName = line.components(separatedBy: ",").last?
                    .trimmingCharacters(in: .whitespaces)
                pendingGroup = attribute("group-title", in: line) ?? "عام"
                if let logo = attribute("tvg-logo", in: line) {
                    pendingLogo = URL(string: logo)
                } else {
                    pendingLogo = nil
                }
            } else if !line.hasPrefix("#"), let url = URL(string: line) {
                let name = (pendingName?.isEmpty == false) ? pendingName! : url.lastPathComponent
                channels.append(Channel(name: name, group: pendingGroup,
                                        logoURL: pendingLogo, streamURL: url))
                pendingName = nil
                pendingGroup = "عام"
                pendingLogo = nil
            }
        }
        return channels
    }

    private static func attribute(_ key: String, in line: String) -> String? {
        guard let keyRange = line.range(of: "\(key)=\"") else { return nil }
        let rest = line[keyRange.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let value = String(rest[..<end])
        return value.isEmpty ? nil : value
    }
}

import Foundation

/// The playlist stays in memory. Never persist its URLs or include them
/// in diagnostics. Media segments are handled by libmpv.
public struct HLSStartupSelection: Equatable, Sendable {
    public let playlist: String
    public let routingURL: URL

    /// A complete plain VOD manifest can be opened from memory. Preserve the
    /// timeline and require explicit network URLs for every media segment.
    /// Leave keys, alternate renditions and complex extensions to the player.
    public static func plainVOD(from data: Data, baseURL: URL) -> Self? {
        guard data.count < 256 * 1024, let text = String(data: data, encoding: .utf8),
              !text.contains("\0"), !text.contains("{$"),
              ["http", "https"].contains(baseURL.scheme?.lowercased() ?? "") else { return nil }
        var lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard lines.first == "#EXTM3U", lines.last == "#EXT-X-ENDLIST",
              lines.count <= 4096 else { return nil }
        var awaitingSegment = false
        var segments = 0
        for index in lines.indices.dropFirst().dropLast() {
            let line = lines[index]
            if line.hasPrefix("#EXTINF:") {
                guard !awaitingSegment, let seconds = Double(line.dropFirst(8).prefix { $0 != "," }),
                      seconds.isFinite, seconds > 0 else { return nil }
                awaitingSegment = true
            } else if line.hasPrefix("#") {
                guard ["#EXT-X-VERSION:", "#EXT-X-MEDIA-SEQUENCE:", "#EXT-X-TARGETDURATION:",
                       "#EXT-X-PLAYLIST-TYPE:VOD", "#EXT-X-INDEPENDENT-SEGMENTS",
                       "#EXT-X-DISCONTINUITY"].contains(where: { line.hasPrefix($0) }),
                      !line.contains("URI=") else { return nil }
            } else {
                guard awaitingSegment, let url = resolve(line, against: baseURL),
                      url.user == nil, url.password == nil, url.pathExtension.lowercased() == "ts"
                else { return nil }
                lines[index] = url.absoluteString
                awaitingSegment = false
                segments += 1
            }
        }
        guard !awaitingSegment, segments > 0 else { return nil }
        return Self(playlist: lines.joined(separator: "\n") + "\n", routingURL: baseURL)
    }

    public static func select(from data: Data, baseURL: URL) -> Self? {
        // At the read limit, the response may be only a prefix of a larger master.
        guard data.count < 256 * 1024,
              let text = String(data: data, encoding: .utf8),
              !text.contains("\0"),
              ["http", "https"].contains(baseURL.scheme?.lowercased() ?? "") else { return nil }
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard lines.first == "#EXTM3U", lines.count <= 4096 else { return nil }
        var globals = ["#EXTM3U"]
        var media: [[String: String]] = []
        var variants: [(attributes: [String: String], url: URL)] = []
        var pending: [String: String]?
        for line in lines.dropFirst() {
            if line.hasPrefix("#EXT-X-STREAM-INF:") {
                guard pending == nil,
                      let attrs = attributes(String(line.dropFirst(18))),
                      attrs["BANDWIDTH"].flatMap(Int.init).map({ $0 > 0 }) == true else { return nil }
                pending = attrs
            } else if !line.hasPrefix("#") {
                guard let attrs = pending, let url = resolve(line, against: baseURL) else { return nil }
                variants.append((attrs, url)); pending = nil
            } else if line.hasPrefix("#EXT-X-MEDIA:") {
                guard pending == nil,
                      let attrs = attributes(String(line.dropFirst(13))) else { return nil }
                media.append(attrs)
            } else if line.hasPrefix("#EXT-X-VERSION:") || line == "#EXT-X-INDEPENDENT-SEGMENTS" {
                globals.append(line)
            } else if line.hasPrefix("#EXT-X-I-FRAME-STREAM-INF:") {
                // Trick-play variants are not needed for startup.
                continue
            } else if line.hasPrefix("#EXT") {
                // Content steering, variables, session keys, LL-HLS and future
                // extensions require separate semantics. Preserve original load.
                return nil
            }
        }
        guard pending == nil, variants.count >= 12 else { return nil }
        // Conservative first implementation: H.264 + AAC, at most 1080p/60.
        // Do not discard unsupported codecs and accidentally select video-only.
        let eligible = variants.filter { item in
            let a = item.attributes
            guard let codecs = value(a["CODECS"]),
                  codecs.split(separator: ",").allSatisfy({
                      $0.hasPrefix("avc1.") || $0.hasPrefix("avc3.") || $0.hasPrefix("mp4a.40.")
                  }), codecs.contains("avc"), codecs.contains("mp4a.40."),
                  let resolution = a["RESOLUTION"] else { return false }
            let size = resolution.split(separator: "x").compactMap { Int($0) }
            guard size.count == 2, size[0] > 0, size[0] <= 1920,
                  size[1] > 0, size[1] <= 1080 else { return false }
            if let rawFPS = a["FRAME-RATE"] {
                guard let fps = Double(rawFPS), fps.isFinite, fps > 0, fps <= 60 else { return false }
            }
            return a["VIDEO"] == nil
        }
        guard let selected = eligible.max(by: {
            (Int($0.attributes["BANDWIDTH"] ?? "") ?? 0) < (Int($1.attributes["BANDWIDTH"] ?? "") ?? 0)
        }) else { return nil }
        var result = globals
        for (key, type) in [("AUDIO", "AUDIO"), ("SUBTITLES", "SUBTITLES"), ("CLOSED-CAPTIONS", "CLOSED-CAPTIONS")] {
            guard let group = value(selected.attributes[key]), group != "NONE" else { continue }
            let matches = media.filter { value($0["TYPE"]) == type && value($0["GROUP-ID"]) == group }
            guard !matches.isEmpty else { return nil }
            for var entry in matches {
                if let uri = value(entry["URI"]) {
                    guard let url = resolve(uri, against: baseURL) else { return nil }
                    entry["URI"] = "\"\(url.absoluteString)\""
                } else if type == "SUBTITLES" { return nil }
                result.append("#EXT-X-MEDIA:" + serialize(entry))
            }
        }
        result.append("#EXT-X-STREAM-INF:" + serialize(selected.attributes))
        result.append(selected.url.absoluteString)
        return Self(playlist: result.joined(separator: "\n") + "\n", routingURL: selected.url)
    }

    private static func resolve(_ value: String, against base: URL) -> URL? {
        guard !value.contains("\""), !value.contains("\r"), !value.contains("\n"),
              !value.contains("{$"),
              let url = URL(string: value, relativeTo: base)?.absoluteURL,
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else { return nil }
        return url
    }

    private static func value(_ raw: String?) -> String? {
        guard let raw else { return nil }
        return raw.hasPrefix("\"") && raw.hasSuffix("\"") ? String(raw.dropFirst().dropLast()) : raw
    }

    private static func attributes(_ text: String) -> [String: String]? {
        var quoted = false, current = "", parts: [String] = []
        for character in text {
            if character == "\"" { quoted.toggle() }
            if character == "," && !quoted { parts.append(current); current = "" }
            else { current.append(character) }
        }
        guard !quoted else { return nil }
        parts.append(current)
        var result: [String: String] = [:]
        for part in parts {
            let pair = part.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2 else { return nil }
            let key = String(pair[0]), raw = String(pair[1])
            guard !key.isEmpty, !raw.isEmpty, result[key] == nil,
                  key.allSatisfy({ $0.isASCII && ($0.isUppercase || $0.isNumber || $0 == "-") }) else { return nil }
            result[key] = raw
        }
        return result
    }

    private static func serialize(_ values: [String: String]) -> String {
        values.keys.sorted().map { "\($0)=\(values[$0]!)" }.joined(separator: ",")
    }
}

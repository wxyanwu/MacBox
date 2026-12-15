import Foundation

public struct SearchResultCluster: Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var year: String?
    public var sources: [VideoSummary]

    public init(id: String, title: String, year: String?, sources: [VideoSummary]) {
        self.id = id
        self.title = title
        self.year = year
        self.sources = sources
    }

    public var primary: VideoSummary? {
        sources.first
    }
}

public enum SearchResultAggregator {
    public static func cluster(_ items: [VideoSummary]) -> [SearchResultCluster] {
        var seen = Set<String>()
        var foldedTitles: [String: String] = [:]
        var clusters: [SearchResultCluster] = []
        var indexByKey: [String: Int] = [:]

        // Keep arrival order and the first source as the primary source. Search
        // results arrive incrementally; re-sorting the sources on every event
        // used to replace an already visible card's title and poster.
        for item in items where seen.insert(item.id).inserted {
            // Many providers return the same titles in one snapshot.
            let folded = foldedTitles[item.title] ?? SearchTitleNormalizer.comparisonKey(item.title)
            foldedTitles[item.title] = folded
            let year = item.year?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            let key = "\(folded)::\(year ?? "<unknown>")"
            if let index = indexByKey[key] {
                clusters[index].sources.append(item)
            } else {
                indexByKey[key] = clusters.count
                clusters.append(
                    SearchResultCluster(
                        id: key,
                        title: item.title,
                        year: year,
                        sources: [item]
                    )
                )
            }
        }
        return clusters
    }

}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}

import Foundation

/// `GET /rules` — `{ list: [규정], totalCount, categories }`
struct ServerRuleListDTO: Decodable {
    let list: [ServerRuleDTO]

    private enum CodingKeys: String, CodingKey { case list }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        list = (try? container.decodeIfPresent([LenientRule].self, forKey: .list))?.compactMap(\.value) ?? []
    }

    /// 한 건이 깨져도 나머지는 보여줘요.
    private struct LenientRule: Decodable {
        let value: ServerRuleDTO?
        init(from decoder: Decoder) throws { value = try? ServerRuleDTO(from: decoder) }
    }
}

/// `GET /rules/{id}` 한 건 — 서버 `rules.json` 형식 (`content` 는 `## 1. 제목` 단락의 마크다운)
/// 문서함(`/docs`) 문서와 섞여도 겹치지 않게 id 는 `rule:{id}` 로 써요.
struct ServerRuleDTO: Decodable {
    let id: String
    let title: String
    let category: String
    let version: String
    let effectiveDate: String?
    let summary: String
    let content: String

    private enum CodingKeys: String, CodingKey { case id, title, category, version, effectiveDate, summary, content }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIntOrString(forKey: .id).description
        title = (try? container.decodeIfPresent(String.self, forKey: .title)) ?? ""
        category = (try? container.decodeIfPresent(String.self, forKey: .category)) ?? ""
        version = (try? container.decodeIfPresent(String.self, forKey: .version)) ?? ""
        effectiveDate = try? container.decodeIfPresent(String.self, forKey: .effectiveDate)
        summary = (try? container.decodeIfPresent(String.self, forKey: .summary)) ?? ""
        content = (try? container.decodeIfPresent(String.self, forKey: .content)) ?? ""
    }

    var slug: String { RuleSummary.serverRulePrefix + id }
    var effectiveAt: Date { effectiveDate.flatMap(ServerDocDTO.day) ?? .distantPast }

    /// 서버 분류(Member · Finance · Project …) → 09 규칙 분류
    var ruleCategory: RuleCategory {
        let text = category.lowercased()
        if text.contains("finance") || category.contains("재무") { return .finance }
        if text.contains("project") || category.contains("프로젝트") { return .project }
        if text.contains("member") || text.contains("people") || category.contains("구성원") || category.contains("인사") { return .people }
        return .operation
    }

    func toLibraryDocument(excerpt: String? = nil) -> LibraryDocument {
        LibraryDocument(id: slug, category: .rule, title: title, summary: summary, excerpt: excerpt, updatedAt: effectiveAt)
    }

    func toRuleSummary(isAcknowledged: Bool, now: Date = Date()) -> RuleSummary {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return RuleSummary(
            id: slug,
            title: title,
            category: ruleCategory,
            department: "Native",
            version: version,
            status: effectiveAt > calendar.startOfDay(for: now) ? .scheduled : .active,
            effectiveAt: effectiveAt,
            revisedAt: effectiveAt,
            isImportant: false,
            isAcknowledged: isAcknowledged,
            changeSummary: nil,
            revisionCount: 0
        )
    }

    /// 제목 · 요약 · 본문에 검색어가 있으면 본문 한 줄을 미리보기로
    func matches(_ keyword: String) -> Bool {
        [title, summary, content].contains { $0.localizedCaseInsensitiveContains(keyword) }
    }

    func excerpt(for keyword: String) -> String {
        content.components(separatedBy: "\n")
            .first { $0.localizedCaseInsensitiveContains(keyword) && !$0.hasPrefix("#") }
            ?? summary
    }

    /// `## 1. 구성원 자격 및 범위` 단락마다 한 조항. `### 소제목` 은 본문 줄로 남겨요.
    func articles() -> [RuleArticle] {
        var articles: [RuleArticle] = []
        var number: Int?
        var heading = ""
        var lines: [String] = []

        func flush() {
            guard !heading.isEmpty else { return }
            let body = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            articles.append(RuleArticle(
                number: number ?? articles.count + 1, title: heading, body: body, isRevised: false, changeNote: nil
            ))
        }

        for line in content.components(separatedBy: "\n") {
            if line.hasPrefix("## ") {
                flush()
                (number, heading) = Self.splitHeading(String(line.dropFirst(3)))
                lines = []
            } else if !heading.isEmpty {
                lines.append(line.hasPrefix("### ") ? String(line.dropFirst(4)) : line)
            }
        }
        flush()
        if articles.isEmpty, !content.isEmpty {
            articles = [RuleArticle(number: 1, title: title, body: content, isRevised: false, changeNote: nil)]
        }
        return articles
    }

    /// "1. 구성원 자격 및 범위" → (1, "구성원 자격 및 범위")
    static func splitHeading(_ text: String) -> (Int?, String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let dot = trimmed.firstIndex(of: "."), let number = Int(trimmed[..<dot]) else { return (nil, trimmed) }
        return (number, trimmed[trimmed.index(after: dot)...].trimmingCharacters(in: .whitespaces))
    }

    func toDetail(acknowledgedAt: Date?) -> RuleDetail {
        RuleDetail(
            rule: toRuleSummary(isAcknowledged: acknowledgedAt != nil),
            articles: articles(),
            acknowledgedAt: acknowledgedAt,
            revisions: [],
            summaryText: summary,
            categoryText: category
        )
    }
}

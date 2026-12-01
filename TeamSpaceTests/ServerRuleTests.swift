import XCTest
@testable import TeamSpace

/// 서버 규정 — GET /rules · /rules/{id} (TeamSpace-backend #29 `rules.json`)
@MainActor
final class ServerRuleTests: XCTestCase {
    private func makeContainer() -> DIContainer {
        let tokenStorage = InMemoryTokenStorage()
        let client = APIClient(baseURL: MockTransport.baseURL, transport: MockTransport(latencyNanoseconds: 0), tokenStorage: tokenStorage)
        return DIContainer(apiClient: client, tokenStorage: tokenStorage)
    }

    func testDecodesServerRuleAndSplitsArticles() throws {
        let json = #"""
        {"code":200,"message":"조회 성공","data":{"list":[
          {"id":3,"title":"구성원 활동 및 운영 기준","category":"Member","version":"2026.11.05","effectiveDate":"2026-11-05",
           "summary":"요약","content":"머리말\n\n## 1. 구성원 자격 및 범위\n\n### 정식 구성원\n재학생이에요.\n\n## 2. 조직 배치\n본문"},
          {"broken":true}
        ],"totalCount":2,"categories":["Member"]}}
        """#
        let list = try APIClient.decodePayload(ServerRuleListDTO.self, from: Data(json.utf8)).list
        XCTAssertEqual(list.count, 1, "깨진 항목은 건너뛰어요")
        let rule = try XCTUnwrap(list.first)
        XCTAssertEqual(rule.slug, "rule:3")
        XCTAssertEqual(rule.ruleCategory, .people)

        let articles = rule.articles()
        XCTAssertEqual(articles.map(\.number), [1, 2])
        XCTAssertEqual(articles.map(\.title), ["구성원 자격 및 범위", "조직 배치"])
        XCTAssertEqual(articles.first?.body, "정식 구성원\n재학생이에요.", "### 소제목은 본문 줄로")

        let document = rule.toLibraryDocument()
        XCTAssertEqual(document.category, .rule)
        XCTAssertEqual(document.id, "rule:3")
    }

    func testLibraryShowsServerRuleAndSearchFindsContent() async throws {
        let container = makeContainer()
        let library = container.makeLibraryViewModel()
        await library.load()
        XCTAssertTrue(library.filteredDocuments.contains { $0.id == "rule:1" && $0.title == "구성원 활동 및 운영 기준" })

        let repository = LibraryRepositoryImpl(client: APIClient(
            baseURL: MockTransport.baseURL, transport: MockTransport(latencyNanoseconds: 0), tokenStorage: InMemoryTokenStorage()
        ))
        let found = try await repository.searchLibrary(keyword: "Founder")
        let hit = try XCTUnwrap(found.first { $0.id == "rule:1" })
        XCTAssertTrue(hit.excerpt?.contains("Founder") == true)
    }

    func testRuleDetailLoadsFromRulesAPI() async throws {
        let viewModel = makeContainer().makeRuleDetailViewModel(ruleId: "rule:1")
        await viewModel.load()
        let detail = try XCTUnwrap(viewModel.detail)
        XCTAssertEqual(detail.rule.title, "구성원 활동 및 운영 기준")
        XCTAssertEqual(detail.articles.map(\.title), ["구성원 자격 및 범위", "조직 배치 및 리더십 활동 기준"])
        XCTAssertTrue(RuleSummary.isServerRule(id: detail.rule.id))
        XCTAssertFalse(RuleSummary.isServerRule(id: "project-principles"))
    }

    func testLibraryStillLoadsWhenRulesFail() async throws {
        struct RulesDownTransport: HTTPTransport {
            let base = MockTransport(latencyNanoseconds: 0)
            func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
                if request.url?.lastPathComponent == "rules", let url = request.url,
                   let response = HTTPURLResponse(url: url, statusCode: 500, httpVersion: nil, headerFields: nil) {
                    return (Data(), response)
                }
                return try await base.send(request)
            }
        }
        let repository = LibraryRepositoryImpl(client: APIClient(
            baseURL: MockTransport.baseURL, transport: RulesDownTransport(), tokenStorage: InMemoryTokenStorage()
        ))
        let overview = try await repository.fetchLibrary()
        XCTAssertEqual(overview.documents.count, 12, "규정을 못 받아도 문서함은 보여줘요")
    }
}

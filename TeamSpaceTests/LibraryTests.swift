import XCTest
@testable import TeamSpace

@MainActor
final class LibraryTests: XCTestCase {
    private func makeContainer() -> DIContainer {
        let tokenStorage = InMemoryTokenStorage()
        let client = APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: tokenStorage
        )
        return DIContainer(apiClient: client, tokenStorage: tokenStorage)
    }

    // MARK: 06-1 문서함

    func testCategoryCountsMatchFigma() async {
        let viewModel = makeContainer().makeLibraryViewModel()

        await viewModel.load()

        XCTAssertEqual(LibraryFilter.allCases.map { viewModel.count(of: $0) }, [13, 5, 3, 3], "서버 규정(/rules) 1건이 운영 규칙에 더해져요")
        XCTAssertEqual(viewModel.countText, "13개의 문서")
        XCTAssertEqual(viewModel.filteredDocuments.first?.title, "Native 프로젝트 운영 원칙", "최근 수정한 문서가 위로")
        XCTAssertEqual(viewModel.latestRevision?.title, "Native 프로젝트 운영 원칙")
        XCTAssertEqual(viewModel.latestRevision?.documentId, "project-principles")
    }

    func testFilterByCategory() async {
        let viewModel = makeContainer().makeLibraryViewModel()
        await viewModel.load()

        viewModel.filter = .template

        XCTAssertEqual(viewModel.filteredDocuments.map(\.title), ["예산 품의서", "프로젝트 인력 지원 요청서", "정산 요청서"])
        XCTAssertEqual(viewModel.countText, "3개의 문서")
    }

    func testUnknownCategoryDecodesSafely() throws {
        let json = Data(#"{"slug":"memo","category":"메모","type":"MEMO","title":"t","copy":"s","date":"2026.10.20"}"#.utf8)

        let dto = try JSONCoder.makeDecoder().decode(ServerDocDTO.self, from: json)

        XCTAssertEqual(dto.toLibraryDocument().category, .unknown)
        XCTAssertEqual(dto.toLibraryDocument().updatedAt, ServerTodoDTO.date(fromDay: "2026-10-20"), "\"2026.10.20\" 도 날짜로 읽어요")
        XCTAssertEqual(LibraryCategory.unknown.badgeTitle, "DOC")
    }

    func testEveryDocumentTypeOpens() {
        for category in [LibraryCategory.rule, .finance, .guide, .unknown] {
            let document = LibraryDocument(id: "doc", category: category, title: "t", summary: "", excerpt: nil, updatedAt: Date())
            XCTAssertEqual(document.route, .ruleDetail(id: "doc"), "\(category) 도 준비 중이 아니라 상세로 열려요")
        }
    }

    func testGuideDetailKeepsDocumentType() async throws {
        let viewModel = makeContainer().makeRuleDetailViewModel(ruleId: "outsourcing-guide")
        await viewModel.load()
        let detail = try XCTUnwrap(viewModel.detail)
        XCTAssertEqual(detail.documentType, .guide)
        XCTAssertFalse(detail.isRule)
        XCTAssertFalse(detail.articles.isEmpty)
    }

    func testAttachExcelKeepsDocumentAndOpens() async throws {
        let viewModel = makeContainer().makeRuleDetailViewModel(ruleId: "outsourcing-guide")
        await viewModel.load()
        let before = try XCTUnwrap(viewModel.detail)
        XCTAssertNil(before.file)

        await viewModel.attachFile(name: "예산안.xlsx", data: Data("sheet".utf8))

        XCTAssertNil(viewModel.errorMessage)
        let after = try XCTUnwrap(viewModel.detail)
        XCTAssertEqual(after.file?.name, "예산안.xlsx")
        XCTAssertEqual(after.documentType, .guide, "종류는 그대로")
        XCTAssertEqual(after.articles, before.articles, "본문은 그대로")
        XCTAssertEqual(after.rule.effectiveAt, before.rule.effectiveAt, "시행일은 그대로")
        XCTAssertEqual(after.revisions.first?.summary, "원본 파일 추가")

        let downloader = try XCTUnwrap(viewModel.attachmentDownloader)
        await downloader.open(try XCTUnwrap(after.file))
        XCTAssertEqual(downloader.previewURL?.lastPathComponent, "예산안.xlsx")
    }

    func testAttachTooLargeFileShowsMessage() async throws {
        let viewModel = makeContainer().makeRuleDetailViewModel(ruleId: "outsourcing-guide")
        await viewModel.load()
        await viewModel.attachFile(name: "큰파일.xlsx", data: Data(count: UploadFileUseCase.maxBytes + 1))
        XCTAssertEqual(viewModel.errorMessage, "10MB 이하 파일만 올릴 수 있어요.")
        XCTAssertNil(viewModel.detail?.file)
    }

    func testGuideBodyFallbacksMatchWeb() throws {
        func articles(_ fields: String) throws -> [RuleArticle] {
            let json = Data(#"{"slug":"b","type":"GUIDE","title":"예산안","copy":"요약",\#(fields)}"#.utf8)
            return try JSONCoder.makeDecoder().decode(ServerDocDTO.self, from: json).articles()
        }
        XCTAssertEqual(try articles(#""sections":[],"body":"첫 줄\n둘째 줄""#).map(\.body), ["첫 줄\n둘째 줄"])
        XCTAssertEqual(try articles(#""content":"내용""#).map(\.body), ["내용"])
        XCTAssertEqual(try articles(#""sections":[]"#).map(\.body), ["요약"])
        XCTAssertEqual(try articles(#""sections":["문장",{"title":"운영비","body":"본문"}]"#).map(\.body), ["문장", "본문"])
        XCTAssertEqual(try articles(#""sections":[{"title":"제2조 예산","lines":["a"]}]"#).map(\.title), ["제2조 예산"])
    }

    func testRevisionBannerText() {
        var components = DateComponents()
        components.year = 2026
        components.month = 10
        components.day = 20
        let date = Calendar.current.date(from: components) ?? Date()

        let revision = LibraryRevision(documentId: "project-principles", title: "프로젝트 운영 원칙", effectiveAt: date)

        XCTAssertEqual(revision.bannerText, "프로젝트 운영 원칙 · 10월 20일 시행")
    }

    // MARK: 06-2 문서 검색

    private func makeSearchViewModel(defaultsName: String = #function) -> LibrarySearchViewModel {
        let tokenStorage = InMemoryTokenStorage()
        let client = APIClient(
            baseURL: MockTransport.baseURL,
            transport: MockTransport(latencyNanoseconds: 0),
            tokenStorage: tokenStorage
        )
        let defaults = UserDefaults(suiteName: "test.library.\(defaultsName)") ?? .standard
        defaults.removeObject(forKey: UserDefaultsRecentSearchRepository.libraryKey)
        let container = DIContainer(
            apiClient: client,
            tokenStorage: tokenStorage,
            recentSearchRepository: UserDefaultsRecentSearchRepository(
                defaults: defaults,
                seed: MockDocStore.recentKeywords
            )
        )
        return container.makeLibrarySearchViewModel()
    }

    func testSearchMatchesFigma() async {
        let viewModel = makeSearchViewModel()
        viewModel.query = "정산"

        await viewModel.search()

        XCTAssertEqual(viewModel.results.map(\.title), ["외주 수금 및 풀 배분 기준", "외주 프로젝트 진행 가이드", "정산 요청서"])
        XCTAssertEqual(
            viewModel.results.map(\.excerpt),
            ["운영풀 · 적립풀 · 배당풀 배분과 정산 방식을 정리해요", "문의 접수부터 납품 후 정산 요청 순서", "프로젝트 종료 후 정산을 요청하는 양식"],
            "서버 검색은 요약(copy)을 그대로 보여줘요"
        )
        XCTAssertEqual(viewModel.resultTitle, "검색 결과 3")
    }

    func testEmptyResultAndBlankQuery() async {
        let viewModel = makeSearchViewModel()

        viewModel.query = "없는검색어"
        await viewModel.search()
        guard case .empty = viewModel.state else { return XCTFail("결과가 없으면 empty") }
        XCTAssertEqual(viewModel.emptyMessage, "‘없는검색어’에 맞는 문서가 없어요. 다른 검색어로 찾아보세요.")

        viewModel.query = "   "
        await viewModel.search()
        guard case .idle = viewModel.state else { return XCTFail("빈 검색어는 검색하지 않아요") }
    }

    func testRecentKeywordsOrderAndLimit() {
        let viewModel = makeSearchViewModel()
        XCTAssertEqual(viewModel.recentKeywords, ["수금", "품의서", "회의"])

        viewModel.selectRecent("회의")
        XCTAssertEqual(viewModel.recentKeywords, ["회의", "수금", "품의서"], "같은 검색어는 맨 앞으로 한 번만")

        for keyword in ["a", "b", "c", "d"] {
            viewModel.query = keyword
            viewModel.submit()
        }
        XCTAssertEqual(viewModel.recentKeywords, ["d", "c", "b", "a", "회의"])
        XCTAssertEqual(viewModel.query, "d")
    }
}

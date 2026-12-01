import XCTest
@testable import TeamSpace

/// 부서 선택지 — 서버 `GET /departments` · 공식 부서 검증 (TeamSpace-backend #26)
@MainActor
final class DepartmentTests: XCTestCase {
    private struct FailingRepository: DepartmentRepository {
        func fetchDepartments() async throws -> [String] { throw AppError.invalidInput("offline") }
    }

    private struct StubRepository: DepartmentRepository {
        let names: [String]
        func fetchDepartments() async throws -> [String] { names }
    }

    private func makeClient(_ transport: HTTPTransport = MockTransport(latencyNanoseconds: 0)) -> APIClient {
        let tokenStorage = InMemoryTokenStorage()
        try? tokenStorage.save(AuthToken(accessToken: "mock-access-token", refreshToken: "r"), persistent: false)
        return APIClient(baseURL: MockTransport.baseURL, transport: transport, tokenStorage: tokenStorage)
    }

    func testFetchDepartmentsReadsItemsFromEnvelope() async throws {
        let transport = DepartmentRecordingTransport(status: 200, json: #"{"code":200,"message":"OK","data":{"items":[{"name":"Founder"},{"name":"NativeOps"}]}}"#)

        let names = try await DepartmentRepositoryImpl(client: makeClient(transport)).fetchDepartments()

        XCTAssertEqual(names, ["Founder", "NativeOps"])
        let request = await transport.lastRequest
        XCTAssertEqual(request?.url?.lastPathComponent, "departments")
        XCTAssertEqual(request?.httpMethod, "GET")
    }

    func testUseCaseFallsBackToOfficialListOnFailureOrEmpty() async {
        let failed = await FetchDepartmentsUseCase(repository: FailingRepository()).execute()
        XCTAssertEqual(failed, Department.official)

        let empty = await FetchDepartmentsUseCase(repository: StubRepository(names: [" ", ""])).execute()
        XCTAssertEqual(empty, Department.official)

        let trimmed = await FetchDepartmentsUseCase(repository: StubRepository(names: [" iOS ", "iOS", "FA"])).execute()
        XCTAssertEqual(trimmed, ["iOS", "FA"], "공백을 지우고 중복은 한 번만")
    }

    func testOfficialListMatchesServerAndIncludesFounder() async throws {
        XCTAssertEqual(Department.official.first, "Founder")
        XCTAssertEqual(Department.official.count, 12)
        let names = try await DepartmentRepositoryImpl(client: makeClient()).fetchDepartments()
        XCTAssertEqual(names, Department.official, "Mock 도 서버 OFFICIAL_DEPARTMENTS 와 같아요")
    }

    func testFounderGroupsWithLeaderInOrganization() {
        XCTAssertEqual(Department(serverDept: "Founder"), .leader)
        XCTAssertEqual(Department(serverDept: "founder"), .leader)
    }

    func testSignupRequestOffersOfficialDepartmentsAndMockRejectsOthers() async {
        let container = DIContainer(apiClient: makeClient(), tokenStorage: InMemoryTokenStorage())
        let viewModel = container.makeAccountRequestViewModel()
        XCTAssertEqual(viewModel.departments, Department.official)
        XCTAssertFalse(viewModel.departments.contains("Leader"), "Leader · PMO · Dev 는 서버가 422 로 막아요")

        viewModel.form = AccountRequestForm(name: "한서준", email: "s26030@gsm.hs.kr", department: "Leader", password: "native2026")
        let rejected = await viewModel.submit()
        XCTAssertNil(rejected)
        XCTAssertNotNil(viewModel.errorMessage)

        viewModel.select("Founder")
        let receipt = await viewModel.submit()
        XCTAssertEqual(receipt?.department, "Founder")
    }

    func testMemberAdminDepartmentOptionsComeFromServer() async {
        let tokenStorage = InMemoryTokenStorage()
        let client = APIClient(baseURL: MockTransport.baseURL, transport: MockTransport(latencyNanoseconds: 0), tokenStorage: tokenStorage)
        let viewModel = DIContainer(apiClient: client, tokenStorage: tokenStorage)
            .makeMemberAdminViewModel(user: AuthUser(id: 1, name: "이시우", roles: [.admin]))

        await viewModel.load()

        XCTAssertEqual(viewModel.departmentOptions, Department.official)
    }
}

private actor DepartmentRecordingTransport: HTTPTransport {
    private let status: Int
    private let json: String
    private(set) var lastRequest: URLRequest?

    init(status: Int, json: String) {
        self.status = status
        self.json = json
    }

    nonisolated func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await record(request)
    }

    private func record(_ request: URLRequest) throws -> (Data, HTTPURLResponse) {
        lastRequest = request
        guard let url = request.url, let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (Data(json.utf8), response)
    }
}

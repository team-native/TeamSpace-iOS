import XCTest
@testable import TeamSpace

/// 재무 요약 설정 [FA · Admin] (GET · PATCH /admin/finance/settings)
@MainActor
final class FinanceSettingsTests: XCTestCase {
    private let fa = AuthUser(id: 5, name: "이시우", roles: [.fa, .pm])
    private let leader = AuthUser(id: 2, name: "김민준", roles: [.leader])

    private func makeContainer() -> DIContainer {
        let tokenStorage = InMemoryTokenStorage()
        try? tokenStorage.save(AuthToken(accessToken: MockTransport.faToken, refreshToken: "r"), persistent: false)
        let client = APIClient(baseURL: MockTransport.baseURL, transport: MockTransport(latencyNanoseconds: 0), tokenStorage: tokenStorage)
        return DIContainer(apiClient: client, tokenStorage: tokenStorage)
    }

    func testLoadMovesDividendIntoOperation() async throws {
        let viewModel = makeContainer().makeFinanceSettingsViewModel(user: fa)
        await viewModel.load()
        // 목업 서버는 아직 운영 40 · 적립 30 · 배당 30 — 배당풀은 운영풀로 옮겨요.
        XCTAssertEqual(viewModel.rows.map(\.pool.label), ["운영풀", "적립풀"])
        XCTAssertEqual(viewModel.rows.map(\.ratioText), ["70", "30"])
        XCTAssertEqual(viewModel.movedDividendAmount, 2_670_000)
        XCTAssertEqual(viewModel.ratioSummaryText, "운영 70% · 적립 30%")
        XCTAssertEqual(viewModel.amountTotalText, "모든 풀 8,900,000원", "옮겨도 합계는 같아요")
        XCTAssertTrue(viewModel.hasChanges, "옮긴 걸 저장해야 해요")
        XCTAssertTrue(viewModel.canSave)
    }

    func testOperationRatioSetsReserveAndSaveAppliesToSummary() async throws {
        let container = makeContainer()
        let viewModel = container.makeFinanceSettingsViewModel(user: fa)
        await viewModel.load()
        viewModel.operationRatio = 60
        XCTAssertEqual(viewModel.rows.map(\.ratioText), ["60", "40"], "적립은 100 - 운영")
        viewModel.operationRatio = 130
        XCTAssertEqual(viewModel.rows.map(\.ratioText), ["100", "0"], "0 ~ 100 으로 맞춰요")
        viewModel.operationRatio = 65
        XCTAssertEqual(viewModel.ratioText, "합계 100%")

        await viewModel.save()

        XCTAssertEqual(viewModel.toastMessage, "재무 설정을 저장했어요")
        XCTAssertNil(viewModel.movedDividendAmount)
        XCTAssertFalse(viewModel.hasChanges)
        XCTAssertEqual(viewModel.rows.first?.pool.color, "#3182f6", "웹 색은 그대로")
        let overview = container.makeFinanceViewModel(user: fa)
        await overview.load()
        let pools = try XCTUnwrap(overview.state.value?.pools)
        XCTAssertEqual(pools.map(\.kind), [.operation, .reserve])
        XCTAssertEqual(pools.map(\.ratio), [65, 35])
        XCTAssertEqual(pools.map(\.amount), [6_230_000, 2_670_000])

        let reloaded = container.makeFinanceSettingsViewModel(user: fa)
        await reloaded.load()
        XCTAssertNil(reloaded.movedDividendAmount, "저장한 뒤엔 배당풀이 없어요")
        XCTAssertFalse(reloaded.hasChanges)
    }

    func testResetRestoresLoadedValues() async throws {
        let viewModel = makeContainer().makeFinanceSettingsViewModel(user: fa)
        await viewModel.load()
        viewModel.operationRatio = 50
        viewModel.rows[1].amountText = ""
        XCTAssertFalse(viewModel.canSave, "빈 금액은 저장할 수 없어요")

        viewModel.reset()
        XCTAssertEqual(viewModel.rows.map(\.ratioText), ["70", "30"])
        XCTAssertEqual(viewModel.rows.map(\.amountText), ["6230000", "2670000"])
    }

    func testEmptySettingsFallBackToServerDefaults() async throws {
        let json = #"{"pools":[],"flow":[],"notices":[]}"#
        let dto = try JSONDecoder().decode(ServerFinanceSettingsDTO.self, from: Data(json.utf8))
        XCTAssertTrue(dto.pools.isEmpty)
        XCTAssertEqual(FinanceSettingsPool.defaults.map(\.ratio), [70, 30], "배당풀 없이 운영 · 적립")

        let pool = try JSONDecoder().decode(ServerFinanceSettingsDTO.Pool.self, from: Data(#"{"id":"reserve","amount":"1,000","ratio":30}"#.utf8))
        XCTAssertEqual(pool.amount, 1_000)
        XCTAssertEqual(pool.label, "reserve", "이름이 없으면 id 로")
        let body = try XCTUnwrap(String(data: JSONEncoder().encode(ServerFinanceSettingsPatchDTO(pools: [pool])), encoding: .utf8))
        XCTAssertFalse(body.contains("flow"), "pools 만 보내요")
    }

    func testOnlyFAOrAdminCanOpen() async throws {
        let viewModel = makeContainer().makeFinanceSettingsViewModel(user: leader)
        await viewModel.load()
        guard case .forbidden = viewModel.state else { return XCTFail("FA · 관리자만 열 수 있어요") }
        XCTAssertTrue(viewModel.rows.isEmpty)
    }
}

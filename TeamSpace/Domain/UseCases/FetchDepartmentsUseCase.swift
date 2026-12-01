import Foundation

/// 부서 선택지 — 서버 목록을 쓰고, 못 받으면 `Department.official` 로 대신해요.
/// 선택지는 보조 정보라 실패해도 화면을 막지 않아요.
struct FetchDepartmentsUseCase: Sendable {
    private let repository: DepartmentRepository

    init(repository: DepartmentRepository) {
        self.repository = repository
    }

    func execute() async -> [String] {
        do {
            var seen = Set<String>()
            let names = try await repository.fetchDepartments()
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && seen.insert($0).inserted }
            return names.isEmpty ? Department.official : names
        } catch {
            AppLog.record(error, context: "departments.fetch")
            return Department.official
        }
    }
}

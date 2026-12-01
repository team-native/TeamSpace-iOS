import Foundation

/// 부서 선택지 — 서버 `GET /departments` (로그인 필요)
protocol DepartmentRepository: Sendable {
    /// 서버 공식 부서 이름 — 서버 순서 그대로
    func fetchDepartments() async throws -> [String]
}

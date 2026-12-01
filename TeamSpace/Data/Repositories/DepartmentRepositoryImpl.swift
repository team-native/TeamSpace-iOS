import Foundation

/// `GET /departments` — `{ code, message, data: { items: [{ name }] } }`
struct DepartmentRepositoryImpl: DepartmentRepository {
    let client: APIClient

    func fetchDepartments() async throws -> [String] {
        do {
            return try await client.request(Endpoint(method: .get, path: "departments"), as: DepartmentListDTO.self)
                .items.map(\.name)
        } catch let error as NetworkError {
            throw error.asAppError
        }
    }
}

struct DepartmentListDTO: Decodable {
    struct Item: Decodable {
        let name: String
    }

    let items: [Item]
}

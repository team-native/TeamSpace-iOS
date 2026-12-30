import Foundation

final class PayoutRepositoryImpl: PayoutRepository, @unchecked Sendable {
    private let client: APIClient

    init(client: APIClient) {
        self.client = client
    }

    func fetchPayouts(approvalId: String?) async throws -> [PayoutRequest] {
        var all: [PayoutRequest] = []
        var cursor: String?
        repeat {
            var query = [URLQueryItem(name: "limit", value: "100")]
            if let approvalId { query.append(URLQueryItem(name: "approvalId", value: approvalId)) }
            if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
            let page = try await request(Endpoint(method: .get, path: "payout-requests", queryItems: query), as: CursorPageDTO<ServerPayoutDTO>.self)
            all += page.items.map { $0.toEntity() }
            cursor = page.nextCursor
        } while cursor != nil && all.count < 300
        return all
    }

    func fetchPayout(id: String) async throws -> PayoutRequest {
        try await request(Endpoint(method: .get, path: "payout-requests/\(id)"), as: ServerPayoutDTO.self).toEntity()
    }

    func create(_ draft: PayoutDraft) async throws -> PayoutRequest {
        try await request(Endpoint(method: .post, path: "payout-requests", body: ServerPayoutCreateRequestDTO(draft)), as: ServerPayoutDTO.self).toEntity()
    }

    func markRead(id: String) async throws -> PayoutRequest {
        try await act(id, "read")
    }

    func markPaid(id: String, input: PayoutPaidInput) async throws -> PayoutRequest {
        try await act(id, "paid", body: ServerPayoutPaidRequestDTO(paidAt: PayoutDay.string(input.paidAt), paidAmount: input.paidAmount, note: input.note, files: input.fileIds))
    }

    func hold(id: String, reason: String) async throws -> PayoutRequest {
        try await act(id, "hold", body: ServerPayoutReasonDTO(reason: reason))
    }

    func resume(id: String) async throws -> PayoutRequest {
        try await act(id, "resume")
    }

    func cancel(id: String, reason: String) async throws -> PayoutRequest {
        try await act(id, "cancel", body: ServerPayoutReasonDTO(reason: reason))
    }

    private func act(_ id: String, _ action: String, body: Encodable? = nil) async throws -> PayoutRequest {
        try await request(Endpoint(method: .post, path: "payout-requests/\(id)/\(action)", body: body), as: ServerPayoutDTO.self).toEntity()
    }

    private func request<Response: Decodable>(_ endpoint: Endpoint, as type: Response.Type) async throws -> Response {
        do {
            return try await client.request(endpoint, as: type)
        } catch let error as NetworkError {
            throw error.asAppError
        }
    }
}

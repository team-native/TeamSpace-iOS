import Foundation

/// 멤버 관리 [Admin] — 목록 · 역할 · 부서 · 활성 · 조직도 연결 · 추가 · 삭제
/// 최종 판단(마지막 관리자 보호 · 중복 연결 등)은 서버가 해요. 여기선 미리 걸러지는 것만 막아요.
struct MemberAdminUseCase {
    private let repository: MemberAdminRepository

    init(repository: MemberAdminRepository) {
        self.repository = repository
    }

    private func requireAdmin(_ user: AuthUser) throws {
        guard user.can(.manageMembers) else { throw AppError.forbidden("멤버 관리는 관리자만 할 수 있어요.") }
    }

    func fetch(user: AuthUser) async throws -> [ManagedMember] {
        try requireAdmin(user)
        return try await repository.fetchMembers()
    }

    func changeRole(_ member: ManagedMember, to role: UserRole, user: AuthUser) async throws -> ManagedMember {
        try requireAdmin(user)
        guard member.hasAccount else { throw AppError.invalidInput("계정이 없는 구성원이에요.") }
        guard ManagedMember.assignableRoles.contains(role) else {
            throw AppError.invalidInput("FA 는 재정 권한 화면에서 정해 주세요.")
        }
        var updated = member
        updated.roles = try await repository.changeRole(userId: member.id, role: role)
        return updated
    }

    func setActive(_ member: ManagedMember, to isActive: Bool, user: AuthUser) async throws -> ManagedMember {
        try requireAdmin(user)
        guard member.hasAccount else { throw AppError.invalidInput("계정이 없는 구성원이에요.") }
        if !isActive, String(user.id) == member.id { throw AppError.invalidInput("내 계정은 끌 수 없어요.") }
        try await repository.update(userId: member.id, isActive: isActive, department: nil, organizationId: nil)
        var updated = member
        updated.isActive = isActive
        return updated
    }

    func changeDepartment(_ member: ManagedMember, to department: String, user: AuthUser) async throws -> ManagedMember {
        try requireAdmin(user)
        let trimmed = department.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { throw AppError.invalidInput("부서를 골라 주세요.") }
        try await repository.update(userId: member.id, isActive: nil, department: trimmed, organizationId: nil)
        var updated = member
        updated.department = trimmed
        return updated
    }

    /// 계정을 조직도 구성원과 이어요. 이미 이어진 계정이면 다른 구성원으로 바꿔요.
    /// (서버는 조직도에 없는 계정에도 "member-25" 같은 id 를 붙여 `linked: true` 로 내려줘서, 연결 여부만으로는 막지 않아요.)
    func link(_ member: ManagedMember, to organizationMember: ManagedMember, user: AuthUser) async throws -> ManagedMember {
        try requireAdmin(user)
        guard member.hasAccount else { throw AppError.invalidInput("계정이 없는 사람은 연결할 수 없어요.") }
        guard let organizationId = organizationMember.organizationId, !organizationMember.hasAccount else {
            throw AppError.invalidInput("이미 계정이 연결된 구성원이에요.")
        }
        guard member.organizationId != organizationId else { throw AppError.invalidInput("이미 그 구성원과 연결된 계정이에요.") }
        try await repository.update(userId: member.id, isActive: nil, department: nil, organizationId: organizationId)
        var updated = member
        updated.organizationId = organizationId
        updated.isLinked = true
        return updated
    }

    func create(_ draft: NewMemberDraft, user: AuthUser) async throws -> CreatedMember {
        try requireAdmin(user)
        var cleaned = draft
        cleaned.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned.email = draft.email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        cleaned.department = draft.department.trimmingCharacters(in: .whitespaces)
        guard !cleaned.name.isEmpty else { throw AppError.invalidInput("이름을 적어 주세요.") }
        guard Self.isEmail(cleaned.email) else { throw AppError.invalidInput("이메일 형식을 확인해 주세요.") }
        guard ManagedMember.assignableRoles.contains(cleaned.role) else {
            throw AppError.invalidInput("FA 는 재정 권한 화면에서 정해 주세요.")
        }
        return try await repository.create(cleaned)
    }

    func delete(_ member: ManagedMember, user: AuthUser) async throws {
        try requireAdmin(user)
        guard member.hasAccount else { throw AppError.invalidInput("계정이 없는 구성원이에요.") }
        guard String(user.id) != member.id else { throw AppError.invalidInput("내 계정은 삭제할 수 없어요.") }
        try await repository.delete(userId: member.id)
    }

    /// 가입 전 조직도 구성원(member-XX)을 조직도 · 팀원 소개에서 빼요 — DELETE /admin/users/{memberId} (백엔드 #27)
    func removeOrganizationMember(_ member: ManagedMember, user: AuthUser) async throws {
        try requireAdmin(user)
        guard !member.hasAccount, let organizationId = member.organizationId else {
            throw AppError.invalidInput("가입 전 구성원만 여기서 지울 수 있어요.")
        }
        do {
            try await repository.delete(userId: organizationId)
        } catch AppError.notFound, AppError.invalidInput, AppError.server(statusCode: 405) {
            throw AppError.invalidInput("서버에서 아직 가입 전 구성원을 지울 수 없어요.")
        }
    }

    static func isEmail(_ text: String) -> Bool {
        let parts = text.split(separator: "@", omittingEmptySubsequences: false)
        return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && !text.contains(" ")
    }
}

import Foundation
import Observation

/// 멤버 관리 [Admin] — GET /people · PATCH /admin/users/{id}(/roles) · POST · DELETE /admin/users
/// 바꾸면 바로 서버에 보내고, 성공하면 목록만 고쳐요.
@Observable
@MainActor
final class MemberAdminViewModel {
    private(set) var state: ViewState<[ManagedMember]> = .idle
    var query = ""
    /// 편집 시트에 띄운 사람 (id 만 들고, 내용은 목록에서 읽어요)
    var editingMemberId: String?
    /// 멤버 추가 시트
    var isAddPresented = false
    var draft = NewMemberDraft()
    /// 방금 만든 계정 — 임시 비밀번호를 한 번만 보여줘요.
    var createdMember: CreatedMember?
    /// 삭제 확인
    var deletingMember: ManagedMember?
    private(set) var processingId: String?
    private(set) var isCreating = false
    var toastMessage: String?
    var errorMessage: String?

    let user: AuthUser
    private let useCase: MemberAdminUseCase
    private let fetchDepartmentsUseCase: FetchDepartmentsUseCase
    /// 부서 선택지 — `GET /departments` (못 받으면 서버 공식 목록)
    private(set) var departmentOptions: [String] = Department.official

    init(user: AuthUser, useCase: MemberAdminUseCase, fetchDepartmentsUseCase: FetchDepartmentsUseCase) {
        self.user = user
        self.useCase = useCase
        self.fetchDepartmentsUseCase = fetchDepartmentsUseCase
    }

    private var all: [ManagedMember] { state.value ?? [] }

    /// 계정이 있는 사람 — 켜진 계정 먼저, 이름순 · 이름 · 이메일 · 부서 검색
    var members: [ManagedMember] {
        let keyword = query.trimmingCharacters(in: .whitespaces)
        return all
            .filter(\.hasAccount)
            .filter { keyword.isEmpty || "\($0.name) \($0.email) \($0.department)".localizedCaseInsensitiveContains(keyword) }
            .sorted { ($0.isActive ? 0 : 1, $0.name) < ($1.isActive ? 0 : 1, $1.name) }
    }

    /// 가입 전 구성원 — 검색어로 거른 목록 (삭제할 수 있어요)
    var pendingOrganizationMembers: [ManagedMember] {
        let keyword = query.trimmingCharacters(in: .whitespaces)
        return unlinkedOrganizationMembers
            .filter { keyword.isEmpty || "\($0.name) \($0.department)".localizedCaseInsensitiveContains(keyword) }
    }

    /// 계정이 아직 없는 조직도 구성원 — 계정 연결 후보
    var unlinkedOrganizationMembers: [ManagedMember] {
        all.filter { !$0.hasAccount && $0.organizationId != nil }.sorted { $0.name < $1.name }
    }

    /// "계정 20명 · 꺼짐 1명 · 조직도 미연결 3명"
    var summaryText: String {
        let accounts = all.filter(\.hasAccount)
        var parts = ["계정 \(accounts.count)명"]
        let inactive = accounts.filter { !$0.isActive }.count
        if inactive > 0 { parts.append("꺼짐 \(inactive)명") }
        let unlinked = accounts.filter { !$0.isLinked }.count
        if unlinked > 0 { parts.append("조직도 미연결 \(unlinked)명") }
        return parts.joined(separator: " · ")
    }

    var editingMember: ManagedMember? {
        editingMemberId.flatMap { id in all.first { $0.id == id } }
    }

    func isMe(_ member: ManagedMember) -> Bool { String(user.id) == member.id }

    var canCreate: Bool {
        !isCreating && !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
            && MemberAdminUseCase.isEmail(draft.email.trimmingCharacters(in: .whitespaces))
    }

    func load() async {
        if state.value == nil { state = .loading }
        async let departments = fetchDepartmentsUseCase.execute()
        do {
            state = .loaded(try await useCase.fetch(user: user))
        } catch AppError.forbidden {
            state = .forbidden
        } catch {
            AppLog.record(error, context: "member.admin.load")
            if state.value == nil { state = .failed(error) }
        }
        departmentOptions = await departments
    }

    func changeRole(_ member: ManagedMember, to role: UserRole) async {
        guard member.primaryRole != role else { return }
        await run(member, context: "member.admin.role") {
            let updated = try await self.useCase.changeRole(member, to: role, user: self.user)
            return (updated, "\(updated.name)님 역할을 \(role.title)(으)로 바꿨어요")
        }
    }

    func setActive(_ member: ManagedMember, to isActive: Bool) async {
        guard member.isActive != isActive else { return }
        await run(member, context: "member.admin.active") {
            let updated = try await self.useCase.setActive(member, to: isActive, user: self.user)
            return (updated, isActive ? "\(updated.name)님 계정을 다시 켰어요" : "\(updated.name)님 계정을 껐어요")
        }
    }

    func changeDepartment(_ member: ManagedMember, to department: String) async {
        guard member.department != department else { return }
        await run(member, context: "member.admin.dept") {
            let updated = try await self.useCase.changeDepartment(member, to: department, user: self.user)
            return (updated, "\(updated.name)님 부서를 \(updated.department)(으)로 바꿨어요")
        }
    }

    func link(_ member: ManagedMember, to organizationMember: ManagedMember) async {
        let linked = await run(member, context: "member.admin.link") {
            let updated = try await self.useCase.link(member, to: organizationMember, user: self.user)
            return (updated, "\(updated.name)님 계정을 조직도의 \(organizationMember.name)님과 연결했어요")
        }
        // 연결하면 후보 · 원래 연결됐던 구성원이 함께 바뀌어서 서버 목록을 다시 받아요.
        if linked { await load() }
    }

    func startAdd() {
        draft = NewMemberDraft()
        isAddPresented = true
    }

    func create() async {
        guard canCreate else { return }
        isCreating = true
        defer { isCreating = false }
        do {
            let created = try await useCase.create(draft, user: user)
            state = .loaded(all + [created.member])
            isAddPresented = false
            createdMember = created
        } catch {
            AppLog.record(error, context: "member.admin.create")
            errorMessage = error.userMessage
        }
    }

    func delete(_ member: ManagedMember) async {
        guard processingId == nil else { return }
        processingId = member.id
        defer { processingId = nil }
        do {
            try await useCase.delete(member, user: user)
            state = .loaded(all.filter { $0.id != member.id })
            if editingMemberId == member.id { editingMemberId = nil }
            toastMessage = "\(member.name)님 계정을 삭제했어요"
        } catch {
            AppLog.record(error, context: "member.admin.delete")
            errorMessage = error.userMessage
        }
    }

    /// 가입 전 구성원 삭제 — 조직도와 팀원 소개에서 빠져요.
    func removeOrganizationMember(_ member: ManagedMember) async {
        guard processingId == nil else { return }
        processingId = member.id
        defer { processingId = nil }
        do {
            try await useCase.removeOrganizationMember(member, user: user)
            state = .loaded(all.filter { $0.id != member.id })
            toastMessage = "\(member.name)님을 조직도에서 뺐어요"
        } catch {
            AppLog.record(error, context: "member.admin.removeOrganizationMember")
            errorMessage = error.userMessage
        }
    }

    /// 한 사람씩 처리하고, 성공하면 목록의 그 사람을 바꿔요.
    @discardableResult
    private func run(
        _ member: ManagedMember,
        context: String,
        _ action: @escaping () async throws -> (ManagedMember, String)
    ) async -> Bool {
        guard processingId == nil else { return false }
        processingId = member.id
        defer { processingId = nil }
        do {
            let (updated, message) = try await action()
            var items = all
            if let index = items.firstIndex(where: { $0.id == updated.id }) { items[index] = updated }
            state = .loaded(items)
            toastMessage = message
            return true
        } catch {
            AppLog.record(error, context: context)
            errorMessage = error.userMessage
            return false
        }
    }
}

extension UserRole {
    /// 멤버 관리 화면 이름
    var title: String {
        switch self {
        case .member: return "구성원"
        case .pm: return "PM"
        case .leader: return "Leader"
        case .fa: return "FA"
        case .admin: return "Admin"
        case .founder: return "Founder"
        case .unknown: return "구성원"
        }
    }
}

extension ManagedMember {
    /// "Design · 구성원" / "PMO · PM"
    var metaText: String {
        [department, primaryRole.title].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

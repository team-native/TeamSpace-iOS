import Foundation

/// 기능별로 필요한 권한 (컨벤션 22: 권한은 이 enum 하나로 관리)
/// 최종 판단은 서버 응답(403)이 기준이고, 앱은 버튼 숨김 같은 UI 힌트로만 사용합니다.
enum Permission: Hashable, Sendable {
    /// 재무 요약 (수금액 · 풀 배분) — 웹 #159 처럼 모두 열람
    case viewFinanceSummary
    /// 재무 상세 (수주 상세 · 프로젝트별 금액 · 거래 내역)
    case viewFinanceDetail
    case approveDocument
    case manageProject
    case answerInquiry
    /// 10-7 전체 공지 작성 (NativeOps · FA · Leader)
    case publishNotice
    /// 공지 확인 현황 · 미확인자 (서버 `require_admin` — Admin 만)
    case viewNoticeReceipts
    /// 일정 추가 · 수정 · 삭제 (서버 `require_admin` — Admin 만)
    case manageEvents
    /// 공지 삭제 (서버 `DELETE /admin/notices` `require_admin` — Admin 만)
    case deleteNotices
    /// 게시글 신고 처리 (서버 `require_admin` — Admin 만)
    case handleReports
    /// 가입 요청 승인 (서버 `require_admin` — Admin 만)
    case approveSignups
    /// 재정 열람 권한 주기 · 회수 (서버 `require_admin` — Admin 만)
    case manageFinancePermissions
    /// 멤버 관리 — 역할 · 부서 · 활성 · 조직도 연결 · 추가 · 삭제 (서버 `require_admin` — Admin 만)
    case manageMembers
    /// 프로젝트 등록 · 기본 정보 수정 (서버 `require_admin` — Admin 만)
    case registerProjects
    /// 문서함 · 규칙 문서 등록 · 개정 (서버 `require_admin` — Admin 만)
    case manageDocs
    /// 은행 거래 확인 · 재정 반영 (서버 `_require_finance_admin` — Admin · FA)
    case manageBankImports
    /// 수금 등록 · 수정 (서버 `/admin/finance/receipts` — Admin · FA)
    case manageReceipts
    /// 게시글 상단 고정 · 남의 댓글 지우기 (서버 `require_admin` · `is_admin_account` — Admin 만)
    case moderatePosts
    /// 지급 요청 목록 · 상세 (서버 `PAYOUT_VIEW_ROLES` — FA · Admin · Founder)
    case viewPayouts
    /// 지급 요청 보내기 · 취소 (서버 `PAYOUT_MANAGER_ROLES` — FA · Admin)
    case requestPayout
    /// 지급 요청 확인 · 지급 완료 · 보류 · 보류 풀기 (서버 — Founder 만)
    case handlePayout
}

extension AuthUser {
    func can(_ permission: Permission) -> Bool {
        let roles = Set(roles)
        switch permission {
        case .deleteNotices:
            return roles.contains(.admin)
        case .viewFinanceSummary:
            // 재무 탭 · 홈 재무 카드는 모두 본다 (웹 #159). 상세 · 관리는 FA · Admin
            return true
        case .viewFinanceDetail:
            return !roles.isDisjoint(with: [.fa, .admin])
        case .viewPayouts:
            return !roles.isDisjoint(with: [.fa, .admin, .founder])
        case .requestPayout:
            return !roles.isDisjoint(with: [.fa, .admin])
        case .handlePayout:
            return roles.contains(.founder)
        case .approveDocument:
            return !roles.isDisjoint(with: [.pm, .fa, .leader, .admin])
        case .manageProject:
            return !roles.isDisjoint(with: [.pm, .leader, .admin])
        case .answerInquiry:
            return !roles.isDisjoint(with: [.fa, .leader, .admin])
        case .publishNotice:
            return !roles.isDisjoint(with: [.fa, .leader, .admin])
        case .manageBankImports, .manageReceipts:
            return !roles.isDisjoint(with: [.fa, .admin])
        case .viewNoticeReceipts, .manageEvents, .handleReports, .approveSignups, .manageFinancePermissions, .manageMembers, .registerProjects, .manageDocs, .moderatePosts:
            return roles.contains(.admin)
        }
    }

    /// 04-1 "내 권한: 구성원"
    var financeScopeTitle: String {
        if can(.viewFinanceDetail) { return roles.contains(.fa) ? "FA" : "운영진" }
        return "구성원"
    }
}

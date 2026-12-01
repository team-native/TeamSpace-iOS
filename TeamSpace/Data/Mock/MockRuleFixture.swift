import Foundation

/// Mock 서버 규정 — 백엔드 `app/data/rules.json` 을 줄인 것
enum MockRuleFixture {
    /// 시행일은 오늘 기준 60일 전 — 언제 돌려도 "최근 개정"에 끼지 않게 해요.
    static var memberRule: [String: Any] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        let day = calendar.date(byAdding: .day, value: -60, to: Date()) ?? Date()
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        let effective = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return [
        "id": 1,
        "title": "구성원 활동 및 운영 기준",
        "category": "Member",
        "version": "2026.11.05",
        "effectiveDate": effective,
        "summary": "본 문서는 Native 구성원이 준수해야 할 기본적인 활동 기준과 조직 운영 원칙을 정합니다. 모든 구성원은 본 기준을 숙지하고 준수해야 합니다.",
        "content": """
        본 문서는 Native 구성원이 준수해야 할 기본적인 활동 기준과 조직 운영 원칙을 정합니다.

        ## 1. 구성원 자격 및 범위

        ### 정식 구성원
        Native의 정식 구성원은 정해진 선발 절차를 거쳐 조직에 소속된 재학생을 의미합니다.

        ### Founder
        Founder는 별도의 선임 절차를 통해 자격을 부여받는 특별 지위로, 일반 구성원 및 UnNative와 구분합니다.

        ## 2. 조직 배치 및 리더십 활동 기준

        ### 조직 배치
        정식 구성원은 1학년 1학기부터 NativeOps의 Part 또는 F&A Division에 소속되어 조직 운영에 참여할 수 있습니다.
        """
    ]
    }
}

import Foundation

/// Native 연혁 한 줄 — 웹 `lib/history.ts` 와 같은 내용 (서버 API 없음)
struct NativeHistoryEvent: Equatable, Hashable, Sendable {
    /// "2026.07.26–27"
    let date: String
    let text: String

    /// "2026.07"
    var month: String { String(date.prefix(7)) }
}

/// 같은 달끼리 묶은 연혁
struct NativeHistoryMonth: Equatable, Identifiable, Sendable {
    let month: String
    let events: [NativeHistoryEvent]

    var id: String { month }
}

enum NativeHistory {
    /// 최신이 위 (native-homepage /history.html 기준)
    static let events: [NativeHistoryEvent] = [
        NativeHistoryEvent(date: "2026.08.04", text: "Geek’s Hackathon 2026에 참여합니다"),
        NativeHistoryEvent(date: "2026.07.28", text: "NativeLab, 이음산업건설 프로젝트를 새로 맡았습니다"),
        NativeHistoryEvent(date: "2026.07.26–27", text: "Native 모임카드를 출시하고 Book-on V2 기획을 시작했습니다"),
        NativeHistoryEvent(date: "2026.07.21", text: "NativeLab의 첫 유니폼을 만들었습니다"),
        NativeHistoryEvent(date: "2026.07.20", text: "NativeLab이 첫 외주 프로젝트 2건을 수주했습니다"),
        NativeHistoryEvent(date: "2026.07.19–20", text: "하이톤 컨퍼런스에 참여하고 Geek’s Hackathon 2026 파트너십을 맺었습니다"),
        NativeHistoryEvent(date: "2026.07.03–07", text: "운영·예산·인력 기준을 정비하고 Hopes 프로젝트 편입, NativeLab·PMO 출범을 이어갔습니다"),
        NativeHistoryEvent(date: "2026.06.20", text: "Native Server 태그를 활성화했습니다"),
        NativeHistoryEvent(date: "2026.05.02", text: "IT-DA 프로젝트를 시작했습니다"),
        NativeHistoryEvent(date: "2026.04.25", text: "GitHub Copilot 콘퍼런스에 참여했습니다"),
        NativeHistoryEvent(date: "2026.04.01–08", text: "Native 팀을 열고 20명과 함께 Book-on 메인 프로젝트를 시작했습니다"),
        NativeHistoryEvent(date: "2026.03.03–06", text: "광주소프트웨어마이스터고 전공동아리를 열고 9명의 첫 멤버가 모였습니다")
    ]

    /// 월별로 묶어 최신 달이 위
    static func months(_ events: [NativeHistoryEvent] = events) -> [NativeHistoryMonth] {
        events.reduce(into: [NativeHistoryMonth]()) { months, event in
            if let last = months.last, last.month == event.month {
                months[months.count - 1] = NativeHistoryMonth(month: last.month, events: last.events + [event])
            } else {
                months.append(NativeHistoryMonth(month: event.month, events: [event]))
            }
        }
    }
}

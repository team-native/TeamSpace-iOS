import SwiftUI

/// 07-7 달력 카드 — 웹 캘린더와 같은 결: 선 없는 카드, 주 사이 얇은 선, 이전 · 오늘 · 다음 묶음, 앞뒤 달 날짜는 흐리게
struct MonthCalendarCard: View {
    let viewModel: ScheduleCalendarViewModel

    private let weekdays = ["일", "월", "화", "수", "목", "금", "토"]

    var body: some View {
        VStack(spacing: Spacing.md) {
            HStack {
                Text(viewModel.monthTitle)
                    .tsFont(.headline)
                    .foregroundStyle(Color.tsInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                MonthNavGroup(
                    isTodayDisabled: viewModel.isShowingThisMonth,
                    onPrevious: { Task { await viewModel.showMonth(offset: -1) } },
                    onToday: { Task { await viewModel.showToday() } },
                    onNext: { Task { await viewModel.showMonth(offset: 1) } }
                )
            }
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(weekdays.enumerated()), id: \.offset) { index, name in
                        Text(name)
                            .tsFont(.caption2)
                            .foregroundStyle(Self.color(forColumn: index, default: .tsInk3).opacity(index == 0 || index == 6 ? 0.8 : 1))
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.bottom, Spacing.sm)
                ForEach(weeks, id: \.first?.id) { week in
                    TSDivider()
                    HStack(spacing: 0) {
                        ForEach(Array(week.enumerated()), id: \.element.id) { column, day in
                            CalendarDayCell(
                                date: day.date,
                                textColor: Self.color(forColumn: column, default: .tsInk),
                                isInMonth: day.isInMonth,
                                isSelected: day.isInMonth && viewModel.isSelected(day.date),
                                isToday: day.isInMonth && viewModel.isToday(day.date),
                                hasEvent: day.isInMonth && !viewModel.events(on: day.date).isEmpty,
                                onTap: { viewModel.select(day.date) }
                            )
                        }
                    }
                    .padding(.vertical, Spacing.xxs)
                }
            }
        }
        .padding(Spacing.lg)
        .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
    }

    private var weeks: [[CalendarDay]] {
        stride(from: 0, to: viewModel.days.count, by: 7).map { Array(viewModel.days[$0..<min($0 + 7, viewModel.days.count)]) }
    }

    /// 일요일은 빨강, 토요일은 파랑
    static func color(forColumn column: Int, default color: Color) -> Color {
        switch column {
        case 0: return .tsNegative
        case 6: return .tsPrimary
        default: return color
        }
    }
}

/// 이전 · 오늘 · 다음 — 한 덩어리 버튼 묶음
private struct MonthNavGroup: View {
    let isTodayDisabled: Bool
    let onPrevious: () -> Void
    let onToday: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onPrevious) {
                TSIcon.chevronLeft.sized(.base, weight: .semibold)
                    .frame(width: 34, height: 32)
            }
            .accessibilityLabel("이전 달")
            Button("오늘", action: onToday)
                .tsFont(.footnoteBold)
                .frame(minWidth: 44, minHeight: 32)
                .disabled(isTodayDisabled)
            Button(action: onNext) {
                TSIcon.chevronRight.sized(.base, weight: .semibold)
                    .frame(width: 34, height: 32)
            }
            .accessibilityLabel("다음 달")
        }
        .buttonStyle(MonthNavButtonStyle())
        .padding(3)
        .background(Color.tsSurface2, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
    }
}

private struct MonthNavButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color.tsInk : Color.tsInk3)
            .background(
                configuration.isPressed ? Color.tsSurface : Color.clear,
                in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
            )
            .contentShape(Rectangle())
    }
}

private struct CalendarDayCell: View {
    let date: Date
    let textColor: Color
    let isInMonth: Bool
    let isSelected: Bool
    let isToday: Bool
    let hasEvent: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                Text("\(Calendar.current.component(.day, from: date))")
                    .tsFont(isInMonth ? .captionBold : .caption)
                    .foregroundStyle(foreground)
                    .frame(width: 32, height: 32)
                    .background(background, in: Circle())
                Circle()
                    .fill(hasEvent && !isSelected ? Color.tsPrimary : Color.clear)
                    .frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Spacing.xxs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isInMonth)
        .accessibilityHidden(!isInMonth)
        .accessibilityLabel(TSFormat.monthDay(date))
        .accessibilityValue(hasEvent ? "일정 있음" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var foreground: Color {
        if isSelected || isToday { return .tsOnPrimary }
        return isInMonth ? textColor : Color.tsInk3.opacity(0.5)
    }

    /// 오늘은 채운 파랑(웹과 같음), 고른 날은 진한 글자색 원
    private var background: Color {
        if isSelected { return isToday ? .tsPrimary : .tsInk }
        if isToday { return .tsPrimary }
        return .clear
    }
}

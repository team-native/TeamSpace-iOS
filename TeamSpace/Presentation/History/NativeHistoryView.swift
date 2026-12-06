import SwiftUI

/// Native 연혁 — 월별 타임라인, 최신이 위 (웹 /inhouse/history)
struct NativeHistoryView: View {
    private let months = NativeHistory.months()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                WorkspacePageTitle(eyebrow: "HISTORY", title: "Native 연혁")
                Text("2026년 3월 9명으로 시작해 지금까지, Native가 걸어온 길이에요.")
                    .tsFont(.footnote)
                    .foregroundStyle(Color.tsInk2)
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    ForEach(months) { month in
                        HistoryMonthSection(month: month)
                    }
                }
                .padding(Spacing.lg)
                .background(Color.tsSurface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xxxl)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            TSNavigationBar(title: "연혁", onBack: { dismiss() })
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.sm)
                .background(Color.tsBackground)
        }
        .background(Color.tsBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct HistoryMonthSection: View {
    let month: NativeHistoryMonth

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(month.month)
                .tsFont(.calloutBold)
                .foregroundStyle(Color.tsPrimary)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(month.events.enumerated()), id: \.element) { index, event in
                    HistoryEventRow(event: event, isLast: index == month.events.count - 1)
                }
            }
        }
    }
}

private struct HistoryEventRow: View {
    let event: NativeHistoryEvent
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            VStack(spacing: 0) {
                Circle()
                    .fill(Color.tsPrimary)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
                if !isLast {
                    Rectangle()
                        .fill(Color.tsLine)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 8)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(event.date)
                    .tsFont(.caption)
                    .foregroundStyle(Color.tsInk3)
                Text(event.text)
                    .tsFont(.footnote)
                    .foregroundStyle(Color.tsInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, isLast ? 0 : Spacing.md)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NativeHistoryView()
}

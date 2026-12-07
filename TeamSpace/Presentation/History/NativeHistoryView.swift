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

/// 웹 연혁과 같은 결 — 진한 달 라벨, 달마다 이어지는 2pt 선, 카드색 테두리를 두른 점
private struct HistoryMonthSection: View {
    let month: NativeHistoryMonth

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(month.month.replacingOccurrences(of: "-", with: "."))
                .tsFont(.headline)
                .foregroundStyle(Color.tsInk)
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ForEach(month.events, id: \.self) { event in
                    HistoryEventRow(event: event)
                }
            }
            .padding(.leading, 22)
            .background(alignment: .leading) {
                Rectangle()
                    .fill(Color.tsLine)
                    .frame(width: 2)
                    .padding(.leading, 6)
            }
        }
    }
}

private struct HistoryEventRow: View {
    let event: NativeHistoryEvent

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(event.date)
                .tsFont(.captionBold)
                .foregroundStyle(Color.tsInk3)
            Text(event.text)
                .tsFont(.callout)
                .foregroundStyle(Color.tsInk)
                .lineSpacing(Spacing.xxs)
                .fixedSize(horizontal: false, vertical: true)
        }
        .overlay(alignment: .topLeading) {
            Circle()
                .fill(Color.tsPrimary)
                .frame(width: 12, height: 12)
                .padding(3)
                .background(Color.tsSurface, in: Circle())
                .offset(x: -24, y: 0)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NativeHistoryView()
}

import QingCore
import SwiftUI

/// Two-column sticky-note wall (ideas DESIGN.md, Layout & Spacing). One layout for all
/// notes, so view order is reading order for VoiceOver and UI tests, and moving a note to
/// the other column animates its position instead of removing and inserting it.
/// ponytail: measures every note on each pass; fine for hundreds, page by month past ~1000.
struct MasonryLayout: Layout {
    var columns: Int
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        return CGSize(width: width, height: placement(width: width, subviews: subviews).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columnWidth = columnWidth(bounds.width)
        let placement = placement(width: bounds.width, subviews: subviews)
        for (subview, item) in zip(subviews, placement.items) {
            subview.place(
                at: CGPoint(x: bounds.minX + CGFloat(item.column) * (columnWidth + spacing), y: bounds.minY + item.y),
                proposal: ProposedViewSize(width: columnWidth, height: nil)
            )
        }
    }

    private func columnWidth(_ width: CGFloat) -> CGFloat {
        let count = CGFloat(max(columns, 1))
        return max(0, (width - spacing * (count - 1)) / count)
    }

    private func placement(width: CGFloat, subviews: Subviews) -> MasonryRules.Placement {
        let proposal = ProposedViewSize(width: columnWidth(width), height: nil)
        let heights = subviews.map { Double($0.sizeThatFits(proposal).height) }
        return MasonryRules.place(heights: heights, columns: columns, spacing: spacing)
    }
}

/// One idea on the wall: note color, full text, when it was written, and a "已转任务" tag.
struct IdeaNote: View {
    let idea: Idea
    let color: GoalColor
    let now: Date

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(idea.text)
                .font(.subheadline.weight(.bold))
                .lineSpacing(3)
                .foregroundStyle(Color.goalInk)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { time; Spacer(minLength: 0); tag }
                VStack(alignment: .leading, spacing: 4) { time; tag }
            }
        }
        .padding(13)
        .background(Color.goal(color), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            if contrast == .increased {
                RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.goalInkSecondary, lineWidth: 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(idea.text)
        .accessibilityValue(IdeaRules.accessibilityValue(idea, now: now))
        .accessibilityInputLabels([Text(String(idea.text.prefix(8)))])
        .accessibilityIdentifier("ideaNote")
    }

    private var time: some View {
        Text(IdeaRules.relativeTime(idea.createdAt, now: now))
            .font(.caption.monospacedDigit())
            .fontDesign(.rounded)
            .foregroundStyle(Color.goalInkSecondary)
    }

    @ViewBuilder
    private var tag: some View {
        if idea.status == .converted {
            Text("✓ 已转任务")
                .font(.caption2.weight(.heavy))
                .foregroundStyle(Color.goalPage)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.goalInk, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .fixedSize()
        }
    }
}

/// The ink strip at the top of the Ideas tab: today's count and how many wait to be sorted,
/// as one VoiceOver element, and "开始整理" while any are pending.
struct IdeasOverview: View {
    let todayCount: Int
    let pendingCount: Int
    /// VoiceOver focus lands on the counts, not the button.
    var focus: AccessibilityFocusState<Bool>.Binding
    let onStartTriage: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(IdeaRules.overviewCaption(todayCount: todayCount))
                    .font(.caption)
                    .opacity(0.75)
                Text(IdeaRules.overviewHeadline(pendingCount: pendingCount))
                    .font(.title2.weight(.black))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(IdeaRules.overviewSpoken(todayCount: todayCount, pendingCount: pendingCount))
            .accessibilityFocused(focus)
            .accessibilityIdentifier("ideasOverview")
            if pendingCount > 0 {
                Button(action: onStartTriage) {
                    Text("开始整理 →")
                        .font(.subheadline.weight(.heavy))
                        // Fixed ink, not the adaptive goal-ink: in dark mode the block turns
                        // light and the button flips to dark with lime text.
                        .foregroundStyle(Color(light: ColorTokens.Light.goalInk, dark: ColorTokens.Dark.goalLime))
                        .padding(.horizontal, 12)
                        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, minHeight: 36)
                        .background(
                            Color(light: ColorTokens.Light.goalLime, dark: ColorTokens.Dark.goalPage),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("开始整理")
                .accessibilityIdentifier("startTriage")
            }
        }
        .foregroundStyle(Color.goalPage)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.goalInk, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

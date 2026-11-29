//
//  QuickBitsSectionView.swift
//  MygraFeatureDashboard
//
//  The rule-based insights list with expandable Apple Intelligence explanations.
//

#if os(iOS)
import SwiftUI
import MygraCore
import MygraDesignSystem
import MygraFeatureShared

struct QuickBitsSectionView: View {
    @Environment(InsightModel.self) private var insights
    @AppStorage(AppStorageKeys.useMetricUnits) private var useMetricUnits: Bool = false

    /// Cycle Insights (opt-in, Plus): the perimenstrual statistic, shown as the first row.
    var cycleResult: PerimenstrualResult? = nil
    let onRefresh: () -> Void

    @State private var expandedKeys: Set<String> = []
    @State private var loadingKeys: Set<String> = []
    @State private var explanations: [String: QuickBitExplanation] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label { Text("Quick Bits") } icon: { Image(systemName: "lightbulb.max.fill").foregroundStyle(.mygraPurpleInk) }
                    .font(.headline)
                Spacer()
                if insights.isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Loading insights")
                } else {
                    Button(action: onRefresh) {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.mygraPurpleInk)
                    .accessibilityLabel("Refresh insights")
                }
            }
            .padding(.bottom, 8)

            if let cycleResult {
                cycleRow(cycleResult)
            }

            if insights.insights.isEmpty && cycleResult == nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No insights yet")
                        .font(.subheadline).bold()
                    Text("Log migraines and connect Health & Weather to see trends and associations.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 6)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(insights.insights.prefix(8)) { insight in
                        let key = insight.dedupeKey.key
                        VStack(alignment: .leading, spacing: 8) {
                            DetailRowView(
                                style: .insight,
                                systemImage: insight.category.systemImage,
                                title: insight.title,
                                subtitle: displayMessage(for: insight),
                                tint: insight.priority.color
                            ) {
                                priorityBadge(insight.priority)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { toggle(insight, key: key) }
                            .hoverLift()
                            .accessibilityAddTraits(.isButton)
                            .accessibilityHint(expandedKeys.contains(key) ? "Collapses the explanation" : "Explains this insight with Apple Intelligence")

                            if expandedKeys.contains(key), loadingKeys.contains(key) || explanations[key] != nil {
                                QuickBitExplanationBubble(
                                    isLoading: loadingKeys.contains(key),
                                    explanation: explanations[key],
                                    tint: insight.priority.color
                                )
                            }
                        }
                    }
                }
            }

            ForEach(Array(insights.errors.enumerated()), id: \.offset) { _, failure in
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
                    Text(failure.errorDescription ?? "").font(.footnote)
                    Spacer()
                }
                .padding(Brand.Space.sm)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Brand.Radius.chip))
            }
        }
        .padding(Brand.Space.lg)
        .cardSurface()
    }

    private func cycleRow(_ result: PerimenstrualResult) -> some View {
        let subtitle: String
        var basis: String?
        switch result {
        case .insufficient(let cycles, let attacks):
            subtitle = MenstrualCycles.insufficientMessage(cycles: cycles, attacks: attacks)
        case .result(let analysis):
            subtitle = MenstrualCycles.summary(analysis)
            basis = MenstrualCycles.basis(analysis)
        }
        // Not a DetailRowView: its subtitle is capped at three lines and this sentence is longer.
        return HStack(alignment: .top, spacing: Brand.Space.md) {
            Image(systemName: "drop.circle.fill")
                .font(.title3)
                .foregroundStyle(.pink)
                .frame(width: 36, height: 36)
                .background(Color.pink.opacity(0.15), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Cycle pattern").font(.headline)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let basis {
                    Text(basis)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Brand.Space.md)
        .background(Color.pink.opacity(0.06), in: RoundedRectangle(cornerRadius: Brand.Radius.control, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func toggle(_ insight: Insight, key: String) {
        Haptics.lightImpact()
        let isExpanded = expandedKeys.contains(key)
        MygraMotion.withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
            if isExpanded {
                expandedKeys.remove(key)
            } else {
                expandedKeys.insert(key)
            }
        }
        guard !isExpanded, insights.canUseIntelligence, explanations[key] == nil, !loadingKeys.contains(key) else { return }
        loadingKeys.insert(key)
        Task {
            let fetched = await insights.explanation(for: insight)
            MygraMotion.withAnimation(.easeInOut) {
                if let fetched { explanations[key] = fetched }
                loadingKeys.remove(key)
            }
        }
    }

    private func priorityBadge(_ priority: InsightPriority) -> some View {
        Text(priority.displayName)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(priority.color.opacity(0.15), in: Capsule())
            .foregroundStyle(priority.color)
    }

    /// Hydration insights are re-rendered in the user's units.
    private func displayMessage(for insight: Insight) -> String {
        guard insight.category == .intakeHydration, let liters = insight.doubleTag("avgLiters") else {
            return insight.message
        }
        if useMetricUnits {
            return String(format: String(localized: "Average water intake: %.1f L on migraine days."), liters)
        }
        let ounces = (liters * UnitConversion.litersToFluidOunces).rounded()
        return String(format: String(localized: "Average water intake: %.0f fl oz on migraine days."), ounces)
    }
}

private struct QuickBitExplanationBubble: View {
    let isLoading: Bool
    let explanation: QuickBitExplanation?
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Spacer()
            Image(systemName: "arrow.turn.down.right")
                .foregroundStyle(tint)
                .padding([.top, .leading], 5)

            Group {
                if isLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(tint)
                        Text("Generating explanation…")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .mygraTransition(.scale.combined(with: .opacity))
                } else if let explanation {
                    VStack(alignment: .leading, spacing: 8) {
                        if !explanation.description.isEmpty {
                            Text(explanation.description)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !explanation.recommendation.isEmpty {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "sparkles")
                                    .foregroundStyle(.mygraPurpleInk)
                                Text(explanation.recommendation)
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .mygraTransition(.scale.combined(with: .opacity))
                }
            }
            .padding(Brand.Space.sm)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Brand.Radius.chip))
        }
    }
}

#if DEBUG
#Preview {
    QuickBitsSectionView(onRefresh: {})
        .padding()
        .previewEnvironment()
}
#endif
#endif

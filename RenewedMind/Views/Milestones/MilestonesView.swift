import SwiftUI
import RenewedMindKit

/// Badges that celebrate consistency. Nothing is ever lost for missing a day.
struct MilestonesView: View {
    @EnvironmentObject private var model: AppModel
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 20) {
                    stat("\(model.streak)", "current streak")
                    stat("\(model.longestStreak)", "best streak")
                    stat("\(model.badgeProgress.filter(\.isEarned).count)/\(Badge.allCases.count)", "badges")
                }
                Text("Missing a day never costs you a badge. Grace, not guilt: every day is a fresh start (Lamentations 3:22–23).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(model.badgeProgress) { item in
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: item.badge.symbol)
                                .font(.title2)
                                .foregroundStyle(item.isEarned ? Palette.gold : Color.secondary.opacity(0.5))
                            Text(item.badge.title).font(.headline)
                            Text(item.badge.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            if item.isEarned {
                                Label("Earned", systemImage: "checkmark.seal.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Palette.teal)
                            } else {
                                ProgressView(value: item.fraction)
                                    .tint(Palette.teal)
                                Text("\(min(item.current, item.target)) of \(item.target)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
                        .padding(14)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .opacity(item.isEarned ? 1 : 0.8)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("badge.\(item.badge.rawValue)")
                    }
                }
            }
            .padding()
        }
        .background(AppBackground())
        .navigationTitle("Milestones")
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title.weight(.bold)).foregroundStyle(Palette.teal)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A brief, non-blocking banner celebrating a newly earned badge.
struct BadgeBanner: View {
    let badge: Badge

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: badge.symbol)
                .font(.title2)
                .foregroundStyle(Palette.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text("Milestone: \(badge.title)").font(.headline)
                Text(badge.encouragement).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(radius: 8, y: 4)
        .padding(.horizontal)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("badge.banner")
    }
}

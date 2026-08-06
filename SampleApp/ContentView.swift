//
//  ContentView.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import FlagKit

/// Debug dashboard demonstrating the SDK end-to-end: SDK stats, a working
/// online/offline network toggle, a deterministic-rollout tester, and every flag
/// with its value, type, source, rollout percentage, and targeting rules.
struct ContentView: View {

    @Bindable var model: DemoModel

    var body: some View {
        NavigationStack {
            List {
                statusSection
                networkSection
                rolloutTesterSection
                flagsSection
            }
            .navigationTitle("FlagKit Debug")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear", systemImage: "trash") {
                        Task { await model.clearCache() }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Refresh", systemImage: "arrow.clockwise") {
                        Task { await model.refresh() }
                    }
                    .disabled(model.isRefreshing)
                }
            }
        }
    }

    // MARK: Sections

    private var statusSection: some View {
        Section("SDK") {
            LabeledContent("Initialized", value: yesNo(model.stats?.isInitialized ?? false))
            LabeledContent("Flags", value: "\(model.stats?.flagCount ?? 0)")
            LabeledContent("Cache status", value: (model.stats?.cacheStatus.rawValue ?? "empty").capitalized)
            LabeledContent("Last refresh", value: model.stats?.lastRefresh?.formatted(date: .abbreviated, time: .standard) ?? "never")
            if let counts = model.stats?.sourceCounts, !counts.isEmpty {
                LabeledContent("Sources", value: sourceSummary(counts))
            }
        }
    }

    private var networkSection: some View {
        Section {
            Toggle("Online", isOn: Binding(
                get: { model.isOnline },
                set: { model.setOnline($0) }
            ))
        } header: {
            Text("Network (demo)")
        } footer: {
            Text("Toggling offline makes Refresh serve the cache; toggling back online auto-refreshes.")
        }
    }

    private var rolloutTesterSection: some View {
        Section {
            TextField("userId", text: $model.userId)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            LabeledContent("new_checkout (50%)", value: yesNo(model.isCheckoutEnabled()))
            LabeledContent("Bucket", value: "\(model.checkoutBucket()) / 99")
        } header: {
            Text("Rollout tester")
        } footer: {
            Text("Deterministic: the same userId always lands in the same bucket. Included when bucket < 50.")
        }
    }

    private var flagsSection: some View {
        Section("Flags (\(model.details.count))") {
            if model.details.isEmpty {
                ContentUnavailableView(
                    "No flags loaded",
                    systemImage: "flag.slash",
                    description: Text("Tap Refresh to fetch from the remote config service.")
                )
            } else {
                ForEach(model.details) { detail in
                    FlagRow(detail: detail)
                }
            }
        }
    }

    // MARK: Helpers

    private func yesNo(_ value: Bool) -> String { value ? "Yes" : "No" }

    private func sourceSummary(_ counts: [FlagSource: Int]) -> String {
        counts
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map { "\($0.key.rawValue): \($0.value)" }
            .joined(separator: ", ")
    }
}

private struct FlagRow: View {
    let detail: FlagDetails

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(detail.flag.key).fontWeight(.medium)
                Spacer()
                Text(detail.flag.value).monospaced().foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                tag(detail.flag.type.rawValue)
                tag(detail.flag.source.rawValue)
                if detail.rolloutPercentage < 100 {
                    tag("rollout \(detail.rolloutPercentage)%")
                }
                if !detail.targetingRules.isEmpty {
                    tag("\(detail.targetingRules.count) rule\(detail.targetingRules.count == 1 ? "" : "s")")
                }
            }
            if !detail.targetingRules.isEmpty {
                ForEach(Array(detail.targetingRules.enumerated()), id: \.offset) { _, rule in
                    Text("• \(rule.attribute.rawValue) \(rule.operator.rawValue) \"\(rule.value)\"")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.quaternary, in: Capsule())
    }
}

#Preview {
    ContentView(model: DemoModel())
}

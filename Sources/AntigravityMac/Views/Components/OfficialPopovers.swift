import SwiftUI
import AppKit

/// Pixel-faithful Official Antigravity Model + Cascading Thinking Effort Popover (Screenshot 28).
struct OfficialModelSelectorPopover: View {
    @Environment(\.agyPalette) var palette
    let currentModel: String
    let currentEffort: ReasoningEffort
    let cliModels: [AgyModelInfo]
    let onSelect: (String, ReasoningEffort) -> Void
    let onRefreshModels: () -> Void
    let onViewUsage: () -> Void
    let onDismiss: () -> Void

    @State private var activeModelId: String = ""
    @State private var activeEffort: ReasoningEffort = .high

    private struct PresetModel: Identifiable {
        let id: String
        let name: String
        let defaultEffortLabel: String
        let isNew: Bool
        let isPartner: Bool
        let isOrchestrator: Bool
    }

    private var displayModels: [PresetModel] {
        var list: [PresetModel] = [
            .init(id: "", name: "Gemini Neon", defaultEffortLabel: "Extra High", isNew: true, isPartner: false, isOrchestrator: false),
            .init(id: "pro", name: "Gemini Carbon", defaultEffortLabel: "Medium", isNew: false, isPartner: false, isOrchestrator: false),
            .init(id: "flash", name: "Gemini Helium", defaultEffortLabel: "Medium", isNew: true, isPartner: false, isOrchestrator: false),
            .init(id: "flash_lite", name: "Gemini Hydrogen", defaultEffortLabel: "Medium", isNew: false, isPartner: false, isOrchestrator: false),
            .init(id: "orchestrator", name: "Orchestrator", defaultEffortLabel: "Gemini Carbon High", isNew: true, isPartner: false, isOrchestrator: true)
        ]
        for m in cliModels where !m.id.isEmpty {
            if !list.contains(where: { $0.id == m.id }) {
                let lower = m.displayName.lowercased()
                list.append(.init(
                    id: m.id,
                    name: m.displayName,
                    defaultEffortLabel: "Medium",
                    isNew: false,
                    isPartner: lower.contains("claude") || lower.contains("gpt"),
                    isOrchestrator: false
                ))
            }
        }
        return list
    }

    private let efforts: [ReasoningEffort] = [.low, .medium, .high, .xhigh]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            // Left Column: Model List + View Usage + Plan Footer
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Model")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(palette.textMuted)
                    Spacer()
                    Button(action: onRefreshModels) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                            .foregroundColor(palette.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("Refresh available models")
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 6)

                VStack(spacing: 1) {
                    ForEach(displayModels) { item in
                        let isSelected = activeModelId == item.id
                        Button(action: {
                            activeModelId = item.id
                            onSelect(item.id, activeEffort)
                        }) {
                            HStack(spacing: 6) {
                                if item.isPartner {
                                    Image(systemName: "sun.max.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(Color(hex: 0xC86A42))
                                        .frame(width: 14)
                                } else if !item.isOrchestrator {
                                    Image(systemName: "sparkle")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(palette.accent)
                                        .frame(width: 14)
                                } else {
                                    Spacer().frame(width: 14)
                                }

                                Text(item.name)
                                    .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                                    .foregroundColor(palette.textPrimary)
                                    .lineLimit(1)

                                Text(isSelected ? activeEffort.displayName : item.defaultEffortLabel)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(palette.textMuted)
                                    .lineLimit(1)

                                if item.isNew {
                                    HStack(spacing: 2) {
                                        Text("New")
                                        Image(systemName: "info.circle").font(.system(size: 8.5))
                                    }
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(palette.textSecondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(palette.surface)
                                    .cornerRadius(4)
                                }

                                Spacer(minLength: 6)

                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(palette.textPrimary)
                                } else {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 9))
                                        .foregroundColor(palette.textMuted)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .agyHoverRow(isSelected: isSelected, cornerRadius: 7)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 8)

                Rectangle().fill(palette.hairline).frame(height: 1)

                Button(action: onViewUsage) {
                    HStack(spacing: 8) {
                        Image(systemName: "gauge")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textSecondary)
                        Text("View Usage")
                            .font(.system(size: 12.5))
                            .foregroundColor(palette.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5))
                            .foregroundColor(palette.textMuted)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .agyHoverRow(isSelected: false, cornerRadius: 0)
                }
                .buttonStyle(.plain)

                Rectangle().fill(palette.hairline).frame(height: 1)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Google AI Pro")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                        Text("Higher limits on AI Ultra")
                            .font(.system(size: 11))
                            .foregroundColor(palette.textMuted)
                    }
                    Spacer()
                    Button(action: onViewUsage) {
                        Text("Upgrade to AI Ultra")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(palette.surface)
                            .cornerRadius(7)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(palette.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .frame(width: 296)

            Rectangle().fill(palette.hairline).frame(width: 1)

            // Right Cascading Column: Thinking Effort
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Thinking effort")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(palette.textMuted)
                    Spacer()
                    Image(systemName: "info.circle")
                        .font(.system(size: 11))
                        .foregroundColor(palette.textMuted)
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)
                .padding(.bottom, 6)

                ForEach(efforts) { eff in
                    let isSel = activeEffort == eff
                    Button(action: {
                        activeEffort = eff
                        onSelect(activeModelId, eff)
                        onDismiss()
                    }) {
                        HStack {
                            Text(eff.displayName)
                                .font(.system(size: 12.5, weight: isSel ? .medium : .regular))
                                .foregroundColor(palette.textPrimary)
                            Spacer()
                            if isSel {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(palette.textPrimary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .agyHoverRow(isSelected: isSel, cornerRadius: 7)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 4)
            .frame(width: 158)
        }
        .background(palette.surfaceElevated)
        .onAppear {
            activeModelId = currentModel
            activeEffort = currentEffort
        }
    }
}

/// Pixel-faithful Official Antigravity Permissions Popover:
/// Request Review | Turbo | Plan with 2-line descriptions and right checkmark.
struct OfficialPermissionsPopover: View {
    @Environment(\.agyPalette) var palette
    let isTurbo: Bool
    let isPlan: Bool
    let onSelectRequestReview: () -> Void
    let onSelectTurbo: () -> Void
    let onSelectPlan: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Permissions")
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(palette.textMuted)
                .padding(.horizontal, 10)
                .padding(.top, 8)
                .padding(.bottom, 4)

            permissionRow(
                icon: "lock",
                title: "Request Review",
                badge: nil,
                subtitle: "Run commands in sandbox; ask before sensitive operations.",
                selected: !isTurbo && !isPlan,
                action: onSelectRequestReview
            )

            permissionRow(
                icon: "exclamationmark.shield",
                title: "Turbo",
                badge: "From settings",
                subtitle: "Run all commands without restrictions.",
                selected: isTurbo,
                action: onSelectTurbo
            )

            permissionRow(
                icon: "map",
                title: "Plan",
                badge: nil,
                subtitle: "Draft an implementation plan before editing files.",
                selected: isPlan && !isTurbo,
                action: onSelectPlan
            )
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 8)
        .frame(width: 356)
        .background(palette.surfaceElevated)
    }

    private func permissionRow(
        icon: String,
        title: String,
        badge: String?,
        subtitle: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 11) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(palette.textPrimary)
                    .frame(width: 20)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                        if let badge = badge {
                            HStack(spacing: 3) {
                                Text(badge)
                                Image(systemName: "info.circle").font(.system(size: 9))
                            }
                            .font(.system(size: 10.5))
                            .foregroundColor(palette.textSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(palette.surface)
                            .cornerRadius(99)
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(palette.textMuted)
                        .lineLimit(2)
                }

                Spacer(minLength: 6)

                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .agyHoverRow(isSelected: selected, cornerRadius: 9)
        }
        .buttonStyle(.plain)
    }
}

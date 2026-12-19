import SwiftUI
import AppKit

// MARK: - Canonical Official Antigravity Model Family Catalog

/// Maps raw `agy models` CLI slugs (e.g. `gemini-4-carbon-low`, `claude-opus-5-5-high`, `gemini-pro-orchestrator-neon`)
/// into the clean 7-family Official Antigravity UI hierarchy so raw CLI slugs and duplicate effort rows never leak into the UI.
struct OfficialModelFamily: Identifiable, Hashable {
    enum IconStyle {
        case geminiSparkle
        case partnerSun
        case orchestrator
    }

    let id: String                // e.g. "gemini-neon", "gemini-carbon", "claude-opus-5-5"
    let displayName: String       // e.g. "Gemini Neon", "Gemini Carbon", "Claude Opus 5.5"
    let defaultEffort: ReasoningEffort
    let supportedEfforts: [ReasoningEffort]
    let isNew: Bool
    let iconStyle: IconStyle
    let orchestratorSublabel: String?
}

enum OfficialModelCatalog {
    static let families: [OfficialModelFamily] = [
        .init(id: "gemini-neon", displayName: "Gemini Neon", defaultEffort: .high, supportedEfforts: [.low, .medium, .high, .xhigh], isNew: true, iconStyle: .geminiSparkle, orchestratorSublabel: nil),
        .init(id: "gemini-carbon", displayName: "Gemini Carbon", defaultEffort: .medium, supportedEfforts: [.low, .medium, .high], isNew: false, iconStyle: .geminiSparkle, orchestratorSublabel: nil),
        .init(id: "gemini-helium", displayName: "Gemini Helium", defaultEffort: .medium, supportedEfforts: [.low, .medium, .high, .xhigh], isNew: true, iconStyle: .geminiSparkle, orchestratorSublabel: nil),
        .init(id: "gemini-hydrogen", displayName: "Gemini Hydrogen", defaultEffort: .medium, supportedEfforts: [.low, .medium, .high, .xhigh], isNew: false, iconStyle: .geminiSparkle, orchestratorSublabel: nil),
        .init(id: "orchestrator", displayName: "Orchestrator", defaultEffort: .high, supportedEfforts: [.medium, .high], isNew: true, iconStyle: .orchestrator, orchestratorSublabel: "Gemini Carbon High"),
        .init(id: "claude-opus-5-5", displayName: "Claude Opus 5.5", defaultEffort: .high, supportedEfforts: [.low, .medium, .high], isNew: false, iconStyle: .partnerSun, orchestratorSublabel: nil),
        .init(id: "claude-sonnet-5-5", displayName: "Claude Sonnet 5.5", defaultEffort: .medium, supportedEfforts: [.low, .medium, .high], isNew: false, iconStyle: .partnerSun, orchestratorSublabel: nil)
    ]

    /// Detects the clean family + effort from any saved CLI model ID or alias.
    static func resolveFamilyAndEffort(modelId: String, fallbackEffort: ReasoningEffort) -> (family: OfficialModelFamily, effort: ReasoningEffort) {
        let lower = modelId.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // Extract effort suffix from CLI slug if present (e.g. gemini-4-carbon-low -> .low)
        var detectedEffort = fallbackEffort
        if lower.hasSuffix("-xhigh") { detectedEffort = .xhigh }
        else if lower.hasSuffix("-high") { detectedEffort = .high }
        else if lower.hasSuffix("-medium") { detectedEffort = .medium }
        else if lower.hasSuffix("-low") { detectedEffort = .low }

        if lower.contains("orchestrator") {
            let eff: ReasoningEffort = lower.contains("carbon") ? .high : .medium
            return (families[4], eff)
        }
        if lower.contains("carbon") || lower == "pro" {
            let clamped = families[1].supportedEfforts.contains(detectedEffort) ? detectedEffort : .high
            return (families[1], clamped)
        }
        if lower.contains("helium") || lower == "flash" {
            let clamped = families[2].supportedEfforts.contains(detectedEffort) ? detectedEffort : .medium
            return (families[2], clamped)
        }
        if lower.contains("hydrogen") || lower == "flash_lite" {
            let clamped = families[3].supportedEfforts.contains(detectedEffort) ? detectedEffort : .medium
            return (families[3], clamped)
        }
        if lower.contains("claude-opus") || lower.contains("opus") {
            let clamped = families[5].supportedEfforts.contains(detectedEffort) ? detectedEffort : .high
            return (families[5], clamped)
        }
        if lower.contains("claude-sonnet") || lower.contains("sonnet") {
            let clamped = families[6].supportedEfforts.contains(detectedEffort) ? detectedEffort : .medium
            return (families[6], clamped)
        }
        // Default / empty / neon -> Gemini Neon
        let clamped = families[0].supportedEfforts.contains(detectedEffort) ? detectedEffort : .high
        return (families[0], clamped)
    }

    /// Maps a selected UI (family, effort) back to the exact CLI model slug reported by `agy models`.
    static func resolveCLISlug(familyId: String, effort: ReasoningEffort, cliModels: [AgyModelInfo]) -> String {
        let suffix: String = {
            switch effort {
            case .low: return "low"
            case .medium: return "medium"
            case .high: return "high"
            case .xhigh, .max: return "xhigh"
            case .none: return "low"
            }
        }()

        // Try exact match against live `agy models` first
        let ids = cliModels.map { $0.id }
        switch familyId {
        case "gemini-neon":
            if let hit = ids.first(where: { $0.lowercased().contains("neon") && !$0.lowercased().contains("orchestrator") && $0.lowercased().hasSuffix("-\(suffix)") }) {
                return hit
            }
            return "gemini-4-neon-\(suffix)"
        case "gemini-carbon":
            let carbonSuffix = suffix == "xhigh" ? "high" : suffix
            if let hit = ids.first(where: { $0.lowercased().contains("carbon") && !$0.lowercased().contains("orchestrator") && $0.lowercased().hasSuffix("-\(carbonSuffix)") }) {
                return hit
            }
            return "gemini-4-carbon-\(carbonSuffix)"
        case "gemini-helium":
            if let hit = ids.first(where: { $0.lowercased().contains("helium") && $0.lowercased().hasSuffix("-\(suffix)") }) {
                return hit
            }
            return "gemini-helium-\(suffix)"
        case "gemini-hydrogen":
            if let hit = ids.first(where: { $0.lowercased().contains("hydrogen") && $0.lowercased().hasSuffix("-\(suffix)") }) {
                return hit
            }
            return "gemini-4-hydrogen-\(suffix)"
        case "orchestrator":
            let preferCarbon = (effort == .high)
            if preferCarbon, let hit = ids.first(where: { $0.lowercased().contains("orchestrator") && $0.lowercased().contains("carbon") }) {
                return hit
            }
            if let hit = ids.first(where: { $0.lowercased().contains("orchestrator") && $0.lowercased().contains("neon") }) {
                return hit
            }
            if let anyOrch = ids.first(where: { $0.lowercased().contains("orchestrator") }) {
                return anyOrch
            }
            return preferCarbon ? "gemini-pro-orchestrator-carbon" : "gemini-pro-orchestrator-neon"
        case "claude-opus-5-5":
            let claudeSuffix = suffix == "xhigh" ? "high" : suffix
            if let hit = ids.first(where: { $0.lowercased().contains("claude-opus") && $0.lowercased().hasSuffix("-\(claudeSuffix)") }) {
                return hit
            }
            return "claude-opus-5-5-\(claudeSuffix)"
        case "claude-sonnet-5-5":
            let claudeSuffix = suffix == "xhigh" ? "high" : suffix
            if let hit = ids.first(where: { $0.lowercased().contains("claude-sonnet") && $0.lowercased().hasSuffix("-\(claudeSuffix)") }) {
                return hit
            }
            return "claude-sonnet-5-5-\(claudeSuffix)"
        default:
            return ""
        }
    }

    /// Clean single-line display tuple for the Composer trigger button.
    static func composerDisplay(modelId: String, effort: ReasoningEffort) -> (iconStyle: OfficialModelFamily.IconStyle, name: String, sublabel: String) {
        let resolved = resolveFamilyAndEffort(modelId: modelId, fallbackEffort: effort)
        if resolved.family.id == "orchestrator" {
            let sub = modelId.lowercased().contains("neon") ? "Gemini Neon" : "Gemini Carbon"
            return (.orchestrator, "Orchestrator", sub)
        }
        return (resolved.family.iconStyle, resolved.family.displayName, resolved.effort.displayName)
    }
}

/// Pixel-faithful Official Antigravity Model + Cascading Thinking Effort Popover (Screenshot 28).
/// Always displays ONLY the 7 clean official model families on the left and Thinking Effort on the right.
struct OfficialModelSelectorPopover: View {
    @Environment(\.agyPalette) var palette
    let currentModel: String
    let currentEffort: ReasoningEffort
    let cliModels: [AgyModelInfo]
    let onSelect: (String, ReasoningEffort) -> Void
    let onRefreshModels: () -> Void
    let onViewUsage: () -> Void
    let onDismiss: () -> Void

    @State private var selectedFamilyId: String = "gemini-neon"
    @State private var focusedFamilyId: String = "gemini-neon"
    @State private var activeEffort: ReasoningEffort = .high

    private var focusedFamily: OfficialModelFamily {
        OfficialModelCatalog.families.first(where: { $0.id == focusedFamilyId }) ?? OfficialModelCatalog.families[0]
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            // Left Column: 7 Clean Official Model Families + View Usage + Plan Footer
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
                    ForEach(OfficialModelCatalog.families) { item in
                        let isSelected = selectedFamilyId == item.id
                        let isFocused = focusedFamilyId == item.id
                        Button(action: {
                            selectedFamilyId = item.id
                            focusedFamilyId = item.id
                            let eff = item.supportedEfforts.contains(activeEffort) ? activeEffort : item.defaultEffort
                            activeEffort = eff
                            let slug = OfficialModelCatalog.resolveCLISlug(familyId: item.id, effort: eff, cliModels: cliModels)
                            onSelect(slug, eff)
                        }) {
                            HStack(spacing: 6) {
                                modelIconView(item.iconStyle)

                                Text(item.displayName)
                                    .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                                    .foregroundColor(palette.textPrimary)
                                    .lineLimit(1)

                                Text(sublabelFor(item, isSelected: isSelected))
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
                            .agyHoverRow(isSelected: isSelected || isFocused, cornerRadius: 7)
                        }
                        .buttonStyle(.plain)
                        .onHover { hovering in
                            if hovering {
                                focusedFamilyId = item.id
                            }
                        }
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

            // Right Cascading Column: Thinking Effort (or Orchestrator Preset)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(focusedFamily.id == "orchestrator" ? "Orchestrator mode" : "Thinking effort")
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

                ForEach(focusedFamily.supportedEfforts) { eff in
                    let isSel = (selectedFamilyId == focusedFamily.id) && (activeEffort == eff)
                    Button(action: {
                        selectedFamilyId = focusedFamily.id
                        activeEffort = eff
                        let slug = OfficialModelCatalog.resolveCLISlug(familyId: focusedFamily.id, effort: eff, cliModels: cliModels)
                        onSelect(slug, eff)
                        onDismiss()
                    }) {
                        HStack {
                            Text(rightOptionTitle(for: focusedFamily, effort: eff))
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
            let resolved = OfficialModelCatalog.resolveFamilyAndEffort(modelId: currentModel, fallbackEffort: currentEffort)
            selectedFamilyId = resolved.family.id
            focusedFamilyId = resolved.family.id
            activeEffort = resolved.effort
        }
    }

    @ViewBuilder
    private func modelIconView(_ style: OfficialModelFamily.IconStyle) -> some View {
        switch style {
        case .geminiSparkle:
            Image(systemName: "sparkle")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(palette.accent)
                .frame(width: 14)
        case .partnerSun:
            Image(systemName: "sun.max.fill")
                .font(.system(size: 11))
                .foregroundColor(Color(hex: 0xC86A42))
                .frame(width: 14)
        case .orchestrator:
            Spacer().frame(width: 14)
        }
    }

    private func sublabelFor(_ item: OfficialModelFamily, isSelected: Bool) -> String {
        if item.id == "orchestrator" {
            return (isSelected && activeEffort == .medium) ? "Gemini Neon" : "Gemini Carbon"
        }
        return isSelected ? activeEffort.displayName : item.defaultEffort.displayName
    }

    private func rightOptionTitle(for family: OfficialModelFamily, effort: ReasoningEffort) -> String {
        if family.id == "orchestrator" {
            return effort == .high ? "Gemini Carbon" : "Gemini Neon"
        }
        return effort.displayName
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

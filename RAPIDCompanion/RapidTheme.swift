import SwiftUI
import UIKit

/// Semantic status levels shared with the RAPID desktop application (`glass_theme.py`).
///
/// Every status chip carries its uppercase textual prefix so state never depends on colour alone.
enum RapidStatus: String, CaseIterable {
    case ready
    case active
    case warning
    case error
    case unavailable
    case simulated

    var prefix: String {
        switch self {
        case .ready: "READY"
        case .active: "ACTIVE"
        case .warning: "WARNING"
        case .error: "ERROR"
        case .unavailable: "UNAVAILABLE"
        case .simulated: "SIMULATED"
        }
    }
}

struct RapidStatusStyle {
    let foreground: Color
    let background: Color
    let border: Color
}

/// Unified RAPID visual language tokens matching `GlassTokens` and the semantic status palette
/// in `rapid_main/glass_theme.py` (and identical to Android's `RapidTokens`).
///
/// Light appearance is the default and matches the RAPID desktop app verbatim. Dark appearance
/// derives from the same UMN Maroon and Gold hues for dim-lab operation.
struct RapidTokens {
    let isDark: Bool
    let maroon: Color
    let maroonDark: Color
    let gold: Color
    let ink: Color
    let muted: Color
    let canvas: Color
    let surface: Color
    let surfaceStrong: Color
    let border: Color
    let outline: Color
    let statusReady: Color
    let statusActive: Color
    let statusWarning: Color
    let statusError: Color
    let statusUnavailable: Color
    let statusSimulated: Color
    let tint: Color
    let canvasTop: Color
    let canvasBottom: Color
    let backdropMaroonGlow: Color
    let backdropGoldGlow: Color
    let cardShadow: Color
    let diagramTray: Color

    func statusStyle(_ status: RapidStatus) -> RapidStatusStyle {
        if isDark {
            switch status {
            case .ready:
                return RapidStatusStyle(
                    foreground: statusReady,
                    background: Color(rgb: 0x14532D, alpha: 115.0 / 255.0),
                    border: Color(rgb: 0x86EFAC, alpha: 102.0 / 255.0)
                )
            case .active:
                return RapidStatusStyle(
                    foreground: statusActive,
                    background: Color(rgb: 0x713F12, alpha: 125.0 / 255.0),
                    border: Color(rgb: 0xFDE047, alpha: 102.0 / 255.0)
                )
            case .warning:
                return RapidStatusStyle(
                    foreground: statusWarning,
                    background: Color(rgb: 0x7C2D12, alpha: 125.0 / 255.0),
                    border: Color(rgb: 0xFDBA74, alpha: 102.0 / 255.0)
                )
            case .error:
                return RapidStatusStyle(
                    foreground: statusError,
                    background: Color(rgb: 0x7F1D1D, alpha: 130.0 / 255.0),
                    border: Color(rgb: 0xFCA5A5, alpha: 102.0 / 255.0)
                )
            case .unavailable:
                return RapidStatusStyle(
                    foreground: statusUnavailable,
                    background: Color(rgb: 0x7F1D1D, alpha: 130.0 / 255.0),
                    border: Color(rgb: 0xFCA5A5, alpha: 102.0 / 255.0)
                )
            case .simulated:
                return RapidStatusStyle(
                    foreground: statusSimulated,
                    background: Color(rgb: 0x4C1D95, alpha: 130.0 / 255.0),
                    border: Color(rgb: 0xC4B5FD, alpha: 102.0 / 255.0)
                )
            }
        } else {
            switch status {
            case .ready:
                return RapidStatusStyle(
                    foreground: statusReady,
                    background: Color(rgb: 0xDCFCE7, alpha: 185.0 / 255.0),
                    border: Color(rgb: 0x15803D, alpha: 80.0 / 255.0)
                )
            case .active:
                return RapidStatusStyle(
                    foreground: statusActive,
                    background: Color(rgb: 0xFEF9C3, alpha: 190.0 / 255.0),
                    border: Color(rgb: 0xCA8A04, alpha: 85.0 / 255.0)
                )
            case .warning:
                return RapidStatusStyle(
                    foreground: statusWarning,
                    background: Color(rgb: 0xFFEDD5, alpha: 190.0 / 255.0),
                    border: Color(rgb: 0xB45309, alpha: 90.0 / 255.0)
                )
            case .error:
                return RapidStatusStyle(
                    foreground: statusError,
                    background: Color(rgb: 0xFEE2E2, alpha: 195.0 / 255.0),
                    border: Color(rgb: 0xB91C1C, alpha: 95.0 / 255.0)
                )
            case .unavailable:
                return RapidStatusStyle(
                    foreground: statusUnavailable,
                    background: Color(rgb: 0xFEE2E2, alpha: 195.0 / 255.0),
                    border: Color(rgb: 0xB91C1C, alpha: 95.0 / 255.0)
                )
            case .simulated:
                return RapidStatusStyle(
                    foreground: statusSimulated,
                    background: Color(rgb: 0xEDE9FE, alpha: 195.0 / 255.0),
                    border: Color(rgb: 0x6D28D9, alpha: 85.0 / 255.0)
                )
            }
        }
    }
}

enum RapidTheme {
    static let light = RapidTokens(
        isDark: false,
        maroon: Color(rgb: 0x7A0219),
        maroonDark: Color(rgb: 0x4C0010),
        gold: Color(rgb: 0xFDB515),
        ink: Color(rgb: 0x261E21),
        muted: Color(rgb: 0x6F6265),
        canvas: Color(rgb: 0xF6EFED),
        surface: Color(rgb: 0xFFFFFF, alpha: 214.0 / 255.0),
        surfaceStrong: Color(rgb: 0xFFFFFF, alpha: 235.0 / 255.0),
        border: Color(rgb: 0xFFFFFF, alpha: 178.0 / 255.0),
        outline: Color(rgb: 0x7A0219, alpha: 56.0 / 255.0),
        statusReady: Color(rgb: 0x14532D),
        statusActive: Color(rgb: 0x713F12),
        statusWarning: Color(rgb: 0x7C2D12),
        statusError: Color(rgb: 0x7F1D1D),
        statusUnavailable: Color(rgb: 0x7F1D1D),
        statusSimulated: Color(rgb: 0x4C1D95),
        tint: Color(rgb: 0x7A0219),
        canvasTop: Color(rgb: 0xFFFBFA),
        canvasBottom: Color(rgb: 0xEFE6E4),
        backdropMaroonGlow: Color(rgb: 0x7A0219, alpha: 24.0 / 255.0),
        backdropGoldGlow: Color(rgb: 0xFDB515, alpha: 34.0 / 255.0),
        cardShadow: Color(rgb: 0x301E23, alpha: 30.0 / 255.0),
        diagramTray: Color(rgb: 0x3B5BA9)
    )

    static let dark = RapidTokens(
        isDark: true,
        maroon: Color(rgb: 0x9A1430),
        maroonDark: Color(rgb: 0x69051A),
        gold: Color(rgb: 0xFDB515),
        ink: Color(rgb: 0xF6EEEF),
        muted: Color(rgb: 0xC4B3B7),
        canvas: Color(rgb: 0x140B0E),
        surface: Color(rgb: 0x26181D, alpha: 214.0 / 255.0),
        surfaceStrong: Color(rgb: 0x312026, alpha: 235.0 / 255.0),
        border: Color(rgb: 0xFFFFFF, alpha: 36.0 / 255.0),
        outline: Color(rgb: 0xB52A44, alpha: 89.0 / 255.0),
        statusReady: Color(rgb: 0x86EFAC),
        statusActive: Color(rgb: 0xFDE047),
        statusWarning: Color(rgb: 0xFDBA74),
        statusError: Color(rgb: 0xFCA5A5),
        statusUnavailable: Color(rgb: 0xFCA5A5),
        statusSimulated: Color(rgb: 0xC4B5FD),
        tint: Color(rgb: 0xFDB515),
        canvasTop: Color(rgb: 0x1F1015),
        canvasBottom: Color(rgb: 0x0D0709),
        backdropMaroonGlow: Color(rgb: 0x7A0219, alpha: 46.0 / 255.0),
        backdropGoldGlow: Color(rgb: 0xFDB515, alpha: 20.0 / 255.0),
        cardShadow: Color(rgb: 0x000000, alpha: 72.0 / 255.0),
        diagramTray: Color(rgb: 0x7AA2F7)
    )

    static func tokens(for colorScheme: ColorScheme) -> RapidTokens {
        colorScheme == .dark ? dark : light
    }

    /// Dynamic app tint: UMN Maroon (`#7A0219`) in light appearance, UMN Gold (`#FDB515`) in dark.
    static let tint = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 253.0 / 255.0, green: 181.0 / 255.0, blue: 21.0 / 255.0, alpha: 1.0)
            : UIColor(red: 122.0 / 255.0, green: 2.0 / 255.0, blue: 25.0 / 255.0, alpha: 1.0)
    })
}

struct RapidBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let tokens = RapidTheme.tokens(for: colorScheme)
        ZStack {
            LinearGradient(
                colors: [tokens.canvasTop, tokens.canvas, tokens.canvasBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [tokens.backdropMaroonGlow, .clear],
                center: UnitPoint(x: 0.12, y: 0.08),
                startRadius: 10,
                endRadius: 420
            )
            RadialGradient(
                colors: [tokens.backdropGoldGlow, .clear],
                center: UnitPoint(x: 0.88, y: 0.10),
                startRadius: 10,
                endRadius: 360
            )
        }
        .ignoresSafeArea()
    }
}

struct RapidStatusChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let status: RapidStatus
    var detail: String? = nil
    var systemImage: String? = nil

    private var labelText: String {
        let trimmed = detail?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty || trimmed.caseInsensitiveCompare(status.prefix) == .orderedSame {
            return status.prefix
        }
        return "\(status.prefix) — \(trimmed)"
    }

    var body: some View {
        let style = RapidTheme.tokens(for: colorScheme).statusStyle(status)
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption.weight(.bold))
            }
            Text(labelText)
                .font(.caption.weight(.bold))
        }
        .foregroundStyle(style.foreground)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(style.background, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(style.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
    }
}

struct RapidPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ButtonView(configuration: configuration)
    }

    private struct ButtonView: View {
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.isEnabled) private var isEnabled
        let configuration: Configuration

        var body: some View {
            let tokens = RapidTheme.tokens(for: colorScheme)
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    configuration.isPressed ? tokens.maroonDark : tokens.maroon,
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .opacity(isEnabled ? 1.0 : 0.45)
        }
    }
}

struct RapidGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ButtonView(configuration: configuration)
    }

    private struct ButtonView: View {
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.isEnabled) private var isEnabled
        let configuration: Configuration

        var body: some View {
            let tokens = RapidTheme.tokens(for: colorScheme)
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tokens.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    tokens.surfaceStrong.opacity(configuration.isPressed ? 0.72 : 1.0),
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(tokens.outline, lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .opacity(isEnabled ? 1.0 : 0.45)
        }
    }
}

struct RapidDangerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ButtonView(configuration: configuration)
    }

    private struct ButtonView: View {
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.isEnabled) private var isEnabled
        let configuration: Configuration

        var body: some View {
            let style = RapidTheme.tokens(for: colorScheme).statusStyle(.error)
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(style.foreground)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    style.background.opacity(configuration.isPressed ? 0.75 : 1.0),
                    in: RoundedRectangle(cornerRadius: 12)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(style.border, lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .opacity(isEnabled ? 1.0 : 0.45)
        }
    }
}

private extension Color {
    init(rgb: UInt32, alpha: Double = 1.0) {
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

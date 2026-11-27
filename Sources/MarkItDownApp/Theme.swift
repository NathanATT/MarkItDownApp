import SwiftUI
import AppKit

// MARK: - Theme choice

enum AppTheme: String, CaseIterable, Identifiable {
    case eggy
    case classic

    static let storageKey = "appTheme"

    static var current: AppTheme {
        UserDefaults.standard.string(forKey: storageKey).flatMap(AppTheme.init) ?? .eggy
    }

    var id: String { rawValue }

    var label: String {
        switch self {
        case .eggy: return "Eggy"
        case .classic: return "Classic"
        }
    }

    var appTitle: String {
        switch self {
        case .eggy: return "Eggy's MarkItDown Machine"
        case .classic: return "MarkItDown"
        }
    }

    /// App-wide bit SwiftUI can't do per-view: Eggy is always light.
    /// (The Eggy app icon is the bundle's AppIcon.icns, so it shows in every theme.)
    func applyToApp() {
        NSApp.appearance = self == .eggy ? NSAppearance(named: .aqua) : nil
    }
}

// MARK: - Eggy palette (taken from the plush: butter body, orange beak, purple hat ribbon, pink tulips)

enum Eggy {
    static let creamNS  = NSColor(hex: 0xFFF8E3)
    static let butterNS = NSColor(hex: 0xFFE896)
    static let yolkNS   = NSColor(hex: 0xF8C94A)
    static let paperNS  = NSColor(hex: 0xFFFDF6)
    static let brownNS  = NSColor(hex: 0x5B4632)

    static let cream  = Color(nsColor: creamNS)
    static let butter = Color(nsColor: butterNS)
    static let yolk   = Color(nsColor: yolkNS)
    static let paper  = Color(nsColor: paperNS)
    static let brown  = Color(nsColor: brownNS)
    static let beak   = Color(nsColor: NSColor(hex: 0xEE8F1F))
    static let ribbon = Color(nsColor: NSColor(hex: 0x8A4FDB))
    static let tulip  = Color(nsColor: NSColor(hex: 0xD9558A))
    static let leaf   = Color(nsColor: NSColor(hex: 0x4FA352))
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

// MARK: - Artwork

enum EggyArt: String {
    case tophat = "eggy-tophat"
    case tulips = "eggy-tulips"
    case plane  = "eggy-plane"
    case no     = "eggy-no"
    case llama  = "eggy-llama"

    private static var cache: [EggyArt: NSImage] = [:]

    /// Loaded from the app bundle's Resources (build.sh copies them there).
    var image: NSImage? {
        if let cached = Self.cache[self] { return cached }
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return nil }
        Self.cache[self] = image
        return image
    }
}

struct EggyImage: View {
    let art: EggyArt
    var height: CGFloat

    init(_ art: EggyArt, height: CGFloat) {
        self.art = art
        self.height = height
    }

    var body: some View {
        if let image = art.image {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: height)
                .shadow(color: Eggy.brown.opacity(0.18), radius: 6, y: 3)
        } else {
            // Running outside the .app bundle (e.g. `swift run`): show a stand-in.
            Image(systemName: "bird.fill")
                .font(.system(size: height * 0.5))
                .foregroundStyle(Eggy.yolk)
                .frame(height: height)
        }
    }
}

/// Eggy in the plane, gently bobbing while a file converts.
/// Driven by a clock rather than a repeatForever animation, so the motion can't
/// leak into the surrounding layout and stops the moment this view goes away.
struct FlyingEggy: View {
    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let wave = sin(t * 2 * .pi / 2.4)          // one bob every 2.4 s
            EggyImage(.plane, height: 120)
                .offset(y: wave * 7)
                .rotationEffect(.degrees(wave * 2.5))
        }
        .frame(height: 140)                            // fixed footprint: neighbours never move
    }
}

struct EggyBanner: View {
    var body: some View {
        HStack(spacing: 10) {
            EggyImage(.tophat, height: 56)
            VStack(alignment: .leading, spacing: 0) {
                Text("Eggy's")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Eggy.ribbon)
                Text("MarkItDown Machine")
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(Eggy.brown)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }
}

// MARK: - Small helpers

extension View {
    /// Eggy gets chunky, filled buttons; Classic keeps the system default.
    @ViewBuilder
    func eggyProminent(_ eggy: Bool) -> some View {
        if eggy { self.buttonStyle(.borderedProminent) } else { self }
    }

    /// Wraps content in Eggy's rounded paper card.
    @ViewBuilder
    func eggyCard(_ eggy: Bool) -> some View {
        if eggy {
            self
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Eggy.yolk.opacity(0.7), lineWidth: 1.5)
                )
                .shadow(color: Eggy.brown.opacity(0.08), radius: 8, y: 2)
                .padding(12)
        } else {
            self
        }
    }
}

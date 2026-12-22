import AppKit
import SwiftUI
import MacMinerCore

/// Catppuccin Mocha palette (https://catppuccin.com/palette/): pastel accents on blue-gray
/// darks. Token names keep the dwarven metals; no mauve or lavender (no purple in the UI).
enum Theme {
    // Backgrounds and lines: Crust, Mantle, Base, Surface 0-2
    static let crust = Color(hex: 0x11111B)
    static let bg = Color(hex: 0x181825)       // Mantle
    static let panel = Color(hex: 0x1E1E2E)    // Base
    static let raised = Color(hex: 0x313244)   // Surface 0
    static let line = Color(hex: 0x45475A)     // Surface 1
    static let iron = Color(hex: 0x585B70)     // Surface 2
    // Text
    static let text = Color(hex: 0xCDD6F4)     // Text
    static let muted = Color(hex: 0xA6ADC8)    // Subtext 0
    // Metals and fire, as pastel accents
    static let brass = Color(hex: 0xF9E2AF)    // Yellow
    static let bronze = Color(hex: 0xFAB387)   // Peach
    static let copper = Color(hex: 0xEBA0AC)   // Maroon
    static let ember = Color(hex: 0xF2CDCD)    // Flamingo
    static let gold = brass
    static let gem = Color(hex: 0x89DCEB)      // Sky
    static let red = Color(hex: 0xF38BA8)      // Red
    static let green = Color(hex: 0xA6E3A1)    // Green
    /// Text and icons drawn on top of a brass plate.
    static let onAccent = crust
    /// Edge of brass plates.
    static let plateEdge = Color(hex: 0xB98A6A)

    /// Brass plate for buttons and selections: Yellow to Peach.
    static let brassPlate = LinearGradient(colors: [Color(hex: 0xFCEFD0), Color(hex: 0xF9E2AF), Color(hex: 0xFAB387)],
                                           startPoint: .top, endPoint: .bottom)
    static let ironPlate = LinearGradient(colors: [Color(hex: 0x313244), Color(hex: 0x1E1E2E)], startPoint: .top, endPoint: .bottom)
    static let barFill = LinearGradient(colors: [Color(hex: 0xF9E2AF), Color(hex: 0xFAB387)], startPoint: .top, endPoint: .bottom)

    static let numberFont = Font.system(size: 15, weight: .bold, design: .rounded).monospacedDigit()
    static let label = Font.system(size: 10, weight: .semibold)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }

    init(_ c: RGBA) {
        self.init(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255, opacity: Double(c.a) / 255)
    }
}

/// Crisp pixel image (no smoothing when scaled up).
struct PixelIcon: View {
    let image: PixelImage
    var scale: CGFloat = 2

    var body: some View {
        Image(nsImage: IconCache.image(image))
            .interpolation(.none)
            .resizable()
            .frame(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            .accessibilityHidden(true)
    }
}

@MainActor
enum IconCache {
    private static var cache: [String: NSImage] = [:]

    static func image(_ img: PixelImage) -> NSImage {
        let key = "\(img.width)x\(img.height)-\(img.pixels.hashValue)"
        if let i = cache[key] { return i }
        let i = img.nsImage(pointScale: 4)
        cache[key] = i
        return i
    }
}

extension RGBA: Hashable {
    func hash(into h: inout Hasher) { h.combine(r); h.combine(g); h.combine(b); h.combine(a) }
}

/// Game-style segmented control.
struct Segmented<T: Hashable & Identifiable>: View {
    let options: [T]
    @Binding var selection: T
    /// Smaller font and padding, for tight headers (keeps >= 5 pt around the text).
    var compact = false
    let label: (T) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { o in
                Button { selection = o } label: {
                    Text(label(o))
                        .font(.system(size: compact ? 9.5 : 11, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, compact ? 6 : 8).padding(.vertical, compact ? 2 : 3)
                        .frame(minWidth: compact ? 30 : 34)
                        .foregroundStyle(selection == o ? Theme.onAccent : Theme.text)
                        .background {
                            if selection == o {
                                RoundedRectangle(cornerRadius: 5).fill(Theme.brassPlate)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(2)
        .background(Theme.bg, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
    }
}

/// Like `Segmented`, but every option switches on and off by itself.
struct MultiSegmented<T: Hashable & Identifiable>: View {
    let options: [T]
    @Binding var selection: Set<T>
    let label: (T) -> String
    /// The full name, for the tooltip and VoiceOver.
    let name: (T) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { o in
                let on = selection.contains(o)
                Button { selection.formSymmetricDifference([o]) } label: {
                    Text(label(o))
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .frame(minWidth: 34)
                        .foregroundStyle(on ? Theme.onAccent : Theme.text)
                        .background { if on { RoundedRectangle(cornerRadius: 5).fill(Theme.brassPlate) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .help(name(o))
                .accessibilityLabel(name(o))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Theme.bg, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
    }
}

/// One spacing scale for the whole popover.
enum Space {
    /// Margin between the panel edge and its content.
    static let edge: CGFloat = 12
    /// Gap between rows and between a toolbar and the list below it.
    static let gap: CGFloat = 5
    /// Padding inside a row: no button closer than this to the row's edge.
    static let inset: CGFloat = 8
}

/// Every button without a plate of its own gives way a little under the finger.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var calm

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !calm ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(calm ? nil : .spring(duration: 0.22, bounce: 0.45), value: configuration.isPressed)
    }
}

/// Lights the background for a moment when `value` goes up: a purchase went through.
struct FlashOnRise: ViewModifier {
    let value: Int
    var radius: CGFloat = 6
    @State private var glow = 0.0

    func body(content: Content) -> some View {
        content
            .background(Theme.brass.opacity(glow * 0.4), in: RoundedRectangle(cornerRadius: radius))
            .onChange(of: value) { old, new in
                guard new > old else { return }
                glow = 1
                withAnimation(.easeOut(duration: 0.55)) { glow = 0 }
            }
    }
}

/// The three button looks: brass plate, outlined iron, red outline for destructive actions.
struct PlateButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, danger }
    var kind: Kind = .secondary
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var calm

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 10.5 : 11, weight: .semibold))
            .lineLimit(1).fixedSize()
            .padding(.horizontal, compact ? 9 : 11).frame(minHeight: compact ? 22 : 24)
            .foregroundStyle(kind == .primary ? Theme.onAccent : kind == .danger ? Theme.red : Theme.text)
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(kind == .primary ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.ironPlate))
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .stroke(kind == .primary ? Theme.plateEdge : kind == .danger ? Theme.red.opacity(0.5) : Theme.line))
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed && !calm ? 0.96 : 1)
            .animation(calm ? nil : .spring(duration: 0.22, bounce: 0.45), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

/// "Lv 60": the level as a quiet chip, never in an alarm color.
struct LevelChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold).monospacedDigit()).fixedSize()
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 4).padding(.vertical, 1)
            .background(Theme.bg.opacity(0.8), in: RoundedRectangle(cornerRadius: 3))
    }
}

/// A price on a plate. When it can't be afforded yet the plate fills up as savings grow,
/// so the player sees how close the purchase is without reading numbers.
struct PricePlate: View {
    let icon: PixelImage
    let text: String
    var suffix: String? = nil
    let affordable: Bool
    /// 0...1, how much of the price is already saved (only when not affordable).
    var progress: Double = 0
    var height: CGFloat = 24
    /// Same width for the plates of a list, so their edges line up.
    var minWidth: CGFloat = 70

    var body: some View {
        HStack(spacing: 4) {
            PixelIcon(image: icon, scale: 1.2)
            Text(text).font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
            if let suffix { Text(suffix).font(.system(size: 9, weight: .semibold, design: .rounded)).opacity(0.7) }
        }
        .lineLimit(1).fixedSize()
        .padding(.horizontal, 9)
        .frame(minWidth: minWidth, minHeight: height)
        .foregroundStyle(affordable ? Theme.onAccent : Theme.text.opacity(0.92))
        .background {
            if affordable {
                RoundedRectangle(cornerRadius: 6).fill(Theme.brassPlate)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.plateEdge))
            } else {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Theme.bg
                        Theme.bronze.opacity(0.26).frame(width: g.size.width * min(1, max(0, progress)))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line))
            }
        }
        .contentShape(Rectangle())
    }
}

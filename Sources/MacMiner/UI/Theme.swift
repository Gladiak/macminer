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
                                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.plateEdge, lineWidth: 1))
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Theme.bg, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
    }
}

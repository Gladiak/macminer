import AppKit
import SwiftUI
import MacMinerCore

/// "Dwarven" palette: soft black and gunmetal backgrounds, forge metals for accents.
enum Theme {
    // Backgrounds and lines: soft black, gunmetal, iron
    static let bg = Color(hex: 0x111213)
    static let panel = Color(hex: 0x1A1C1E)
    static let raised = Color(hex: 0x25282B)
    static let line = Color(hex: 0x383C40)
    static let iron = Color(hex: 0x50555B)
    // Text: parchment and warm stone
    static let text = Color(hex: 0xECE4D4)
    static let muted = Color(hex: 0x9C968A)
    // Metals and fire
    static let brass = Color(hex: 0xD9AE55)
    static let bronze = Color(hex: 0xA86F35)
    static let copper = Color(hex: 0xC8643A)
    static let ember = Color(hex: 0xFF8A3D)
    static let gold = brass
    static let gem = Color(hex: 0x5EE0FF)
    static let red = Color(hex: 0xD9573F)
    static let green = Color(hex: 0x7BD88F)

    /// Hammered brass plate for buttons and selections.
    static let brassPlate = LinearGradient(colors: [Color(hex: 0xEDC873), Color(hex: 0xC8923F), Color(hex: 0x9A6A2E)],
                                           startPoint: .top, endPoint: .bottom)
    static let ironPlate = LinearGradient(colors: [Color(hex: 0x2E3236), Color(hex: 0x222528)], startPoint: .top, endPoint: .bottom)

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
                        .foregroundStyle(selection == o ? Color(hex: 0x1A120A) : Theme.text)
                        .background {
                            if selection == o {
                                RoundedRectangle(cornerRadius: 5).fill(Theme.brassPlate)
                                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(hex: 0x5A3D1C), lineWidth: 1))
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

import CoreImage
import CoreGraphics
import SpriteKit

/// Qualità grafica (Opzioni).
enum GraphicsQuality: String, CaseIterable, Identifiable {
    case high, balanced, saver
    var id: String { rawValue }

    var label: String {
        switch self {
        case .high: "Alta"
        case .balanced: "Bilanciata"
        case .saver: "Risparmio"
        }
    }

    var framesPerSecond: Int {
        switch self {
        case .high: 60
        case .balanced: 30
        case .saver: 15
        }
    }
}

/// Filtro tilt-shift: sfoca le bande alta e bassa dell'immagine (effetto diorama).
/// SpriteKit imposta `inputImage` via KVC; la maschera si adatta alla dimensione reale.
final class TiltShiftFilter: CIFilter {
    @objc dynamic var inputImage: CIImage?
    var radius: Double = 3.2
    var band: Double = 0.30

    override var outputImage: CIImage? {
        guard let input = inputImage else { return nil }
        let e = input.extent
        guard e.height > 0, e.width.isFinite else { return input }
        let top = CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: 0, y: e.maxY), "inputColor0": CIColor.white,
            "inputPoint1": CIVector(x: 0, y: e.maxY - e.height * band), "inputColor1": CIColor.black,
        ])!.outputImage!
        let bottom = CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: 0, y: e.minY), "inputColor0": CIColor.white,
            "inputPoint1": CIVector(x: 0, y: e.minY + e.height * band), "inputColor1": CIColor.black,
        ])!.outputImage!
        let mask = CIFilter(name: "CIAdditionCompositing", parameters: [
            kCIInputImageKey: top, kCIInputBackgroundImageKey: bottom,
        ])!.outputImage!.cropped(to: e)
        let blurred = CIFilter(name: "CIMaskedVariableBlur", parameters: [
            kCIInputImageKey: input.clampedToExtent(), "inputMask": mask, kCIInputRadiusKey: radius,
        ])!.outputImage
        return blurred?.cropped(to: e)
    }
}

/// Texture generate al volo (gradienti morbidi per luci, vignetta, color grading).
@MainActor
enum EffectTextures {
    static let radial: SKTexture = {
        let size = 128
        let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let colors = [CGColor(gray: 1, alpha: 1), CGColor(gray: 1, alpha: 0.75), CGColor(gray: 1, alpha: 0)] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors, locations: [0, 0.4, 1])!
        let c = CGPoint(x: size / 2, y: size / 2)
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(size / 2), options: [])
        return SKTexture(cgImage: ctx.makeImage()!)
    }()

    static let dot: SKTexture = {
        let size = 16
        let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let colors = [CGColor(red: 1, green: 0.92, blue: 0.78, alpha: 1), CGColor(red: 1, green: 0.92, blue: 0.78, alpha: 0)] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors, locations: [0, 1])!
        let c = CGPoint(x: size / 2, y: size / 2)
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(size / 2), options: [])
        return SKTexture(cgImage: ctx.makeImage()!)
    }()

    static func vignette(size: CGSize) -> SKTexture {
        let w = Int(size.width), h = Int(size.height)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let colors = [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 0.62)] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors, locations: [0, 0.5, 1])!
        ctx.scaleBy(x: 1, y: CGFloat(h) / CGFloat(w))
        let c = CGPoint(x: w / 2, y: w / 2)
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(w) * 0.62, options: [.drawsAfterEndLocation])
        return SKTexture(cgImage: ctx.makeImage()!)
    }

    /// Gradiente per blend `.multiplyX2`: grigio 50% = neutro; ombre fredde in alto, luci calde in basso.
    static let grade: SKTexture = {
        let ctx = CGContext(data: nil, width: 4, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let colors = [CGColor(red: 0.53, green: 0.50, blue: 0.44, alpha: 1), CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1),
                      CGColor(red: 0.45, green: 0.52, blue: 0.60, alpha: 1)] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 64), options: [])
        return SKTexture(cgImage: ctx.makeImage()!)
    }()
}

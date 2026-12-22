import CoreImage
import CoreGraphics
import SpriteKit

/// Graphics quality (Settings).
enum GraphicsQuality: String, CaseIterable, Identifiable {
    case high, balanced, saver
    var id: String { rawValue }

    var label: String {
        switch self {
        case .high: "High"
        case .balanced: "Balanced"
        case .saver: "Saver"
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

/// Tilt-shift filter: blurs the top and bottom bands of the image (diorama effect).
/// SpriteKit sets `inputImage` via KVC; the mask adapts to the actual size.
final class TiltShiftFilter: CIFilter {
    @objc dynamic var inputImage: CIImage?
    var radius: Double = 3.2
    var band: Double = 0.30

    override var outputImage: CIImage? {
        guard let input = inputImage else { return nil }
        let e = input.extent
        guard e.height > 0, e.width.isFinite else { return input }
        // The mask depends on the size alone: built once, not at every frame.
        let mask = bands(e)
        let blurred = CIFilter(name: "CIMaskedVariableBlur", parameters: [
            kCIInputImageKey: input.clampedToExtent(), "inputMask": mask, kCIInputRadiusKey: radius,
        ])!.outputImage
        return blurred?.cropped(to: e)
    }

    private var made: (extent: CGRect, mask: CIImage)?

    private func bands(_ e: CGRect) -> CIImage {
        if let made, made.extent == e { return made.mask }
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
        made = (e, mask)
        return mask
    }
}

/// Textures generated on the fly (soft gradients for lights, vignette, color grading).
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

    /// Radial gain for `.multiplyX2` blending: 50% gray leaves a pixel unchanged, lighter values brighten it.
    /// About ×1.7 in the middle (slightly warm), ×1.45 halfway, ×1.25 at the edges.
    static func centerGain(size: CGSize) -> SKTexture {
        let w = Int(size.width), h = Int(size.height)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 0.62, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let colors = [CGColor(red: 0.86, green: 0.83, blue: 0.78, alpha: 1), CGColor(red: 0.74, green: 0.72, blue: 0.70, alpha: 1),
                      CGColor(red: 0.62, green: 0.62, blue: 0.63, alpha: 1)] as CFArray
        let g = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.55, 1])!
        ctx.scaleBy(x: 1, y: CGFloat(h) / CGFloat(w))
        let c = CGPoint(x: w / 2, y: w / 2)
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(w) * 0.62, options: [.drawsAfterEndLocation])
        return SKTexture(cgImage: ctx.makeImage()!)
    }

    /// Gradient for `.multiplyX2` blending: 50% gray = neutral; cool shadows on top, warm highlights at the bottom.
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

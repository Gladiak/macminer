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

/// Tilt-shift: softens the top and bottom bands of the image (diorama effect). A shader rather than a Core Image
/// filter: the same picture for a fraction of the processor time.
@MainActor
enum TiltShift {
    /// Share of the height that each band takes, and how far apart the samples are, in pixels.
    private static let band = 0.16, reach = 1.5

    static func shader() -> SKShader {
        SKShader(source: """
        void main() {
            float y = gl_FragCoord.y / u_height;
            float k = clamp(1.0 - min(y, 1.0 - y) / \(band), 0.0, 1.0);
            vec4 c = texture2D(u_texture, v_tex_coord);
            if (k > 0.02) {
                vec2 d = vec2(abs(dfdx(v_tex_coord.x)), abs(dfdy(v_tex_coord.y))) * (\(reach) * k);
                vec4 cross = texture2D(u_texture, v_tex_coord + vec2(d.x, 0.0)) + texture2D(u_texture, v_tex_coord - vec2(d.x, 0.0))
                    + texture2D(u_texture, v_tex_coord + vec2(0.0, d.y)) + texture2D(u_texture, v_tex_coord - vec2(0.0, d.y));
                vec4 corners = texture2D(u_texture, v_tex_coord + d) + texture2D(u_texture, v_tex_coord - d)
                    + texture2D(u_texture, v_tex_coord + vec2(d.x, -d.y)) + texture2D(u_texture, v_tex_coord + vec2(-d.x, d.y));
                c = c * 0.25 + cross * 0.125 + corners * 0.0625;
            }
            gl_FragColor = c;
        }
        """, uniforms: [SKUniform(name: "u_height", float: Float(MineScene.sceneSize.height * 2))])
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

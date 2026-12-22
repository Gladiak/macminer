import Foundation

// Shared raster primitives for the high-detail sprites and the low-resolution effects layer.
func roundInt(_ v: Double) -> Int { Int(v.rounded()) }
extension PixelCanvas {
    mutating func art(_ x: Int, _ y: Int, _ rows: [String], _ pal: [Character: RGBA] = MinerArt.colors) {
        blit(PixelImage(rows: rows, palette: pal), x, y)
    }
    mutating func line(_ x: Int, _ y: Int, _ xx: Int, _ yy: Int, _ c: RGBA, _ size: Int = 1) {
        let n = max(1, abs(xx - x), abs(yy - y))
        for i in 0...n {
            let f = Double(i) / Double(n)
            fill(x + roundInt(Double(xx - x) * f) - size / 2, y + roundInt(Double(yy - y) * f) - size / 2, size, size, c)
        }
    }
    mutating func outline(_ img: PixelImage, _ x: Int = 0, _ y: Int = 0) {
        for j in 0..<img.height {
            for i in 0..<img.width where img[i, j].a > 0 {
                fill(x + i - 1, y + j, 3, 1, MinerArt.ink)
                plot(x + i, y + j - 1, MinerArt.ink)
                plot(x + i, y + j + 1, MinerArt.ink)
            }
        }
        blit(img, x, y)
    }

    mutating func glow(_ x: Int, _ y: Int, _ radius: Int, _ color: RGBA, _ amount: Double) {
        for j in -radius...radius {
            for i in -radius...radius {
                let b = max(0, 1 - sqrt(Double(i * i + j * j)) / Double(radius))
                plot(x + i, y + j, color.alpha(amount * b * b))
            }
        }
    }

    mutating func path(_ chain: [(Int, Int)], _ c: RGBA, _ size: Int = 1) {
        for (u, v) in zip(chain, chain.dropFirst()) { line(u.0, u.1, v.0, v.1, c, size) }
    }
    mutating func oval(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGBA) {
        for i in -h...h {
            let k = roundInt(Double(w) * sqrt(max(0, 1 - pow(Double(i) / Double(h), 2))))
            fill(x - k, y + i, k * 2 + 1, 1, c)
        }
    }
    mutating func loop(_ x: Int, _ y: Int, _ r: Int, _ col: RGBA, _ size: Int = 1) {
        for t in 0..<180 {
            let a = Double(t) * Double.pi / 90
            fill(x + roundInt(Double(r) * cos(a)) - size / 2, y + roundInt(Double(r) * sin(a)) - size / 2, size, size, col)
        }
    }
    mutating func sparkle(_ x: Int, _ y: Int, _ c: RGBA, _ r: Int) {
        line(x - r, y, x + r, y, c)
        line(x, y - r, x, y + r, c)
        plot(x, y, RGBA(0xfffee7))
    }
    mutating func shard(_ x: Int, _ y: Int, _ h: Int, _ w: Int, _ skew: Int, _ p: [RGBA]) {
        let cap = max(3, h / 3)
        for t in 0..<h {
            let mid = x + roundInt(Double(skew) * Double(t) / Double(h))
            let span = min(w, (h - 1 - t) * w / cap)
            let yy = y - 1 - t
            fill(mid - span - 1, yy, span * 2 + 3, 1, RGBA(0x161330))
            for u in -span...span {
                let v = t >= h - cap ? (u < 0 ? 4 : 3) : (u == -span ? 3 : (u < 0 ? 2 : (u == span ? 0 : 1)))
                plot(mid + u, yy, p[v])
            }
            if t > h - cap - 3 { plot(mid, yy, p[4]) }
        }
        plot(x + skew, y - h - 1, p[4])
    }
    mutating func cluster(_ x: Int, _ y: Int, _ s: Int, _ p: [RGBA], _ sign: Int = 1) {
        glow(x, y - s / 2, 2 * s, p[2], 0.48)
        shard(x + 4 * sign, y, s * 2 / 3, 2, 4 * sign, p)
        shard(x - 4 * sign, y, s * 3 / 5, 2, -4 * sign, p)
        shard(x, y, s, max(2, s / 6), sign, p)
        shard(x + 2 * sign, y, s / 3, 1, 2 * sign, p)
        fill(x - 7, y - 1, 15, 1, p[0])
    }
}

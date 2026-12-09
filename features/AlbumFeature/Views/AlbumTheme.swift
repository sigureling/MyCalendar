import SwiftUI
import AppKit

enum AlbumTheme {
    static let canvas = Color(red: 0.055, green: 0.049, blue: 0.045)
    static let surface = Color(red: 0.098, green: 0.088, blue: 0.081)
    static let elevated = Color(red: 0.138, green: 0.123, blue: 0.112)
    static let shelf = Color(red: 0.045, green: 0.040, blue: 0.037)
    static let ink = Color(red: 0.945, green: 0.914, blue: 0.859)
    static let muted = Color(red: 0.690, green: 0.651, blue: 0.596)
    static let faint = ink.opacity(0.48)
    static let accent = Color(red: 0.865, green: 0.435, blue: 0.255)
    static let brass = Color(red: 0.824, green: 0.667, blue: 0.435)
    static let safelight = Color(red: 0.720, green: 0.235, blue: 0.125)
    static let hairline = ink.opacity(0.10)
    static let border = ink.opacity(0.16)

    static let font: Font = .system(size: 12)
    static let mono: Font = .system(size: 10.5, weight: .medium, design: .monospaced)
    static let eyebrow: Font = .system(size: 10, weight: .semibold, design: .monospaced)
    static let heroTitle: Font = .system(size: 38, weight: .light, design: .serif)
    static let title: Font = .system(size: 20, weight: .regular, design: .serif)
    static let dayHeading: Font = .system(size: 18, weight: .light, design: .serif)
    static let section: Font = .system(size: 10.5, weight: .semibold, design: .monospaced)
    static let row: Font = .system(size: 13.5, weight: .regular)
    static let rowIcon: Font = .system(size: 13.5, weight: .medium)
}

enum AlbumDrag {
    static let prefix = "mycal-album:"
    static func token(_ url: URL) -> String { prefix + url.path }
    static func url(_ token: String) -> URL? {
        token.hasPrefix(prefix) ? URL(fileURLWithPath: String(token.dropFirst(prefix.count))) : nil
    }
}

struct FilmBackdrop: View {
    var sidebar = false

    var body: some View {
        ZStack {
            sidebar ? AlbumTheme.shelf : AlbumTheme.canvas
            LightLeak(sidebar: sidebar, opacity: sidebar ? 0.34 : 0.48)
            if let grain = FilmGrain.tile {
                Image(nsImage: grain)
                    .resizable(resizingMode: .tile)
                    .opacity(sidebar ? 0.11 : 0.14)
                    .blendMode(.overlay)
                    .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }
}

struct LightLeak: View {
    var sidebar = false
    let opacity: Double

    var body: some View {
        if let leak = sidebar ? FilmLeak.sidebar : FilmLeak.gallery {
            Image(nsImage: leak)
                .resizable()
                .interpolation(.high)
                .opacity(opacity)
                .blendMode(.screen)
                .allowsHitTesting(false)
        }
    }
}

private enum FilmLeak {
    static let gallery: NSImage? = render(width: 280, height: 360, sidebar: false)
    static let sidebar: NSImage? = render(width: 120, height: 320, sidebar: true)

    private static func render(width: Int, height: Int, sidebar: Bool) -> NSImage? {
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        for y in 0..<height {
            let v = Double(y) / Double(max(1, height - 1))
            let edgeFade = sin(v * .pi)
            let spine: Double
            let spread: Double
            let vWeight: Double
            if sidebar {
                spine = 0.06 + 0.045 * sin(v * 3.4 + 0.9) - 0.02 * cos(v * 6.1)
                spread = 0.085 + 0.035 * sin(v * 2.8 + 0.2)
                let flare = exp(-pow((v - 0.34) / 0.32, 2))
                vWeight = pow(edgeFade, 0.7) * (0.18 + 0.82 * flare)
            } else {
                spine = 0.88 + 0.048 * sin(v * 3.1 + 0.5) - 0.026 * cos(v * 5.9 - 0.7)
                spread = 0.052 + 0.028 * sin(v * 2.5 - 0.4) + 0.014 * cos(v * 6.7 + 1.2)
                let flareTop = exp(-pow((v - 0.24) / 0.25, 2))
                let flareLow = 0.58 * exp(-pow((v - 0.68) / 0.20, 2))
                vWeight = pow(edgeFade, 0.85) * (0.16 + 0.84 * max(flareTop, flareLow))
            }
            for x in 0..<width {
                let u = Double(x) / Double(max(1, width - 1))
                let dx = u - spine
                let sigma = (sidebar ? (dx > 0 ? spread * 1.45 : spread * 0.75)
                             : (dx < 0 ? spread * 0.72 : spread * 1.48))
                let ribbon = exp(-(dx * dx) / (2 * sigma * sigma)) * vWeight
                var exposure = ribbon
                if !sidebar {
                    let gateCenter = 0.985 + 0.015 * sin(v * 4.3 + 0.8)
                    let gateW = 0.038 + 0.018 * cos(v * 3.7)
                    let gate = 0.52 * exp(-pow((u - gateCenter) / gateW, 2)) * exp(-pow((v - 0.40) / 0.30, 2)) * edgeFade
                    let wispSpine = 0.79 + 0.035 * cos(v * 4.1 + 1.4)
                    let wisp = 0.22 * exp(-pow((u - wispSpine) / 0.032, 2)) * exp(-pow((v - 0.31) / 0.19, 2))
                    exposure = min(1.0, ribbon + gate + wisp)
                }
                let e = min(1.0, max(0.0, exposure))
                let r = pow(e, 0.72)
                let g = pow(e, 1.38) * 0.60
                let b = pow(e, 2.75) * 0.20
                let offset = y * bytesPerRow + x * 4
                pixels[offset] = UInt8(min(255, Int((r * 255).rounded())))
                pixels[offset + 1] = UInt8(min(255, Int((g * 255).rounded())))
                pixels[offset + 2] = UInt8(min(255, Int((b * 255).rounded())))
                pixels[offset + 3] = UInt8(min(255, Int((e * 255).rounded())))
            }
        }
        return filmImage(pixels, width: width, height: height, size: NSSize(width: width, height: height), interpolate: true)
    }
}

private enum FilmGrain {
    static let tile: NSImage? = makeTile()

    private static func makeTile() -> NSImage? {
        let size = 256
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        func nextUnit() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) & 0xFFFF) / 65535.0
        }
        for i in 0..<(size * size) {
            let gauss = (nextUnit() + nextUnit() + nextUnit() + nextUnit() - 2.0) * 0.62
            let luma = min(255, max(0, Int((128.0 + gauss * 128.0).rounded())))
            let offset = i * 4
            pixels[offset] = UInt8(luma)
            pixels[offset + 1] = UInt8(luma)
            pixels[offset + 2] = UInt8(luma)
            pixels[offset + 3] = 255
        }
        return filmImage(pixels, width: size, height: size, size: NSSize(width: 128, height: 128), interpolate: false)
    }
}

private func filmImage(_ pixels: [UInt8], width: Int, height: Int, size: NSSize, interpolate: Bool) -> NSImage? {
    guard let provider = CGDataProvider(data: Data(pixels) as CFData),
          let cg = CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: interpolate, intent: .defaultIntent
          ) else { return nil }
    return NSImage(cgImage: cg, size: size)
}

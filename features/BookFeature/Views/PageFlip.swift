import AppKit
import QuartzCore

@MainActor
final class PageFlip {
    typealias Sheet = (image: NSImage?, rect: CGRect)
    private static let duration = 0.55
    private let root = CALayer()
    private var finished = false
    private let onFinish: () -> Void

    static func turn(host: NSView, before: [Sheet], after: [Sheet], forward: Bool, tint: NSColor, onFinish: @escaping () -> Void) -> PageFlip? {
        guard let first = before.first, let last = before.last, let landing = forward ? after.first : after.last else { return nil }
        let spread = before.count > 1 || after.count > 1
        let rect = forward ? last.rect : first.rect
        let front = forward ? last.image : (spread ? first.image : landing.image)
        let under: [Sheet] = spread ? (forward ? Array(before.dropLast()) : Array(before.dropFirst())) : (forward ? [] : [first])
        let from: CGFloat = forward ? 0 : (spread ? 0 : -.pi)
        let to: CGFloat = forward ? -.pi : (spread ? .pi : 0)
        return PageFlip(host: host, under: under, rect: rect, front: front, back: spread ? landing.image : nil,
                        hingeRight: !forward && spread, from: from, to: to, tint: tint, onFinish: onFinish)
    }

    private init?(host: NSView, under: [Sheet], rect: CGRect, front: NSImage?, back: NSImage?,
                  hingeRight: Bool, from: CGFloat, to: CGFloat, tint: NSColor, onFinish: @escaping () -> Void) {
        guard let base = host.layer, rect.width > 1 else { return nil }
        self.onFinish = onFinish
        let scale = host.window?.backingScaleFactor ?? 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.frame = host.bounds
        var perspective = CATransform3DIdentity
        perspective.m34 = -1 / 2400
        root.sublayerTransform = perspective
        for sheet in under {
            let layer = Self.sheet(sheet.image, size: sheet.rect.size, scale: scale, tint: tint)
            layer.frame = sheet.rect
            root.addSublayer(layer)
        }
        let leaf = CATransformLayer()
        leaf.bounds = CGRect(origin: .zero, size: rect.size)
        leaf.anchorPoint = CGPoint(x: hingeRight ? 1 : 0, y: 0.5)
        leaf.position = CGPoint(x: hingeRight ? rect.maxX : rect.minX, y: rect.midY)
        let face = Self.sheet(front, size: rect.size, scale: scale, tint: tint)
        let reverse = Self.sheet(back, size: rect.size, scale: scale, tint: tint)
        face.frame = leaf.bounds
        reverse.frame = leaf.bounds
        reverse.transform = CATransform3DMakeRotation(.pi, 0, 1, 0)
        face.isDoubleSided = false
        reverse.isDoubleSided = false
        leaf.addSublayer(face)
        leaf.addSublayer(reverse)
        leaf.transform = CATransform3DMakeRotation(from, 0, 1, 0)
        root.addSublayer(leaf)
        base.addSublayer(root)
        CATransaction.commit()

        CATransaction.begin()
        CATransaction.setAnimationDuration(Self.duration)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(controlPoints: 0.35, 0.05, 0.25, 1))
        CATransaction.setCompletionBlock { [weak self] in MainActor.assumeIsolated { self?.finish() } }
        let spin = CABasicAnimation(keyPath: "transform.rotation.y")
        spin.fromValue = from
        spin.toValue = to
        leaf.transform = CATransform3DMakeRotation(to, 0, 1, 0)
        leaf.add(spin, forKey: "flip")
        let rising = from == 0
        Self.shade(face, from: rising ? 0 : 0.22, to: rising ? 0.22 : 0)
        Self.shade(reverse, from: rising ? 0.22 : 0, to: rising ? 0 : 0.22)
        CATransaction.commit()
    }

    func finish() {
        guard !finished else { return }
        finished = true
        root.removeFromSuperlayer()
        onFinish()
    }

    private static func shade(_ sheet: CALayer, from: Float, to: Float) {
        guard let shade = sheet.sublayers?.first else { return }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = from
        fade.toValue = to
        shade.opacity = to
        shade.add(fade, forKey: "shade")
    }

    private static func sheet(_ image: NSImage?, size: CGSize, scale: CGFloat, tint: NSColor) -> CALayer {
        let layer = CALayer()
        layer.bounds = CGRect(origin: .zero, size: size)
        layer.backgroundColor = tint.cgColor
        layer.contentsScale = scale
        layer.contentsGravity = .resize
        layer.contents = image
        let shade = CALayer()
        shade.frame = layer.bounds
        shade.backgroundColor = NSColor.black.cgColor
        shade.opacity = 0
        layer.addSublayer(shade)
        return layer
    }
}

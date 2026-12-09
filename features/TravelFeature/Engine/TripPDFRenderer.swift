import AppKit
import CoreGraphics

struct TripPDFRenderer {
    static let pageSize = CGSize(width: 595.28, height: 841.89)
    static let margin: CGFloat = 40
    static let mapSize = CGSize(width: pageSize.width - margin * 2, height: 340)

    let content: TripPDFContent
    let mapImage: CGImage?

    static let accent = NSColor(srgbRed: 0.18, green: 0.44, blue: 0.87, alpha: 1)
    static let ink = NSColor(srgbRed: 0.11, green: 0.12, blue: 0.14, alpha: 1)
    static let secondary = NSColor(srgbRed: 0.42, green: 0.45, blue: 0.50, alpha: 1)
    static let hairline = NSColor(srgbRed: 0.86, green: 0.88, blue: 0.91, alpha: 1)
    static let cardFill = NSColor(srgbRed: 0.965, green: 0.972, blue: 0.984, alpha: 1)

    static func text(_ string: String, size: CGFloat, weight: NSFont.Weight = .regular,
                     color: NSColor = ink, lineSpacing: CGFloat = 2) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = lineSpacing
        style.lineBreakMode = .byWordWrapping
        return NSAttributedString(string: string, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: style,
        ])
    }

    static func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        guard text.length > 0 else { return 0 }
        let rect = text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                     options: [.usesLineFragmentOrigin, .usesFontLeading])
        return ceil(rect.height)
    }

    static func draw(_ text: NSAttributedString, in rect: CGRect) {
        text.draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    }

    struct Block {
        var height: CGFloat
        var keepWithNext: Bool = false
        var draw: (CGRect) -> Void
    }

    var contentWidth: CGFloat { Self.pageSize.width - Self.margin * 2 }

    func makeBlocks() -> [Block] {
        var blocks: [Block] = []
        let width = contentWidth

        let title = Self.text(content.title.isEmpty ? "未命名旅行" : content.title, size: 26, weight: .bold)
        let range = Self.text(content.dateRange, size: 12, color: Self.secondary)
        let titleH = Self.height(of: title, width: width)
        let rangeH = Self.height(of: range, width: width)
        blocks.append(Block(height: titleH + 6 + rangeH + 18) { rect in
            Self.draw(title, in: CGRect(x: rect.minX, y: rect.minY, width: width, height: titleH))
            Self.draw(range, in: CGRect(x: rect.minX, y: rect.minY + titleH + 6, width: width, height: rangeH))
        })

        let stats = content.stats
        blocks.append(Block(height: 62 + 16) { rect in let gap: CGFloat = 10
            let boxW = (width - gap * CGFloat(stats.count - 1)) / CGFloat(stats.count)
            for (i, stat) in stats.enumerated() {
                let box = CGRect(x: rect.minX + CGFloat(i) * (boxW + gap), y: rect.minY, width: boxW, height: 62)
                Self.fillRounded(box, radius: 8, color: Self.cardFill)
                Self.text(stat.label, size: 10, color: Self.secondary)
                    .draw(with: box.insetBy(dx: 12, dy: 10), options: [.usesLineFragmentOrigin])
                Self.text(stat.value, size: 16, weight: .semibold)
                    .draw(with: CGRect(x: box.minX + 12, y: box.minY + 28, width: boxW - 24, height: 24),
                          options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            }
        })

        if let timeline = content.timeline { blocks.append(timelineBlock(timeline)) }

        let mapH = Self.mapSize.height
        let image = mapImage
        blocks.append(Block(height: mapH + 20) { rect in
            let frame = CGRect(x: rect.minX, y: rect.minY, width: width, height: mapH)
            if let image {
                Self.drawImage(image, in: frame, radius: 10)
            } else {
                Self.fillRounded(frame, radius: 10, color: Self.cardFill)
                let msg = Self.text("路线地图不可用", size: 13, color: Self.secondary)
                let h = Self.height(of: msg, width: width)
                let size = msg.size()
                msg.draw(at: CGPoint(x: frame.midX - size.width / 2, y: frame.midY - h / 2))
            }
            Self.strokeRounded(frame, radius: 10, color: Self.hairline)
        })

        let section = Self.text("行程", size: 15, weight: .semibold)
        let sectionH = Self.height(of: section, width: width)
        blocks.append(Block(height: sectionH + 10, keepWithNext: true) { rect in
            Self.draw(section, in: CGRect(x: rect.minX, y: rect.minY, width: width, height: sectionH))
        })
        if content.stops.isEmpty {
            let t = Self.text("这次旅行还没有地点。", size: 11, color: Self.secondary)
            blocks.append(Block(height: 20) { rect in t.draw(at: rect.origin) })
        }
        for (i, stop) in content.stops.enumerated() {
            blocks.append(contentsOf: stopBlocks(stop))
            if i < content.legs.count {
                blocks.append(legBlock(content.legs[i]))
            }
        }
        return blocks
    }

    func stopBlocks(_ stop: TripPDFContent.Stop) -> [Block] {
        let width = contentWidth
        let inset: CGFloat = 14
        let badge: CGFloat = 24
        let textX = inset + badge + 10
        let textW = width - textX - inset
        var blocks: [Block] = []

        let name = Self.text(stop.name, size: 15, weight: .semibold)
        let nameH = Self.height(of: name, width: textW)
        let address = stop.address.flatMap { $0.isEmpty ? nil : Self.text($0, size: 10, color: Self.secondary) }
        let addressH = address.map { Self.height(of: $0, width: textW) } ?? 0
        let headerH = inset + max(badge, nameH + (address == nil ? 0 : addressH + 2)) + 8
        blocks.append(Block(height: headerH, keepWithNext: true) { rect in Self.cardPiece(rect, top: true, bottom: false)
            let circle = CGRect(x: rect.minX + inset, y: rect.minY + inset, width: badge, height: badge)
            Self.drawBadge(stop.number, in: circle, color: Self.stopColor(stop.number - 1))
            Self.draw(name, in: CGRect(x: rect.minX + textX, y: rect.minY + inset + 1, width: textW, height: nameH))
            if let address { Self.draw(address, in: CGRect(x: rect.minX + textX, y: rect.minY + inset + nameH + 3, width: textW, height: addressH)) }
        })

        var rows: [(String, String)] = [("时间", stop.stay)]
        for (label, text) in [("住宿", stop.lodging.joined(separator: "\n")), ("备注", stop.notes)] {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            for (i, p) in trimmed.components(separatedBy: .newlines).enumerated() {
                rows.append((i == 0 ? label : "", p.isEmpty ? " " : p))
            }
        }

        let labelW: CGFloat = 58
        for (i, row) in rows.enumerated() {
            let isLast = i == rows.count - 1
            let label = Self.text(row.0, size: 10, weight: .medium, color: Self.secondary)
            let value = Self.text(row.1, size: 11, lineSpacing: 2.5)
            let valueW = textW - labelW
            let valueH = Self.height(of: value, width: valueW)
            let h = valueH + 5 + (isLast ? inset - 2 : 0)
            blocks.append(Block(height: h) { rect in Self.cardPiece(rect, top: false, bottom: isLast)
                label.draw(with: CGRect(x: rect.minX + textX, y: rect.minY + 1, width: labelW, height: 14),
                           options: [.usesLineFragmentOrigin])
                Self.draw(value, in: CGRect(x: rect.minX + textX + labelW, y: rect.minY, width: valueW, height: valueH))
            })
        }
        return blocks
    }

    func legBlock(_ leg: TripPDFContent.Leg) -> Block {
        let width = contentWidth
        let x: CGFloat = 14 + 12
        var string = "↓  \(leg.modeTitle)"
        let notes = leg.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty { string += "  ·  \(notes)" }
        let t = Self.text(string, size: 10.5, weight: .medium, color: Self.secondary)
        let textW = width - x - 20
        let h = Self.height(of: t, width: textW)
        let total = max(30, h + 16)
        return Block(height: total) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return }
            ctx.saveGState()
            ctx.setStrokeColor(Self.accent.withAlphaComponent(0.5).cgColor)
            ctx.setLineWidth(1.5)
            ctx.setLineDash(phase: 0, lengths: [3, 3])
            ctx.move(to: CGPoint(x: rect.minX + x, y: rect.minY + 2))
            ctx.addLine(to: CGPoint(x: rect.minX + x, y: rect.maxY - 2))
            ctx.strokePath()
            ctx.restoreGState()
            Self.draw(t, in: CGRect(x: rect.minX + x + 14, y: rect.minY + (total - h) / 2, width: textW, height: h))
        }
    }

    static func fillRounded(_ rect: CGRect, radius: CGFloat, color: NSColor) {
        color.setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    }

    static func strokeRounded(_ rect: CGRect, radius: CGFloat, color: NSColor) {
        color.setStroke()
        let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.25, dy: 0.25), xRadius: radius, yRadius: radius)
        path.lineWidth = 0.5
        path.stroke()
    }

    static func cardPiece(_ rect: CGRect, top: Bool, bottom: Bool) {
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: rect).addClip()
        let above: CGFloat = top ? 0 : 20, below: CGFloat = bottom ? 0 : 20
        fillRounded(CGRect(x: rect.minX, y: rect.minY - above, width: rect.width, height: rect.height + above + below),
                    radius: 10, color: cardFill)
        NSGraphicsContext.restoreGraphicsState()
    }

    static func stopColor(_ index: Int) -> NSColor {
        let c = StopPalette.color(index)
        return NSColor(srgbRed: c.red, green: c.green, blue: c.blue, alpha: 1)
    }

    func timelineBlock(_ timeline: TripPDFContent.Timeline) -> Block {
        let width = contentWidth
        let planned = timeline.items.last?.endDay ?? 0
        let total = max(timeline.spanNights ?? 0, planned, 1)
        let barH: CGFloat = 22, top: CGFloat = 22
        return Block(height: top + barH + 34) { rect in
            Self.text("时间安排", size: 12, weight: .semibold).draw(at: CGPoint(x: rect.minX, y: rect.minY))
            let dayW = width / CGFloat(total)
            let bar = CGRect(x: rect.minX, y: rect.minY + top, width: width, height: barH)
            Self.fillRounded(bar, radius: 6, color: Self.cardFill)
            Self.strokeRounded(bar, radius: 6, color: Self.hairline)
            if let span = timeline.spanNights, planned < span {
                let free = Self.text("未安排 \(span - planned) 晚", size: 9, color: Self.secondary)
                let x = bar.minX + CGFloat(planned) * dayW
                if CGFloat(span - planned) * dayW > free.size().width + 8 {
                    free.draw(at: CGPoint(x: x + 6, y: bar.midY - free.size().height / 2))
                }
            }
            for (i, item) in timeline.items.enumerated() where item.nights > 0 {
                let seg = CGRect(x: bar.minX + CGFloat(item.startDay) * dayW, y: bar.minY,
                                 width: CGFloat(item.nights) * dayW, height: barH).insetBy(dx: 1, dy: 1)
                Self.fillRounded(seg, radius: 5, color: Self.stopColor(i))
                let label = Self.text("\(i + 1)", size: 10, weight: .bold, color: .white)
                if seg.width > label.size().width + 4 {
                    label.draw(at: CGPoint(x: seg.midX - label.size().width / 2, y: seg.midY - label.size().height / 2))
                }
            }
            for (i, item) in timeline.items.enumerated() where item.nights == 0 {
                let d: CGFloat = 14
                let x = min(max(bar.minX + CGFloat(item.startDay) * dayW, bar.minX + d / 2), bar.maxX - d / 2)
                let dot = CGRect(x: x - d / 2, y: bar.minY - d / 2 + 1, width: d, height: d)
                Self.drawBadge(i + 1, in: dot, color: Self.stopColor(i), size: 8)
            }
            if let span = timeline.spanNights, planned > span {
                let x = bar.minX + CGFloat(span) * dayW
                NSColor.systemRed.setFill()
                NSBezierPath(rect: CGRect(x: x - 1, y: bar.minY - 3, width: 2, height: barH + 6)).fill()
                let over = Self.text("超出 \(planned - span) 晚", size: 9, weight: .medium, color: .systemRed)
                over.draw(at: CGPoint(x: min(x + 4, bar.maxX - over.size().width), y: rect.minY + 4))
            }
            let step = max(1, Int(ceil(36 / dayW)))
            for day in stride(from: 0, through: total, by: step) {
                let x = bar.minX + CGFloat(day) * dayW
                let label = timeline.startDate
                    .flatMap { Calendar.current.date(byAdding: .day, value: day, to: $0) }
                    .map(Fmt.tickDay) ?? "第\(day + 1)天"
                let t = Self.text(label, size: 8.5, color: Self.secondary)
                let w = t.size().width
                t.draw(at: CGPoint(x: min(max(x - w / 2, bar.minX), bar.maxX - w), y: bar.maxY + 5))
            }
        }
    }

    static func drawBadge(_ number: Int, in rect: CGRect, color: NSColor, size: CGFloat? = nil) {
        color.setFill()
        NSBezierPath(ovalIn: rect).fill()
        let label = text("\(number)", size: size ?? (number > 99 ? 9 : 11), weight: .bold, color: .white)
        let labelSize = label.size()
        label.draw(at: CGPoint(x: rect.midX - labelSize.width / 2, y: rect.midY - labelSize.height / 2))
    }

    static func drawImage(_ image: CGImage, in rect: CGRect, radius: CGFloat) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).addClip()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(origin: .zero, size: rect.size))
        ctx.restoreGState()
    }

    func paginate(_ blocks: [Block]) -> [[(Block, CGFloat)]] {
        let top = Self.margin
        let bottom = Self.pageSize.height - Self.margin - 24
        var pages: [[(Block, CGFloat)]] = [[]]
        var y = top
        var i = 0
        while i < blocks.count {
            let block = blocks[i]
            var groupH = block.height
            var j = i
            while blocks[j].keepWithNext, j + 1 < blocks.count {
                j += 1
                groupH += blocks[j].height
            }
            let needed = min(groupH, bottom - top)
            if y + needed > bottom, !pages[pages.count - 1].isEmpty {
                pages.append([])
                y = top
            }
            pages[pages.count - 1].append((block, y))
            y += block.height
            i += 1
        }
        return pages
    }

    func render() -> Data {
        let data = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: Self.pageSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, [kCGPDFContextTitle as String: content.title,
                  kCGPDFContextCreator as String: "MyCalendar",
              ] as CFDictionary) else { return Data() }

        let pages = paginate(makeBlocks())
        let footerStamp = Fmt.day(content.generatedAt)
        for (index, page) in pages.enumerated() {
            ctx.beginPDFPage(nil)
            ctx.saveGState()
            ctx.translateBy(x: 0, y: Self.pageSize.height)
            ctx.scaleBy(x: 1, y: -1)
            let previous = NSGraphicsContext.current
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)

            for (block, y) in page {
                block.draw(CGRect(x: Self.margin, y: y, width: contentWidth, height: block.height))
            }
            let footer = Self.text("MyCalendar 旅行 · \(content.title) · 生成于 \(footerStamp)", size: 8.5, color: Self.secondary)
            footer.draw(at: CGPoint(x: Self.margin, y: Self.pageSize.height - Self.margin))
            let pageLabel = Self.text("第 \(index + 1) / \(pages.count) 页", size: 8.5, color: Self.secondary)
            pageLabel.draw(at: CGPoint(x: Self.pageSize.width - Self.margin - pageLabel.size().width,
                                       y: Self.pageSize.height - Self.margin))

            NSGraphicsContext.current = previous
            ctx.restoreGState()
            ctx.endPDFPage()
        }
        ctx.closePDF()
        return data as Data
    }
}

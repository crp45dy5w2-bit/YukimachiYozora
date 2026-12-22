import SwiftUI
import QuartzCore

/// 星図の色。昼は白い紙に刷った星図、夜は紺の空に光る星
struct ChartInk {
    let night: Bool
    private func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }

    var sky: NSColor { night ? c(0.055, 0.08, 0.17) : c(1, 1, 1) }
    var rim: NSColor { night ? c(0.11, 0.14, 0.24) : c(0.965, 0.975, 0.99) }
    var rimLine: NSColor { night ? c(0.55, 0.62, 0.78, 0.45) : c(0.30, 0.38, 0.52, 0.40) }
    var text: NSColor { night ? c(0.84, 0.88, 0.96) : c(0.20, 0.27, 0.42) }
    var weak: NSColor { night ? c(0.60, 0.67, 0.82) : c(0.42, 0.49, 0.62) }
    var grid: NSColor { night ? c(0.6, 0.7, 0.9, 0.13) : c(0.3, 0.4, 0.6, 0.14) }
    var ecliptic: NSColor { night ? c(1, 0.80, 0.50, 0.38) : c(0.85, 0.52, 0.18, 0.50) }
    var line: NSColor { night ? c(0.56, 0.68, 0.92, 0.50) : c(0.36, 0.47, 0.68, 0.55) }
    var milky: NSColor { night ? c(0.62, 0.72, 0.96, 0.085) : c(0.45, 0.58, 0.82, 0.10) }
    var cover: NSColor { night ? c(0.10, 0.125, 0.21, 0.86) : c(0.93, 0.95, 0.98, 0.86) }
    var horizon: NSColor { night ? c(0.74, 0.80, 0.93, 0.75) : c(0.36, 0.45, 0.60, 0.65) }
    var town: NSColor { night ? c(0.03, 0.04, 0.085, 0.94) : c(0.72, 0.77, 0.85, 0.94) }
    var snowCap: NSColor { night ? c(0.74, 0.79, 0.90) : c(1, 1, 1) }
    var lamp: NSColor { c(1, 0.82, 0.52, 0.9) }
    var accent: NSColor { night ? c(1, 0.72, 0.38) : c(0.88, 0.45, 0.10) }
    var deepSky: NSColor { night ? c(0.55, 0.88, 0.86, 0.9) : c(0.10, 0.50, 0.52, 0.9) }

    func star(_ bv: Double) -> NSColor {
        if !night { return bv > 1.35 ? c(0.66, 0.25, 0.16) : c(0.13, 0.20, 0.38) }
        switch bv {
        case ..<0.0: return c(0.78, 0.86, 1)
        case ..<0.3: return c(0.90, 0.94, 1)
        case ..<0.75: return c(1, 0.98, 0.93)
        case ..<1.25: return c(1, 0.90, 0.72)
        default: return c(1, 0.76, 0.56)
        }
    }

    func body(_ b: Body) -> NSColor {
        switch b {
        case .sun: return c(1, 0.62, 0.20)
        case .moon: return c(0.98, 0.93, 0.74)
        case .mercury: return c(0.66, 0.70, 0.76)
        case .venus: return c(1, 0.90, 0.55)
        case .mars: return c(0.95, 0.42, 0.28)
        case .jupiter: return c(0.95, 0.76, 0.52)
        case .saturn: return c(0.86, 0.76, 0.42)
        }
    }

    static func font(_ size: CGFloat, bold: Bool = false) -> NSFont {
        NSFont(name: bold ? "HiraMinProN-W6" : "HiraMinProN-W3", size: size) ?? .systemFont(ofSize: size)
    }
    /// 星の丸の半径（盤の半径が300のとき）
    static func radius(_ mag: Double) -> CGFloat { CGFloat(max(0.42, 3.3 * pow(0.70, mag))) }
}

struct WheelView: NSViewRepresentable {
    @ObservedObject var store: SkyStore
    var night: Bool
    /// 星座線と名前を出すか
    var guides: Bool
    /// 地平線の窓を大きく見るか
    var closer: Bool

    func makeNSView(context: Context) -> Wheel { Wheel(store: store) }
    func updateNSView(_ view: Wheel, context: Context) { view.update(night: night, guides: guides, closer: closer) }
}

/// 星座早見盤。星の面は一枚の絵にしておき、時刻が変わったら回すだけにする。
/// 座標は上向きが正。盤の中心が天の北極、下が南、左が東。
final class Wheel: NSView {
    private let store: SkyStore
    private var night = false
    private var guides = true
    private var closer = false
    private var ink: ChartInk { ChartInk(night: night) }

    private let disc = CALayer()
    private let twinkles = CALayer()
    private let mark = CAShapeLayer()
    private let labels = CALayer()
    private let bodies = CALayer()
    private let cover = CALayer()

    private struct Label { let layer: CALayer; let at: Equatorial; let offset: CGPoint; let selection: Selection }
    private var labelItems: [Label] = []
    private var bodyLayers: [Body: (icon: CALayer, name: CALayer)] = [:]
    private var moonKey = -1
    private var drawnKey = ""
    private var labelKey = ""

    // 大きさ
    private var center: CGPoint {
        guard closer else { return CGPoint(x: bounds.midX, y: bounds.midY) }
        // 窓のまんなかを、画面のまんなかへ
        return CGPoint(x: bounds.midX, y: bounds.midY - (horizonPoint(0, 0).y + horizonPoint(180, 0).y) / 2)
    }
    private var full: CGFloat {
        let fit = max(40, min(bounds.width, bounds.height) / 2 - 3)
        guard closer else { return fit }
        // 地平線の窓（東西の幅と南北の高さ）が、ちょうど入る大きさ
        let lat = store.place.latitude, span = 90 - limit
        let halfWidth = (0..<180).map { a -> Double in
            let h = Astro.hourAngle(altitude: 0, azimuth: Double(a), latitude: lat)
            return (90 - h.dec) / span * abs(Astro.sind(h.hour))
        }.max() ?? 0.6
        let halfHeight = 90 / span   // 北の地平線から南の地平線まで180度
        let sky = min((bounds.width / 2 - 26) / halfWidth, (bounds.height / 2 - 26) / halfHeight)
        return max(fit, sky / 0.86)
    }
    private var k: CGFloat { full / 300 }
    /// 文字の大きさの倍率。盤ほどには大きくしない
    private var tk: CGFloat { max(0.88, min(1.5, k.squareRoot())) }
    private var hourWidth: CGFloat { max(15, 19 * k) }
    private var dateWidth: CGFloat { max(17, 23 * k) }
    private var skyR: CGFloat { full - hourWidth - dateWidth }
    /// 盤のふちの赤緯。その土地から見える、いちばん南の星まで
    private var limit: Double { store.place.latitude - 90 - 1 }
    private var scale: CGFloat { window?.backingScaleFactor ?? 2 }

    init(store: SkyStore) {
        self.store = store
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        for l in [disc, labels, bodies, cover] { layer?.addSublayer(l) }
        disc.addSublayer(twinkles)
        disc.addSublayer(mark)
        mark.fillColor = nil
        mark.lineCap = .round
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("星座早見盤")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override var mouseDownCanMoveWindow: Bool { false }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        refresh()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        refresh()
    }

    override func layout() {
        super.layout()
        refresh()
    }

    func update(night: Bool, guides: Bool, closer: Bool) {
        self.closer = closer
        self.night = night
        self.guides = guides
        refresh()
    }

    // MARK: 位置

    /// 恒星時0時の盤の上の点（中心が原点）
    private func onDisc(_ e: Equatorial) -> CGPoint { point(hour: -e.ra, dec: e.dec) }
    private func point(hour: Double, dec: Double) -> CGPoint {
        let r = skyR * CGFloat((90 - dec) / (90 - limit))
        return CGPoint(x: r * CGFloat(Astro.sind(hour)), y: -r * CGFloat(Astro.cosd(hour)))
    }
    /// いま画面に見えている点
    private func onScreen(_ e: Equatorial) -> CGPoint {
        let p = point(hour: store.lst - e.ra, dec: e.dec)
        return CGPoint(x: center.x + p.x, y: center.y + p.y)
    }
    private func horizonPoint(_ az: Double, _ alt: Double) -> CGPoint {
        let h = Astro.hourAngle(altitude: alt, azimuth: az, latitude: store.place.latitude)
        return point(hour: h.hour, dec: h.dec)
    }
    private func horizonPath(_ alt: Double = 0) -> CGMutablePath {
        let p = CGMutablePath()
        for a in stride(from: 0.0, to: 360, by: 2) {
            a == 0 ? p.move(to: horizonPoint(a, alt)) : p.addLine(to: horizonPoint(a, alt))
        }
        p.closeSubpath()
        return p
    }
    private func ring(_ r: CGFloat) -> CGRect { CGRect(x: -r, y: -r, width: r * 2, height: r * 2) }

    // MARK: 組み立て

    private func refresh() {
        guard bounds.width > 60, bounds.height > 60, window != nil else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let key = "\(Int(full * 2)) \(closer) \(night) \(guides) \(store.place.name) \(scale)"
        if key != drawnKey {
            drawnKey = key
            let box = ring(full)
            for l in [disc, cover] {
                l.bounds = CGRect(origin: .zero, size: box.size)
                l.contentsScale = scale
            }
            disc.contents = picture(full * 2) { self.drawDisc($0) }
            cover.contents = picture(full * 2) { self.drawCover($0) }
            twinkles.position = CGPoint(x: full, y: full)
            mark.position = CGPoint(x: full, y: full)
            makeTwinkles()
            makeBodies()
            labelKey = ""
        }
        for l in [disc, cover] { l.position = center }
        layer?.cornerRadius = closer ? 14 : 0
        disc.transform = CATransform3DMakeRotation(CGFloat(store.lst * .pi / 180), 0, 0, 1)

        let selected = store.selection
        let lk = "\(key) \(String(describing: selected))"
        if lk != labelKey {
            labelKey = lk
            makeLabels(selected)
            drawMark(selected)
        }
        for l in labelItems {
            let p = onScreen(l.at)
            l.layer.position = CGPoint(x: (p.x + l.offset.x).rounded(), y: (p.y + l.offset.y).rounded())
        }
        placeBodies(selected)
        hideOverlaps(selected)
        setAccessibilityValue(store.date.formatted(date: .long, time: .shortened))
    }

    private func picture(_ side: CGFloat, _ draw: (CGContext) -> Void) -> CGImage? { picture(CGSize(width: side, height: side), draw) }
    private func picture(_ size: CGSize, _ draw: (CGContext) -> Void) -> CGImage? {
        let w = Int((size.width * scale).rounded(.up)), h = Int((size.height * scale).rounded(.up))
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: size.width / 2, y: size.height / 2)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        draw(ctx)
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()
    }

    // MARK: 星の面

    private func drawDisc(_ ctx: CGContext) {
        let r = skyR
        // 日付の輪
        ctx.setFillColor(ink.rim.cgColor)
        ctx.fillEllipse(in: ring(r + dateWidth))
        ctx.setFillColor(ink.sky.cgColor)
        ctx.fillEllipse(in: ring(r))
        ctx.setStrokeColor(ink.rimLine.cgColor)
        ctx.setLineWidth(0.8)
        ctx.strokeEllipse(in: ring(r))
        drawDates(ctx)

        ctx.saveGState()
        ctx.addEllipse(in: ring(r))
        ctx.clip()

        // 天の川：濃いところほど何枚も重なる
        let unit = r / CGFloat(90 - limit)
        ctx.setFillColor(ink.milky.cgColor)
        for level in store.sky.milky {
            let path = CGMutablePath()
            for ringPts in level {
                // もとの点は (r cosα, r sinα)。盤の上では (-r sinα, -r cosα)
                path.addLines(between: ringPts.map { CGPoint(x: -$0.y * unit, y: -$0.x * unit) })
                path.closeSubpath()
            }
            ctx.addPath(path)
            ctx.fillPath(using: .evenOdd)
        }

        // 赤緯の輪と赤経の線
        ctx.setStrokeColor(ink.grid.cgColor)
        ctx.setLineWidth(0.7)
        for d in stride(from: 60.0, to: limit, by: -30) { ctx.strokeEllipse(in: ring(unit * CGFloat(90 - d))) }
        for h in stride(from: 0.0, to: 360, by: 30) {
            ctx.move(to: onDisc(Equatorial(ra: h, dec: 80)))
            ctx.addLine(to: onDisc(Equatorial(ra: h, dec: limit)))
        }
        ctx.strokePath()

        // 黄道：太陽の通り道
        ctx.setStrokeColor(ink.ecliptic.cgColor)
        ctx.setLineDash(phase: 0, lengths: [3, 4])
        ctx.setLineWidth(0.9)
        for l in stride(from: 0.0, through: 360, by: 3) {
            let e = Equatorial(ra: atan2(Astro.sind(l) * Astro.cosd(23.439), Astro.cosd(l)) * 180 / .pi,
                               dec: asin(Astro.sind(l) * Astro.sind(23.439)) * 180 / .pi)
            l == 0 ? ctx.move(to: onDisc(e)) : ctx.addLine(to: onDisc(e))
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        if guides {
            ctx.setStrokeColor(ink.line.cgColor)
            ctx.setLineWidth(max(0.7, 0.9 * k))
            for c in store.sky.constellations { ctx.addPath(linePath(c)) }
            ctx.strokePath()
        }

        // 星雲・星団は小さな点線の輪
        ctx.setStrokeColor(ink.deepSky.cgColor)
        ctx.setLineWidth(1)
        for d in store.sky.deepSky {
            let p = onDisc(d.at), s = max(2.6, 3.2 * k)
            ctx.setLineDash(phase: 0, lengths: [1.6, 1.4])
            ctx.strokeEllipse(in: CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2))
        }
        ctx.setLineDash(phase: 0, lengths: [])

        for s in store.sky.stars.reversed() where s.at.dec > limit {
            let p = onDisc(s.at), sr = ChartInk.radius(s.mag) * k
            let color = ink.star(s.bv)
            if night && s.mag < 2 {
                let glow = CGGradient(colorsSpace: nil, colors: [color.withAlphaComponent(0.42).cgColor, color.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
                ctx.drawRadialGradient(glow, startCenter: p, startRadius: 0, endCenter: p, endRadius: sr * 3.4, options: [])
            }
            // 線の上でも星がくっきり見えるように、明るい星は少しふちを抜く
            if s.mag < 3.5 && guides {
                ctx.setFillColor(ink.sky.cgColor)
                ctx.fillEllipse(in: CGRect(x: p.x - sr - 1, y: p.y - sr - 1, width: sr * 2 + 2, height: sr * 2 + 2))
            }
            ctx.setFillColor(color.withAlphaComponent(s.mag > 4.5 ? 0.6 : 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: p.x - sr, y: p.y - sr, width: sr * 2, height: sr * 2))
        }
        ctx.restoreGState()
    }

    private func linePath(_ c: Constellation) -> CGPath {
        let path = CGMutablePath()
        for l in c.lines { path.addLines(between: l.filter { $0.dec > limit - 4 }.map(onDisc)) }
        return path
    }

    /// 日付の輪。時刻の輪と合うところが、いまの日付と時刻になる
    private func drawDates(_ ctx: CGContext) {
        let c = SkyStore.calendar
        let year = c.component(.year, from: store.date)
        let r = skyR
        guard var day = c.date(from: DateComponents(year: year, month: 1, day: 1)) else { return }
        ctx.setStrokeColor(ink.rimLine.cgColor)
        while c.component(.year, from: day) == year {
            let d = c.component(.day, from: day), m = c.component(.month, from: day)
            // 真夜中に真上へ来る向き
            let angle = 180 - Astro.siderealTime(day, longitude: store.place.longitude)
            let length: CGFloat = d == 1 ? dateWidth : d % 10 == 0 && d < 30 ? 7 * k : d % 5 == 0 && d < 30 ? 5 * k : 2.8 * k
            let dir = CGPoint(x: CGFloat(Astro.sind(angle)), y: -CGFloat(Astro.cosd(angle)))
            let outer = r + dateWidth
            ctx.setLineWidth(d == 1 ? 0.9 : 0.6)
            ctx.move(to: CGPoint(x: dir.x * outer, y: dir.y * outer))
            ctx.addLine(to: CGPoint(x: dir.x * (outer - length), y: dir.y * (outer - length)))
            ctx.strokePath()
            if d == 15 { ringText("\(m)月", angle: angle, radius: r + dateWidth * 0.40, size: max(9.5, 11 * k), color: ink.text, ctx) }
            if d == 10 || d == 20 { ringText("\(d)", angle: angle, radius: r + dateWidth * 0.36, size: max(6.5, 7.5 * k), color: ink.weak, ctx) }
            guard let next = c.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
    }

    /// 輪にそって、頭を外に向けた字を書く
    private func ringText(_ s: String, angle: Double, radius: CGFloat, size: CGFloat, color: NSColor, bold: Bool = false, _ ctx: CGContext) {
        let t = NSAttributedString(string: s, attributes: [.font: ChartInk.font(size, bold: bold), .foregroundColor: color])
        let b = t.size()
        ctx.saveGState()
        ctx.rotate(by: CGFloat((angle + 180) * .pi / 180))
        t.draw(at: CGPoint(x: -b.width / 2, y: radius - b.height / 2))
        ctx.restoreGState()
    }

    // MARK: 動かない面（時刻の輪、地平線の窓、地平線に並ぶ町）

    private func drawCover(_ ctx: CGContext) {
        let r = skyR, inner = r + dateWidth
        // 時刻の輪
        ctx.setFillColor(ink.rim.cgColor)
        ctx.addEllipse(in: ring(full - 0.5))
        ctx.addEllipse(in: ring(inner))
        ctx.fillPath(using: .evenOdd)
        ctx.setStrokeColor(ink.rimLine.cgColor)
        ctx.setLineWidth(1)
        ctx.strokeEllipse(in: ring(full - 0.5))
        ctx.strokeEllipse(in: ring(inner))
        for i in 0..<144 {
            let angle = 180 + Double(i) * 2.5
            let dir = CGPoint(x: CGFloat(Astro.sind(angle)), y: -CGFloat(Astro.cosd(angle)))
            let l: CGFloat = i % 6 == 0 ? 6 * k : i % 3 == 0 ? 4.5 * k : 2.5 * k
            ctx.setLineWidth(i % 6 == 0 ? 1.1 : 0.6)
            ctx.move(to: CGPoint(x: dir.x * inner, y: dir.y * inner))
            ctx.addLine(to: CGPoint(x: dir.x * (inner + l), y: dir.y * (inner + l)))
            ctx.strokePath()
            if i % 6 == 0 {
                let h = i / 6
                let dark = h >= 18 || h <= 5
                ringText("\(h)時", angle: angle, radius: inner + hourWidth * 0.62, size: max(8.5, 9.5 * k),
                         color: dark ? ink.text : ink.weak.withAlphaComponent(0.6), bold: dark, ctx)
            }
        }

        // 地平線の下は、うすい紙でおおう
        ctx.saveGState()
        ctx.addEllipse(in: ring(r - 0.4))
        ctx.addPath(horizonPath())
        ctx.setFillColor(ink.cover.cgColor)
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addEllipse(in: ring(r - 0.4))
        ctx.clip()
        drawTown(ctx)
        ctx.addPath(horizonPath())
        ctx.setStrokeColor(ink.horizon.cgColor)
        ctx.setLineWidth(1.4)
        ctx.strokePath()
        ctx.restoreGState()

        // 方角。南は盤のふちに近いので、内がわに置く
        for (name, az) in [("北", 0.0), ("北東", 45.0), ("東", 90.0), ("南東", 135.0), ("南", 180.0), ("南西", 225.0), ("西", 270.0), ("北西", 315.0)] {
            let main = az.truncatingRemainder(dividingBy: 90) == 0
            let edge = horizonPoint(az, 0), zenith = horizonPoint(0, 90)
            let d = CGPoint(x: edge.x - zenith.x, y: edge.y - zenith.y), len = hypot(d.x, d.y)
            let away: CGFloat = (az == 180 ? -20 : az == 135 || az == 225 ? -18 : 13) * k
            let p = CGPoint(x: edge.x + d.x / len * away, y: edge.y + d.y / len * away)
            let t = NSAttributedString(string: name, attributes: [.font: ChartInk.font((main ? 15 : 10) * max(0.8, k), bold: main),
                                                                  .foregroundColor: main ? ink.accent : ink.weak])
            let b = t.size()
            t.draw(at: CGPoint(x: p.x - b.width / 2, y: p.y - b.height / 2))
        }
    }

    /// 地平線にぐるりと並ぶ、雪の町
    private func drawTown(_ ctx: CGContext) {
        var rng = SeededRandom(seed: 42)
        let houses = CGMutablePath(), caps = CGMutablePath(), lamps = CGMutablePath()
        var az = 0.0
        while az < 360 {
            let w = Double.random(in: 2.4...5.5, using: &rng), h = Double.random(in: 1.0...3.0, using: &rng)
            let gable = Int.random(in: 0..<3, using: &rng) == 0
            let a = az, b = min(360, az + w), m = (a + b) / 2
            let top = gable ? h + 1.0 : h
            houses.addLines(between: [horizonPoint(a, -0.2), horizonPoint(a, h), horizonPoint(m, top), horizonPoint(b, h), horizonPoint(b, -0.2)])
            houses.closeSubpath()
            caps.addLines(between: [horizonPoint(a, h - 0.1), horizonPoint(a, h + 0.45), horizonPoint(m, top + 0.45),
                                    horizonPoint(b, h + 0.45), horizonPoint(b, h - 0.1), horizonPoint(m, top - 0.1)])
            caps.closeSubpath()
            if h > 1.5, Int.random(in: 0..<100, using: &rng) < 45 {
                let p = horizonPoint(m, h * 0.55), s = 1.0 * k
                lamps.addRect(CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2))
            }
            az += w + (Int.random(in: 0..<4, using: &rng) == 0 ? 0.8 : 0)
        }
        ctx.setFillColor(ink.town.cgColor)
        ctx.addPath(houses)
        ctx.fillPath()
        ctx.setFillColor(ink.snowCap.cgColor)
        ctx.addPath(caps)
        ctx.fillPath()
        ctx.setFillColor(night ? ink.lamp.cgColor : NSColor.white.cgColor)
        ctx.addPath(lamps)
        ctx.fillPath()
    }

    // MARK: 名前

    private func textLayer(_ s: String, size: CGFloat, color: NSColor, bold: Bool = false) -> CALayer {
        let shadow = NSShadow()
        shadow.shadowColor = ink.sky.withAlphaComponent(0.95)
        shadow.shadowBlurRadius = 2.5
        let t = NSAttributedString(string: s, attributes: [.font: ChartInk.font(size, bold: bold), .foregroundColor: color, .shadow: shadow])
        let b = t.size(), full = CGSize(width: ceil(b.width) + 6, height: ceil(b.height) + 4)
        let l = CALayer()
        l.bounds = CGRect(origin: .zero, size: full)
        l.contentsScale = scale
        l.contents = picture(full) { _ in t.draw(at: CGPoint(x: -b.width / 2, y: -b.height / 2)) }
        return l
    }

    private func makeLabels(_ selected: Selection?) {
        labelItems.forEach { $0.layer.removeFromSuperlayer() }
        labelItems = []
        func add(_ l: CALayer, _ at: Equatorial, _ offset: CGPoint, _ s: Selection) {
            labels.addSublayer(l)
            labelItems.append(Label(layer: l, at: at, offset: offset, selection: s))
        }
        for (i, c) in store.sky.constellations.enumerated() {
            let on = selected == .constellation(i)
            guard on || (guides && (c.rank <= 2 || k > 1.25)) else { continue }
            for at in c.labels where at.dec > limit + 3 {
                add(textLayer(c.short, size: (on ? 13 : c.rank == 1 ? 11 : 9.5) * tk,
                              color: on ? ink.accent : c.rank == 1 ? ink.text : ink.weak, bold: on || c.rank == 1),
                    at, .zero, .constellation(i))
            }
        }
        for (i, s) in store.sky.stars.enumerated() where s.name != nil && s.at.dec > limit {
            let on = selected == .star(i)
            guard on || (guides && (s.mag < 1.4 || s.name == "北極星") && s.at.dec > limit + 2) else { continue }
            let l = textLayer(s.name!, size: (on ? 12 : 8.5) * tk, color: on ? ink.accent : ink.star(s.bv).withAlphaComponent(0.9), bold: on)
            add(l, s.at, CGPoint(x: 0, y: -9 * k - 3), .star(i))
        }
        if case .deepSky(let i) = selected {
            add(textLayer(store.sky.deepSky[i].ja, size: 12 * tk, color: ink.accent, bold: true),
                store.sky.deepSky[i].at, CGPoint(x: 0, y: -11 * k - 3), .deepSky(i))
        }
    }

    /// 重なる名前は、大事なものだけ残す。惑星、一等級の星座、星、ほかの星座の順
    private func hideOverlaps(_ selected: Selection?) {
        var used = bodyLayers.values.map { $0.name.frame.insetBy(dx: 3, dy: 3) }
        func rank(_ l: Label) -> Int {
            if l.selection == selected { return 0 }
            switch l.selection {
            case .constellation(let i): return store.sky.constellations[i].rank == 1 ? 1 : 3
            default: return 2
            }
        }
        for l in labelItems.sorted(by: { rank($0) < rank($1) }) {
            let f = l.layer.frame.insetBy(dx: 3, dy: 3)
            let hidden = rank(l) > 0 && used.contains { $0.intersects(f) }
            l.layer.isHidden = hidden
            if !hidden { used.append(f) }
        }
    }

    /// 選んだものを、だいだい色でなぞる
    private func drawMark(_ selected: Selection?) {
        mark.strokeColor = ink.accent.cgColor
        mark.lineWidth = max(1.4, 1.8 * k)
        switch selected {
        case .constellation(let i): mark.path = linePath(store.sky.constellations[i])
        case .star, .deepSky:
            let p = onDisc(store.position(selected!)), r = 7 * k
            mark.path = CGPath(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2), transform: nil)
        default: mark.path = nil
        }
    }

    // MARK: 太陽・月・惑星

    private func makeBodies() {
        bodies.sublayers?.forEach { $0.removeFromSuperlayer() }
        bodyLayers = [:]
        moonKey = -1
        for b in Body.allCases {
            let r = (b == .sun || b == .moon ? 8 : b == .venus || b == .jupiter ? 4.6 : 3.8) * max(0.85, k)
            let icon = CALayer(), box = CGSize(width: r * 5, height: r * 5)
            icon.bounds = CGRect(origin: .zero, size: box)
            icon.contentsScale = scale
            if b != .moon {
                let color = ink.body(b)
                icon.contents = picture(box) { ctx in
                    if self.night || b == .sun {
                        let glow = CGGradient(colorsSpace: nil, colors: [color.withAlphaComponent(0.55).cgColor, color.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
                        ctx.drawRadialGradient(glow, startCenter: .zero, startRadius: r * 0.6, endCenter: .zero, endRadius: r * 2.3, options: [])
                    }
                    ctx.setFillColor(color.cgColor)
                    ctx.fillEllipse(in: self.ring(r))
                    if !self.night {
                        ctx.setStrokeColor(color.blended(withFraction: 0.5, of: .black)!.cgColor)
                        ctx.setLineWidth(0.8)
                        ctx.strokeEllipse(in: self.ring(r))
                    }
                    if b == .saturn {
                        ctx.rotate(by: 0.35)
                        ctx.setStrokeColor(color.blended(withFraction: self.night ? 0 : 0.4, of: .black)!.cgColor)
                        ctx.setLineWidth(1)
                        ctx.strokeEllipse(in: CGRect(x: -r * 1.9, y: -r * 0.6, width: r * 3.8, height: r * 1.2))
                    }
                }
            }
            let name = textLayer(b.rawValue, size: 10 * tk, color: night ? ink.body(b) : ink.body(b).blended(withFraction: 0.45, of: .black)!, bold: true)
            bodies.addSublayer(icon)
            bodies.addSublayer(name)
            bodyLayers[b] = (icon, name)
        }
    }

    private func placeBodies(_ selected: Selection?) {
        for (b, l) in bodyLayers {
            let e = Astro.position(b, store.date)
            let p = onScreen(e)
            l.icon.position = p
            l.name.position = CGPoint(x: p.x.rounded(), y: (p.y - (b == .sun || b == .moon ? 16 : 12) * max(0.85, k)).rounded())
            l.icon.borderWidth = selected == .body(b) ? 1.5 : 0
            l.icon.borderColor = ink.accent.cgColor
            l.icon.cornerRadius = l.icon.bounds.width / 2
        }
        guard let moon = bodyLayers[.moon]?.icon else { return }
        let phase = Astro.moonPhase(store.date), key = Int(phase / 3)
        if key != moonKey {
            moonKey = key
            moon.contents = picture(moon.bounds.size) { self.drawMoon($0, lit: (1 - Astro.cosd(phase)) / 2, r: 8 * max(0.85, self.k)) }
        }
        // 明るい側を、太陽のある向きへ
        let m = Astro.unit(Astro.position(.moon, store.date)), s = Astro.unit(Astro.position(.sun, store.date))
        let q = m + (s - m) * 0.02
        let toward = Equatorial(ra: Astro.wrap(atan2(q.y, q.x) * 180 / .pi), dec: atan2(q.z, (q.x * q.x + q.y * q.y).squareRoot()) * 180 / .pi)
        let a = onScreen(Astro.position(.moon, store.date)), t = onScreen(toward)
        moon.transform = CATransform3DMakeRotation(atan2(t.y - a.y, t.x - a.x), 0, 0, 1)
    }

    /// 右がわが明るい月
    private func drawMoon(_ ctx: CGContext, lit: Double, r: CGFloat) {
        let color = ink.body(.moon)
        if night {
            let glow = CGGradient(colorsSpace: nil, colors: [color.withAlphaComponent(0.4 * lit).cgColor, color.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(glow, startCenter: .zero, startRadius: r * 0.8, endCenter: .zero, endRadius: r * 2.4, options: [])
        }
        ctx.setFillColor((night ? NSColor(srgbRed: 0.22, green: 0.26, blue: 0.37, alpha: 1) : NSColor(srgbRed: 0.50, green: 0.55, blue: 0.65, alpha: 1)).cgColor)
        ctx.fillEllipse(in: ring(r))
        // 右の半円と、欠けぎわの半分の楕円
        let bulge = CGFloat(1 - 2 * lit) * r
        let path = CGMutablePath()
        for i in 0...24 {
            let a = CGFloat(-90 + Double(i) * 7.5) * .pi / 180
            let p = CGPoint(x: cos(a) * r, y: sin(a) * r)
            i == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        for i in 0...24 {
            let a = CGFloat(90 - Double(i) * 7.5) * .pi / 180
            path.addLine(to: CGPoint(x: cos(a) * bulge, y: sin(a) * r))
        }
        path.closeSubpath()
        ctx.setFillColor(color.cgColor)
        ctx.addPath(path)
        ctx.fillPath()
        if !night {
            ctx.setStrokeColor(NSColor(srgbRed: 0.35, green: 0.40, blue: 0.52, alpha: 1).cgColor)
            ctx.setLineWidth(0.8)
            ctx.strokeEllipse(in: ring(r))
        }
    }

    // MARK: またたき

    /// 夜は、明るい星がゆっくりまたたく
    private func makeTwinkles() {
        twinkles.sublayers?.forEach { $0.removeFromSuperlayer() }
        guard night, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        for s in store.sky.stars where s.mag < 1.7 && s.at.dec > limit {
            let r = ChartInk.radius(s.mag) * k * 4.2, l = CALayer()
            l.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2)
            l.position = onDisc(s.at)
            l.contentsScale = scale
            let color = ink.star(s.bv)
            l.contents = picture(r * 2) { ctx in
                let g = CGGradient(colorsSpace: nil, colors: [color.withAlphaComponent(0.6).cgColor, color.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
                ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: r, options: [])
            }
            l.opacity = 0.1
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = 0.05
            a.toValue = 0.85
            a.duration = .random(in: 1.6...3.4)
            a.timeOffset = .random(in: 0...3)
            a.autoreverses = true
            a.repeatCount = .infinity
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            // なめらかさはいらないので、描く回数をおさえる
            a.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 15, preferred: 12)
            l.add(a, forKey: "twinkle")
            twinkles.addSublayer(l)
        }
    }

    // MARK: さわる

    private enum Grab { case sky, dates }
    private var grab: Grab = .sky
    private var downAt = CGPoint.zero
    private var lastAngle: CGFloat = 0
    private var turned = 0.0
    private var dateAtGrab = Date()
    private var moved = false

    private func angle(_ p: CGPoint) -> CGFloat { atan2(p.y - center.y, p.x - center.x) }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        downAt = convert(event.locationInWindow, from: nil)
        lastAngle = angle(downAt)
        turned = 0
        moved = false
        dateAtGrab = store.date
        grab = hypot(downAt.x - center.x, downAt.y - center.y) > skyR ? .dates : .sky
    }

    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if !moved {
            guard hypot(p.x - downAt.x, p.y - downAt.y) > 4 else { return }
            moved = true
            store.stopFlow()
            NSCursor.closedHand.set()
        }
        var d = angle(p) - lastAngle
        if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }
        lastAngle = angle(p)
        turned += Double(d) * 180 / .pi
        // 星の面を回すと時刻が、ふちの輪を回すと日付が変わる
        switch grab {
        case .sky: store.set(dateAtGrab.addingTimeInterval(turned / 360 * 86164))
        case .dates: store.set(dateAtGrab.addingTimeInterval((turned / 360 * 365.2422).rounded() * 86400))
        }
    }

    override func mouseUp(with event: NSEvent) {
        if moved { NSCursor.arrow.set(); return }
        store.selection = hit(downAt)
    }

    override func scrollWheel(with event: NSEvent) {
        let d = Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 60 : 600)
        guard d != 0 else { return }
        store.stopFlow()
        store.set(store.date.addingTimeInterval(d))
    }

    private func hit(_ p: CGPoint) -> Selection? {
        guard hypot(p.x - center.x, p.y - center.y) < skyR else { return store.selection }
        func far(_ e: Equatorial) -> CGFloat { let q = onScreen(e); return hypot(q.x - p.x, q.y - p.y) }
        if let b = Body.allCases.map({ ($0, far(Astro.position($0, store.date))) }).min(by: { $0.1 < $1.1 }), b.1 < 11 * max(1, k) { return .body(b.0) }
        // 名前そのものを押したとき
        if let l = labelItems.last(where: { !$0.layer.isHidden && $0.layer.frame.insetBy(dx: 1, dy: 1).contains(p) }) { return l.selection }
        if let s = store.sky.deepSky.indices.map({ ($0, far(store.sky.deepSky[$0].at)) }).min(by: { $0.1 < $1.1 }), s.1 < 6 * max(1, k) { return .deepSky(s.0) }
        if let s = store.sky.stars.indices.filter({ store.sky.stars[$0].name != nil }).map({ ($0, far(store.sky.stars[$0].at)) })
            .min(by: { $0.1 < $1.1 }), s.1 < 6 * max(1, k) { return .star(s.0) }
        // いちばん近い星座線
        var best: (Int, CGFloat)?
        for (i, c) in store.sky.constellations.enumerated() {
            for l in c.lines {
                let q = l.map(onScreen)
                for j in 1..<max(1, q.count) {
                    let d = distance(p, q[j - 1], q[j])
                    if d < best?.1 ?? .infinity { best = (i, d) }
                }
            }
        }
        if let best, best.1 < 18 * max(1, k) { return .constellation(best.0) }
        return nil
    }

    private func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let d = CGPoint(x: b.x - a.x, y: b.y - a.y), l = d.x * d.x + d.y * d.y
        let t = l == 0 ? 0 : max(0, min(1, ((p.x - a.x) * d.x + (p.y - a.y) * d.y) / l))
        return hypot(p.x - a.x - d.x * t, p.y - a.y - d.y * t)
    }
}

// 星座早見盤に、雪の結晶の北極星と北斗七星があるアプリアイコン (1024x1024 PNG) を描く。
// 使い方: swift Tools/make_icon.swift <出力先.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }
let blue = rgb(0.40, 0.50, 0.66)

// 背景：上は白、下はほんのり青い雪の日の空
let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: [rgb(1, 1, 1), rgb(0.86, 0.90, 0.96)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: size), end: .zero, options: [])

// 小さな雪の粒
var seed: UInt64 = 7
func rnd() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
}
ctx.setFillColor(rgb(0.62, 0.68, 0.78, 0.35))
for _ in 0..<30 {
    let x = rnd() * size, y = rnd() * size, r = 6 + rnd() * 10
    if hypot(x - size / 2, y - size / 2) < 560 { continue }
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

// 早見盤：白いふちと目もり、紺の空
let c = CGPoint(x: size / 2, y: size / 2)
func disc(_ r: CGFloat) -> CGRect { CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2) }
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 36, color: rgb(0.25, 0.33, 0.48, 0.32))
ctx.setFillColor(rgb(0.97, 0.98, 1))
ctx.fillEllipse(in: disc(405))
ctx.restoreGState()
ctx.setStrokeColor(blue)
ctx.setLineCap(.round)
for i in 0..<48 {
    let a = CGFloat(i) * .pi / 24, long = i % 4 == 0
    ctx.setLineWidth(long ? 13 : 7)
    ctx.move(to: CGPoint(x: c.x + cos(a) * 386, y: c.y + sin(a) * 386))
    ctx.addLine(to: CGPoint(x: c.x + cos(a) * (long ? 352 : 368), y: c.y + sin(a) * (long ? 352 : 368)))
    ctx.strokePath()
}
ctx.saveGState()
ctx.addEllipse(in: disc(330))
ctx.clip()
let sky = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(0.07, 0.10, 0.21), rgb(0.20, 0.26, 0.44)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: c.y + 330), end: CGPoint(x: 0, y: c.y - 330), options: [])
for _ in 0..<70 {
    let x = rnd() * size, y = rnd() * size, r = 2.5 + rnd() * 4
    ctx.setFillColor(rgb(0.85, 0.90, 1, 0.55))
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}
// 北斗七星
let dipper = [(292, 420), (386, 452), (462, 420), (548, 400), (584, 310), (722, 330), (716, 444)].map { CGPoint(x: $0.0, y: $0.1) }
ctx.setStrokeColor(rgb(0.62, 0.73, 0.95, 0.75))
ctx.setLineWidth(9)
ctx.setLineJoin(.round)
ctx.addLines(between: dipper + [dipper[3]])
ctx.strokePath()
for p in dipper {
    ctx.setFillColor(rgb(1, 0.95, 0.80))
    ctx.fillEllipse(in: CGRect(x: p.x - 20, y: p.y - 20, width: 40, height: 40))
}
// 雪の結晶の北極星
let pole = CGPoint(x: 560, y: 665), R: CGFloat = 92
ctx.setStrokeColor(rgb(1, 1, 1))
ctx.setLineWidth(15)
for i in 0..<6 {
    let a = CGFloat(i) * .pi / 3 + .pi / 2
    ctx.move(to: pole)
    ctx.addLine(to: CGPoint(x: pole.x + cos(a) * R, y: pole.y + sin(a) * R))
    let base = CGPoint(x: pole.x + cos(a) * R * 0.6, y: pole.y + sin(a) * R * 0.6)
    for side in [-1.0, 1.0] as [CGFloat] {
        ctx.move(to: base)
        ctx.addLine(to: CGPoint(x: base.x + cos(a + side * .pi / 3) * R * 0.28, y: base.y + sin(a + side * .pi / 3) * R * 0.28))
    }
}
ctx.strokePath()
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")

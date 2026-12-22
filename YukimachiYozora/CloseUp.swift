import SwiftUI

/// 選んだ星座の拡大図。北が上、東が左
struct CloseUp: View {
    let constellation: Constellation
    let night: Bool

    var body: some View {
        let ink = ChartInk(night: night)
        Canvas { ctx, size in
            let pts = constellation.lines.flatMap { $0 }
            guard !pts.isEmpty else { return }
            var sum = SIMD3<Double>.zero
            for p in pts { sum += Astro.unit(p) }
            let dec = atan2(sum.z, (sum.x * sum.x + sum.y * sum.y).squareRoot()) * 180 / .pi
            let mid = Equatorial(ra: atan2(sum.y, sum.x) * 180 / .pi, dec: dec)

            /// 平射図法。中心のうら側は nil
            func flat(_ e: Equatorial) -> CGPoint? {
                let d = e.ra - mid.ra
                let c = Astro.sind(mid.dec) * Astro.sind(e.dec) + Astro.cosd(mid.dec) * Astro.cosd(e.dec) * Astro.cosd(d)
                guard c > -0.2 else { return nil }
                let q = 2 / (1 + c)
                return CGPoint(x: -q * Astro.cosd(e.dec) * Astro.sind(d),
                               y: -q * (Astro.cosd(mid.dec) * Astro.sind(e.dec) - Astro.sind(mid.dec) * Astro.cosd(e.dec) * Astro.cosd(d)))
            }
            let all = pts.compactMap(flat)
            let (x0, x1) = (all.map(\.x).min()!, all.map(\.x).max()!), (y0, y1) = (all.map(\.y).min()!, all.map(\.y).max()!)
            let zoom = min((size.width - 34) / max(x1 - x0, 0.09), (size.height - 40) / max(y1 - y0, 0.09))
            func at(_ e: Equatorial) -> CGPoint? {
                flat(e).map { CGPoint(x: size.width / 2 + ($0.x - (x0 + x1) / 2) * zoom, y: size.height / 2 + ($0.y - (y0 + y1) / 2) * zoom) }
            }

            var lines = Path()
            for l in constellation.lines { lines.addLines(l.compactMap(at)) }
            ctx.stroke(lines, with: .color(Color(nsColor: ink.accent).opacity(0.75)), lineWidth: 1.2)

            let box = CGRect(origin: .zero, size: size).insetBy(dx: -4, dy: -4)
            var names: [(String, CGPoint)] = []
            for s in SkyData.shared.stars.reversed() {
                guard let p = at(s.at), box.contains(p) else { continue }
                let r = max(0.5, ChartInk.radius(s.mag) * 1.15)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(Color(nsColor: ink.star(s.bv)).opacity(s.mag > 4.5 ? 0.55 : 1)))
                if let n = s.name, s.constellation == constellation.id { names.append((n, p)) }
            }
            // 明るい星から順に、重ならないところへ名前を書く
            var used: [CGRect] = []
            for (n, p) in names.reversed() {
                let t = ctx.resolve(Text(n).font(.custom("Hiragino Mincho ProN", size: 9)).foregroundColor(Color(nsColor: ink.text)))
                let b = t.measure(in: size)
                let x = min(max(p.x, b.width / 2 + 3), size.width - b.width / 2 - 3)
                let r = CGRect(x: x - b.width / 2, y: p.y + 5, width: b.width, height: b.height)
                if used.contains(where: { $0.intersects(r) }) || r.maxY > size.height { continue }
                used.append(r)
                ctx.draw(t, in: r)
            }
        }
        .background(Color(nsColor: ink.sky))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(nsColor: ink.rimLine), lineWidth: 0.8))
        .accessibilityLabel("\(constellation.ja)の拡大図")
    }
}

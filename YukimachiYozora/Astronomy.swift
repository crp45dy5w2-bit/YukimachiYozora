import Foundation

/// 星の位置の計算。角度はすべて度。赤道座標は J2000。
enum Astro {
    static func sind(_ d: Double) -> Double { sin(d * .pi / 180) }
    static func cosd(_ d: Double) -> Double { cos(d * .pi / 180) }
    static func wrap(_ d: Double) -> Double { let r = d.truncatingRemainder(dividingBy: 360); return r < 0 ? r + 360 : r }

    static func julianDay(_ date: Date) -> Double { date.timeIntervalSince1970 / 86400 + 2440587.5 }
    private static func centuries(_ date: Date) -> Double { (julianDay(date) - 2451545) / 36525 }

    /// 地方恒星時：いま真南にある星の赤経
    static func siderealTime(_ date: Date, longitude: Double) -> Double {
        wrap(280.46061837 + 360.98564736629 * (julianDay(date) - 2451545) + longitude)
    }

    /// 高さと方角（北0・東90・南180・西270）
    static func horizontal(_ e: Equatorial, lst: Double, latitude: Double) -> (altitude: Double, azimuth: Double) {
        let h = lst - e.ra
        let s = sind(latitude) * sind(e.dec) + cosd(latitude) * cosd(e.dec) * cosd(h)
        let y = -cosd(e.dec) * sind(h)
        let x = sind(e.dec) * cosd(latitude) - cosd(e.dec) * sind(latitude) * cosd(h)
        return (asin(min(1, max(-1, s))) * 180 / .pi, wrap(atan2(y, x) * 180 / .pi))
    }

    /// 高さと方角から、時角と赤緯へ（地平線の形を描くため）
    static func hourAngle(altitude a: Double, azimuth z: Double, latitude: Double) -> (hour: Double, dec: Double) {
        let s = sind(latitude) * sind(a) + cosd(latitude) * cosd(a) * cosd(z)
        let y = -sind(z) * cosd(a)
        let x = sind(a) * cosd(latitude) - cosd(a) * cosd(z) * sind(latitude)
        return (atan2(y, x) * 180 / .pi, asin(min(1, max(-1, s))) * 180 / .pi)
    }

    // MARK: 太陽と惑星（JPL の近似軌道要素、1800〜2050年）

    private struct Orbit { let a, e, i, l, w, o: (Double, Double) }
    private static let earth = Orbit(a: (1.00000261, 0.00000562), e: (0.01671123, -0.00004392), i: (-0.00001531, -0.01294668),
                                     l: (100.46457166, 35999.37244981), w: (102.93768193, 0.32327364), o: (0, 0))
    private static let orbits: [Body: Orbit] = [
        .mercury: Orbit(a: (0.38709927, 0.00000037), e: (0.20563593, 0.00001906), i: (7.00497902, -0.00594749),
                        l: (252.25032350, 149472.67411175), w: (77.45779628, 0.16047689), o: (48.33076593, -0.12534081)),
        .venus: Orbit(a: (0.72333566, 0.00000390), e: (0.00677672, -0.00004107), i: (3.39467605, -0.00078890),
                      l: (181.97909950, 58517.81538729), w: (131.60246718, 0.00268329), o: (76.67984255, -0.27769418)),
        .mars: Orbit(a: (1.52371034, 0.00001847), e: (0.09339410, 0.00007882), i: (1.84969142, -0.00813131),
                     l: (-4.55343205, 19140.30268499), w: (-23.94362959, 0.44441088), o: (49.55953891, -0.29257343)),
        .jupiter: Orbit(a: (5.20288700, -0.00011607), e: (0.04838624, -0.00013253), i: (1.30439695, -0.00183714),
                        l: (34.39644051, 3034.74612775), w: (14.72847983, 0.21252668), o: (100.47390909, 0.20469106)),
        .saturn: Orbit(a: (9.53667594, -0.00125060), e: (0.05386179, -0.00050991), i: (2.48599187, 0.00193609),
                       l: (49.95424423, 1222.49362201), w: (92.59887831, -0.41897216), o: (113.66242448, -0.28867794)),
    ]

    /// 太陽から見た位置（黄道座標、天文単位）
    private static func heliocentric(_ q: Orbit, _ t: Double) -> (Double, Double, Double) {
        func at(_ v: (Double, Double)) -> Double { v.0 + v.1 * t }
        let e = at(q.e), a = at(q.a), i = at(q.i), o = at(q.o)
        let peri = at(q.w) - o
        let m = wrap(at(q.l) - at(q.w)) * .pi / 180
        var ecc = m + e * sin(m)
        for _ in 0..<8 { ecc -= (ecc - e * sin(ecc) - m) / (1 - e * cos(ecc)) }
        let x = a * (cos(ecc) - e), y = a * (1 - e * e).squareRoot() * sin(ecc)
        let (cw, sw, co, so, ci, si) = (cosd(peri), sind(peri), cosd(o), sind(o), cosd(i), sind(i))
        return ((cw * co - sw * so * ci) * x + (-sw * co - cw * so * ci) * y,
                (cw * so + sw * co * ci) * x + (-sw * so + cw * co * ci) * y,
                sw * si * x + cw * si * y)
    }

    private static func equatorial(x: Double, y: Double, z: Double) -> Equatorial {
        let eps = 23.43928
        let ye = y * cosd(eps) - z * sind(eps), ze = y * sind(eps) + z * cosd(eps)
        return Equatorial(ra: wrap(atan2(ye, x) * 180 / .pi), dec: atan2(ze, (x * x + ye * ye).squareRoot()) * 180 / .pi)
    }

    static func position(_ body: Body, _ date: Date) -> Equatorial {
        let t = centuries(date)
        if body == .moon { return moon(t) }
        let e = heliocentric(earth, t)
        guard let q = orbits[body] else { return equatorial(x: -e.0, y: -e.1, z: -e.2) }
        // 光が届くまでのあいだに惑星が動くぶんも見こむ
        var p = heliocentric(q, t)
        let far = ((p.0 - e.0) * (p.0 - e.0) + (p.1 - e.1) * (p.1 - e.1) + (p.2 - e.2) * (p.2 - e.2)).squareRoot()
        p = heliocentric(q, t - far * 0.0057755 / 36525)
        return equatorial(x: p.0 - e.0, y: p.1 - e.1, z: p.2 - e.2)
    }

    /// 月（Meeus の式の、大きな項だけ）
    private static func moon(_ t: Double) -> Equatorial {
        let l = 218.3164477 + 481267.88123421 * t
        let d = 297.8501921 + 445267.1114034 * t
        let m = 357.5291092 + 35999.0502909 * t
        let n = 134.9633964 + 477198.8675055 * t
        let f = 93.2720950 + 483202.0175233 * t
        var lon = l
        let lonTerms: [(Double, Double)] = [
            (6.288774, n), (1.274027, 2 * d - n), (0.658314, 2 * d), (0.213618, 2 * n), (-0.185116, m),
            (-0.114332, 2 * f), (0.058793, 2 * d - 2 * n), (0.057066, 2 * d - m - n), (0.053322, 2 * d + n),
            (0.045758, 2 * d - m), (-0.040923, m - n), (-0.034720, d), (-0.030383, m + n), (0.015327, 2 * d - 2 * f),
        ]
        for (k, a) in lonTerms { lon += k * sind(a) }
        var lat = 0.0
        let latTerms: [(Double, Double)] = [
            (5.128122, f), (0.280602, n + f), (0.277693, n - f), (0.173237, 2 * d - f), (0.055413, 2 * d - n + f),
            (0.046271, 2 * d - n - f), (0.032573, 2 * d + f), (0.017198, 2 * n + f),
        ]
        for (k, a) in latTerms { lat += k * sind(a) }
        lon -= 1.39697 * t   // その日の春分点から J2000 へ
        return equatorial(x: cosd(lat) * cosd(lon), y: cosd(lat) * sind(lon), z: sind(lat))
    }

    private static func eclipticLongitude(_ e: Equatorial) -> Double {
        let eps = 23.43928
        return wrap(atan2(sind(e.ra) * cosd(eps) + tan(e.dec * .pi / 180) * sind(eps), cosd(e.ra)) * 180 / .pi)
    }

    /// 太陽と月の黄経の差（0 = 新月、180 = 満月）
    static func moonPhase(_ date: Date) -> Double {
        wrap(eclipticLongitude(position(.moon, date)) - eclipticLongitude(position(.sun, date)))
    }

    /// 月齢：直前の新月からの日数
    static func moonAge(_ date: Date) -> Double {
        var age = moonPhase(date) / 360 * 29.530589
        for _ in 0..<4 {
            var off = moonPhase(date.addingTimeInterval(-age * 86400))
            if off > 180 { off -= 360 }
            age += off / 360 * 29.530589
        }
        return max(0, age)
    }

    static func unit(_ e: Equatorial) -> SIMD3<Double> {
        SIMD3(cosd(e.dec) * cosd(e.ra), cosd(e.dec) * sind(e.ra), sind(e.dec))
    }
}

struct Equatorial: Equatable {
    var ra: Double
    var dec: Double
}

enum Body: String, CaseIterable {
    case sun = "太陽", moon = "月", mercury = "水星", venus = "金星", mars = "火星", jupiter = "木星", saturn = "土星"

    var note: String {
        switch self {
        case .sun: "昼の主役。星座の中を一年かけてひとまわりしている。太陽のいる星座は、昼の空にあるので見えない。"
        case .moon: "およそ27日で空をひとまわりする。毎日同じ時刻に見ると、少しずつ東へ動いていく。"
        case .mercury: "太陽のすぐそばを回る小さな惑星。夕方か明け方の低い空に、少しのあいだだけ見える。"
        case .venus: "とても明るい惑星。夕方の西の空なら宵の明星、明け方の東の空なら明けの明星と呼ばれる。"
        case .mars: "赤い惑星。およそ2年2か月ごとに地球に近づいて、とても明るくなる。"
        case .jupiter: "いちばん大きな惑星。落ち着いた明るい光で、双眼鏡なら四つの大きな月も見える。"
        case .saturn: "輪のある惑星。肉眼では、少し黄色い静かな星に見える。輪は小さな望遠鏡で見える。"
        }
    }
}

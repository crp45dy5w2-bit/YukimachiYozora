import SwiftUI

struct Place: Hashable {
    let name: String
    let latitude: Double
    let longitude: Double

    static let all = [
        Place(name: "札幌", latitude: 43.06, longitude: 141.35), Place(name: "青森", latitude: 40.82, longitude: 140.74),
        Place(name: "仙台", latitude: 38.27, longitude: 140.87), Place(name: "新潟", latitude: 37.92, longitude: 139.04),
        Place(name: "東京", latitude: 35.68, longitude: 139.69), Place(name: "名古屋", latitude: 35.18, longitude: 136.91),
        Place(name: "大阪", latitude: 34.69, longitude: 135.50), Place(name: "広島", latitude: 34.39, longitude: 132.46),
        Place(name: "福岡", latitude: 33.59, longitude: 130.40), Place(name: "鹿児島", latitude: 31.60, longitude: 130.56),
        Place(name: "那覇", latitude: 26.21, longitude: 127.68),
    ]
}

enum Selection: Hashable {
    case constellation(Int), body(Body), deepSky(Int), star(Int)
}

struct Shower {
    let name: String
    let month: Int
    let day: Int

    static let all = [
        Shower(name: "しぶんぎ座流星群", month: 1, day: 4),
        Shower(name: "こと座流星群", month: 4, day: 22),
        Shower(name: "みずがめ座エータ流星群", month: 5, day: 6),
        Shower(name: "ペルセウス座流星群", month: 8, day: 13),
        Shower(name: "オリオン座流星群", month: 10, day: 21),
        Shower(name: "しし座流星群", month: 11, day: 17),
        Shower(name: "ふたご座流星群", month: 12, day: 14),
        Shower(name: "こぐま座流星群", month: 12, day: 22),
    ]
}

/// 盤がいま指している時刻と場所、選んでいるもの
@MainActor
final class SkyStore: ObservableObject {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        c.locale = Locale(identifier: "ja_JP")
        return c
    }()
    let sky = SkyData.shared

    @Published private(set) var date = Date()
    /// いまの時刻に合わせて動いているか
    @Published private(set) var live = true
    @Published private(set) var flowing = false
    /// 選んでいるもの。新しく選ぶと、小さな鈴が鳴る
    @Published var selection: Selection? {
        didSet { if selection != nil && selection != oldValue { Bell.shared.chime() } }
    }
    @Published var place: Place { didSet { UserDefaults.standard.set(place.name, forKey: "place") } }

    private var clock: Timer?
    private var flow: Timer?

    init() {
        let saved = UserDefaults.standard.string(forKey: "place") ?? "東京"
        place = Place.all.first { $0.name == saved } ?? Place.all[4]
        let t = Timer(timeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if let self, self.live { self.date = Date() } }
        }
        t.tolerance = 2
        RunLoop.main.add(t, forMode: .common)
        clock = t
    }

    // MARK: 時刻

    /// 軌道の式が合う範囲（1900〜2050年）におさめる
    func set(_ d: Date) {
        live = false
        date = min(max(d, Date(timeIntervalSince1970: -2_208_988_800)), Date(timeIntervalSince1970: 2_524_600_000))
    }

    func now() {
        stopFlow()
        live = true
        date = Date()
    }

    /// その日の夜8時
    func tonight() {
        stopFlow()
        set(Self.calendar.date(bySettingHour: 20, minute: 0, second: 0, of: date) ?? date)
    }

    /// ひと晩を1分ほどで流す
    func toggleFlow() {
        if flowing { stopFlow(); return }
        flowing = true
        let t = Timer(timeInterval: 1 / 24, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if let self { self.set(self.date.addingTimeInterval(720 / 24)) } }
        }
        RunLoop.main.add(t, forMode: .common)
        flow = t
    }

    func stopFlow() {
        flow?.invalidate()
        flow = nil
        flowing = false
    }

    // MARK: 空のようす

    var lst: Double { Astro.siderealTime(date, longitude: place.longitude) }

    func altitude(_ e: Equatorial) -> Double { Astro.horizontal(e, lst: lst, latitude: place.latitude).altitude }

    var sunAltitude: Double { altitude(Astro.position(.sun, date)) }

    var skyNote: String {
        switch sunAltitude {
        case (-0.8)...: "いまは昼の空。星は太陽の光にかくれています"
        case (-6)...: "日が沈んだあと、または昇る前の明るい空です"
        case (-12)...: "明るい星が見える、うす暗い空です"
        case (-18)...: "もう少しで、まっ暗な空です"
        default: "まっ暗な夜空です"
        }
    }

    /// 前後2日以内に活動のいちばん盛んな流星群
    var shower: Shower? {
        let c = Self.calendar
        let year = c.component(.year, from: date)
        return Shower.all.first { s in
            guard let peak = c.date(from: DateComponents(year: year, month: s.month, day: s.day, hour: 12)) else { return false }
            return abs(peak.timeIntervalSince(date)) < 2 * 86400
        }
    }

    func position(_ s: Selection) -> Equatorial {
        switch s {
        case .constellation(let i): sky.constellations[i].labels[0]
        case .body(let b): Astro.position(b, date)
        case .deepSky(let i): sky.deepSky[i].at
        case .star(let i): sky.stars[i].at
        }
    }

    func name(_ s: Selection) -> String {
        switch s {
        case .constellation(let i): sky.constellations[i].ja
        case .body(let b): b.rawValue
        case .deepSky(let i): sky.deepSky[i].ja
        case .star(let i): sky.stars[i].name ?? ""
        }
    }

    /// 「南東の空、高さ 43°」
    func whereabouts(_ s: Selection) -> String {
        let e = position(s)
        let h = Astro.horizontal(e, lst: lst, latitude: place.latitude)
        if h.altitude > 75 { return "ほぼ頭の真上" }
        if h.altitude > 0 {
            let names = ["北", "北東", "東", "南東", "南", "南西", "西", "北西"]
            return "\(names[Int((h.azimuth / 45).rounded()) % 8])の空、高さ \(Int(h.altitude.rounded()))°"
        }
        if 90 - abs(place.latitude - e.dec) < 0 { return "\(place.name)では、まんなかが地平線の上に出ません" }
        return "いまは地平線の下"
    }

    /// 夜8時に真南へ来るころ。「2月上旬」
    func season(_ e: Equatorial) -> String {
        let c = Self.calendar
        let year = c.component(.year, from: date)
        guard let start = c.date(from: DateComponents(year: year, month: 1, day: 1, hour: 20)) else { return "" }
        let days = Astro.wrap(e.ra - Astro.siderealTime(start, longitude: place.longitude)) / 0.98564736629
        let d = c.dateComponents([.month, .day], from: start.addingTimeInterval(min(days, 364) * 86400))
        let part = (d.day ?? 1) <= 10 ? "上旬" : (d.day ?? 1) <= 20 ? "中旬" : "下旬"
        return "\(d.month ?? 1)月\(part)"
    }

    /// 星座線の点のうち、地平線の上にある割合
    func visibleShare(_ c: Constellation) -> Double {
        let pts = c.lines.flatMap { $0 }
        guard !pts.isEmpty else { return altitude(c.labels[0]) > 0 ? 1 : 0 }
        return Double(pts.filter { altitude($0) > 0 }.count) / Double(pts.count)
    }

    /// いまの見どころ。高いところにある有名な星座と、出ている惑星
    var highlights: [Selection] {
        let bodies = Body.allCases.filter { $0 != .sun && altitude(Astro.position($0, date)) > 3 }.map(Selection.body)
        let cons = sky.constellations.indices
            .filter { sky.constellations[$0].rank == 1 }
            .map { ($0, altitude(sky.constellations[$0].labels[0])) }
            .filter { $0.1 > 25 }.sorted { $0.1 > $1.1 }.prefix(6)
            .map { Selection.constellation($0.0) }
        return bodies + cons
    }
}

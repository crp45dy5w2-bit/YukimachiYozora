import Foundation

struct Star {
    let at: Equatorial
    let mag: Double
    /// 色（小さいほど青白く、大きいほど赤い）
    let bv: Double
    let name: String?
    let constellation: String?
}

struct Constellation {
    let id: String
    let ja: String
    let latin: String
    let rank: Int
    let story: String
    let labels: [Equatorial]
    let lines: [[Equatorial]]
    var short: String { ja.hasSuffix("座") ? String(ja.dropLast()) : ja }
}

struct DeepSky {
    let ja: String
    let code: String
    let kind: String
    let note: String
    let at: Equatorial
}

/// アプリに入っている星のデータ
struct SkyData {
    let stars: [Star]
    let constellations: [Constellation]
    let deepSky: [DeepSky]
    /// 天の川の濃さごとの輪郭。天の北極を中心にした平面の点（単位は度）
    let milky: [[[CGPoint]]]

    static let shared = SkyData()

    private init() {
        guard let url = Bundle.main.url(forResource: "Sky", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { fatalError("Sky.json が読めない") }
        func eq(_ v: Any?) -> Equatorial {
            let p = v as? [Double] ?? [0, 0]
            return Equatorial(ra: p[0], dec: p[1])
        }
        stars = (root["stars"] as? [[Any]] ?? []).map { s in
            func num(_ i: Int) -> Double { (s[i] as? NSNumber)?.doubleValue ?? 0 }
            return Star(at: Equatorial(ra: num(0), dec: num(1)), mag: num(2), bv: num(3),
                        name: s.count > 4 ? s[4] as? String : nil, constellation: s.count > 5 ? s[5] as? String : nil)
        }
        constellations = (root["constellations"] as? [[String: Any]] ?? []).map { c in
            Constellation(id: c["id"] as? String ?? "", ja: c["ja"] as? String ?? "", latin: c["la"] as? String ?? "",
                          rank: c["rank"] as? Int ?? 3, story: c["story"] as? String ?? "",
                          labels: (c["labels"] as? [Any] ?? []).map(eq),
                          lines: (c["lines"] as? [[Any]] ?? []).map { $0.map(eq) })
        }
        deepSky = (root["dso"] as? [[String: Any]] ?? []).map { d in
            DeepSky(ja: d["ja"] as? String ?? "", code: d["code"] as? String ?? "", kind: d["kind"] as? String ?? "",
                    note: d["note"] as? String ?? "", at: eq(d["at"]))
        }
        milky = (root["milky"] as? [[[[Double]]]] ?? []).map { $0.map { $0.map { CGPoint(x: $0[0], y: $0[1]) } } }
    }
}

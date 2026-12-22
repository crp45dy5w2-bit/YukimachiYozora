#!/usr/bin/env python3
"""星のデータをアプリ用に小さくまとめて YukimachiYozora/Sky.json を作る。

使い方: python3 Tools/make_sky.py <d3-celestial の data フォルダ>
もとのデータ: https://github.com/ofrohn/d3-celestial （BSD 3-Clause, Olaf Frohn）
"""
import json, math, os, sys

src = sys.argv[1]
here = os.path.dirname(os.path.abspath(__file__))
load = lambda n: json.load(open(os.path.join(src, n), encoding="utf-8"))
ra = lambda x: round(x % 360, 3)

# 円盤と拡大図に名前を出す星（HIP番号）
NAMES = {
    32349: "シリウス", 30438: "カノープス", 69673: "アルクトゥルス", 71683: "リギル・ケンタウルス", 91262: "ベガ",
    24608: "カペラ", 24436: "リゲル", 37279: "プロキオン", 7588: "アケルナル", 27989: "ベテルギウス",
    68702: "ハダル", 97649: "アルタイル", 60718: "アクルックス", 21421: "アルデバラン", 65474: "スピカ",
    80763: "アンタレス", 37826: "ポルックス", 113368: "フォーマルハウト", 62434: "ミモザ", 102098: "デネブ",
    49669: "レグルス", 33579: "アダラ", 36850: "カストル", 61084: "ガクルックス", 85927: "シャウラ",
    25336: "ベラトリックス", 25428: "エルナト", 26311: "アルニラム", 109268: "アルナイル", 26727: "アルニタク",
    62956: "アリオト", 15863: "ミルファク", 90185: "カウス・アウストラリス", 54061: "ドゥーベ", 34444: "ウェズン",
    67301: "アルカイド", 28360: "メンカリナン", 31681: "アルヘナ", 100751: "ピーコック", 11767: "北極星",
    30324: "ミルザム", 46390: "アルファルド", 9884: "ハマル", 50583: "アルギエバ", 3419: "ディフダ",
    92855: "ヌンキ", 677: "アルフェラッツ", 5447: "ミラク", 27366: "サイフ", 72607: "コカブ",
    86032: "ラス・アルハゲ", 14576: "アルゴル", 9640: "アルマク", 57632: "デネボラ", 76267: "アルフェッカ",
    65378: "ミザール", 100453: "サドル", 3179: "シェダル", 87833: "エルタニン", 25930: "ミンタカ", 746: "カフ",
    53910: "メラク", 72105: "イザール", 107315: "エニフ", 2081: "アンカア", 58001: "フェクダ", 113881: "シェアト",
    105199: "アルデラミン", 113963: "マルカブ", 14135: "メンカル", 25985: "アルネブ", 59803: "ギェナー",
    74785: "ズベン・エスカマリ", 72622: "ズベン・エルゲヌビ", 77070: "ウヌクアルハイ", 8903: "シェラタン",
    26634: "ファクト", 80816: "コルネフォロス", 84345: "ラス・アルゲティ", 1067: "アルゲニブ", 17702: "アルキオネ",
    63608: "ビンデミアトリックス", 107556: "デネブ・アルゲディ", 63125: "コルカロリ", 106278: "サダルスウド",
    109074: "サダルメリク", 95947: "アルビレオ", 59774: "メグレズ", 68756: "ツバン", 8796: "モサラー",
    100064: "アルゲディ", 101769: "ロタネブ", 101958: "スアロキン", 107259: "ガーネット・スター",
    53740: "アルケス", 44066: "アクベンス", 75695: "ヌサカン", 104987: "キタルファ",
}

# 星雲・星団・銀河（メシエ番号、名前、種類、ひとこと）
DSO = [
    ("M31", "アンドロメダ銀河", "銀河", "およそ250万光年むこうの、となりの大きな銀河。暗い空なら肉眼でもぼんやり見える。"),
    ("M45", "すばる", "散開星団", "プレアデス星団。生まれて間もない青白い星の集まりで、目のいい人なら6つか7つ数えられる。"),
    ("M42", "オリオン大星雲", "星雲", "三つ星の下にぼうっと光る、星が生まれている雲。双眼鏡だと鳥が羽を広げたように見える。"),
    ("M44", "プレセペ星団", "散開星団", "かに座の甲羅の中の星の群れ。名前は「飼い葉おけ」という意味。"),
    ("M13", "ヘルクレス座球状星団", "球状星団", "何十万もの古い星が丸く集まった、北の空でいちばん立派な球状星団。"),
    ("M8", "干潟星雲", "星雲", "いて座の天の川の中の、星が生まれている雲。空が暗ければ肉眼でも気づく。"),
    ("M7", "トレミー星団", "散開星団", "さそりのしっぽのそばの、大きな明るい星団。2世紀のプトレマイオスも書き残した。"),
    ("M57", "環状星雲", "惑星状星雲", "こと座にある、指輪のような形のガス。一生を終えた星が残したもの。望遠鏡で見える。"),
    ("M27", "亜鈴状星雲", "惑星状星雲", "こぎつね座にある、鉄アレイのような形の星の名残。双眼鏡でも小さく見える。"),
    ("M51", "子持ち銀河", "銀河", "大きな渦巻銀河が、小さな銀河と手をつないでいるように見える。望遠鏡で見える。"),
    ("M81", "ボーデの銀河", "銀河", "おおぐま座の頭の近くの渦巻銀河。およそ1200万光年むこうにある。"),
    ("M1", "かに星雲", "超新星の名残", "1054年に大爆発した星の名残。藤原定家の日記『明月記』にも記録がある。"),
    ("M33", "さんかく座銀河", "銀河", "正面を向いた淡い渦巻銀河。およそ270万光年むこうにある。"),
    ("M35", "M35", "散開星団", "ふたご座の足もとの、細かい星がにぎやかな星団。双眼鏡がおすすめ。"),
    ("M41", "M41", "散開星団", "シリウスのすぐ南にある星団。双眼鏡でシリウスを見ると、いっしょに視野に入る。"),
    ("M22", "M22", "球状星団", "いて座の南斗六星のそばの、大きくて明るい球状星団。"),
    ("M104", "ソンブレロ銀河", "銀河", "つばの広い帽子を横から見たような形の銀河。望遠鏡で見える。"),
    ("M101", "回転花火銀河", "銀河", "北斗七星の柄の先の近くにある、正面向きの大きな渦巻銀河。とても淡い。"),
]
EXTRA = [
    ("ヒアデス星団", "散開星団", 66.75, 15.87, "おうしの顔のV字を作る、いちばん近い散開星団。アルデバランは手前にいる別の星。"),
    ("二重星団", "散開星団", 35.2, 57.14, "ペルセウスとカシオペヤの間に、二つの星団がよりそっている。双眼鏡で見るととてもきれい。"),
    ("オメガ星団", "球状星団", 201.70, -47.48, "全天でいちばん大きな球状星団。東京では、初夏の南の低い空に見える。"),
]


def simplify(pts, eps):
    """線の形をほとんど変えずに、点を間引く"""
    keep = {0, len(pts) - 1}
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        (x0, y0), (x1, y1) = pts[a], pts[b]
        dx, dy = x1 - x0, y1 - y0
        length = math.hypot(dx, dy)
        best, at = 0, None
        for i in range(a + 1, b):
            px, py = pts[i][0] - x0, pts[i][1] - y0
            d = math.hypot(px, py) if length < 1e-9 else abs(px * dy - py * dx) / length
            if d > best:
                best, at = d, i
        if at is not None and best > eps:
            keep.add(at)
            stack += [(a, at), (at, b)]
    return [pts[i] for i in sorted(keep)]


def polar(p):
    r, a = 90 - p[1], math.radians(p[0])
    return (r * math.cos(a), r * math.sin(a))


names = load("starnames.json")
stars = []
for f in load("stars.6.json")["features"]:
    x, y = f["geometry"]["coordinates"]
    try:
        bv = round(float(f["properties"]["bv"]), 2)
    except (KeyError, TypeError, ValueError):
        bv = 0.6
    s = [ra(x), round(y, 3), f["properties"]["mag"], bv]
    if f["id"] in NAMES:
        s += [NAMES[f["id"]], names[str(f["id"])]["c"]]
    stars.append(s)
stars.append([34.837, -2.978, 3.5, 1.5, "ミラ", "Cet"])   # 変光星なので、もとの表に入っていない（明るさは目安）
stars.sort(key=lambda s: s[2])
found = {s[4] for s in stars if len(s) > 4}
print("名前が見つからなかった星:", [n for n in NAMES.values() if n not in found])

story = dict(l.rstrip("\n").split("|", 1) for l in open(os.path.join(here, "stories.txt"), encoding="utf-8") if "|" in l)
lines = {}
for f in load("constellations.lines.json")["features"]:
    lines.setdefault(f["id"], []).extend([[[ra(x), round(y, 2)] for x, y in l] for l in f["geometry"]["coordinates"]])
cons = {}
for f in load("constellations.json")["features"]:
    x, y = f["geometry"]["coordinates"]
    c = cons.setdefault(f["id"], {"id": f["id"], "ja": f["properties"]["ja"], "la": f["properties"]["la"], "rank": int(f["properties"]["rank"]),
                                  "labels": [], "lines": lines[f["id"]], "story": story[f["id"]]})
    if f["id"] == "Ser":
        c["la"] = "Serpens"
    c["labels"].append([ra(x), round(y, 2)])
assert len(cons) == 88

milky = []
for f in load("mw.json")["features"]:
    if f["id"] not in ("ol1", "ol2", "ol3", "ol4"):
        continue
    rings = []
    for poly in f["geometry"]["coordinates"]:
        for ring in poly:
            pts = [polar(p) for p in ring]
            half = len(pts) // 2          # 輪を二つに分けて間引く
            s = simplify(pts[:half + 1], 0.22)[:-1] + simplify(pts[half:], 0.22)
            if len(s) > 5:
                rings.append([[round(a, 1), round(b, 1)] for a, b in s])
    milky.append(rings)

messier = {f["id"]: f for f in load("messier.json")["features"]}
dso = []
for m, ja, kind, note in DSO:
    x, y = messier[m]["geometry"]["coordinates"]
    dso.append({"ja": ja, "code": m, "kind": kind, "at": [ra(x), round(y, 2)], "note": note})
for ja, kind, x, y, note in EXTRA:
    dso.append({"ja": ja, "code": "", "kind": kind, "at": [x, y], "note": note})

out = os.path.join(here, "..", "YukimachiYozora", "Sky.json")
json.dump({"stars": stars, "constellations": sorted(cons.values(), key=lambda c: c["ja"]), "milky": milky, "dso": dso},
          open(out, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
print(f"星 {len(stars)}  星座 {len(cons)}  天の川 {[sum(map(len, m)) for m in milky]}  {os.path.getsize(out) // 1024}KB")

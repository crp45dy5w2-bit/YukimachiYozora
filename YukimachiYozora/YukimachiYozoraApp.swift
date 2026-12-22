import SwiftUI

@main
struct YukimachiYozoraApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Yukimachi Yozora", id: "main") {
            YozoraScreen().frame(minWidth: 520, minHeight: 700)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 660, height: 880)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

private let mincho = "Hiragino Mincho ProN"

struct YozoraScreen: View {
    @StateObject private var store = SkyStore()
    @AppStorage("night") private var night = true
    @AppStorage("guides") private var guides = true
    @AppStorage("closer") private var closer = false
    @AppStorage(Bell.mutedKey) private var muted = false
    @State private var listing = false
    @State private var picking = false

    private var p: Palette { Palette(night: night) }
    private var text: Color { night ? Color(red: 0.88, green: 0.90, blue: 0.95) : Color(white: 0.18) }

    var body: some View {
        ZStack {
            LinearGradient(colors: night ? [Palette.nightSkyTop, Palette.nightSkyBottom] : [.white, Color(red: 0.89, green: 0.92, blue: 0.97)],
                           startPoint: .top, endPoint: .bottom)
            CityscapeView(night: night, level: 0.45)
            SnowView(strums: 0, night: night)

            VStack(spacing: 10) {
                header
                if listing {
                    shelf
                } else {
                    WheelView(store: store, night: night, guides: guides, closer: closer)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    card
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 32)
            .padding(.bottom, 62)

            VStack {
                Spacer()
                HStack(spacing: 8) {
                    if !listing {
                        Text(closer ? "空を回すと、時刻が変わります" : "星の面を回すと時刻、ふちの輪を回すと日付")
                            .font(.custom(mincho, size: 11)).foregroundStyle(p.icon)
                            .padding(.horizontal, 10).frame(height: 24)
                            .background(p.panel, in: Capsule())
                    }
                    Spacer()
                    RoundButton(symbol: listing ? "xmark" : "list.bullet", help: listing ? "一覧を閉じる" : "星座の一覧") { listing.toggle() }
                    RoundButton(symbol: store.flowing ? "pause" : "play", help: store.flowing ? "止める（スペースキー）" : "ひと晩を流す（スペースキー）") { store.toggleFlow() }
                    RoundButton(symbol: closer ? "minus.magnifyingglass" : "plus.magnifyingglass", help: closer ? "盤ぜんたいを見る" : "空の窓を大きく見る") { closer.toggle() }
                    RoundButton(symbol: guides ? "point.3.connected.trianglepath.dotted" : "sparkles", help: guides ? "線と名前を消す" : "線と名前を出す") { guides.toggle() }
                    RoundButton(symbol: muted ? "speaker.slash" : "speaker.wave.2", help: muted ? "鈴の音を出す" : "鈴の音を消す") { muted.toggle() }
                    RoundButton(symbol: night ? "moon.stars" : "sun.max", help: night ? "昼にする" : "夜にする") { night.toggle() }
                }
                .padding(16)
            }
        }
        .ignoresSafeArea()
        .environment(\.night, night)
        .preferredColorScheme(night ? .dark : .light)
        .background(WindowSetup(onKey: handle))
    }

    // MARK: 日付と場所

    private var header: some View {
        VStack(spacing: 4) {
            HStack(spacing: 14) {
                Button { picking = true } label: {
                    Text(Self.stamp.string(from: store.date))
                        .font(.custom(mincho, size: 22).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(text)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).focusable(false).help("日付と時刻をえらぶ")
                .popover(isPresented: $picking, arrowEdge: .bottom) { picker }

                Menu {
                    ForEach(Place.all, id: \.self) { q in Button(q.name) { store.place = q } }
                } label: {
                    Text("\(store.place.name)の空").font(.custom(mincho, size: 14)).foregroundStyle(text)
                }
                .menuStyle(.borderlessButton).fixedSize().focusable(false).help("見る場所をえらぶ")
            }
            HStack(spacing: 10) {
                Text(store.skyNote).font(.custom(mincho, size: 12)).foregroundStyle(p.icon)
                if !store.live { pill("いまに戻す") { store.now() } }
                if store.sunAltitude > -6 { pill("この日の夜8時") { store.tonight() } }
            }
            .frame(height: 24)
        }
    }

    private var picker: some View {
        DatePicker("", selection: Binding(get: { store.date }, set: { store.stopFlow(); store.set($0) }),
                   displayedComponents: [.date, .hourAndMinute])
            .datePickerStyle(.graphical).labelsHidden()
            .environment(\.calendar, SkyStore.calendar)
            .environment(\.timeZone, SkyStore.calendar.timeZone)
            .environment(\.locale, Locale(identifier: "ja_JP"))
            .padding(14)
    }

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.calendar = SkyStore.calendar
        f.locale = Locale(identifier: "ja_JP")
        f.timeZone = SkyStore.calendar.timeZone
        f.dateFormat = "y年M月d日（E） H:mm"
        return f
    }()

    private func pill(_ s: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(s).font(.custom(mincho, size: 12)).foregroundStyle(text)
                .padding(.horizontal, 10).frame(height: 23)
                .background(p.panel, in: Capsule()).overlay(Capsule().stroke(p.panelStroke)).contentShape(Capsule())
        }
        .buttonStyle(.plain).focusable(false)
    }

    // MARK: 下の札

    private var card: some View {
        Group {
            if let s = store.selection { detail(s) } else { tonight }
        }
        .frame(maxWidth: 620, alignment: .topLeading)
        .frame(height: 158, alignment: .topLeading)
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(p.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.panelStroke))
    }

    private var tonight: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("この空の見どころ").font(.custom(mincho, size: 15).weight(.semibold)).foregroundStyle(text)
            let list = store.highlights
            Flow(spacing: 6) {
                ForEach(list, id: \.self) { s in
                    pill(s == .body(.moon) ? String(format: "月（月齢 %.1f）", Astro.moonAge(store.date)) : store.name(s)) { store.selection = s }
                }
            }
            if let m = store.shower {
                Text("\(m.name)のころです。").font(.custom(mincho, size: 12)).foregroundStyle(text)
            }
            Text("星座や星、星雲（点線の輪）を押すと、おはなしが出ます。").font(.custom(mincho, size: 11)).foregroundStyle(p.icon)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detail(_ s: Selection) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Text(store.name(s)).font(.custom(mincho, size: 19).weight(.semibold)).foregroundStyle(text)
                    Text(subtitle(s)).font(.custom(mincho, size: 11)).foregroundStyle(p.icon)
                }
                Text(store.whereabouts(s)).font(.custom(mincho, size: 12)).monospacedDigit()
                    .foregroundStyle(Color(nsColor: ChartInk(night: night).accent))
                ScrollView {
                    Text(story(s)).font(.custom(mincho, size: 13)).foregroundStyle(text)
                        .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .scrollIndicators(.never)
            }
            if case .constellation(let i) = s {
                CloseUp(constellation: store.sky.constellations[i], night: night).frame(width: 172, height: 158)
            }
        }
    }

    private func subtitle(_ s: Selection) -> String {
        switch s {
        case .constellation(let i): return "\(store.sky.constellations[i].latin)　夜8時の見ごろ \(store.season(store.position(s)))"
        case .body(.moon): return String(format: "月齢 %.1f", Astro.moonAge(store.date))
        case .body: return ""
        case .deepSky(let i):
            let d = store.sky.deepSky[i]
            return d.code.isEmpty || d.code == d.ja ? d.kind : "\(d.code)　\(d.kind)"
        case .star(let i):
            let star = store.sky.stars[i]
            return String(format: "%.1f等", star.mag).replacingOccurrences(of: "-", with: "−")
        }
    }

    private func story(_ s: Selection) -> String {
        switch s {
        case .constellation(let i): return store.sky.constellations[i].story
        case .body(let b): return b.note
        case .deepSky(let i): return store.sky.deepSky[i].note
        case .star(let i):
            let star = store.sky.stars[i]
            guard let c = store.sky.constellations.first(where: { $0.id == star.constellation }) else { return "" }
            let color = star.bv < 0 ? "青白い" : star.bv < 0.3 ? "白い" : star.bv < 0.75 ? "うすい黄色の" : star.bv < 1.25 ? "だいだい色の" : "赤っぽい"
            return "\(c.ja)の、\(color)星。\n\(c.story)"
        }
    }

    // MARK: 一覧

    private var shelf: some View {
        let all = store.sky.constellations.indices.map { ($0, store.visibleShare(store.sky.constellations[$0])) }
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                group("いま空に出ている星座", all.filter { $0.1 > 0.6 }.map(\.0))
                group("少しだけ見えている星座", all.filter { $0.1 > 0 && $0.1 <= 0.6 }.map(\.0))
                group("いまは地平線の下の星座", all.filter { $0.1 == 0 }.map(\.0))
                VStack(alignment: .leading, spacing: 7) {
                    Text("星雲・星団・銀河").font(.custom(mincho, size: 12).weight(.semibold)).foregroundStyle(p.icon)
                    Flow(spacing: 6) {
                        ForEach(store.sky.deepSky.indices, id: \.self) { i in pill(store.sky.deepSky[i].ja) { choose(.deepSky(i)) } }
                    }
                }
                Text("星のデータ：d3-celestial（Olaf Frohn、BSD 3-Clause License）")
                    .font(.custom(mincho, size: 10)).foregroundStyle(p.iconWeak)
            }
            .frame(maxWidth: 620, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.never)
    }

    @ViewBuilder
    private func group(_ title: String, _ list: [Int]) -> some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                Text(title).font(.custom(mincho, size: 12).weight(.semibold)).foregroundStyle(p.icon)
                Flow(spacing: 6) {
                    ForEach(list, id: \.self) { i in pill(store.sky.constellations[i].ja) { choose(.constellation(i)) } }
                }
            }
        }
    }

    private func choose(_ s: Selection) {
        store.selection = s
        listing = false
    }

    // MARK: キーボード

    private func handle(_ e: NSEvent) -> Bool {
        func move(_ seconds: Double) { store.stopFlow(); store.set(store.date.addingTimeInterval(seconds)) }
        switch e.keyCode {
        case 123: move(-600)
        case 124: move(600)
        case 125: move(-86400)
        case 126: move(86400)
        case 49: store.toggleFlow()
        case 36: store.now()
        case 53: if listing { listing = false } else { store.selection = nil }
        default: return false
        }
        return true
    }
}

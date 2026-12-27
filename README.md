<p align="center">
  <img src="docs/icon.png" width="128" alt="Yukimachi Yozora のアイコン">
</p>

<h1 align="center">Yukimachi Yozora</h1>

<p align="center">雪の町で、星座早見盤をくるくる回す。「ゆきまちよぞら」（macOS 14 以降）</p>

## できること

- **星座早見盤**：星の面を回すと時刻、ふちの輪を回すと日付が変わります。日本の11の町から選べます
- **6等星まで約5,000個の星**と88星座、天の川、21の星雲・星団・銀河
- **太陽・月・惑星**：その日その時刻の位置と、月の満ち欠け
- **星座のおはなし**：星座を押すと、小さな鈴が鳴って、短い説明と拡大図が出ます
- **昼と夜**：昼は白い紙の星図、夜は紺の空

## ダウンロード

[Releases](../../releases/latest) から `YukimachiYozora.zip` をダウンロードしてください。macOS 14 以降（Apple シリコン / Intel）。

Apple の有料の署名を受けていないため、**はじめて開くときだけ** Mac が確認の画面を出します。くわしい手順は[配布ページ](https://crp45dy5w2-bit.github.io/YukimachiYozora/)にあります。

## キー

← → 10分ずつ ／ ↑ ↓ 1日ずつ ／ スペース ひと晩を流す ／ return いまに戻す ／ esc 選んだものを外す

## データ

- 星、星座線、天の川、メシエ天体の位置：[d3-celestial](https://github.com/ofrohn/d3-celestial)（Copyright (c) 2015, Olaf Frohn、BSD 3-Clause License。全文は `Tools/d3-celestial-LICENSE.txt`）
- 惑星の位置：JPL の近似軌道要素から計算（1900〜2050年）。月は主な項だけの計算式
- 星座のおはなし：`Tools/stories.txt`。直したら `python3 Tools/make_sky.py <d3-celestial の data フォルダ>` で `Sky.json` を作り直します

姉妹アプリ：[Yukimachi](https://github.com/crp45dy5w2-bit/Yukimachi)（書く）、[Yukimachi Bunko](https://github.com/crp45dy5w2-bit/YukimachiBunko)（読む）、[Yukimachi Timer](https://github.com/crp45dy5w2-bit/YukimachiTimer)（はかる）、[Yukimachi Monitor](https://github.com/crp45dy5w2-bit/YukimachiMonitor)（見る）、[Yukimachi Chord](https://github.com/crp45dy5w2-bit/YukimachiChord)（弾く）、[Yukimachi Tantei](https://github.com/crp45dy5w2-bit/YukimachiTantei)（さがす）、[Yukimachi Kissa](https://github.com/crp45dy5w2-bit/YukimachiKissa)（話す）、[Yukimachi Kamenoko](https://github.com/crp45dy5w2-bit/YukimachiKamenoko)（眺める）、[Yukimachi micro.](https://github.com/crp45dy5w2-bit/YukimachiMicro)（のぞく）、[Yukimachi cosmos.](https://github.com/crp45dy5w2-bit/YukimachiCosmos)（見届ける）、[Yukimachi atom.](https://github.com/crp45dy5w2-bit/YukimachiAtom)（くっつける）、[Yukimachi quanta.](https://github.com/crp45dy5w2-bit/YukimachiQuanta)（そそぐ）、[Yukimachi Law](https://github.com/crp45dy5w2-bit/YukimachiLaw)（引く）、[Yukimachi Drive](https://github.com/crp45dy5w2-bit/YukimachiDrive)（歪ませる）

原案・制作 ねこもんく工房

---

<p align="center"><sub>POWERED BY CLAUDE CODE</sub></p>

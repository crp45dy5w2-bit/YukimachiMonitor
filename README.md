<p align="center">
  <img src="docs/icon.png" width="128" alt="Yukimachi Monitor のアイコン">
</p>

<h1 align="center">Yukimachi Monitor</h1>

<p align="center">Mac がいそがしいほど、雪が強くなる。<br>雪の町のパソコンモニター「ゆきまちモニター」（macOS）</p>

---

## できること

- **円グラフでひと目でわかる** — CPU、GPU、メモリ、SSD / HDD の使用率。外付けのディスクも出ます
- **温度** — チップと内蔵 SSD の温度（Apple シリコンの Mac）
- **いそがしいほど、雪が強く** — 暇なときはちらほら、CPU をたくさん使うと大雪に
- **85% をこえると灯りの色に** — 使いすぎのときは、円が町の窓のような暖かい色に変わります
- **メニューバーにも** — CPU の使用率と温度を、画面の上に小さく。窓を閉じても続きます
- **昼と夜** — 夜にすると空が紺色になり、町の窓に灯りがともります

雪と円の描画は GPU にまかせて、モニター自身が重くならないようにしています。

## ダウンロード

[Releases](../../releases/latest) から `YukimachiMonitor.zip` をダウンロードしてください。macOS 14 以降（Apple シリコン / Intel）。

Apple の有料の署名を受けていないため、**はじめて開くときだけ** Mac が確認の画面を出します。
一度開こうとしたあと、**システム設定 → プライバシーとセキュリティ** のいちばん下にある **「このまま開く」** を押してください。
くわしい手順は[配布ページ](https://crp45dy5w2-bit.github.io/YukimachiMonitor/)にあります。

## 数字について

- **温度**は、読み取れたセンサーのうち、いちばん熱いところの値です。CPU と GPU がひとつのチップに入っていて温度を分けて読めない Mac では、「チップ」としてひとつにまとめて出します
- Intel の Mac では温度は出ません。外付けディスクは、温度のかわりに残りの容量を出します
- 温度は、Apple が公式には説明していない仕組みで読んでいます。macOS の更新で読めなくなることがあります
- 動作の確認は、M6 の Mac で行っています

## 自分でビルドする

1. Xcode（16 以降）で `YukimachiMonitor.xcodeproj` を開く
2. ⌘R で実行

コマンドでビルドする場合:

```bash
xcodebuild -project YukimachiMonitor.xcodeproj -scheme YukimachiMonitor -configuration Release build
```

## フォルダの中身

| 場所 | 中身 |
| --- | --- |
| `YukimachiMonitor/YukimachiMonitorApp.swift` | 画面とメニューバー（SwiftUI） |
| `YukimachiMonitor/Sampler.swift` | 使用率と温度を読むしくみ |
| `YukimachiMonitor/Monitor.swift` | 2秒ごとに読んで画面に渡す |
| `YukimachiMonitor/RingGauge.swift` | 円グラフ |
| `YukimachiMonitor/PartIcon.swift` | 部品の小さなアイコン |
| `YukimachiMonitor/SnowView.swift` | 降る雪 |
| `YukimachiMonitor/CityscapeView.swift` | 町並みと、積もった雪 |
| `docs/` | 配布ページ（GitHub Pages） |
| `Tools/make_icon.swift` | アイコンを描くスクリプト |
| `Tools/package_free.sh` | 配布用の zip を作るスクリプト |

姉妹アプリ：[Yukimachi](https://github.com/crp45dy5w2-bit/Yukimachi)（書く）、[Yukimachi Bunko](https://github.com/crp45dy5w2-bit/YukimachiBunko)（読む）、[Yukimachi Timer](https://github.com/crp45dy5w2-bit/YukimachiTimer)（はかる）、[Yukimachi Chord](https://github.com/crp45dy5w2-bit/YukimachiChord)（弾く）、[Yukimachi Tantei](https://github.com/crp45dy5w2-bit/YukimachiTantei)（さがす）、[Yukimachi Kissa](https://github.com/crp45dy5w2-bit/YukimachiKissa)（話す）、[Yukimachi Kamenoko](https://github.com/crp45dy5w2-bit/YukimachiKamenoko)（眺める）、[Yukimachi Yozora](https://github.com/crp45dy5w2-bit/YukimachiYozora)（見上げる）、[Yukimachi micro.](https://github.com/crp45dy5w2-bit/YukimachiMicro)（のぞく）、[Yukimachi cosmos.](https://github.com/crp45dy5w2-bit/YukimachiCosmos)（見届ける）、[Yukimachi atom.](https://github.com/crp45dy5w2-bit/YukimachiAtom)（くっつける）、[Yukimachi quanta.](https://github.com/crp45dy5w2-bit/YukimachiQuanta)（そそぐ）、[Yukimachi Law](https://github.com/crp45dy5w2-bit/YukimachiLaw)（引く）

## ライセンス

[MIT License](LICENSE)

---

<p align="center"><sub>POWERED BY CLAUDE CODE</sub></p>

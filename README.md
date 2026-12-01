# AgendaGauge

Google カレンダーと Google Tasks の予定を、デスクトップに常に表示しておくウィジェットです。

**このブランチ（`windows`）は Windows 版（Rainmeter スキン）です。** Ubuntu 版（Conky）は [`ubuntu` ブランチ](../../tree/ubuntu) にあります。

次の予定までの残り時間を、大きな数字とゲージで見せます。

## 表示するもの

- **次の予定**：残り時間を大きな数字で表示（例：IN 25 min）。ゲージは開始60分前から伸び始め、60〜31分は緑、30〜11分は黄、10分以下は赤になる
- **予定の最中**：「NOW」と、終わるまでの残り時間（ENDS IN 40 min）
- **今日の残りの予定**、**明日の予定**（見出しを分けて表示）
- **終日の予定**：1行にまとめて表示
- **タスク**：期日を過ぎたものと、1週間以内のもの。それ以外は件数だけ
- データが15分以上取れないときは、右上に「OFFLINE」と最後に取れた時刻

一番下の「CALENDAR ↗」「TASKS ↗」を押すと、Google カレンダーと Google Tasks をブラウザで開きます。

## しくみ

1. Google Apps Script のウェブアプリ（`AppsScript/Code.gs`）が、自分の Google カレンダーと Google Tasks を読み、JSON を返す（形式は [docs/json-spec.md](docs/json-spec.md)）
2. ウィジェットが5分ごとにその JSON を取りに行く。残り時間とゲージは、手元の時計で毎秒描き直す
3. 最後に取れたデータは PC の中にキャッシュとして保存し、ネットにつながらないときもそれを表示し続ける

ウェブアプリは、自分で決めた合言葉（トークン）が付いていないと何も返しません。ウェブアプリの URL と合言葉はこのリポジトリには入っていません。セットアップの途中で自分で作り、PC の設定フォルダに保存します。

## Rainmeter とは

[Rainmeter](https://www.rainmeter.net/) は、Windows のデスクトップに、時計やメーターなどの小さな部品（スキン）を置ける無料・オープンソースのソフトです。このウィジェットは、Rainmeter のスキンとして動きます。先に Rainmeter を入れておいてください。

- [はじめかた（Getting Started）](https://docs.rainmeter.net/manual/getting-started/)：入れ方と基本の使い方（英語）
- [公式マニュアル](https://docs.rainmeter.net/)：スキンの書き方（英語）

## 動く環境

- Windows と [Rainmeter](https://www.rainmeter.net/)
- Google アカウント（Google カレンダー、Google Tasks）

## セットアップ

[docs/setup.md](docs/setup.md)

## ファイル構成

```
AgendaGauge/
├ AppsScript/            データを作る Google Apps Script
│ ├ Code.gs
│ └ appsscript.json
├ Skin/                  Windows 版（Rainmeter スキン）
│ ├ AgendaGauge.ini      部品の定義と、変えてよい数値（[Variables]）
│ └ AgendaGauge.lua      データの読み込みと表示の計算
└ docs/                  セットアップ手順と、データの仕様
```

## 使わせてもらっているもの

- [rxi/json.lua](https://github.com/rxi/json.lua)（MIT License, Copyright (c) 2020 rxi）：JSON の読み取り。`AgendaGauge.lua` の中に、ライセンス表示ごと取り込んでいます。

## 作り方

AI（Claude）と一緒に作りました。

## ライセンス

[MIT License](LICENSE)

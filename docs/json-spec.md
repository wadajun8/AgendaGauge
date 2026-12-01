# AgendaGauge データ仕様（JSON v3）

Rainmeter スキン（`Skin/AgendaGauge.ini`）が読むデータの形式。
作るのは Google Apps Script（`AppsScript/Code.gs`）。正本はこのファイル。


## 取得方法

- Apps Script のウェブアプリの URL に `?token=<合言葉>` を付けて GET する
- 合言葉が違うときは `{"version":3,"error":"unauthorized"}` を返す
- 内部エラーのときは `{"version":3,"error":"internal"}` を返す
- 同じ結果を最大60秒キャッシュする（何度呼んでも Google 側の負担が増えないように）

## 全体

```json
{
  "version": 3,
  "generated_epoch": 1796009640,
  "generated_at": "2026-11-30T12:34:00+09:00",
  "timezone": "Asia/Tokyo",
  "calendar_url": "https://calendar.google.com/calendar/r/day/2026/11/30",
  "tasks_url": "https://tasks.google.com/",
  "days": [ <Day 今日>, <Day 明日> ],
  "tasks": [ <Task>, ... ]
}
```

| 項目 | 型 | 内容 |
|---|---|---|
| version | 数値 | 常に 3 |
| error | 文字列 | エラーのときだけ入る。入っていたらスキンは使わない（キャッシュも上書きしない） |
| generated_epoch | 数値 | 作った時刻（UNIX秒）。OFFLINE 判定に使う |
| generated_at | 文字列 | 作った時刻（人が読む用） |
| timezone | 文字列 | 日付の区切りに使ったタイムゾーン。常に Asia/Tokyo |
| calendar_url | 文字列 | 今日の日表示の URL |
| tasks_url | 文字列 | Google Tasks の URL |
| days | 配列 | 今日と明日の2件。スキンは配列の順番ではなく `date` で今日を選ぶ |
| tasks | 配列 | すべてのリストの未完了タスク（期日での絞り込みはスキン側） |

## Day

```json
{
  "date": "2026-11-30",
  "label": "11.30 MON",
  "day_url": "https://calendar.google.com/calendar/r/day/2026/11/30",
  "all_day": [ { "title": "誕生日", "url": "https://www.google.com/calendar/event?eid=..." } ],
  "events": [ <Event>, ... ]
}
```

- `all_day`：終日予定。複数日の予定は、かかっている日すべてに入る（API の end.date はその日を含まない）
- `events`：時刻のある予定。開始が早い順（同じなら終了が早い順、同じならカレンダーの並び順）。日をまたぐ予定は、かかっている日すべてに入る

## Event

```json
{
  "title": "打ち合わせ",
  "location": "会議室B",
  "start": "13:00",
  "end": "15:00",
  "start_epoch": 1796011200,
  "end_epoch": 1796018400,
  "continued": false,
  "url": "https://www.google.com/calendar/event?eid=..."
}
```

| 項目 | 内容 |
|---|---|
| title | 予定名。空なら `(no title)` |
| location | 場所の1行目。なければ `""` |
| start / end | 表示用の時刻（HH:mm、Asia/Tokyo） |
| start_epoch / end_epoch | 計算用の時刻（UNIX秒）。カウントダウンとゲージはこれで計算する |
| continued | その日より前に始まった予定（前日から続いている）なら true |
| url | Google カレンダーの予定の詳細ページ |

対象にするカレンダー：Google カレンダーで表示中（チェックが入っている）のもの。
除く予定：キャンセル、自分が辞退したもの、集中時間・不在・勤務場所・誕生日の種類のもの。

## Task

```json
{ "title": "報告書提出", "due": "2026-11-30", "url": "https://tasks.google.com/..." }
```

| 項目 | 内容 |
|---|---|
| title | タスク名（空のタスクは入れない） |
| due | 期日（YYYY-MM-DD）。なければ `""` |
| url | タスクの URL（取れなければ tasks_url と同じ） |

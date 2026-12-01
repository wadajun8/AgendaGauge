# AgendaGauge セットアップ手順

予定ウィジェットを動かすために、ユーザーが行う作業の手順。全部で4段階、20〜30分ほど。
合言葉（TOKEN）と URL は秘密なので、人に見せたり、公開する場所に貼ったりしないこと。

---

## 1. Apps Script を用意する（Google 側）

1. ブラウザで https://script.google.com を開き、「新しいプロジェクト」を押す
2. 左上の「無題のプロジェクト」を押して、名前を `AgendaGauge Feed` にする
3. 左の歯車（プロジェクトの設定）を開き、「『appsscript.json』マニフェスト ファイルをエディタで表示する」にチェックを入れる
4. 左の「<>」（エディタ）に戻る
   - `appsscript.json` を開き、中身をすべて消して、このリポジトリの `AppsScript/appsscript.json` の中身を貼る
   - `コード.gs`（または `Code.gs`）を開き、中身をすべて消して、このリポジトリの `AppsScript/Code.gs` の中身を貼る
   - 保存（Ctrl+S）

## 2. 合言葉を作り、データが取れるか確かめる

1. 上のツールバーの関数の選択欄で `setupToken` を選び、「実行」を押す
2. 「承認が必要です」と出たら「権限を確認」→ 自分のアカウントを選ぶ
   - 「このアプリは Google で確認されていません」と出たら「詳細」→「AgendaGauge Feed（安全ではないページ）に移動」→「許可」
   - 自分で作ったスクリプトなので、この表示は正常。求められる権限は「カレンダーとタスクの読み取り」だけ
3. 下の「実行ログ」に `TOKEN: ...` と出る。この英数字が合言葉。あとで使うので控えておく（チャットには貼らない）
4. 関数の選択欄で `testFeed` を選んで「実行」
   - ログに `2026-11-30: events=3, all_day=1, first="打ち合わせ"` のような行が出れば成功
   - 日本語の予定名が正しく出ているかを、ここで一度見ておく

## 3. ウェブアプリとして公開する

1. 右上の「デプロイ」→「新しいデプロイ」
2. 歯車（種類の選択）→「ウェブアプリ」
3. 設定
   - 説明：`AgendaGauge v1`
   - 次のユーザーとして実行：**自分**
   - アクセスできるユーザー：**全員**（Rainmeter はログインできないため。合言葉がないと何も返さない）
4. 「デプロイ」を押し、表示された「ウェブアプリの URL」（`https://script.google.com/macros/s/..../exec`）をコピーする
5. 確認：ブラウザのアドレス欄に `URL?token=合言葉` を入れて開く
   - 予定の JSON（文字の並び）が表示されれば成功
   - `{"version":3,"error":"unauthorized"}` なら合言葉が違う

## 4. Rainmeter 側を設定する（PC 側）

### 4-1. 秘密のファイルを作る
1. Windows キー＋R →「名前を指定して実行」に `%APPDATA%\Rainmeter` と入れて OK
2. 開いたフォルダに、新しいフォルダ `AgendaGauge` を作る
3. メモ帳を開いて、次の2行を書く（`<URL>` と `<合言葉>` を置き換える）
   ```
   [Variables]
   FeedURL=<URL>?token=<合言葉>
   ```
4. 「名前を付けて保存」→ 場所は今作った `AgendaGauge` フォルダ、ファイルの種類は「すべてのファイル」、ファイル名は `secret.inc`

このフォルダには、あとでスキンが自動でキャッシュ（`cache.json`）も作る。

### 4-2. スキンを入れる
1. エクスプローラーで `ドキュメント\Rainmeter\Skins\` を開き、フォルダ `AgendaGauge` を作る
2. このリポジトリの `Skin\` の中身（`AgendaGauge.ini` と `AgendaGauge.lua`）を、そこへコピーする
3. タスクバーの Rainmeter アイコンを右クリック →「スキンの管理」（Manage）
4. 左下の「更新」（Refresh all）を押す →一覧の `AgendaGauge` → `AgendaGauge.ini` を選んで「読み込み」（Load）
5. ウィジェットをドラッグして好きな場所に置く

---

## 最初の動作確認

上から順に確かめる。

1. **日本語の予定名が正しく出るか**（いちばん大事）
2. 大きな数字（IN ◯ min）と、その下のゲージが出ているか
3. 一番下の「CALENDAR ↗」「TASKS ↗」を押すと、それぞれブラウザで開くか
4. ウィジェットをドラッグで動かせるか
5. 右クリックメニューに「今すぐ更新」があり、押すとデータが取り直されるか

### うまくいかないとき
| 表示 | 考えられる原因 |
|---|---|
| Setup needed / secret.inc not found | `secret.inc` の場所・名前が違う（`%APPDATA%\Rainmeter\AgendaGauge\secret.inc`）。`.txt` が付いていないか |
| No data yet / Token mismatch | 合言葉が違う。`secret.inc` の token を確かめる |
| No data yet / Waiting for first update | URL が違う、またはネットにつながっていない。手順3-5 のブラウザ確認を試す |
| 右上に OFFLINE · 時刻 | 15分以上データが取れていない。ネット接続を確かめる |

Rainmeter のログ（スキンの管理 → 左下「ログを開く」）を人や AI に見せるときは、URL と合言葉の部分を消してから見せる。

---

## あとから変えるとき

### 見た目の数値を変える
`ドキュメント\Rainmeter\Skins\AgendaGauge\AgendaGauge.ini` の `[Variables]`（拡大率 `Scale`、透明度 `Opacity`、件数 `MaxToday` など）を書き換えて、Rainmeter で「更新」。

### 新しい版に入れ替えるとき
このリポジトリの新しい `Skin/` の中身を、もう一度 `ドキュメント\Rainmeter\Skins\AgendaGauge\` にコピーして上書き → Rainmeter で「更新」。

### Apps Script を新しい版にするとき（URL を変えない更新）
1. Apps Script エディタで `Code.gs`（必要なら `appsscript.json`）を貼り直して保存
2. 「デプロイ」→「デプロイを管理」→ 鉛筆（編集）→ バージョン：**新バージョン** →「デプロイ」
3. 「新しいデプロイ」は使わない（URL が変わってしまう）

### 合言葉を変えたいとき
`setupToken` をもう一度実行 → 新しい合言葉で `secret.inc` を書き直す → Rainmeter で「更新」。古い合言葉はその時点で使えなくなる。

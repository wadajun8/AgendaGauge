# AgendaGauge セットアップ手順（Ubuntu 版）

Ubuntu で予定ウィジェットを動かすための手順。全部で5段階、15分ほど。 データは Windows 版と同じ Apps Script を使う。Apps Script の設定（`setup.md` の1〜3）が済んでいれば、Google 側の作業はいらない。 合言葉（TOKEN）と URL は秘密なので、人に見せたり、公開する場所に貼ったりしないこと。

以下の `$` で始まる行は「端末」（Ctrl+Alt+T）に入力するコマンド。`$` は入力しない。

---

## 1\. 必要なものを入れる

```
$ sudo apt update
$ sudo apt install conky-all fonts-noto-cjk curl
```

- `conky-all`：ウィジェットを表示するソフト（描画に使う Lua・Cairo 入り）  
- `fonts-noto-cjk`：日本語のフォント（入っていれば何も起きない）  
- `curl`：データを取りに行く道具（入っていなくても wget で代わりに動く）

## 2\. 画面の方式を確かめる

```
$ echo $XDG_SESSION_TYPE
```

- `x11` と出たら、そのまま次へ  
- `wayland` と出たら、Conky が「ほかのウィンドウの下」に留まらず、手前に出てくることがある。そうなったら次の方法で切り替える  
  1. ログアウトする  
  2. ログイン画面でユーザー名を選び、パスワード欄が出たら右下の歯車を押す  
  3. 「Ubuntu on Xorg」を選んでログインする（次回からもこの方式になる）

## 3\. ファイルを置く

1. フォルダを作る

```
$ mkdir -p ~/.config/conky/agendagauge
```

2. このリポジトリの `Conky/` にある次の2つを、そのフォルダにコピーする

   - `agendagauge.conf`  
   - `agendagauge.lua`

```
$ git clone -b ubuntu https://github.com/wadajun8/AgendaGauge.git ~/AgendaGauge
$ cp ~/AgendaGauge/Conky/agendagauge.conf ~/AgendaGauge/Conky/agendagauge.lua ~/.config/conky/agendagauge/
```

   （git がなければ `sudo apt install git` で入れる）

## 4\. 秘密のファイルを作る

1. フォルダを作り、テキストエディタでファイルを開く

```
$ mkdir -p ~/.config/agendagauge
$ gnome-text-editor ~/.config/agendagauge/secret.conf
```

   （エディタが開かないときは `gedit` か `nano` に置き換える）

2. 次の1行を書いて保存する（`<URL>` と `<合言葉>` は Windows 版の `secret.inc` と同じもの）

```
FEED_URL=<URL>?token=<合言葉>
```

3. 自分だけが読めるようにする

```
$ chmod 600 ~/.config/agendagauge/secret.conf
```

キャッシュ（最後に取れたデータ）は、自動で `~/.cache/agendagauge/cache.json` に作られる。

## 5\. 起動する

```
$ conky -c ~/.config/conky/agendagauge/agendagauge.conf &
```

画面の右上にウィジェットが出れば成功。

### ログインしたら自動で出るようにする

```
$ mkdir -p ~/.config/autostart
$ printf '[Desktop Entry]\nType=Application\nName=AgendaGauge\nExec=conky -p 10 -c %s/.config/conky/agendagauge/agendagauge.conf\nX-GNOME-Autostart-enabled=true\n' "$HOME" > ~/.config/autostart/agendagauge.desktop
```

---

## 最初の動作確認

1. **日本語の予定名が正しく出るか**（四角や「?」になっていたら、すぐ伝える）  
2. 大きな数字（IN ◯ min）と、その下のゲージが出ているか  
3. ほかのウィンドウを開いたとき、ウィジェットがその下に隠れるか

### うまくいかないとき

| 表示 | 考えられる原因 |
| :---- | :---- |
| Setup needed / secret.conf not found | `~/.config/agendagauge/secret.conf` の場所・名前・中身（`FEED_URL=` で始まるか）を確かめる |
| No data yet / Token mismatch | 合言葉が違う |
| No data yet / Waiting for first update | URL が違うか、ネットにつながっていない。ブラウザで URL を開いて JSON が出るか確かめる |
| 右上に OFFLINE · 時刻 | 15分以上データが取れていない |
| 何も出ない | 端末で `conky -c ~/.config/conky/agendagauge/agendagauge.conf` を `&` なしで実行し、出てくるメッセージ（`agendagauge:` で始まる行など）を伝える。URL と合言葉が写っていたら消してから伝える |

---

## ふだんの使い方

- **今すぐデータを取り直す**：`$ touch ~/.cache/agendagauge/refresh`（数秒で取り直す）  
- **止める**：`$ pkill -f agendagauge.conf`  
- **見た目の数値を変える**：`~/.config/conky/agendagauge/agendagauge.conf` の `AG = { ... }` を書き換えて保存する（Conky が自動で読み直す）  
- **置き場所を変える**：同じファイルの `alignment`（`top_right` など）と `gap_x`・`gap_y`（端からの距離）を変える

### Windows 版との違い

- クリックできない（一番下の CALENDAR／TASKS のリンクは出ない）  
- 右クリックの「今すぐ更新」の代わりに、上の `touch` コマンドを使う  
- ドラッグで動かせない（置き場所は設定ファイルで決める）

### 新しい版に入れ替えるとき

このリポジトリの新しい `Conky/` の2つのファイルを、もう一度 `~/.config/conky/agendagauge/` にコピーする。

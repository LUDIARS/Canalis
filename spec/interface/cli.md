# interface: CLI 起動契約 (`canalis`)

実行ファイル `canalis` (Windows は `canalis.exe`)。GitHub Release の `canalis-windows-x64.zip` / `canalis-linux-x64.tar.gz`、
またはソースからビルドした `build/bin/canalis` ([setup/installation.md](../setup/installation.md))。
正本: `native/src/cli/` (`main.cpp`・`commands.cpp`・`adapters.cpp`)。

## コマンド

```
canalis notion-crawl <databaseId> [--out <dir>] [--max-depth N] [--max-pages N]
canalis config <subcommand> ...
canalis crawl <adapter> --config <JSON | @file>
canalis notion-public-crawl <url> [--max-depth N] [--max-pages N] [--timeout ms] [--scroll-delay ms] [--max-scrolls N] [--strict-scroll]
canalis website-parse --url <url>   (HTML は標準入力)
canalis steam-review-summary --app-id <N> [--polite-delay ms]
```

未知コマンドは stderr `commands: notion-crawl, config, crawl, notion-public-crawl, website-parse, steam-review-summary` + exit 2。
例外は `canalis: <message>` を stderr に出して exit 1。

### 取得のサブコマンド (`crawl` ほか)

Node などの別言語の利用者が実行ファイルを子プロセスで呼ぶための口 (spec/plan/cpp-port.md §3)。出力は UTF-8 の JSON。

| コマンド | 標準出力 | exit |
|---|---|---|
| `crawl <adapter> --config <JSON \| @file>` | `RawRecord` を 1 行 1 件の JSON。config は adapter ごとのキー、camelCase (website: `url` / `userAgent` / `timeoutMs`、notion-public: `url` / `options{timeout, scrollDelay, maxScrolls, strictScroll}`、notion: `databaseId` / `token` / `crawl{maxDepth, maxPages, includeChildDatabases}`)。adapter は website・notion-public・notion・youtube (`videoId` / `apiKey` / `maxResults` / `textFormat`)・reddit (`subreddit` / `postId` / `subredditForPost` / `limit` / `sort` / `mode`)・discord (`channelId` / `token` / `guildId` / `options`)・discord-guild (`guildId` / `token` / `channelTypes` / `excludeChannelIds` / `options`)・steam-new-releases (`maxApps` / `countryCode` / `language`)・steam-app-reviews (`appId` / `languages` / `filter` / `maxReviews` / `stopAtRecommendationId`)・steam-user-reviews (`steamId` / `maxPages` / `language`)。Steam は共通で `politeDelayMs` | 0 成功 / 2 引数の誤り・未知の adapter / 1 取得の失敗 (`canalis: <message>`) |
| `notion-public-crawl <url> ...` | `crawlPublicPages` の結果 (`rootUrl` / `pages` / `errors` / `truncated`) を 1 行の JSON | 0 (ページごとの失敗は `errors`) / 2 引数の誤り |
| `steam-review-summary --app-id <N> [--polite-delay ms]` | Steam のレビュー集計 (`query_summary`、`total_reviews` など。無ければ `{}`) を 1 行の JSON | 0 / 2 引数の誤り / 1 取得の失敗 |
| `website-parse --url <url>` | 標準入力の HTML を fallback パーサで解析した `{title?, text, links}` を 1 行の JSON (取得はしない。利用者が自分の取得規則で取った HTML を渡す) | 0 / 2 引数の誤り / 1 入力が 64 MiB を超えた |

挙動の要点 (TS 版からの差の経緯は `native/docs/port-notes/`):
- `--max-depth` / `--max-pages` などの数値が整数でなければ usage + exit 2。
- notion-public の `strictScroll` / `--strict-scroll` (既定 off): ページの高さが 2 回続けて変わらないまでスクロールし、`maxScrolls` に達したらそのページを失敗にする (`crawl` は exit 1、`notion-public-crawl` は `errors` に積む)。既定は、高さが 1 回変わらなければ止め、上限に達しても黙って続ける。全文を取り切る必要がある利用者 (Concordia の本文確認) が指定する。
- notion-public は導入済みの Edge / Chrome を使う (env `CANALIS_BROWSER` で実行ファイルを指定可)。
- website と notion-public は、既定で private network (loopback・社内アドレス等) のページを取得しない。

### `notion-crawl`

→ [feature/notion-crawl-cli.md](../feature/notion-crawl-cli.md)。出力 `<out>/notion/<databaseId>/<stamp>.jsonl`。

| exit | 条件 |
|---|---|
| 0 | クロール成功 |
| 2 | databaseId 欠落 / token 未設定 / 数値の誤り |
| 1 | 例外 (`canalis: <message>` を stderr) |

### `config` サブコマンド (設定 UI)

token は暗号化保存、非シークレットは平文 ([data/config-store.md](../data/config-store.md))。

| サブコマンド | 用途 |
|---|---|
| `config set notion.token [value]` | token を暗号化保存 (value 省略で非表示入力 / `echo … \| …` でパイプ可) |
| `config set notion.version <v>` | Notion-Version (平文) |
| `config set notion.minIntervalMs <ms>` | レート間隔 ms (平文) |
| `config unset notion.token` | token 削除 |
| `config show` | 設定一覧 (token は末尾 4 文字マスク表示、出所 env/config/none) |
| `config path` | config.json のパス表示 |

## 環境変数

- `NOTION_TOKEN` — あれば config の暗号化トークンより優先。
- `CANALIS_CONFIG_PATH` / `CANALIS_MASTER_KEY` — config 保存先 / 復号 master 鍵 ([setup/configuration.md](../setup/configuration.md))。
- `NOTION_VERSION` / `NOTION_MIN_INTERVAL_MS` — あれば config の `notion.version` / `notion.minIntervalMs` より優先。
- `CANALIS_BROWSER` — notion-public が使うブラウザの実行ファイル。
- `DISCORD_BOT_TOKEN` — discord / discord-guild で config に token が無いときに使う。

## C++ API (フルパイプライン)

CLI は ① + raw のみ。②→③ を含む実行は C++ から `canalis::runner::run_pipeline(manifest, deps)` を呼ぶ
([feature/manifest.md](../feature/manifest.md))。ターゲットは [setup/installation.md](../setup/installation.md) の表。

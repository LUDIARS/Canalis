# feature: notion-crawl CLI (standalone ① + raw 保存)

## 目的

②/③ のサービス固有コード無しで動く範囲 = **① Crawl + raw 保存**だけを提供する standalone エントリ。
Tirocinium の `scripts/notion-crawl` を置き換える。実体: `native/src/cli/commands.cpp` (`notion_crawl`)。

## 振る舞い

```
canalis notion-crawl <databaseId> [--out <dir>] [--max-depth N] [--max-pages N]
```

入力 = Notion database id + オプション →

1. `config::resolve_notion_token()` で token 解決 (env `NOTION_TOKEN` 優先 → config の暗号化トークン)。
   未設定なら exit 2 + 案内メッセージ。
2. 非シークレット設定 (version / minInterval) は env (`NOTION_VERSION` / `NOTION_MIN_INTERVAL_MS`) 優先 → config の値を Notion クライアントへ渡す。
3. `crawl::notion::NotionSource::crawl({databaseId, token, {maxDepth, maxPages}})` で `RawRecord` の列を取得。
4. `save::JsonlRawSink({<out>/notion/<databaseId>})` で JSONL 保存。

出力 = `<out>/notion/<databaseId>/<timestamp>.jsonl` (既定 `--out data/raw`)。
標準出力に `crawled <n> records → …` を表示。

## 引数

| 引数 | 既定 | 説明 |
|---|---|---|
| `<databaseId>` | (必須) | Notion database id。無ければ usage + exit 2 |
| `--out <dir>` | `data/raw` | 出力ルート。実配置は `<dir>/notion/<databaseId>/` |
| `--max-depth N` | (adapter 既定 3) | クロール深さ。整数でなければ usage + exit 2 |
| `--max-pages N` | (adapter 既定 500) | 最大ページ数。整数でなければ usage + exit 2 |

## config サブコマンド

`canalis config …` で token 等の設定 UI を提供する → [interface/cli.md](../interface/cli.md) / [data/config-store.md](../data/config-store.md)。

## 制約 / 現状

- CLI は crawl + raw 保存のみ。②→③ を含むフルパイプラインは C++ から `runner::run_pipeline()` を呼ぶ。
- 未知コマンドは `commands: notion-crawl, config, crawl, notion-public-crawl, website-parse, steam-review-summary` を stderr に出して exit 2。

関連: [feature/crawl-stage.md](./crawl-stage.md) / [interface/cli.md](../interface/cli.md)

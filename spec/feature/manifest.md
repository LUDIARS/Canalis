# feature: マニフェスト (パイプライン宣言)

## 目的

各サービスがコードでなく宣言データでパイプラインの流れを定義する「フォーマット」。
`canalis::runner::run_pipeline(manifest, deps)` が解釈する。書式は **JSON だけ**で、`core::load_manifest()` で読み込む (YAML は読まない)。

正本: `native/src/canalis/core/manifest.hpp` (`Manifest` / `load_manifest` / `manifest_from_json`)。

## スキーマ (`Manifest`)

| キー | 形 | 説明 |
|---|---|---|
| `pipeline` | 文字列 | 必須。ログ / レポート用の名前 |
| `crawl.sources` | `[{ adapter, config }]` | ①取得元 (複数可) |
| `crawl.rawSave` | `{ adapter, accepts, config? }` | 任意: raw verbatim 保存 |
| `transform` | 文字列 | ②Transform の adapter 名 (省略時は crawl + rawSave のみ) |
| `save` | `[{ adapter, accepts, config? }]` | ③保存先 (複数可) |
| `replayFrom` | `{ adapter, accepts, config? }` | 任意: 再処理の起点 |

`accepts` は `"raw" | "rdb" | "kg" | "ft"`。C++ では `core::Manifest` / `SourceSpec` / `SinkSpec` (キーは snake_case: `raw_save`・`replay_from`)。

`adapter` 名 → インスタンスの解決はサービス側が `deps` 注入で行う (core はグローバル registry を持たない)。

## 例 (DESIGN より)

```json
{
  "pipeline": "tr-companies",
  "crawl": {
    "sources": [{ "adapter": "notion", "config": { "databaseId": "..." } }],
    "rawSave": { "adapter": "jsonl", "accepts": "raw", "config": { "dir": "data/raw/tr" } }
  },
  "transform": "tr:company-normalize",
  "save": [
    { "adapter": "postgres",  "accepts": "rdb" },
    { "adapter": "reco-kuzu", "accepts": "kg" }
  ]
}
```

postgres は企業の行、reco-kuzu は推薦タグの関係 (graph) を受ける。

## ローダ (`load_manifest`)

- JSON として読む。拡張子 `.yaml` / `.yml` は JSON への変換を案内して `std::runtime_error` (spec/plan/cpp-port.md D3。既存の YAML manifest は JSON に変換して使う)。
- 入力は確保の前に上限をかける。読めない・壊れた JSON は `std::runtime_error`。
- 最小バリデーション: `pipeline` (string) と `crawl` (object) が必須、欠ければ `std::runtime_error`。

## 振る舞い上の制約

- `save[].accepts` は対応 sink の `accepts()` と一致必須 (runner が突合、不一致は `std::runtime_error`)。
- `replayFrom` + `deps.replay_loader` 指定時は crawl.sources を起点にしない ([feature/replay.md](./replay.md))。

関連: [feature/pipeline-overview.md](./pipeline-overview.md) / [data/sink-envelope.md](../data/sink-envelope.md)

# feature: 再処理 (replay)

## 目的

①→②が常に `RawRecord` の列で受け渡されるので、raw store はその同じ形のバッファになる。
②のロジックを変えたら**再クロールせず** raw store → ② → ③ で焼き直せる。
クロールはレート制限 / 元データ消失 / コスト高なので、これが実運用で効く。

## 振る舞い

`runner::run_pipeline(manifest, deps)` (`native/src/canalis/runner/runner.hpp`):

- `manifest.replayFrom` があり、かつ `deps.replay_loader` が注入されていれば **replay モード**
  (`RunReport.mode = "replay"`)。
- replay 時は `deps.replay_loader(manifest.replay_from)` で `RawRecord` の列を読み込み、
  crawl.sources を起点にしない。
- replay 時は **raw 保存をスキップ**する (replay 元を上書きしない)。
- 以降の ②→③ は crawl モードと同一。

## raw store の読み戻し (参照実装)

`native/src/canalis/save/raw_writer.hpp`:

- `save::load_raw_records_from_file(file)` — 1 本の JSONL を `RawRecord` の列に復元。
- `save::load_raw_records_from_dir(dir)` — ディレクトリ内の `*.jsonl` をファイル名昇順で連結。

`deps.replay_loader` はこれらを使って `SinkSpec` (raw store の場所) から `RawRecord` の列を返す関数として注入する。

## 例 (manifest)

```json
"replayFrom": { "adapter": "jsonl", "accepts": "raw", "config": { "dir": "data/raw/tr" } }
```

関連: [data/raw-jsonl-store.md](../data/raw-jsonl-store.md) / [feature/manifest.md](./manifest.md)

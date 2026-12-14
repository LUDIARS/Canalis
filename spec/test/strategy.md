# test: テスト戦略

ランナー = ctest (`native/tests/**/<name>_tests.cpp` を 1 本ずつ実行ファイルにして登録、テスト名は `<ディレクトリ>.<name>`)。
CI (`.github/workflows/ci.yml`) は ubuntu で `cmake -S native -B build` → `cmake --build build` → `ctest --test-dir build` を実行する。
Release の添付 (`release-bundle.yml`) も Windows / Linux それぞれでビルドの後に ctest を通す。

設計原則 (DESIGN §0.1) どおり、決定論処理が主なのでテストは外部通信せず **偽のサーバ・記録した応答・注入**で契約を固定する。
各 ①source は API / 取得関数 / `PageFetcher`、②/③は executor / runner を注入できるよう作られている。

## 種別と担保するもの

| 種別 | 対象テスト | 何を担保するか |
|---|---|---|
| ビルド | `cmake --build` (`/W4 /WX`・`-Wall -Wextra -Wpedantic -Werror`) | 警告なしで通る (契約の型整合) |
| ①→RawRecord 契約 | `crawl.notion` / `crawl.notion_public` / `crawl.reddit_youtube` / `crawl.website` / `crawl.discord` / `crawl.steam` | 偽の API / fetcher で、各 source が `RawRecord` (source/sourceId/fetchedAt/text/raw/meta) を仕様どおり詰めること |
| golden (互換) | `native/tests/golden/*.gen.mjs` が作った fixtures を読む各テスト | 暗号化 config の往復・Steam のパース・website の fallback パーサが、TS 版 (v0.9.0) と同じ結果を出すこと |
| HTTP / CDP | `infra.http_client` / `infra.cdp_client` | 期限・応答の上限・SSRF 対策・転送の制限、偽のブラウザ (pipe の相手) との CDP のやりとり |
| manifest / runner | `runner.runner` | JSON manifest の読み込みと必須フィールド (pipeline/crawl) の検査、YAML の拒否、①→raw→②→③ の振り分け・replay |
| ②→③ 契約 | `save.writers` / `save.raw_writer` | Postgres の upsert 文・Kuzu の MERGE の生成と注入した実行関数への受け渡し、`FtSink` の data.jsonl + job.json と runner の起動 (実 FT はしない) |
| 分類カスケード・LLM executor | `llm.llm` | Tier0(決定論) で取れれば LLM を呼ばず、取れなければ次段へ委ねて tier を記録すること。偽のサーバで chat/completions の要求・応答・エラー処理 |
| config ストア | `config.store` | token 暗号化往復で復元、非シークレット平文、解決順 (env 優先→config)、マスク表示 |
| CLI | `cli.cli` | 実行ファイル `canalis` を起動し、引数・出力・終了コードを確かめる |

golden の fixtures を作り直すときは `native/tests/golden/*.gen.mjs` を node で実行する (Node の組み込みだけを使う。ビルドやテストの実行には Node は要らない)。

## 担保していない範囲 (現状)

- 実 Notion / YouTube / Reddit / Discord / Steam API への live 通信 (偽のサーバ・記録した応答で契約固定のみ)。
- 実 DB (Postgres / Kuzu) での通電 (SQL / Cypher の生成と受け渡しまで)。
- notion-public の実ブラウザ描画は `infra.browser_e2e` だけで、`CANALIS_BROWSER_E2E=1` のときだけ動く (loopback の偽のページを取り、外への通信は塞ぐ)。CI では動かさない。
- FT runner (Python) の実学習 (runner は偽物。`runners/ft/` の `--dry-run` でデータ契約のみ確認可)。

関連: [feature/pipeline-overview.md](../feature/pipeline-overview.md) / [interface/sink-executors.md](../interface/sink-executors.md)

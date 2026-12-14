# Canalis — Claude 向けメモ

LUDIARS 共有データ取込パイプライン基盤。略称 **Ci**。

## これは何か

外部データを ① crawl → ② clean/categorize → ③ save の 3 ステージで取り込む共有 lib。
契約 (型) で疎結合。Tr の Notion クローラ / Di の外部コメント収集を載せ替えるために作成。
C++20 だけ (`native/`、ターゲット `canalis::*` と実行ファイル `canalis`)。TS 版は v0.9.0 で退役し、npm には publish しない。

## 鉄則 (踏み外し厳禁)

- **LLM をできる限り排除する。** 共有 lib に LLM 依存を足さない (SDK/API キー禁止)。
  整形は決定論 (セレクタ/正規表現/Lector/辞書/ルール) が第一。LLM はサービス ② の opt-in のみ
  (`canalis::llm` に隔離し、core / crawl / save からは使わない)。
- **②Transform を共有 lib に置かない。** ②はサービス固有 = 各サービスリポ。
  共有 lib は ①adapter / ③writer / 契約 / runner だけ (規約 §3)。
- **③writer に table-map/射影/サービス知識を入れない。** ②が最終形まで作り、③は verbatim 書込。
- **③writer に DB ドライバを直接依存させない。** `canalis::save::SqlExecutor` / `CypherExecutor` (`std::function`) を注入。FT も `FtRunner` を注入。

## branch 運用

- substantive な編集は feat/ ブランチ + PR (main 直編集しない)。
- Ars 配下なので CI green ならオートマージ (squash+delete) 可。

## 関連

- `共通スクレイピングlib構想` (取得層の前身) / **Lector** (HTML→構造化、②で利用)。
- 移植元: Tirocinium `packages/notion` + `scripts/notion-crawl`。
- 設計詳細: `DESIGN.md`。C++ 化の経緯: `spec/plan/cpp-port.md`・`native/docs/port-notes/`。
- ビルドとテスト: `native/README.md` (`cmake -S native -B build` → `ctest --test-dir build`)。

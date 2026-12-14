# Canalis

> ラテン語で「管・水路」。LUDIARS 共有**データ取込パイプライン基盤**。

外部データを **① crawl/scrape → ② clean/categorize → ③ save/import** の 3 ステージで
取り込む。各ステージは型 (契約) で疎結合に接続され、サービスは **マニフェスト**で流れを宣言する。

- **① Crawl** — 取得元 adapter (汎用)。website・notion-public・notion (公式 API)・youtube・reddit・discord・steam。
- **② Clean** — サービス内部仕様への整形・分類 (**サービス固有**、各リポに置く)。
- **③ Save** — 保存先 writer (汎用)。`raw(jsonl)` / `postgres` / `kuzu` / `ft`。

C++20 の静的ライブラリと実行ファイル `canalis` で、ソースは `native/` にある。
TS 版 (npm `@ludiars/canalis`) は v0.9.0 が最後で、今後は publish しない (経緯は `spec/plan/cpp-port.md`)。

## 設計原則

- **LLM をできる限り排除する。** 共有 lib は LLM 依存ゼロ。整形は決定論 (セレクタ/正規表現/
  パーサ/辞書/ルール) を第一とし、LLM はサービス ②の中の opt-in に限る。詳細は `DESIGN.md §0.1`。
- **整形の知識は ②に集約、③は verbatim 書込。** ③writer は DB エンジン 1 種につき 1 個で全サービス共有。
- **共有 lib は 1 サービス専用ロジックを持たない。** ②は各サービスリポ。

## 入手

**ビルド済みの実行ファイル (GitHub Release)**: Release の asset を取り、同じ Release の `<asset>.sha256` (SHA-256 の 16 進 1 行) と照合してから展開する。

| asset | 中身 |
|---|---|
| `canalis-windows-x64.zip` | `canalis.exe` と、同じフォルダに置く OpenSSL 3 / MSVC ランタイムの DLL、`BUILD.json` (版・commit・build 時刻) |
| `canalis-linux-x64.tar.gz` | `canalis` と `BUILD.json`。OpenSSL 3 は OS のもの (`libssl3`) を使う |

```bash
curl -LO https://github.com/LUDIARS/Canalis/releases/download/<tag>/canalis-linux-x64.tar.gz
curl -LO https://github.com/LUDIARS/Canalis/releases/download/<tag>/canalis-linux-x64.tar.gz.sha256
echo "$(cat canalis-linux-x64.tar.gz.sha256)  canalis-linux-x64.tar.gz" | sha256sum -c -
mkdir canalis && tar -xzf canalis-linux-x64.tar.gz -C canalis
```

Release への添付は `.github/workflows/release-bundle.yml` が Release の公開時に行う (既存 Release への後付けは workflow_dispatch で tag を指定)。

**ソースからビルド**: CMake 3.24 以上・C++20 のコンパイラ・OpenSSL 3 が要る。手順と依存の指定は `native/README.md`。

```bash
cmake -S native -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build -j2
ctest --test-dir build --output-on-failure -j2   # 実行ファイルは build/bin/canalis
```

ブラウザは同梱しない。notion-public は導入済みの Edge / Chrome を CDP で使う (別のブラウザは env `CANALIS_BROWSER` に実行ファイルのパスを入れる)。

## 使い方 (実行ファイル `canalis`)

```bash
# Notion token を暗号化して config.json に保存 (env を使わない設定 UI)
canalis config set notion.token            # 対話入力 (echo 非表示)
#   または: echo "$NOTION_TOKEN" | canalis config set notion.token
canalis config show                        # token はマスク表示

# Notion DB をクロールして raw JSONL に保存 (Tr scripts/notion-crawl 置換)
canalis notion-crawl <databaseId> --out data/raw      # → data/raw/notion/<databaseId>/<stamp>.jsonl

# 任意の adapter で取得し、RawRecord を 1 行 1 件の JSON で標準出力へ
canalis crawl website --config '{"url":"https://example.com/"}'
canalis crawl notion-public --config @notion-public.json
```

トークンは `config.json` (作業ディレクトリ直下・gitignore、env `CANALIS_CONFIG_PATH` で変更可) に **salt 付き AES-256-GCM** で暗号化保存される
(Excubitor と同方式)。master 鍵は env `CANALIS_MASTER_KEY` → 無ければマシン束縛値 (hostname+user)。
非シークレット (`notion.version` / `notion.minIntervalMs`) は平文。env `NOTION_TOKEN` があればそちらを優先。

| `config` サブコマンド | 用途 |
|---|---|
| `config set notion.token [value]` | token を暗号化保存 (value 省略で非表示入力 / パイプ可) |
| `config set notion.version <v>` | Notion-Version (平文) |
| `config set notion.minIntervalMs <ms>` | レート間隔 ms (平文) |
| `config unset notion.token` | token 削除 |
| `config show` | 設定一覧 (token マスク) |
| `config path` | config.json のパス |

ほかのコマンド (`notion-public-crawl`・`website-parse`・`steam-review-summary`)、adapter ごとの config のキー、終了コードは `spec/interface/cli.md`。

## C++ から組み込む (add_subdirectory)

Canalis を submodule にして `native/` を `add_subdirectory` し、必要なターゲットをリンクする。詳細 (依存の共有・`CANALIS_COMPILE_BEAST`) は `native/README.md` の「他のプロジェクトから組み込む」。

```cmake
add_subdirectory(lib/canalis/native ${CMAKE_BINARY_DIR}/_canalis EXCLUDE_FROM_ALL)
target_link_libraries(my_app PRIVATE canalis::runner canalis::crawl canalis::save)
```

フルパイプライン (① → raw 保存 → ② → ③) は `canalis::runner::run_pipeline` に manifest (JSON) と実体を渡して動かす。

```cpp
#include "canalis/core/manifest.hpp"
#include "canalis/runner/runner.hpp"
#include "canalis/save/postgres_writer.hpp"
#include "canalis/save/raw_writer.hpp"

const auto manifest = canalis::core::load_manifest("pipelines/tr.json");  // YAML は読まない (JSON のみ)
canalis::save::JsonlRawSink jsonl({"data/raw/tr", std::nullopt});
canalis::save::PostgresSink postgres(my_sql_executor);   // DB ドライバは利用者側 (SqlExecutor を注入)
canalis::runner::PipelineDeps deps;
deps.sources["notion"] = &my_notion_source;                // core::JsonSource の実装
deps.transforms["tr:company-normalize"] = &my_transform;   // ② はサービス側
deps.sinks["jsonl"] = &jsonl;
deps.sinks["postgres"] = &postgres;
const auto report = canalis::runner::run_pipeline(manifest, deps);
```

詳細・契約・マニフェスト仕様は **`DESIGN.md`**。

## ステータス

① adapter・契約・runner・③ writer・llm・CLI を C++ で実装済み (移植の経緯は `spec/plan/cpp-port.md`)。実 DB との結合テストは未。
残タスクは `DESIGN.md §6`。

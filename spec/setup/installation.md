# setup: インストール / ビルド / 配布

実行ファイル `canalis` と C++20 の静的ライブラリ (`native/`)。正本: `native/CMakeLists.txt` / `native/cmake/` / `.github/workflows/` (`ci.yml`・`release-bundle.yml`)。

## 前提

- CMake 3.24 以上・C++20 のコンパイラ (CI: Visual Studio 2022 / Ubuntu の GCC)・Ninja (任意)。
- OpenSSL 3 (システムのもの。Windows は OpenSSL-Win64 を `-DOPENSSL_ROOT_DIR` で渡す、Linux は `libssl-dev`)。
- Boost (Asio / Beast、ヘッダのみ)・nlohmann_json・Lorica は configure のときにハッシュ / commit 固定で取る ([native/docs/DEPENDENCIES.md](../../native/docs/DEPENDENCIES.md))。
- `notion-public` adapter は導入済みの Edge / Chrome を CDP pipe で使う (env `CANALIS_BROWSER` → Edge → Chrome の順に探す)。ブラウザはダウンロードしない。
- FT runner (`runners/ft/`) は core 外。Python + WSL2/Linux + CUDA 前提 (`runners/ft/requirements.txt`)。

## ビルド済みの実行ファイルを使う (GitHub Release)

| asset | 中身 |
|---|---|
| `canalis-windows-x64.zip` | `canalis.exe` と、同じフォルダに置く OpenSSL 3 / MSVC ランタイムの DLL、`BUILD.json` |
| `canalis-linux-x64.tar.gz` | `canalis` と `BUILD.json` (OpenSSL 3 は OS の `libssl3` を使う) |

- `releases/download/<tag>/<asset>` で取り、同じ Release の `<asset>.sha256` (SHA-256 の 16 進 1 行) と照合してから展開する。
- `BUILD.json` は `{name, tag, commit, os, builtAt}`。
- 添付は `release-bundle.yml` が Release の公開時に行う (既存 Release への後付けは workflow_dispatch で tag を指定)。

## ソースからビルドする

```bash
cmake -S native -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build -j2
ctest --test-dir build --output-on-failure -j2   # 実行ファイルは build/bin/canalis
```

Windows (Visual Studio 2022) は `-G "Visual Studio 17 2022" -A x64 -DOPENSSL_ROOT_DIR=<OpenSSL の場所>`。
取得済みの依存を使う指定 (`FETCHCONTENT_SOURCE_DIR_*` など) は [native/README.md](../../native/README.md)。

## C++ から組み込む

submodule にして `add_subdirectory(<canalis>/native …)` し、ターゲットをリンクする ([native/README.md](../../native/README.md) の「他のプロジェクトから組み込む」)。

| ターゲット | 内容 |
|---|---|
| `canalis::core` | 契約 (raw_record / envelope / pipeline / manifest) |
| `canalis::crawl` | ①adapter (website / notion-public / notion / youtube / reddit / discord / steam) |
| `canalis::save` | ③writer + `command_runner` |
| `canalis::runner` | `run_pipeline` |
| `canalis::config` | 暗号化 config |
| `canalis::llm` | opt-in LLM 機構 (core/crawl/save とは別系統) |
| `canalis::base` / `canalis::infra` | 下回り (JSON・HTTP クライアント・ブラウザ)。上のターゲットが使う |

## 公開

- GitHub Release に OS 別の実行ファイルを付ける (上記)。
- npm (GitHub Packages の `@ludiars/canalis`) は v0.9.0 が最後で、今後は publish しない。既存の版は消していない (spec/plan/cpp-port.md §9 段階 7)。

関連: [setup/configuration.md](./configuration.md) / [test/strategy.md](../test/strategy.md)

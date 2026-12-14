# data: config.json (設定ストア)

作業ディレクトリ直下の `config.json` に保持する設定。`notion.token` のみ暗号化、非シークレットは平文。
正本: `native/src/canalis/config/store.hpp` + `native/src/canalis/config/crypto.hpp`。
形式は TS 版 (v0.9.0 まで) と同じで、TS 版で保存した config.json もそのまま読める。

## 保存先 / master 鍵

- パス: env `CANALIS_CONFIG_PATH` → 無ければ `<cwd>/config.json` (`.gitignore` 済、コミットされない)。
- master 鍵: env `CANALIS_MASTER_KEY` → 無ければマシン束縛値 `canalis:<hostname>:<username>`。

## スキーマ (JSON)

```jsonc
{
  "notion": {
    "tokenEnc": { /* EncryptedBlob。暗号化済 integration token */ },
    "version": "2022-06-28",     // Notion-Version ヘッダ (非シークレット・平文)
    "minIntervalMs": 350         // API 呼出最小間隔 ms (非シークレット・平文)
  }
}
```

すべて任意。CLI から触れるキー: `notion.token` / `notion.version` / `notion.minIntervalMs`。

## EncryptedBlob (暗号化トークン)

salt 付き AES-256-GCM (Excubitor の secrets 暗号と同方式。OpenSSL の EVP で実装)。全フィールド base64。

```jsonc
{ "v": 1, "salt": "...", "iv": "...", "tag": "...", "data": "..." }
```

- 鍵導出 = `scrypt(masterSecret, salt, 32)` (N=16384, r=8, p=1)。salt はレコード毎ランダム (16 bytes)、iv 12 bytes。
- master 鍵が変わると復号失敗 → `config::get_stored_token()` は `std::nullopt` を返す (例外にしない)。

## 解決順 (crawl 時)

- token: env `NOTION_TOKEN` 優先 → 無ければ `config.json` の暗号化トークンを復号。
- 非シークレット: `config::notion_settings()` が env `NOTION_VERSION` / `NOTION_MIN_INTERVAL_MS` を優先し、
  無ければ config の `version` / `minIntervalMs` を返す。Notion クライアントは env を書き換えず、この値を引数で受け取る。

関連: [interface/cli.md](../interface/cli.md) (config サブコマンド) / [setup/configuration.md](../setup/configuration.md)

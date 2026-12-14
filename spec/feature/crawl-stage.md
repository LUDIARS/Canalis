# feature: ① Crawl ステージ (取得元 adapter)

## 目的

取得元から生データを取得し、source 非依存の `RawRecord` の列へ正規化する汎用ステージ。
adapter (`Source` 実装) を足せば取得元が増える。実体は `native/src/canalis/crawl/<source>/`。

## 契約 (`Source`)

```cpp
// native/src/canalis/core/pipeline.hpp
template <class Config>
class Source {
public:
    virtual std::string_view name() const = 0;                       // manifest の crawl.sources[].adapter と突合
    virtual std::vector<RawRecord> crawl(const Config& config) = 0;  // 失敗は例外
};
using JsonSource = Source<Json>;  // manifest / runner から使う形 (config を JSON のまま受ける)
```

各 source は実 API/ブラウザを叩く部分を取得関数 / API / `PageFetcher` 等で**注入可能**にしており、
テストは偽のサーバ・記録した応答で `①→RawRecord` 契約を固定する。`now` も注入可 (fetchedAt の決定性)。
CLI からは `canalis crawl <adapter> --config <JSON>` で同じ adapter を使える ([interface/cli.md](../interface/cli.md))。

## 実装済 adapter (実物)

| adapter `name` | 取得元 | 主な config | 認証 |
|---|---|---|---|
| `notion` | Notion DB クロール (Tr packages/notion 移植) | `databaseId` / `token?` / `crawl?{maxDepth,maxPages}` | integration token |
| `notion-public` | 公開 Notion ページ (導入済みの Edge / Chrome を CDP で描画) | `url` / `options?{timeout,scrollDelay,maxScrolls,strictScroll}` | 不要 |
| `youtube` | YouTube Data API v3 コメントスレッド | `videoId` / `apiKey` / `maxResults?` / `textFormat?` | API キー |
| `reddit` | Reddit 公開 JSON API (posts / comments) | `subreddit?` / `postId?` / `limit?` / `sort?` / `mode?` | 不要 (User-Agent 必須) |
| `website` | 任意 URL の HTML 取得 → 構造化テキスト | `url` / `userAgent?` / `timeoutMs?` | 不要 |
| `discord` / `discord-guild` | Discord REST API v10 (チャンネル / ギルド) | `channelId` または `guildId` / `token?` / `options?` | Bot token |
| `steam-new-releases` | Steam store 検索の新作一覧 (リリース日降順、`results_html` を決定論パース) | `maxApps?` / `countryCode?` / `language?` | 不要 |
| `steam-app-reviews` | Steam appreviews API (cursor 全件、`stopAtRecommendationId` で増分打ち切り) | `appId` / `languages?` / `maxReviews?` | 不要 |
| `steam-user-reviews` | steamcommunity プロフィールの全レビュー (HTML 決定論パース、非公開は空) | `steamId` (SteamID64) / `maxPages?` | 不要 |

> `website` は `HtmlParser` を注入する口を持つ (Lector 接続用)。未注入時はタグ除去 + タイトル抽出の
> フォールバックパーサを使う。

### steam (新作一覧 / アプリ別レビュー / ユーザ別レビュー) (SPEC-CRAWL-STEAM)

3 系とも取得関数 / `sleep` / `now` 注入可・polite delay 既定 1200ms・API キー不要。
集計だけ欲しい場合は `steam::fetch_app_review_summary(http, appId)` (num_per_page=0) が `total_reviews` を
1 リクエストで返す (レビュー数閾値のフィルタ用。CLI は `canalis steam-review-summary`)。ユーザ別レビューに公式 API は無いため
steamcommunity プロフィール `recommended` ページをマーカー切り出し + タグ除去で決定論パースする
(SteamID64 以外は fail-fast、非公開プロフィールは空配列)。SteamID64 は `meta.steamId` に保持し、
同一人物の横断同定 (ペルソナ元データ化) は利用側 ② (Discutere `steam-persona`) が行う。
外部から受ける app ID・ページ/件数上限・API filter は URL を組み立てる前に検証し、リダイレクトは
同じホストの https への転送だけを最大 3 回たどる (個人用 URL を設定した人は `/profiles/<SteamID64>/…` が
`/id/<名前>/…` へ 302 で送られるため。別ホスト・http への転送は拒否する)。取得失敗時の例外には、
SteamID64 を含むリクエスト URL や転送先を出力しない。

## 振る舞い

入力 = adapter 固有 config → 処理 = 取得元 API/ブラウザを叩いてページ送り等で全件取得 →
出力 = `RawRecord` の列 (`source` / `sourceId` / `fetchedAt` / `text` / `raw` / `meta` を埋める)。

各 source の `raw` / `meta` への詰め方は [data/raw-record.md](../data/raw-record.md)、
外部エンドポイントの前提は [interface/external-sources.md](../interface/external-sources.md)。

## 制約 / 現状

- youtube / reddit / website / discord は Di 用に追加済。Lector を parse に組み込む口 (`HtmlParser` の注入) は未配線部あり。
- website / notion-public は既定で private network (loopback・社内アドレス等) を取得しない。
- crawl はレート制限 / 元データ消失 / コスト高なので、raw 保存 → replay が実運用で効く ([feature/replay.md](./replay.md))。

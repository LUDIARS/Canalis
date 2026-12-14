# interface: 外部取得元 (① crawler が叩く外部 contract)

①Crawl adapter が叩く外部ソースのエンドポイント・認証・前提。実体は `native/src/canalis/crawl/<source>/`。
各 adapter は取得関数 / API / `PageFetcher` を注入可能にしており、テストは偽のサーバ・記録した応答で実通信せず契約検証する。
通信は Canalis の HTTP クライアント (`native/src/canalis/infra/http_client.hpp`、期限・応答の上限・SSRF 対策) が行う。
config は `canalis crawl <adapter> --config` に渡す JSON のキー (camelCase) で書く。C++ の Config 構造体では snake_case。

## notion (Notion API)

- adapter: `crawl::notion::NotionSource` (`native/src/canalis/crawl/notion/`、Tr packages/notion 移植)。
- 認証: integration token (`config.token` / env `NOTION_TOKEN`)。`Notion-Version` ヘッダは env `NOTION_VERSION`。
- config: `{ databaseId, token?, crawl?: { maxDepth?, maxPages? } }`。
- 前提: database id を起点に再帰クロール。`crawl.maxDepth` / `maxPages` で抑制。

## notion-public (公開 Notion ページ / ブラウザ)

- adapter: `crawl::notion_public::NotionPublicSource` (`BrowserFetcher` でブラウザ描画)。token 不要。
- config: `{ url, options?: { timeout=30000, scrollDelay=800, maxScrolls=15, strictScroll=false } }`。`strictScroll` の意味は [interface/cli.md](./cli.md)。
- 前提: 導入済みの Edge / Chrome を CDP pipe で使う (env `CANALIS_BROWSER` → Edge → Chrome の順に探す。ダウンロードはしない、[setup/installation.md](../setup/installation.md))。スクロールで遅延ロードを取り込む。
- 既定で private network (loopback・社内アドレス等) のページは取得しない。

## youtube (YouTube Data API v3)

- base: `https://www.googleapis.com/youtube/v3` (`commentThreads`)。
- 認証: API キー (`config.apiKey`)。
- config: `{ videoId, apiKey, maxResults=100, textFormat='plainText' }`。
- 前提: `part=snippet`、`nextPageToken` でページ送りし `maxResults` まで取得。非 200 は例外。

## reddit (公開 JSON API)

- base: `https://www.reddit.com`。posts=`/r/<sub>/<sort>.json`、comments=`/r/<sub>/comments/<postId>.json`。
- 認証: 不要。ただし **User-Agent 必須** (`Canalis-Crawler/1.0 (LUDIARS; +https://github.com/LUDIARS)`)。
- config: `{ subreddit? | postId?, subredditForPost?, limit?, sort?='hot', mode?='posts'|'comments' }`。
- 前提: comments は `[postListing, commentsListing]` の 2 要素配列。`t1` コメントを再帰 flatten。

## website (任意 HTML)

- 任意 URL を取得 (`User-Agent`=`Canalis-Crawler/1.0 …`、timeout 既定 10000ms、応答本文の上限 16 MiB)。既定で private network は取得しない。
- config: `{ url, userAgent?, timeoutMs? }`。
- HTML→構造化テキストは `HtmlParser` を注入 (Lector 接続口)。未注入時はタグ除去フォールバック (`fallback_parse`)。

## discord (Discord REST API v10)

- base: `https://discord.com/api/v10`。channels/messages・guilds/channels・guilds/threads/active・archived threads。
- 認証: Bot token (`config.token` / env `DISCORD_BOT_TOKEN`)。
- config (channel): `{ channelId, token?, guildId?, options?: { maxMessages=100, before?, after?, oldestFirst? } }`。
- config (guild): `{ guildId, token?, channelTypes?=[0,5,15], excludeChannelIds?, options? }`。
- 前提: ページネーションは before/after カーソル。guild crawl は text/announcement/forum を走査。

## steam (Steam ストア / コミュニティ)

- adapter: `crawl::steam::SteamNewReleasesSource` / `SteamAppReviewsSource` / `SteamUserReviewsSource` (`native/src/canalis/crawl/steam/`)。
- 認証: 不要 (API キー不要)。HTML / JSON を決定論でパースする。転送は同じホストに限る。
- config: 新作一覧 `{ maxApps?, countryCode?, language? }`・アプリ別レビュー `{ appId, languages?, filter?, maxReviews?, stopAtRecommendationId? }`・ユーザ別レビュー `{ steamId, maxPages?, language? }`。共通で `politeDelayMs`。

関連: [feature/crawl-stage.md](../feature/crawl-stage.md) / [data/raw-record.md](../data/raw-record.md)

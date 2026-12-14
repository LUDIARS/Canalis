# interface: ③Sink の DB ドライバ注入 contract

③writer は DB ドライバに直接依存しない。consumer (サービス側) が driver で executor 関数を実装して注入する
(`save::SqlExecutor` / `save::CypherExecutor`)。これにより共有 lib は postgres / kuzu のドライバを依存に持たない。

## SqlExecutor (PostgresSink)

```cpp
// native/src/canalis/save/postgres_writer.hpp
using SqlExecutor = std::function<void(const std::string& query, const std::vector<Json>& params)>;
PostgresSink(SqlExecutor exec, std::string name = "postgres");
```

- パラメタ化クエリ (`$1, $2, …`) を実行する関数。値は返さない。失敗は例外。
- 例: libpqxx などのドライバで、`params` を `$1…` にバインドして `query` を実行するラムダを渡す。
- `PostgresSink` が生成する SQL は `INSERT INTO "table" (…) VALUES ($1,…) ON CONFLICT (…) DO UPDATE SET …`。

## CypherExecutor (KuzuSink)

```cpp
// native/src/canalis/save/kuzu_writer.hpp
using CypherExecutor = std::function<void(const std::string& query, const Json& params)>;
KuzuSink(CypherExecutor exec, KuzuSinkConfig config = {}, std::string name = "kuzu");   // config.key_prop
```

- named パラメタ (`$key`, `$p_<prop>`, `$fromKey`, `$toKey`) の object を渡す。
- 例: Kuzu の C++ API で `query` を prepare し、`params` の各値をバインドして実行するラムダを渡す。
- `KuzuSink` が生成する Cypher は `MERGE (n:Label {key:$key}) SET …` / `MATCH … MERGE (a)-[r:Rel]->(b) SET …`。
- **前提**: 対象 node/edge テーブルは事前にマイグレーションで作成済 (Kuzu 厳格スキーマ、サービスの責務)。

## raw / ft sink

- `JsonlRawSink` は driver 不要 (ファイル書き込みのみ) → [data/raw-jsonl-store.md](../data/raw-jsonl-store.md)。
- `FtSink` は `FtRunner` を注入 (外部プロセス起動) → [interface/ft-runner.md](./ft-runner.md)。

関連: [feature/save-stage.md](../feature/save-stage.md) / [data/sink-envelope.md](../data/sink-envelope.md)

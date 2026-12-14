# interface: opt-in ローカル LLM executor (`canalis::llm`)

②Transform が opt-in で注入する LLM 機構の境界。**別ターゲット `canalis::llm` に隔離**され、core/crawl/save は include もリンクもしない
(DESIGN §0.1)。SDK 依存・API キー要求は無い (Canalis の HTTP クライアント + base URL のみ)。正本: `native/src/canalis/llm/`。

## LlmExecutor (注入 contract)

```cpp
// native/src/canalis/llm/types.hpp
struct LlmRequest { std::string prompt; std::optional<std::string> system, model; std::optional<int> max_tokens; std::optional<std::int64_t> timeout_ms; };
struct LlmResponse { std::string text; std::optional<LlmUsage> usage; };   // LlmUsage{input_tokens, output_tokens}
using LlmExecutor = std::function<LlmResponse(const LlmRequest& request)>;
```

`SqlExecutor` / `CypherExecutor` / `FtRunner` と同じ「driver は注入」思想。失敗は例外 (②側で握って heuristic にフォールバック)。

## local_openai_executor

OpenAI 互換 `/v1/chat/completions` を叩く `LlmExecutor` を作る (`native/src/canalis/llm/local_openai.hpp`)。

```cpp
LlmExecutor local_openai_executor(LocalOpenAiOptions options);  // {base_url, model, api_key?, timeout_ms?, 差し替え用の取得関数}
```

- 対応: Ollama / vLLM / LM Studio / llama.cpp server (例 Ollama `http://localhost:11434/v1`, model `gemma…`)。
- POST `<baseUrl>/chat/completions` に `{ model, max_tokens, messages, stream:false }`。
  `system` があれば system message を前置。`api_key` 設定時のみ `Authorization: Bearer`。
- 既定 `max_tokens=4096` / `timeout=120000ms` (reasoning モデルの空応答を防ぐため広め)。
- 非 200 / 空 `message.content` は `std::runtime_error`。`usage` (prompt/completion tokens) をマップ。

## 分類カスケード機構 (LLM を極力呼ばない枠)

- `Cascade(tiers, {min_confidence})` — Tier0=決定論 `lexicon_scorer` / Tier1=注入ローカルモデル / Tier2=注入 LLM の順で評価。
  各段 `TierScorer` が `std::nullopt`=abstain なら次段、確信が出た段で打ち切り `ScoreResult.tier` に段 index を記録。
- `lexicon_scorer(config)` — 辞書・信号ベースの決定論スコアラ (LLM 非依存)。
- `executor_scorer(options)` — 注入 `LlmExecutor` を `TierScorer` 化。
- `to_classification_example(text, result)` — カスケード結果を FT(分類) 教師に変換 (tier フィルタで silver/gold 選別)。

関連: [feature/transform-stage.md](../feature/transform-stage.md) / [feature/ft-import.md](../feature/ft-import.md)

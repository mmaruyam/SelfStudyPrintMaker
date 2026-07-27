# Research & Design Decisions

## Summary

- **Feature**: `entitlement-and-free-limit`
- **Discovery Scope**: Complex Integration
- **Key Findings**:
  - StoreKit 2 は `Product.purchase()` の成功結果を `VerificationResult<Transaction>` として返すため、`.verified` だけを利用権へ反映し、付与後に `finish()` する必要がある。
  - 保留取引は購入結果だけでは完了せず、完了時には `Transaction.updates` で受信する。起動時の `Transaction.currentEntitlements` と継続監視が両方必要である。
  - `AppStore.sync()` は認証プロンプトを表示する可能性があるため、復元ボタンという明示的な利用者操作からのみ実行する。

## Research Log

### StoreKit 2 の取引確認・更新

- **Context**: 非消耗型の全機能解除を、安全に購入・復元・後続更新へ反映する必要がある。
- **Sources Consulted**: Apple公式 `Product.PurchaseResult`、`Transaction.Transactions`、`AppStore.sync()`。
- **Findings**:
  - 購入結果には成功、保留、利用者による取り消しがあり、成功はさらに検証済み／未検証に分岐する。
  - `Transaction.updates` はアプリ外・他端末を含む更新を送る非同期列であり、保留購入の完了もここで受信できる。
  - `currentEntitlements` は現在利用可能な取引を初期状態へ反映する用途に適し、`sync()` は明示的な復元操作に限定する。
- **Implications**: StoreKitを直接Viewから呼ばず、起動時同期・購入・復元・更新監視を一つのサービスに集約する。未検証取引は状態更新も `finish()` も行わない。

### 無料日次制限と生成契約

- **Context**: 失敗した生成で無料枠を失わず、連続タップで同日の複数生成が通らないことが必要である。
- **Sources Consulted**: プロジェクトの brief、roadmap、`worksheet-domain-generation` と `worksheet-creation-preview` の仕様。
- **Findings**:
  - 上流作成フローは `WorksheetSettings` の変換後に `ProblemGenerator` を呼び、成功時だけ `WorksheetDocument` をプレビューへ渡す。
  - 無料利用の可否は生成規則でなく設定の演算種別と問題数だけに依存する。
- **Implications**: 作成ViewModelは「許可確認 → 既存生成 → 成功通知」の順で本仕様のゲートを呼ぶ。日次記録は成功通知で初めて更新し、ゲートの処理中フラグで同時実行を防ぐ。

## Architecture Pattern Evaluation

| Option | Description | Strengths | Risks / Limitations | Notes |
|--------|-------------|-----------|---------------------|-------|
| ViewからStoreKitを直接利用 | 購入シートのViewが取引を処理する | 初期実装が短い | 更新監視と検証が分散し、テスト困難 | 不採用 |
| StoreKitサービス + ゲート | 利用権、無料枠、生成許可を明示的なサービスへ分離 | 契約が明確で、UIとテストを分離できる | 小さな注入境界が必要 | 採用 |
| サーバー側利用権 | 外部サーバーで検証・同期する | 複数端末の独自制御が可能 | 本プロジェクトのネットワーク禁止と範囲外 | 不採用 |

## Design Decisions

### Decision: 検証済み取引だけを全機能解除へ反映する

- **Context**: 利用権の改ざん・未確認状態を避ける必要がある。
- **Alternatives Considered**:
  1. 購入成功の列挙値だけで付与する。
  2. `VerificationResult` を分岐して検証済みだけ付与する。
- **Selected Approach**: `currentEntitlements`、`purchase()`、`updates` の各経路で `.verified` かつ対象商品IDの取引だけを扱う。
- **Rationale**: StoreKit 2の公式契約に一致し、同じ安全基準を全経路に適用できる。
- **Trade-offs**: 未検証時は購入済みと見せず、再試行または復元が必要になる。
- **Follow-up**: SandboxとStoreKit Configurationで成功・保留・取消・未検証の表示を確認する。

### Decision: 日次枠は生成成功後に端末ローカルへ記録する

- **Context**: 無効な設定や生成失敗で無料枠を消費させない。
- **Alternatives Considered**:
  1. ゲート通過時に即時消費する。
  2. 生成成功の通知を受けて消費する。
- **Selected Approach**: 後者を採用し、処理中はゲートが同一操作を直列化する。
- **Rationale**: 要件の失敗時非消費を満たし、問題生成の責務を変更しない。
- **Trade-offs**: 成功通知が必須の統合契約になる。
- **Follow-up**: 生成器の失敗・キャンセル・連続タップを回帰テストする。

## Risks & Mitigations

- 商品IDがApp Store Connectと一致しない — 商品IDは設定型に一元化し、商品を取得できないときは購入を開始せず無料範囲を維持する。
- Ask to Buyなど保留購入を即時成功と誤認する — 保留表示後も更新監視を継続する。
- 日付変更・連続操作による枠の誤消費 — カレンダー注入と一意な日付キー、処理中状態の単一化をテストする。

## References

- [Apple: Product.PurchaseResult](https://developer.apple.com/documentation/StoreKit/Product/PurchaseResult) — 成功・保留・取消と検証結果の扱い。
- [Apple: Transaction.Transactions](https://developer.apple.com/documentation/storekit/transaction/transactions) — `currentEntitlements` と `updates` の非同期列。
- [Apple: AppStore.sync()](https://developer.apple.com/documentation/storekit/appstore/sync%28%29) — 明示的な復元操作での同期。

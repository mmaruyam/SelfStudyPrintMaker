# Design Document: entitlement-and-free-limit

## Overview

この仕様は、保護者のプリント作成操作に無料範囲・日次回数・全機能解除を適用する。無料利用者は加算または減算を10問以下で当日1回まで作成でき、それ以外の条件と当日の2回目は、問題生成前に購入導線へ遷移する。購入済み状態は、StoreKit 2で検証済みの非消耗型取引だけから得る。

作成・プレビュー仕様は条件入力と問題生成を所有し続ける。本仕様はその間に明示的なゲートを置き、許可後の成功通知だけを受けて無料枠を記録する。StoreKit 2の起動時確認、購入、復元、取引更新監視はViewから隔離する。

### Goals

- 無料条件、当日1回、購入済みの無制限という判定を一箇所で一貫させる。
- 検証済み取引だけで利用権を付与し、保留・取消・失敗を安全に案内する。
- 上流の作成フローを、生成規則を複製せず生成前ゲートへ統合する。
- 購入導線・状態変化を日本語でアクセシブルに表示する。

### Non-Goals

- 問題の生成、設定フォーム、PDF、履歴、広告、アカウント、クラウド同期。
- サブスクリプション、追加パック、サーバー検証、App Store Connectの商品登録・価格管理。

## Boundary Commitments

### This Spec Owns

- `WorksheetSettings` の演算種別・問題数だけを用いる無料範囲ポリシーと、端末内の日次利用記録。
- 生成前判定、生成成功時の無料枠消費、購入導線の状態。
- StoreKit 2の商品取得、検証済み取引の反映、購入、復元、`Transaction.updates` の監視。
- 購入・制限関連の日本語文言とアクセシビリティ。

### Out of Boundary

- `WorksheetSettings` の妥当性判定、問題生成、`WorksheetDocument`、プレビュー画面の内容。
- App Store Connectの商品ID登録・価格、サーバー、SwiftData履歴、PDF・共有・印刷。
- ユーザーの児童名、タイトル、問題・解答を利用権サービスへ渡すこと。

### Allowed Dependencies

- 上流 `WorksheetSettings`、`WorksheetDocument`、作成仕様が公開する `WorksheetCreationGenerationRequest`、`prepareGeneration()`、`continueAuthorizedGeneration(_:)`。
- iOS 17の `StoreKit`、`Foundation`（`UserDefaults`、`Calendar`、`Date`）、SwiftUI/Observation。
- XCTestとStoreKit Testingはテストターゲットのみで使用する。外部ライブラリ・外部ネットワーク・SwiftDataへの依存は禁止する。

### Revalidation Triggers

- 無料範囲（演算、問題数、回数、暦日）の事業ルールを変更する場合。
- `WorksheetSettings` の演算または問題数の型・意味、作成画面の生成開始／成功通知の順序を変更する場合。
- 商品ID、商品種別、StoreKit検証方針、アプリ起動ライフサイクルを変更する場合。
- 履歴やPDFが生成操作を直接起動するようになった場合。

## Architecture

### Existing Architecture Analysis

現在のアプリは `Domain`、`Services`、`Features` のSwiftUI構成で、作成仕様は `WorksheetCreationViewModel` がフォームを `WorksheetSettingsDraft.makeSettings()` で変換し、`WorksheetCreationGenerationRequest` を公開する。利用権・日次保存・StoreKitは未実装である。本仕様がこの開始拡張点を受け、認可済み要求だけを `continueAuthorizedGeneration(_:)` へ渡す統合を所有する。

### Architecture Pattern & Boundary Map

「利用権同期」と「無料枠・生成ゲート」を分離する。前者だけがStoreKitを知り、後者は購入済みかどうかと設定を受け取るため、無料枠のユニットテストにStoreKit環境を必要としない。

```mermaid
flowchart LR
  V[WorksheetCreationView] --> VM[WorksheetCreationViewModel]
  VM --> Q[WorksheetCreationGenerationRequest]
  Q --> G[WorksheetGenerationGate]
  G --> P[FreeAccessPolicy]
  G --> U[DailyFreeUsageStore]
  G --> E[EntitlementStore]
  G -->|allowed| VM
  VM --> PG[ProblemGenerator]
  PG --> D[WorksheetDocument]
  D --> G
  E --> SK[StoreKit 2]
  E --> S[EntitlementPurchaseSheet]
```

- **Selected pattern**: StoreKit境界を持つ状態サービスと、純粋に近い生成ゲートの組合せ。
- **Dependency direction**: `Domain` → `Services/Entitlement` → `Features/Generator` と `Features/Entitlement` → `App`。`Domain` と `ProblemGenerator` はStoreKitやUserDefaultsをimportしない。購入用Viewはサービスを通じてのみ状態を変更する。
- **Build vs adopt**: 購入と検証はプラットフォーム標準のStoreKit 2を採用する。日次枠は一端末・一日・一回だけのため、外部依存やSwiftDataを導入せずUserDefaultsを使用する。

### Technology Stack

| Layer | Choice / Version | Role | Notes |
|---|---|---|---|
| Domain policy | Swift 5 / iOS 17 | 無料条件・ゲート結果 | StoreKit非依存 |
| StoreKit | StoreKit 2 / iOS 17 | 商品、検証、購入、復元、更新監視 | 検証済み取引だけを採用 |
| Local state | Foundation `UserDefaults` / iOS 17 | 日次の無料作成記録 | 端末ローカル、個人情報を保存しない |
| UI state | Observation, SwiftUI / iOS 17 | 購入導線・操作中状態 | 日本語・アクセシブル |
| Test | XCTest, StoreKit Testing | ポリシー、ゲート、取引分岐 | 実App Store不要 |

## File Structure Plan

```text
Sources/
├── Services/Entitlement/
│   ├── EntitlementConfiguration.swift       # 商品IDと無料範囲の不変設定
│   ├── EntitlementStore.swift               # StoreKit同期、購入、復元、更新監視
│   ├── DailyFreeUsageStore.swift            # 暦日ごとの無料成功記録
│   ├── FreeAccessPolicy.swift               # 設定から無料／有料要件を判定
│   └── WorksheetGenerationGate.swift        # 生成前許可と成功後消費の契約
├── Features/Entitlement/
│   ├── EntitlementPurchaseSheet.swift       # 制限理由、購入・復元UI
│   └── EntitlementStrings.swift             # 日本語・VoiceOver文言
├── Features/Generator/
│   ├── WorksheetCreationViewModel.swift     # ゲートを生成フローへ統合
│   └── WorksheetCreationView.swift          # 購入シート提示のみを統合
└── App/
    └── StudyPrintMakerApp.swift             # EntitlementStore開始・終了管理
Tests/
├── FreeAccessPolicyTests.swift               # 条件境界のテスト
├── WorksheetGenerationGateTests.swift        # 日次枠・成功後消費のテスト
└── EntitlementStoreTests.swift               # 検証・購入・復元状態のテスト
```

### Modified Files

- `Sources/Features/Generator/WorksheetCreationViewModel.swift` — 作成仕様の開始要求を受けて `WorksheetGenerationGate` を統合し、認可済み要求だけを継続する。問題生成の規則は変更しない。
- `Sources/Features/Generator/WorksheetCreationView.swift` — ゲートの `GenerationAuthorization` に対応する購入導線状態を `sheet` として提示する。フォームの入力責務は維持する。
- `Sources/App/StudyPrintMakerApp.swift` — アプリ存続中に利用権の初期同期と更新監視を開始し、終了時に監視Taskを取り消す。

## System Flows

```mermaid
sequenceDiagram
  participant P as 保護者
  participant C as CreationViewModel
  participant G as GenerationGate
  participant E as EntitlementStore
  participant R as ProblemGenerator
  P->>C: プレビューを作る
  C->>C: draft.makeSettings()
  C->>G: begin(request.settings)
  G->>E: isFullAccess
  alt 購入済みまたは無料枠あり
    G-->>C: allowed(ticket)
    C->>C: continueAuthorizedGeneration(request)
    C->>R: generateDocument(settings:metadata:)
    alt 生成成功
      R-->>C: WorksheetDocument
      C->>G: complete(ticket, success: true)
      C-->>P: プレビュー
    else 生成失敗
      C->>G: complete(ticket, success: false)
      C-->>P: 修正・再試行案内
    end
  else 制限中または有料条件
    G-->>C: requiresPurchase(reason)
    C-->>P: 購入シート
  end
```

```mermaid
stateDiagram-v2
  [*] --> loading
  loading --> free: 初期取引なし・取得失敗
  loading --> fullAccess: 検証済み対象取引
  free --> purchasing: 購入
  purchasing --> fullAccess: 検証済み成功
  purchasing --> pending: 保留
  purchasing --> free: 取消・失敗・未検証
  pending --> fullAccess: updatesで検証済み取引
  pending --> free: 再確認で利用権なし
  fullAccess --> fullAccess: updatesで対象取引
```

## Requirements Traceability

| Requirement | Summary | Components | Interfaces | Flows |
|---|---|---|---|---|
| 1.1, 1.2, 1.3, 1.4 | 無料条件・購入済み・取得失敗 | `FreeAccessPolicy`, `WorksheetGenerationGate`, `EntitlementStore` | `GenerationAuthorization`, `begin(settings:)` | 生成前ゲート |
| 2.1, 2.2, 2.3, 2.4, 2.5 | 日次1回と成功後のみ消費 | `DailyFreeUsageStore`, `WorksheetGenerationGate` | `GenerationAuthorization`, `complete(_:outcome:)` | 生成前ゲート |
| 3.1, 3.2, 3.3, 3.4, 3.5 | 生成前の分岐と購入提示 | `WorksheetGenerationGate`, `WorksheetCreationViewModel`, `EntitlementPurchaseSheet` | `GenerationAuthorization`, `continueAuthorizedGeneration(_:)` | 生成前ゲート |
| 4.1, 4.2, 4.3, 4.4, 4.5, 4.6 | 購入、復元、検証、更新監視 | `EntitlementStore`, `EntitlementPurchaseSheet` | `purchaseFullAccess()`, `restorePurchases()` | `EntitlementStatus` / `EntitlementActionState` |
| 5.1, 5.2, 5.3, 5.4 | アクセシビリティ、文言、個人情報非収集 | `EntitlementPurchaseSheet`, `EntitlementStrings` | `EntitlementStatus` / `EntitlementActionState` | 購入シート |

## Components and Interfaces

| Component | Domain/Layer | Intent | Req Coverage | Key Dependencies | Contracts |
|---|---|---|---|---|---|
| `FreeAccessPolicy` | Service | 無料条件を設定から判定 | 1.1, 1.2 | `WorksheetSettings` (P0) | Service |
| `DailyFreeUsageStore` | Service | 当日の成功回数を保存・読取 | 2.1–2.5 | `UserDefaults`, `Calendar` (P0) | Service |
| `WorksheetGenerationGate` | Service | 生成許可と成功後消費を直列化 | 1.1–3.5 | Policy, Usage, Entitlement (P0) | Service, State |
| `EntitlementStore` | Service | StoreKitの利用権ライフサイクル | 1.3, 1.4, 4.1–4.6 | StoreKit 2 (P0) | Service, State |
| `EntitlementPurchaseSheet` | UI | 制限・購入・復元・結果の表示 | 3.2, 3.3, 3.5, 4.1–4.5, 5.1–5.4 | Store, Strings (P0) | State |
| `WorksheetCreationViewModel` | Feature integration | ゲートと既存生成を順序どおり接続 | 3.1–3.5 | Gate, ProblemGenerator (P0) | Service, State |

### Access Policy and Gate

#### FreeAccessPolicy

**Responsibilities & Constraints**

- 演算が `.addition` または `.subtraction` かつ `questionCount <= 10` の場合だけ `.freeEligible` を返す。
- 学年、数値範囲、繰り上がり等の生成規則を再検証しない。`WorksheetSettings` の型が唯一の入力である。

```swift
enum AccessRequirement: Equatable, Sendable {
    case freeEligible
    case requiresFullAccess(reason: AccessRestrictionReason)
}

enum AccessRestrictionReason: Equatable, Sendable {
    case operation
    case questionCount
    case dailyFreeLimitReached
}

struct FreeAccessPolicy: Sendable {
    func requirement(for settings: WorksheetSettings) -> AccessRequirement
}
```

#### DailyFreeUsageStore

**Responsibilities & Constraints**

- `UserDefaults` には日付キーと当日の成功回数のみを保存し、児童名、タイトル、問題、取引情報を保存しない。
- 注入した `Calendar` と日付供給元でローカル暦日を比較し、日付が変われば0回として読む。書込みは成功した無料生成に限る。

```swift
struct DailyFreeUsage: Equatable, Sendable {
    let day: Date
    let successfulGenerationCount: Int
}

protocol DailyFreeUsageStoring: Sendable {
    func usage(on day: Date) -> DailyFreeUsage
    func recordSuccessfulFreeGeneration(on day: Date)
}
```

#### WorksheetGenerationGate

**Responsibilities & Constraints**

- `begin(settings:)` は購入済みなら `.allowed(.fullAccess)`、無料条件で当日未使用なら `.allowed(.free(ticket))`、それ以外なら `.requiresPurchase(reason)` を返す。
- `GenerationTicket` はゲートが発行した一回限りの値であり、`.free` の成功だけが `complete` で日次記録される。失敗・キャンセル・二重完了は記録しない。
- `isProcessing` を単一の状態として保持し、許可判定から完了まで別の開始要求を拒否する。本仕様の統合層は成功・失敗・取消のすべてで `complete` を呼ぶ。

```swift
enum GenerationAuthorization: Equatable, Sendable {
    case allowed(GenerationTicket)
    case requiresPurchase(AccessRestrictionReason)
    case busy
}

enum GenerationOutcome: Sendable { case succeeded, failed, cancelled }

@MainActor
final class WorksheetGenerationGate {
    func begin(settings: WorksheetSettings) -> GenerationAuthorization
    func complete(_ ticket: GenerationTicket, outcome: GenerationOutcome)
}
```

### StoreKit Entitlement

#### EntitlementStore

**Responsibilities & Constraints**

- 起動時に商品を読み込み、`Transaction.currentEntitlements` を走査して対象商品IDの `.verified` 取引だけを `fullAccess` へ反映する。取得不能時は `.free` として無料枠を継続する。
- アプリ存続中は一つのTaskで `Transaction.updates` を監視する。検証済み対象取引を反映してから `finish()` し、未検証取引を付与も完了もさせない。
- 購入は商品の取得済み状態でだけ開始する。`.success(.verified(transaction))` は付与・`finish()`、`.success(.unverified)`、`.pending`、`.userCancelled`、throwをそれぞれ識別可能な状態へ変換する。
- 復元は明示操作でのみ `AppStore.sync()` を呼び、その後に現在利用権を再読み込みする。商品未取得、同期失敗、利用権なしを購入済みにしない。

```swift
enum EntitlementStatus: Equatable, Sendable {
    case loading
    case free
    case fullAccess
    case purchasePending
    case productUnavailable
}

enum EntitlementActionState: Equatable, Sendable {
    case idle
    case purchasing
    case restoring
    case message(EntitlementMessage)
}

@MainActor @Observable
final class EntitlementStore {
    private(set) var status: EntitlementStatus
    private(set) var actionState: EntitlementActionState
    var hasFullAccess: Bool { get }
    func start() async
    func stop()
    func purchaseFullAccess() async
    func restorePurchases() async
}
```

- Preconditions: `start()` はApp起動後に一度、`purchaseFullAccess()` と `restorePurchases()` は `.idle` 時だけ呼ぶ。
- Postconditions: `hasFullAccess` は対象商品の検証済み取引にのみ真になる。購入結果・復元結果は技術詳細なしの表示可能な状態になる。
- Invariants: 商品IDは `EntitlementConfiguration.fullAccessProductID` だけを参照し、取引の `productID` が一致することを確認する。

### Feature Integration and UI

#### WorksheetCreationViewModel integration

- 作成仕様の `prepareGeneration()` が返した `WorksheetCreationGenerationRequest` に対し、本仕様が `gate.begin(settings:)` を呼ぶ。これが生成前ゲート、無料制限、購入遷移を統合する唯一の実装箇所である。
- `.allowed(ticket)` でのみ `continueAuthorizedGeneration(request)` を呼び、生成成功時に `gate.complete(ticket, .succeeded)`、既知・未知の失敗時に `.failed`、取消時に `.cancelled` を呼ぶ。
- `.requiresPurchase(reason)` は入力と既存プレビューを保ったまま `purchaseSheetReason` を設定し、`.busy` は重複操作を表示する。購入成功後は利用者が同じ「プレビューを作る」を再度選択して生成する。

#### EntitlementPurchaseSheet

- `AccessRestrictionReason` と `EntitlementActionState` を `EntitlementStrings` で日本語へ変換する。
- 購入、復元、閉じるの各操作は処理中無効化し、VoiceOverラベル・値・ヒントを持つ。StoreKitが提供する価格・購入確認は改変しない。
- 児童名、タイトル、問題・解答をプロパティに受け取らず、表示・ログにも含めない。

## Data Models

```mermaid
classDiagram
  class WorksheetSettings
  class AccessRequirement
  class GenerationTicket
  class DailyFreeUsage
  class EntitlementStatus
  WorksheetSettings --> AccessRequirement
  AccessRequirement --> GenerationTicket
  DailyFreeUsage --> GenerationTicket : free success only
```

- `DailyFreeUsage` は端末ローカルの短い状態で、日付と成功回数のみを持つ。アカウント横断・端末横断の一貫性は本仕様の対象外である。
- `EntitlementStatus.fullAccess` の根拠はStoreKitが検証した対象取引であり、UserDefaultsに購入済みフラグをキャッシュして根拠にしてはならない。

## Error Handling

| Category | Source | User response | Recovery |
|---|---|---|---|
| 有料条件・日次上限 | Gate | 制限理由と購入・復元 | 条件変更、購入、翌日 |
| 商品取得不能 | StoreKit | 購入を開始できない案内 | 無料範囲、再試行 |
| 購入保留 | PurchaseResult | 保留中の案内 | `updates` を待つ |
| 取消・未検証・購入失敗 | PurchaseResult / verification | 購入済みにせず、再試行・復元 | 再試行、復元、無料範囲 |
| 復元失敗・利用権なし | AppStore.sync / entitlements | 復元できなかった案内 | 再試行、無料範囲 |
| 無料生成失敗 | ProblemGenerator | 既存の入力修正・再試行案内 | 枠を消費しない |

購入結果・検証エラーの生データ、児童名、問題、タイトルはログ・画面に出力しない。開発中の診断ログも商品IDと分類済みエラーだけに限定する。

## Testing Strategy

- **Unit — `FreeAccessPolicyTests`**: 加算・減算の5/10問を無料、乗除算と20/30問を有料とする境界を確認する。
- **Unit — `WorksheetGenerationGateTests`**: 未購入の初回成功だけが日次記録を1にし、失敗・取消・二重完了は非消費、日付変更は再利用可、購入済みは記録なし、処理中は`busy`を確認する。
- **Unit — `EntitlementStoreTests`**: 検証済み対象取引だけが`fullAccess`、未検証・別商品・取得失敗は`free`、購入の成功・保留・取消・失敗、復元の成功・失敗・利用権なし、更新監視を検証する。
- **Integration — 作成フロー**: 設定変換後・生成前にゲートが呼ばれ、有料条件は生成器を呼ばず購入シートを表示し、無料成功はプレビューと1回記録、生成失敗は非記録になることを確認する。
- **UI/Accessibility**: 制限理由、購入、復元、閉じる、処理中、結果がVoiceOverで日本語として読み上げられ、最大Dynamic Type・ライト/ダークモードで切り捨てなく操作できることを確認する。

## Security Considerations

- StoreKit 2が返す`VerificationResult`をすべて分岐し、検証済み・対象商品IDの取引だけを受け入れる。
- 購入済み状態をローカルの任意フラグから復元せず、起動時にStoreKitの現在利用権を確認する。
- `AppStore.sync()` は利用者が復元を選んだ場合だけ実行し、不要な認証プロンプトを避ける。

# Design Document: worksheet-creation-preview

## Overview

この仕様は、保護者がホームから計算プリントの条件を編集し、生成後に問題用紙と解答用紙を確認できるSwiftUIの作成体験を提供する。条件の算術的妥当性と問題生成は上流の `worksheet-domain-generation` に委譲し、本仕様は入力途中の表示状態、生成の開始、失敗の案内、プレビュー表示だけを扱う。

利用者は新規作成または復元設定から条件を設定し、生成成功時に同一の `WorksheetDocument` を問題・解答の二つの表示モードで確認する。保存済み文書は、編集・生成不能な読み取り専用プレビューとして表示する。本仕様は設定変換後の生成開始要求と認可済み要求の継続点を公開し、後続仕様がその間へ認可を差し込めるようにする。

### Goals

- すべての作成条件を入力でき、演算に応じて関係する条件だけを分かりやすく表示する。
- View外の状態とユースケースで、Domainの完全な文書または理由付き失敗を扱う。
- 未生成、検証失敗、予期しない失敗を区別し、VoiceOver・Dynamic Type・ダークモードで確認可能にする。

### Non-Goals

- 算術規則、設定の生成可能性、乱数、`WorksheetDocument` の生成を実装・変更しない。
- PDF共有・印刷、SwiftData保存・履歴レコードの復元、課金・無料上限のポリシーを実装しない。ただし後続機能が利用する作成開始・読み取り専用プレビューの公開契約は本仕様で固定する。
- 文言の多言語化や独自デザインシステムを導入しない。

## Boundary Commitments

### This Spec Owns

- 作成フォームのドラフト、条件からDomain設定への変換、入力・生成・プレビューの画面状態、および復元設定・保存済み文書を受け取る公開開始契約。
- Domainの識別可能な生成失敗を、修正行動が分かる日本語の利用者向け文言へ変換する責務。
- 問題／解答の表示切替、未生成状態、主要操作のアクセシビリティラベル、作成関連文言。

### Out of Boundary

- `WorksheetSettings` の算術検証、候補生成、`WorksheetDocument` の内容および正解の決定。
- 生成済み文書の永続化、復元、履歴表示、PDFレイアウト、共有・印刷。
- 利用回数・購入可否の判定、購入遷移、および生成前認可の具体的な統合。後続仕様が生成開始要求を認可し、認可済み要求だけを本仕様の継続点へ渡す。

### Allowed Dependencies

- `worksheet-domain-generation` が公開する `WorksheetSettings`、`WorksheetDocument`、`WorksheetDocumentMetadata`、`WorksheetGenerationError`、`ProblemGenerator<SystemRandomNumberProvider>`。
- SwiftUI、Foundation、Observation（iOS 17標準）。外部ライブラリ、SwiftData、UIKit、StoreKit、ネットワークへの依存は追加しない。

### Revalidation Triggers

- 上流の `WorksheetSettings` のフィールド・列挙値、`WorksheetGenerationError` のケース、または `generateDocument` シグネチャが変わる場合。
- `WorksheetDocument` の問題順、解答・余りの表示契約、タイトル・児童名の意味が変わる場合。
- 後続の履歴または利用権仕様が、生成前・生成後に作成画面へ新しい状態遷移を要求する場合。

## Architecture

### Existing Architecture Analysis

既存の `HomeView` は `NavigationStack` 内で `WorksheetGeneratorView` を開く。生成画面は `@State` の `WorksheetSettings` に直接条件を保持するが、生成操作、エラー表示、プレビュー画面は未実装である。`RootView` の履歴タブは本仕様の変更対象外である。

### Architecture Pattern & Boundary Map

フォームの入力途中状態を `WorksheetSettingsDraft` に保持し、`WorksheetCreationViewModel` が生成ボタンをユースケースとして処理する。Viewは状態を描画して操作をViewModelへ送るだけにし、生成規則はDomainだけが所有する。

```mermaid
flowchart LR
    H[HomeView / History] --> C[WorksheetCreationView]
    C --> V[WorksheetCreationViewModel]
    V --> F[WorksheetSettingsDraft]
    F --> R[WorksheetCreationGenerationRequest]
    R --> X[後続仕様の認可拡張点]
    X -->|認可済み要求| G[ProblemGenerator]
    G --> D[WorksheetDocument]
    D --> P[WorksheetPreviewView]
    G --> E[WorksheetGenerationError]
    E --> V
```

- **Selected pattern**: ViewModel + 表示用フォームドラフト。View外で変換・生成・失敗状態を扱う。
- **Dependency direction**: `Domain` → `Features/Generator` の状態・マッパー → `Features/Generator` のSwiftUI View → `Features/Home` の遷移。左方向への逆依存を禁止する。
- **Existing patterns preserved**: `NavigationStack`、`TabView`、標準SwiftUIコントロール、Domainの純粋Swift生成器。
- **Steering compliance**: ビジネスロジックをViewに置かず、外部依存を追加せず、iOS 17標準APIだけを使用する。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| UI | SwiftUI / iOS 17 | フォーム、ナビゲーション、プレビュー、アクセシビリティ | セマンティックな標準コントロールを使用 |
| State | Observation / iOS 17 | ViewModelの観測可能な画面状態 | View外にユースケースを配置 |
| Domain | Swift / iOS 17 | `WorksheetSettings` と文書生成 | 上流仕様のみが算術規則を所有 |
| Test | XCTest / iOS 17 | マッピング、状態遷移、表示モード | ネットワーク不要 |

## File Structure Plan

### Directory Structure

```text
Sources/
├── Features/
│   ├── Home/
│   │   └── HomeView.swift                         # 作成画面への遷移
│   └── Generator/
│       ├── WorksheetCreationView.swift            # 条件フォームと画面状態の描画
│       ├── WorksheetCreationViewModel.swift       # 変換、生成、失敗、遷移状態
│       ├── WorksheetSettingsDraft.swift           # 入力途中のフォーム値とDomain変換
│       ├── WorksheetPreviewView.swift             # 問題／解答の文書表示
│       └── WorksheetCreationStrings.swift         # 日本語UI文言とアクセシビリティ文言
└── Services/
    └── ProblemGenerator.swift                     # 上流仕様で拡張されるDomain生成器
Tests/
└── WorksheetCreationViewModelTests.swift          # 作成フローの単体回帰テスト
```

### Modified Files

- `Sources/Features/Home/HomeView.swift` — 作成遷移先を `WorksheetCreationView` に変更する。
- `Sources/Features/Generator/WorksheetGeneratorView.swift` — 旧来の最小フォームを削除または互換ラッパーへ置き換え、作成体験の所有権を新Viewへ一本化する。
- `Sources/Services/ProblemGenerator.swift` — 本仕様は変更を所有しない。上流仕様による `generateDocument(settings:metadata:)` 契約を消費する。

## System Flows

```mermaid
sequenceDiagram
    participant Parent as 保護者
    participant View as CreationView
    participant Model as CreationViewModel
    participant Domain as ProblemGenerator
    participant Preview as PreviewView
    Parent->>View: 条件を編集
    View->>Model: ドラフトを更新
    Parent->>View: プレビュー作成
    View->>Model: generate
    Model->>Model: draft.makeSettings()
    Model-->>Model: WorksheetCreationGenerationRequest を公開
    Note over Model: 後続仕様はここで認可し、認可済み要求だけを継続する
    Model->>Domain: generateDocument(settings:metadata:)
    alt 成功
        Domain-->>Model: WorksheetDocument
        Model-->>Preview: document and problem mode
        Preview-->>Parent: 問題表示
    else 検証失敗
        Domain-->>Model: WorksheetGenerationError
        Model-->>View: 日本語の修正案内
    else 予期しない失敗
        Model-->>View: 再試行案内
    end
```

生成中は二重実行を防ぎ、成功するまで既存のプレビュー文書を置換しない。編集操作は前回のエラーを消し、生成操作であらためて検証する。

## Requirements Traceability

| Requirement | Summary | Components | Interfaces | Flows |
|-------------|---------|------------|------------|-------|
| 1.1–1.5 | 新規・復元・読み取り専用の開始 | `WorksheetCreationViewModel`, `WorksheetCreationLaunchRequest` | `start(request:)` | 作成開始 |
| 2.1–2.5 | 演算に応じた条件編集 | `WorksheetSettingsDraft`, `WorksheetCreationView` | `makeSettings()` | 条件編集 |
| 3.1–3.7 | 生成開始拡張点、認可済み継続、検証・失敗 | `WorksheetCreationViewModel`, `WorksheetCreationGenerationRequest`, `WorksheetGenerationErrorMapper` | `prepareGeneration()`, `continueAuthorizedGeneration(_:)` | 生成分岐 |
| 4.1–4.5 | 問題／解答プレビュー | `WorksheetPreviewView`, `WorksheetPreviewMode` | View state | 成功分岐 |
| 5.1–5.5 | アクセシビリティと一貫した文言 | `WorksheetCreationStrings`, 各SwiftUI View | Accessibility labels | 全画面 |

## Components and Interfaces

| Component | Domain/Layer | Intent | Req Coverage | Key Dependencies | Contracts |
|-----------|--------------|--------|--------------|------------------|-----------|
| `WorksheetSettingsDraft` | Feature state | 入力途中の条件を安全に保持・変換 | 2.1–2.5, 3.1, 3.3 | Domain settings | Service |
| `WorksheetCreationViewModel` | Feature state | 作成開始、認可済み生成継続、プレビュー状態を管理 | 1.2, 1.4, 1.5, 3.1–3.7, 4.5 | Draft, Domain generator | Service, State |
| `WorksheetCreationView` | UI | フォーム・未生成・エラーを描画 | 1.1–1.3, 2.1–2.5, 3.3–3.5, 5.1–5.5 | ViewModel, strings | State |
| `WorksheetPreviewView` | UI | 文書を問題／解答モードで表示 | 4.1–4.5, 5.1–5.5 | Document, strings | State |
| `WorksheetCreationStrings` | UI support | 作成関連の日本語文言を一元化 | 3.3, 3.4, 5.1, 5.5 | none | none |

### Feature State

#### WorksheetSettingsDraft

| Field | Detail |
|-------|--------|
| Intent | 編集途中の文字列・選択値を保持し、明示的にDomain設定へ変換する。 |
| Requirements | 2.1, 2.2, 2.3, 2.4, 2.5, 3.1, 3.3 |

**Responsibilities & Constraints**

- 数値入力は未確定状態を保持できる文字列とし、学年・問題数は選択肢で保持する。
- `includesCarry` は「指定なし・含める・含めない」のUI選択を `Bool?` へ、除算モードは `DivisionMode` へ変換する。
- `makeSettings()` は数値の欠落・整数変換失敗だけを `WorksheetFormError` として返す。範囲と算術的な生成可能性は再検証しない。

##### Service Interface

```swift
enum WorksheetFormError: Equatable {
    case emptyNumber(field: WorksheetNumericField)
    case invalidNumber(field: WorksheetNumericField)
}

struct WorksheetSettingsDraft: Equatable {
    var grade: Int
    var operation: ArithmeticOperation
    var questionCount: Int
    var minimumText: String
    var maximumText: String
    var carryConstraint: CarryConstraint
    var allowsNegativeAnswer: Bool
    var divisionMode: DivisionMode
    var studentName: String
    var title: String

    func makeSettings() throws -> WorksheetSettings
}
```

- Preconditions: なし。
- Postconditions: 成功時は入力値を欠落なく `WorksheetSettings` へ写像する。
- Invariants: `WorksheetSettings` の算術的ルールを重複して実装しない。

#### WorksheetCreationViewModel

| Field | Detail |
|-------|--------|
| Intent | 作成フォーム、生成状態、失敗、プレビュー遷移を単一の画面状態として管理する。 |
| Requirements | 1.2, 3.1, 3.2, 3.3, 3.4, 3.5, 4.4, 4.5 |

**Dependencies**

- Inbound: `WorksheetCreationView` — 編集・生成・戻る操作 (P0)
- Outbound: `WorksheetSettingsDraft` — 設定変換 (P0)
- Outbound: `ProblemGenerator<SystemRandomNumberProvider>` — 完全な文書生成 (P0)
- Outbound: `WorksheetGenerationError` — 原因識別 (P0)

**Contracts**: Service [x] / State [x]

##### Service Interface

```swift
enum WorksheetCreationDestination: Equatable {
    case form
    case preview(document: WorksheetDocument, access: WorksheetPreviewAccess)
}

enum WorksheetPreviewAccess: Equatable { case editable, readOnly }

enum WorksheetCreationLaunchRequest: Equatable {
    case new
    case editRestoredSettings(WorksheetSettings)
    case regenerateRestoredSettings(WorksheetSettings)
    case readOnlyPreview(WorksheetDocument)
}

enum WorksheetCreationLaunchError: Equatable {
    case invalidRestoredSettings
    case invalidStoredDocument
}

enum WorksheetCreationStatus: Equatable {
    case idle
    case generating
    case validationMessage(String)
    case recoverableFailure(String)
}

struct WorksheetCreationGenerationRequest: Equatable {
    let settings: WorksheetSettings
    let metadata: WorksheetDocumentMetadata
}

@MainActor
@Observable
final class WorksheetCreationViewModel {
    var draft: WorksheetSettingsDraft
    private(set) var destination: WorksheetCreationDestination
    private(set) var status: WorksheetCreationStatus

    func start(request: WorksheetCreationLaunchRequest) -> Result<Void, WorksheetCreationLaunchError>
    func updateDraft(_ update: (inout WorksheetSettingsDraft) -> Void)
    func prepareGeneration() -> Result<WorksheetCreationGenerationRequest, WorksheetFormError>
    func continueAuthorizedGeneration(_ request: WorksheetCreationGenerationRequest)
    func returnToForm()
}
```

- `start(request:)` は他機能に公開する安定した開始契約である。`.editRestoredSettings(settings)` は `settings` だけから編集可能なドラフトを開始し、`.regenerateRestoredSettings(settings)` は同じ復元ドラフトから共通の `prepareGeneration()` を要求する。どちらも保存済み問題列を受け取らない。`.readOnlyPreview(document)` は同一文書を `.preview(document:, access: .readOnly)` にして、編集・再生成を許可しない。開始前提を満たさない入力では `.invalidRestoredSettings` または `.invalidStoredDocument` を返し、既存状態を変えない。
- Preconditions: `prepareGeneration()` と `continueAuthorizedGeneration(_:)` は `.generating` 以外かつ編集可能な開始状態でのみ処理する。後者には前者が発行した未使用の要求だけを渡す。
- Postconditions: `prepareGeneration()` は `draft.makeSettings()` の成功後、生成要求ごとに新しい `UUID` と現在時刻を持つ `WorksheetCreationGenerationRequest` を返す。後続仕様はこの要求を認可し、認可済みの場合だけ `continueAuthorizedGeneration(_:)` を呼ぶ。後者だけが `ProblemGenerator.generateDocument(settings:metadata:)` を呼び、成功時は `.preview(document:, access: .editable)` へ、入力・Domain失敗時はフォームと理由付き状態へ遷移する。
- Invariants: 新規・復元設定からの再生成はいずれも同じ開始要求を公開し、認可・無料制限・購入導線の具体的ロジックを本仕様へ持ち込まない。Historyを含む呼出元は `ProblemGenerator` を直接呼ばず、後続の認可統合を経て認可済み継続点だけを呼ぶ。Domainのエラーを握りつぶさず、既存のプレビュー文書を失敗結果で上書きしない。

#### WorksheetGenerationErrorMapper

| Field | Detail |
|-------|--------|
| Intent | フォーム・Domainの失敗を一貫した日本語の修正案内へ変換する。 |
| Requirements | 3.3, 3.4, 5.5 |

- `WorksheetFormError` は対象フィールド名を含む案内へ、`.invalidGrade`、`.unsupportedQuestionCount`、`.invalidValueRange`、`.impossibleOperationCondition` などのDomainエラーは対応する修正案内へ変換する。
- 未知の `Error` は技術的な詳細を表示せず、再試行案内へ変換する。

### UI

#### WorksheetCreationView

- `Form` のセクションを「基本情報」「問題」「数値の範囲」「学習段階」に分ける。演算に応じて繰り上がり／繰り下がり、負数、除算モードを表示する。
- `.generating` 中の生成ボタンは無効化し、進行中ラベルを表示する。エラーはフォーム上部に表示し、VoiceOverで読めるようにする。
- 固定の高さ・文字サイズ・色値を使わず、`Label`、`Picker`、`TextField`、`Button` の意味論を維持する。

#### WorksheetPreviewView

- `WorksheetPreviewMode.problem` と `.answer` を切り替えるアクセシブルな選択コントロールを持つ。
- 問題モードは `ArithmeticProblem.displayText` を、解答モードは同じ順序で答えと余りを表示する。空文書を生成しないDomain契約に依存するが、防御的に空配列時は生成案内を表示する。
- 編集可能プレビューだけが条件を修正でき、操作は `returnToForm()` を呼んで同じドラフトを維持する。読み取り専用プレビューは問題／解答切替だけを提供し、条件修正・再生成を表示しない。

#### WorksheetCreationStrings

- 作成、生成中、未生成、検証失敗、再試行、問題、解答、アクセシビリティラベルを静的な日本語文言として集約する。
- Viewに表示用文字列を散在させない。Domainエラーのraw値や例外説明を利用者へ表示しない。

## Data Models

```mermaid
classDiagram
    class WorksheetSettingsDraft {
        +Int grade
        +String minimumText
        +String maximumText
        +CarryConstraint carryConstraint
    }
    class WorksheetSettings {
        +Int grade
        +ArithmeticOperation operation
        +Int questionCount
        +Int minValue
        +Int maxValue
    }
    class WorksheetDocument {
        +UUID id
        +Date createdAt
        +WorksheetSettings settings
        +[ArithmeticProblem] problems
    }
    WorksheetSettingsDraft --> WorksheetSettings : maps on generate
    WorksheetSettings --> WorksheetDocument : generates
```

- `WorksheetSettingsDraft` は画面内だけの一時値で、永続化・PDF・履歴には渡さない。
- `WorksheetDocument` は上流Domainの不変スナップショットで、本仕様は変更せず読み取り専用で表示する。
- 生成失敗時に `WorksheetDocument` を作成しない。プレビュー画面は成功文書だけを受け取る。

## Error Handling

| Category | Source | UI response | Recovery |
|----------|--------|-------------|----------|
| 入力形式 | `WorksheetFormError` | 対象数値を入力・修正する日本語案内 | フィールド編集後に再生成 |
| Domain検証 | `WorksheetGenerationError` | 範囲・問題数・演算条件を修正する日本語案内 | 条件編集後に再生成 |
| 予期しない失敗 | 未知の `Error` | 技術詳細を含まない再試行案内 | 同じ条件で再生成 |
| 未生成 | `destination == .form` | 条件を設定して生成する案内 | 生成操作 |

エラー状態はログに個人名やタイトルを出力しない。本仕様はネットワーク・認証・保存を扱わないため、追加のセキュリティ境界は導入しない。

## Testing Strategy

- **Unit**: `WorksheetSettingsDraft.makeSettings()` が空・非整数の数値を識別し、有効な全入力を上流 `WorksheetSettings` に正しく写像することを検証する。
- **Unit**: ViewModelが成功時に完全な文書をプレビューへ渡し、入力失敗・Domain検証失敗・未知失敗でフォームに留まることを検証する。
- **Unit**: `.generating` 中に重複生成せず、編集時に過去のエラーが消えることを検証する。
- **UI**: 作成開始から加算・減算・除算の条件が操作でき、演算に対応しない条件が誤解を生まない表示になることを検証する。
- **UI**: 問題／解答の切替が同順の問題を表示し、問題モードに正解が出ないことを検証する。
- **Accessibility**: VoiceOverラベル、最大Dynamic Type、ライト／ダークモード、キーボードフォーカス順で主要操作とエラーを確認する。

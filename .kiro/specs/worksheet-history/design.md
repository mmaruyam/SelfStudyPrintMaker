# Design Document: worksheet-history

## Overview

この仕様は、生成済みの `WorksheetDocument` を端末内へ保存し、保護者が過去のプリントを一覧・詳細で確認して再利用できるようにする。保存済み内容の表示は当時の問題スナップショットをそのまま読む操作であり、同条件再生成は保存設定から新しい問題文書を生成する操作である。この二つを同じ操作やデータ経路にしない。

利用者は履歴から既存の問題・解答を確認し、必要なら設定を作成画面へ戻して編集できる。また、再入力なしで同じ条件の新規プリントを生成できる。壊れたJSONやSwiftDataの保存失敗は、既存の文書・履歴を破壊せず、回復可能な表示状態へ変換する。

### Goals

- `WorksheetDocument` の設定と問題を正確に端末内へ保存・復元する。
- 保存済み内容の再表示と、設定に基づく新規生成を利用者・内部契約の両方で分離する。
- 破損データをクラッシュさせず、他の履歴利用を妨げない。
- 履歴の空状態、失敗状態、主要操作をアクセシブルに提供する。

### Non-Goals

- 問題生成規則、`WorksheetSettings` の検証、PDF描画、共有・印刷。
- 履歴の削除、検索、並べ替え、クラウド同期、共有。
- 無料回数・購入の利用権判定。

## Boundary Commitments

### This Spec Owns

- `WorksheetHistoryEntity` とドメインのJSON変換、保存、復元、重複防止。
- 履歴一覧、詳細、破損した履歴の利用不能状態。
- 保存済み文書を読み取り専用でプレビュー表示する遷移。
- 保存済み設定の作成画面への復元と、設定からの新規文書生成要求。

### Out of Boundary

- `WorksheetSettings`、`ArithmeticProblem`、`WorksheetDocument` のフィールドや算術規則の変更。
- 作成フォームの編集・生成画面、問題／解答表示コンポーネントの内部実装。
- PDF、AirPrint、StoreKit、ネットワーク、履歴削除。

### Allowed Dependencies

- `worksheet-domain-generation` の `WorksheetSettings`、`ArithmeticProblem`、`WorksheetDocument`。
- `worksheet-creation-preview` の `WorksheetCreationLaunchRequest`、`WorksheetCreationLaunchError`、`WorksheetCreationViewModel.start(request:)`、`WorksheetPreviewAccess`。Historyはこれらの公開開始契約だけを使い、`ProblemGenerator`、`WorksheetGenerationGate`、`GenerationAuthorization` へ依存しない。
- SwiftData、SwiftUI、Foundation、ObservationのiOS 17標準API。外部ライブラリ、ネットワークへの依存は追加しない。

### Revalidation Triggers

- `WorksheetSettings`、`ArithmeticProblem`、`WorksheetDocument` の`Codable`フィールド、識別子、作成日時、問題順が変わる場合。
- 作成仕様の設定復元または既存文書プレビューの公開遷移契約が変わる場合。
- `WorksheetHistoryEntity` の識別子・JSON列・SwiftDataモデルコンテナが変わる場合。
- 履歴削除、同期、PDF出力などが保存済みデータの所有権を要求する場合。

## Architecture

### Existing Architecture Analysis

`WorksheetHistoryEntity` はすでにSwiftDataモデルとして登録され、`id`、`createdAt`、`title`、`settingsJSON`、`problemsJSON` を持つ。既存 `HistoryView` は作成日時の降順クエリと空状態のみを持ち、JSONの変換、詳細、復元、失敗処理は未実装である。作成画面は上流文書とフォームドラフトを所有し、履歴はそのロジックを複製してはならない。

### Architecture Pattern & Boundary Map

永続化境界を `WorksheetHistoryRepository` に集中し、Feature層は型付きの復元結果を表示・遷移に使う。リポジトリは正規の復元単位を `WorksheetDocument` とし、`WorksheetHistoryEntity` のメタデータと復元後文書の `id`・`createdAt`・`title` を照合する。照合またはデコードに失敗したものは `unavailable` として扱い、部分文書を返さない。

```mermaid
flowchart LR
    D[WorksheetDocument] --> R[WorksheetHistoryRepository]
    R --> E[WorksheetHistoryEntity]
    E --> R
    R -->|available document| H[HistoryViewModel]
    R -->|unavailable reason| H
    H --> L[HistoryView]
    H --> X[HistoryDetailView]
    X -->|readOnlyPreview(document)| C[Creation start(request:)]
    X -->|edit / regenerate settings| C
    C -->|認可済み生成または読取専用表示| P[WorksheetPreviewView]
```

- **Selected pattern**: SwiftDataリポジトリ＋Feature ViewModel。永続化・JSON・整合性検査はInfrastructure、表示状態と遷移意図はFeatureに分ける。
- **Dependency direction**: Domain → Infrastructure/History → Features/History → SwiftUI。HistoryはCreationの公開遷移を利用するが、CreationからHistoryへ逆依存しない。保存の呼び出しは生成成功後の統合点で行う。
- **Existing patterns preserved**: `@Query` による作成日時降順、SwiftUIの `ContentUnavailableView`、`@MainActor @Observable` のViewModel、Domain値型の`Codable`。
- **Steering compliance**: ビジネスロジックをViewに置かず、端末内完結、SwiftData使用、外部通信なしを守る。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| Data | SwiftData / iOS 17 | エンティティの保持・一意性 | `id` を一意キーにする |
| Serialization | Foundation `JSONEncoder` / `JSONDecoder` | 設定・問題の永続化境界 | 生JSONをUIへ渡さない |
| UI/State | SwiftUI + Observation / iOS 17 | 一覧、詳細、回復可能な状態 | ViewModelが画面状態を所有 |
| Domain | 上流純粋Swift型 | 文書復元と新規生成 | 算術規則を再実装しない |
| Test | XCTest | JSON、重複、状態遷移、破損回帰 | ネットワーク不要 |

## File Structure Plan

### Directory Structure

```text
Sources/
├── Infrastructure/
│   ├── WorksheetHistoryEntity.swift          # SwiftData永続化レコード
│   └── WorksheetHistoryRepository.swift      # JSON変換、保存、復元、重複防止
├── Features/
│   ├── History/
│   │   ├── HistoryView.swift                 # 一覧、空・保存失敗状態の描画
│   │   ├── HistoryViewModel.swift            # 一覧・詳細・保存の状態遷移
│   │   ├── HistoryDetailView.swift           # 保存内容、復元、再生成操作の描画
│   │   └── HistoryStrings.swift              # 日本語文言とアクセシビリティ文言
└── App/
    └── RootView.swift                        # 生成成功後の保存統合点
Tests/
├── WorksheetHistoryRepositoryTests.swift     # JSON・整合性・重複・破損の回帰
└── HistoryViewModelTests.swift               # 一覧／詳細／復元／失敗状態の回帰
```

### Modified Files

- `Sources/Infrastructure/WorksheetHistoryEntity.swift` — 現行フィールドを保持し、必要なら履歴タイトルを文書設定と一貫させる。
- `Sources/Features/History/HistoryView.swift` — 行を`HistoryViewModel`と詳細遷移へ接続する。
- `Sources/Features/Generator/WorksheetCreationViewModel.swift` — 本仕様は変更を所有しない。`worksheet-creation-preview` が公開する `start(request:)` を利用する。
- `Sources/App/RootView.swift` — 生成成功文書を一度だけ履歴保存する統合点を追加する。保存失敗時もプレビューを保持する。

## System Flows

```mermaid
sequenceDiagram
    participant User as 保護者
    participant Detail as HistoryDetailView
    participant VM as HistoryViewModel
    participant Repo as WorksheetHistoryRepository
    participant Creation as WorksheetCreationViewModel
    User->>Detail: 保存済み内容を表示
    Detail->>VM: openStoredDocument
    VM->>Repo: decode(entity)
    alt 復元成功
        Repo-->>VM: WorksheetDocument
        VM->>Creation: start(readOnlyPreview(document))
    else 破損
        Repo-->>VM: unavailable
        VM-->>Detail: 一覧へ戻る案内
    end
    User->>Detail: 設定を編集または同じ設定で新しく生成
    Detail->>VM: launchCreation(entity, intent)
    VM->>Repo: decodeSettings(entity)
    VM->>Creation: start(editRestoredSettings / regenerateRestoredSettings)
    Note over Creation: 再生成は必ずGenerationGateを通る
```

再生成が失敗しても元の履歴エンティティと保存済み文書は不変である。復元・再生成中は二重操作を抑止し、エラーでは詳細または一覧へ復帰可能な状態を保つ。

## Requirements Traceability

| Requirement | Summary | Components | Interfaces | Flows |
|-------------|---------|------------|------------|-------|
| 1.1–1.4 | 保存・再表示・重複・保存失敗 | Repository, HistoryViewModel, RootView | `save(document:)` | 保存 |
| 2.1–2.4 | 一覧・空状態・詳細・表示モード | HistoryView, HistoryDetailView | `readOnlyPreview(document:)` | 保存済み内容表示 |
| 3.1–3.4 | 設定編集・認可済み新規再生成 | HistoryViewModel, CreationViewModel | `start(request:)` | 作成フロー開始 |
| 4.1–4.4 | 破損データの隔離 | Repository, HistoryViewModel | `HistoryLoadResult` | 復元失敗 |
| 5.1–5.4 | 意図の明示・アクセシビリティ | HistoryStrings, HistoryView, HistoryDetailView | view state | 全画面 |

## Components and Interfaces

### Infrastructure

#### WorksheetHistoryRepository

| Field | Detail |
|-------|--------|
| Intent | SwiftDataエンティティとドメイン文書の唯一の変換・保存境界を提供する。 |
| Requirements | 1.1, 1.2, 1.3, 1.4, 2.3, 3.1, 3.2, 4.1, 4.3, 4.4 |

**Responsibilities & Constraints**

- `WorksheetSettings` と `[ArithmeticProblem]` をJSONで個別に符号化し、文書ID・日時・設定タイトルがエンティティと一致することを検査して完全な `WorksheetDocument` を復元する。
- 既存IDの保存は `.duplicate` とし、上書き・黙った二重登録を行わない。
- 復号、整合性検査、SwiftData保存の例外を利用者表示用の型付き失敗に変換する。JSONの内容、児童名、問題本文をエラーへ含めない。

**Contracts**: Service [x]

```swift
enum WorksheetHistoryError: Equatable {
    case duplicateDocument
    case encodingFailed
    case persistenceFailed
    case unavailableRecord
}

enum WorksheetHistoryLoadResult: Equatable {
    case available(WorksheetDocument)
    case unavailable
}

@MainActor
struct WorksheetHistoryRepository {
    func save(_ document: WorksheetDocument, in context: ModelContext) throws
    func load(_ entity: WorksheetHistoryEntity) -> WorksheetHistoryLoadResult
    func restoreSettings(from entity: WorksheetHistoryEntity) -> Result<WorksheetSettings, WorksheetHistoryError>
}
```

- Preconditions: `save` は上流生成が成功した完全な文書だけを受け取る。
- Postconditions: 成功後のエンティティは文書ID、作成日時、設定題名、設定JSON、問題JSONを失わない。
- Invariants: `load` は部分的な文書を返さず、`restoreSettings` は問題JSONが壊れていても設定JSONが有効なら設定だけを返せる。保存済み内容の表示は両方が有効な場合だけ許可する。

### Feature State

#### HistoryViewModel

| Field | Detail |
|-------|--------|
| Intent | 履歴の保存、詳細、復元、再生成の非UI状態と遷移意図を管理する。 |
| Requirements | 1.1, 1.3, 1.4, 2.3, 3.1–3.4, 4.1–4.3, 5.1, 5.2 |

```swift
enum HistoryDestination: Equatable {
    case list
    case detail(WorksheetHistoryEntity.ID)
    case creation(WorksheetCreationLaunchRequest)
}

enum HistoryCreationIntent: Equatable {
    case edit
    case regenerate
}

enum HistoryStatus: Equatable {
    case idle
    case saving
    case regenerating
    case saveFailure
    case unavailableRecord
    case regenerationFailure
}

@MainActor
@Observable
final class HistoryViewModel {
    private(set) var destination: HistoryDestination
    private(set) var status: HistoryStatus

    func saveGeneratedDocument(_ document: WorksheetDocument, in context: ModelContext)
    func openStoredDocument(_ entity: WorksheetHistoryEntity)
    func launchCreation(_ entity: WorksheetHistoryEntity, intent: HistoryCreationIntent)
    func returnToList()
}
```

- `HistoryCreationIntent` は `.edit` と `.regenerate` の二値である。`openStoredDocument` は `load` の `.available` に限り `.creation(.readOnlyPreview(document))` を設定し、文書を直接プレビューへ渡さない。
- `launchCreation` は有効な設定だけを取り出し、`.edit` では `.creation(.editRestoredSettings(settings))`、`.regenerate` では `.creation(.regenerateRestoredSettings(settings))` を設定する。保存済み問題を渡さず、`ProblemGenerator`、メタデータ、利用権認可を直接扱わない。
- 作成フローが返す `WorksheetCreationLaunchError` は履歴の技術詳細なしの復帰案内へ写像する。再生成の成功・失敗・購入要求・無料枠記録は作成フローと生成前ゲートの責務であり、元エンティティは常に変更しない。
- 保存と作成開始は進行中の重複呼出しを無視し、失敗時も直前の有効な遷移先を不完全な結果で置換しない。

#### HistoryView / HistoryDetailView / HistoryStrings

- `HistoryView` は作成日時の降順を維持し、空状態では新規作成への明示的な案内を表示する。利用不能な行も表示するが、読み取り可能な状態を示して有効な行の操作を妨げない。
- `HistoryDetailView` は「保存済みの問題を表示」と「この設定で新しく生成」を別ボタン・別説明にする。保存済み内容は作成フローの `.readOnlyPreview` 契約を使い、履歴は `WorksheetPreviewView` を直接生成・操作しない。
- `HistoryStrings` は保存、再試行、利用不能、一覧へ戻る、保存済み内容、同条件再生成、VoiceOverラベルを日本語で一元化する。

## Data Models

```mermaid
classDiagram
    class WorksheetHistoryEntity {
        UUID id
        Date createdAt
        String title
        Data settingsJSON
        Data problemsJSON
    }
    class WorksheetDocument {
        UUID id
        Date createdAt
        WorksheetSettings settings
        ArithmeticProblem[] problems
    }
    WorksheetHistoryEntity ..> WorksheetDocument : encode/decode
```

- 正規化されたドメイン契約は `WorksheetDocument(id, createdAt, settings, problems)` であり、エンティティの`id`と`createdAt`は必ず一致する。
- `settingsJSON` は `WorksheetSettings`、`problemsJSON` は `[ArithmeticProblem]` のUTF-8 JSONである。文書全体の別形式JSONや辞書型への変換は導入しない。
- `title` は `document.settings.title` と同一に保存・検査する。題名が欠ける・異なるレコードは利用不能とする。
- SwiftDataの一意キーは`id`。削除・更新はこの仕様の対象外である。

## Error Handling

| Category | Source | UI response | Recovery |
|----------|--------|-------------|----------|
| 重複保存 | 同一文書ID | 既に保存済みの案内 | プレビューを維持し履歴を確認 |
| 符号化／保存失敗 | JSON / SwiftData | 保存できなかった再試行案内 | 再試行、生成済み内容は保持 |
| 破損レコード | JSON・整合性検査 | 内容を復元できない案内 | 履歴一覧へ戻る |
| 設定復元不可 | 設定JSON | 条件を復元できない案内 | 元履歴を維持して一覧へ戻る |
| 作成開始失敗 | `WorksheetCreationLaunchError` | 条件を開始できない案内 | 詳細または一覧へ戻る |
| 再生成の認可・生成失敗 | 作成フロー／生成前ゲート | 購入導線、重複操作、または条件修正の案内 | 作成フロー内で再試行 |

エラーの表示・アクセシビリティ値・ログにはJSON、生の例外説明、児童名、問題文を含めない。SwiftDataのコンテキスト保存に失敗した場合も、メモリ上のプレビューと既存エンティティを削除・書換しない。

## Testing Strategy

- **Unit**: Repositoryが有効な文書を設定JSON・問題JSONへ符号化し、同一のID、日時、題名、設定、問題順、答え、余りを復元することを検証する。
- **Unit**: 同一IDの二重保存、符号化／コンテキスト保存失敗、設定JSON破損、問題JSON破損、ID・日時・題名の不一致で、部分文書を返さないことを検証する。
- **Unit**: 設定だけが有効なレコードは `.editRestoredSettings`／`.regenerateRestoredSettings` の開始要求に利用でき、問題表示は利用不能になることを検証する。
- **Unit**: ViewModelが保存失敗でプレビューを保持し、保存済み表示・設定編集・新規再生成を別の `WorksheetCreationLaunchRequest` にし、履歴が `ProblemGenerator` を直接呼ばず元履歴を変更しないことを検証する。新ID・新日時・認可済み生成の確認は作成フローのテスト責務とする。
- **UI**: 空状態、日時降順一覧、詳細の二つの明確な操作、利用不能状態から一覧へ戻る操作を検証する。
- **Accessibility**: VoiceOverで履歴行、保存状態、表示切替、設定編集、再生成、復帰操作が識別でき、最大Dynamic Type・ダークモード・キーボードで操作可能なことを確認する。

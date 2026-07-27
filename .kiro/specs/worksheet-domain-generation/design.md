# Design Document: worksheet-domain-generation

## Overview

この仕様は、保護者が選んだ算数設定から正しい問題と解答を安定して得られる、プリント作成のドメイン基盤を提供する。設定の有効性と生成可能性を生成前に確定し、成功時には後続のプレビュー、PDF、履歴でそのまま利用できる `WorksheetDocument` を返す。

対象は小学生向けの整数による四則演算である。生成規則は SwiftUI、SwiftData、UIKit、ネットワークに依存しない純粋な Swift 値型へ閉じ込め、乱数・文書メタデータを注入できるため、XCTest で再現可能にする。

### Goals

- 設定不正と演算条件を満たせない範囲を、理由付きで生成前に拒否する。
- 指定問題数の算術的に正しい問題を、全演算で一貫して生成する。
- 問題・設定・メタデータを `WorksheetDocument` として安定した契約で後続仕様へ渡す。
- 固定乱数列を使って生成規則を決定論的に単体テストできるようにする。

### Non-Goals

- SwiftUIの入力制御、エラーメッセージ表示、アクセシビリティ。
- PDF描画、共有、印刷、ファイル保存。
- SwiftData履歴、設定のJSON化、課金・無料利用判定。
- 文章題、負の被演算子、分数、小数、乗除算の筆算における繰り上がり条件。

## Boundary Commitments

### This Spec Owns

- `WorksheetSettings` の静的な範囲検証と、演算条件を満たす候補が存在するかの検証。
- 加算、減算、乗算、割り切れる除算、余りあり除算の算術不変条件。
- 加算の繰り上がりと減算の繰り下がりの判定・候補化。
- 問題列と生成時メタデータを保持する `WorksheetDocument` のドメイン契約。
- 乱数注入と生成規則の XCTest。

### Out of Boundary

- UIが検証失敗をどのような文言・状態で表示するか。
- PDF用の表示順、ページ分割、解答用紙の表現。
- 文書の保存、再読込、共有、印刷、購入可否。

### Allowed Dependencies

- `Foundation` の `UUID` と `Date`。これらは既定の文書メタデータ供給にのみ用いる。
- XCTest は `Tests` ターゲット内だけで用いる。
- 既存の `ArithmeticProblem` と `WorksheetSettings` を拡張する。UI、SwiftData、UIKit、StoreKit、外部ライブラリへの依存は禁止する。

### Revalidation Triggers

- `WorksheetSettings` のフィールド、問題数候補、数値範囲の意味、または演算列挙値を変更する場合。
- `ArithmeticProblem` または `WorksheetDocument` のシリアライズ対象・識別子・時刻の契約を変更する場合。
- 繰り上がり／繰り下がり、除算モード、負数許可の解釈を変更する場合。
- 後続仕様が生成済み文書ではなく設定から再生成する契約へ変更する場合。

## Architecture

### Existing Architecture Analysis

既存の `Domain` には `ArithmeticProblem` と `WorksheetSettings`、`Services` にはジェネリックな `ProblemGenerator<R>` がある。現在は問題数と範囲の最低限の検証だけを `generate` に置き、除算の被除数が範囲外になり得る。Viewは既存の生成器を直接利用しているが、今後は検証・生成の結果だけを利用する。

### Architecture Pattern & Boundary Map

選択するのは「検証済み設定 → 演算別候補構築 → 注入乱数による選択 → 文書化」の純粋なドメインパイプラインである。候補構築を公開UIから隔離することで、生成成功後の不変条件を明確にする。

```mermaid
flowchart LR
    S[WorksheetSettings] --> V[WorksheetSettingsValidator]
    V -->|有効| C[ProblemCandidateFactory]
    V -->|無効| E[WorksheetGenerationError]
    C -->|候補あり| G[ProblemGenerator<R>]
    C -->|候補なし| E
    R[RandomNumberProviding] --> G
    M[DocumentMetadataProviding] --> G
    G --> D[WorksheetDocument]
    D --> U[作成・PDF・履歴仕様]
```

- **Selected pattern**: 純粋な値型ドメインパイプライン。検証と候補化を分離して、生成器は選択と文書化だけを担当する。
- **Domain boundaries**: `Domain` は型・不変条件・候補規則、`Services` は乱数を使った生成オーケストレーションを所有する。
- **Existing patterns preserved**: `RandomNumberProviding` のジェネリック注入、`Codable`・`Equatable` の値型モデル。
- **Steering compliance**: View外の業務ロジック、純粋Swift、テスト可能性、外部通信なしを満たす。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| Domain | Swift 5 / iOS 17 | 設定、問題、検証、候補規則 | UI・永続化非依存 |
| Service | Swift 5 / iOS 17 | 乱数による候補選択と文書生成 | `RandomNumberProviding` を注入 |
| Test | XCTest | 決定論的・性質ベースの単体検証 | ネットワーク不要 |

## File Structure Plan

### Directory Structure

```text
Sources/
├── Domain/
│   ├── ArithmeticProblem.swift              # 演算種別、問題、算術表示の値型
│   ├── WorksheetSettings.swift              # 設定、除算・繰り上がり条件、検証エラー
│   ├── WorksheetDocument.swift              # 生成済み文書の値型
│   └── ProblemCandidateFactory.swift        # 演算別候補の構築と算術不変条件
└── Services/
    └── ProblemGenerator.swift               # 乱数注入、検証、候補選択、文書化
Tests/
└── ProblemGeneratorTests.swift              # 固定乱数を使う生成器・検証の回帰テスト
```

### Modified Files

- `Sources/Domain/ArithmeticProblem.swift` — `Sendable` を含む値型契約と、演算に必要な表示・同一性を整える。
- `Sources/Domain/WorksheetSettings.swift` — 問題数・学年・範囲・演算条件の検証および繰り上がり／繰り下がりの解釈を追加する。
- `Sources/Services/ProblemGenerator.swift` — 既存の簡易生成を、検証済み候補から選択して `WorksheetDocument` を返す実装へ置換する。
- `Tests/ProblemGeneratorTests.swift` — 現在の減算テストを維持・拡張し、全規則を固定乱数で確認する。

### New Files

- `Sources/Domain/WorksheetDocument.swift` — `id`、`createdAt`、`settings`、`problems` を持つ生成済み文書。
- `Sources/Domain/ProblemCandidateFactory.swift` — 各演算で範囲・繰り上がり・繰り下がり・除算モードを満たす候補を列挙する内部ドメイン型。

## System Flows

```mermaid
sequenceDiagram
    participant Caller as 後続機能
    participant Generator as ProblemGenerator
    participant Validator as SettingsValidator
    participant Candidates as CandidateFactory
    participant RNG as RandomProvider
    Caller->>Generator: generateDocument(settings, metadata)
    Generator->>Validator: validate(settings)
    alt 検証失敗
        Validator-->>Generator: reasoned error
        Generator-->>Caller: failure（文書なし）
    else 有効
        Generator->>Candidates: candidates(for: settings)
        alt 候補なし
            Candidates-->>Generator: impossible condition
            Generator-->>Caller: failure（文書なし）
        else 候補あり
            loop 問題数回
                Generator->>RNG: next(candidate index)
                RNG-->>Generator: selected candidate
            end
            Generator-->>Caller: WorksheetDocument
        end
    end
```

## Requirements Traceability

| Requirement | Summary | Components | Interfaces | Flows |
|-------------|---------|------------|------------|-------|
| 1.1 | 基本設定の検証 | `WorksheetSettingsValidator` | `validate(_:)` | 生成前検証 |
| 1.2 | 理由付き拒否 | `WorksheetGenerationError` | `Result` / `throws` | 失敗分岐 |
| 1.3 | 繰り上がり・繰り下がり候補の存在 | `ProblemCandidateFactory` | `candidates(for:)` | 候補なし分岐 |
| 1.4 | 除算候補の存在 | `ProblemCandidateFactory` | `candidates(for:)` | 候補なし分岐 |
| 2.1 | 三演算の件数・範囲 | `ProblemGenerator` | `generateDocument` | 候補選択 |
| 2.2 | 正解の算術一致 | `ArithmeticProblem`、候補工場 | `ArithmeticProblem` 初期化 | 候補構築 |
| 2.3 | 非負減算 | `ProblemCandidateFactory` | `candidates(for:)` | 候補構築 |
| 2.4 | 負数許可時の順序保持 | `ProblemCandidateFactory` | `candidates(for:)` | 候補構築 |
| 3.1 | 繰り上がり必須 | `ProblemCandidateFactory` | 桁演算判定 | 候補構築 |
| 3.2 | 繰り上がり禁止 | `ProblemCandidateFactory` | 桁演算判定 | 候補構築 |
| 3.3 | 繰り下がり必須 | `ProblemCandidateFactory` | 桁演算判定 | 候補構築 |
| 3.4 | 繰り下がり禁止 | `ProblemCandidateFactory` | 桁演算判定 | 候補構築 |
| 3.5 | 対象外演算の中立性 | `WorksheetSettingsValidator` | 条件解釈 | 生成前検証 |
| 4.1 | 除算の件数・範囲 | `ProblemCandidateFactory`、`ProblemGenerator` | `candidates(for:)` | 候補選択 |
| 4.2 | 割り切れる除算 | `ArithmeticProblem` | 除算候補不変条件 | 候補構築 |
| 4.3 | 余りあり除算 | `ArithmeticProblem` | 除算候補不変条件 | 候補構築 |
| 4.4 | 不可能な除算の全失敗 | `ProblemGenerator` | `throws WorksheetGenerationError` | 候補なし分岐 |
| 5.1 | 文書の完全性 | `WorksheetDocument` | `generateDocument` | 成功分岐 |
| 5.2 | 問題列の決定性 | `RandomNumberProviding`、`ProblemGenerator` | 注入された乱数 | 候補選択 |
| 5.3 | 部分文書なし | `ProblemGenerator` | `throws` | 失敗分岐 |
| 5.4 | UI・通信からの独立 | 全Domain/Service型 | 同期Swift API | 全体 |

## Components and Interfaces

| Component | Domain/Layer | Intent | Req Coverage | Key Dependencies | Contracts |
|-----------|--------------|--------|--------------|------------------|-----------|
| `WorksheetSettingsValidator` | Domain | 設定の静的・生成可能性検証 | 1.1–1.4, 3.5, 4.4 | CandidateFactory | Service |
| `ProblemCandidateFactory` | Domain | 演算別候補と桁演算条件の構築 | 1.3–1.4, 2.1–2.4, 3.1–3.5, 4.1–4.3 | Settings | Service |
| `ProblemGenerator<R>` | Service | 候補を選択して文書化 | 1.2, 2.1, 4.4, 5.1–5.4 | Validator, RNG, metadata | Service |
| `WorksheetDocument` | Domain | 生成済み内容の不変スナップショット | 5.1–5.3 | Settings, Problems | Data |

### Domain

#### WorksheetSettings and validation

| Field | Detail |
|-------|--------|
| Intent | UIに依存せず、生成の入力を表現・検証する。 |
| Requirements | 1.1, 1.2, 1.3, 1.4, 3.5, 4.4 |

**Responsibilities & Constraints**

- `grade` は1...6、`questionCount` は `{5, 10, 20, 30}`、`minValue...maxValue` は非負の整数範囲とする。
- `includesCarry: Bool?` は加算では繰り上がり、減算では繰り下がりを意味する。`nil` は制約なし、乗除算では常に無視する。
- `divisionMode` は除算でのみ解釈する。`withRemainder` は余りが必ず正、`exact` は余りが0である。
- `WorksheetGenerationError` は `.invalidGrade`、`.unsupportedQuestionCount`、`.invalidValueRange`、`.impossibleOperationCondition` のように、後続UIが理由を識別できるケースを持つ。

##### Service Interface

```swift
enum WorksheetSettingsValidator {
    static func validate(_ settings: WorksheetSettings) throws
}
```

- Preconditions: なし。
- Postconditions: 成功時、基本条件を満たす。候補存在は次の候補工場で確認する。
- Invariants: UI型・永続化型・ネットワーク型を受け取らない。

#### ProblemCandidateFactory

| Field | Detail |
|-------|--------|
| Intent | 設定範囲内で演算規則を満たす `ArithmeticProblem` 候補を構築する。 |
| Requirements | 1.3, 1.4, 2.1–2.4, 3.1–3.5, 4.1–4.3 |

**Responsibilities & Constraints**

- 加減乗算は `left` と `right` が必ず設定範囲内である候補のみを作る。
- 減算は負数禁止時に `left >= right`、許可時には両方の順序を候補として保持する。
- 桁ごとの右から左への計算で、加算の `leftDigit + rightDigit + carryIn >= 10` を繰り上がり、減算の `leftDigit - borrowIn < rightDigit` を繰り下がりと判定する。
- 除算は `right > 0`、`left` と `right` が範囲内、`exact` では `left % right == 0`、`withRemainder` では `left % right > 0` を満たす。
- 候補が空なら生成器が `.impossibleOperationCondition` を返す。候補工場自身は乱数、時刻、UUIDを持たない。

##### Service Interface

```swift
enum ProblemCandidateFactory {
    static func candidates(for settings: WorksheetSettings) -> [ArithmeticProblem]
}
```

- Preconditions: `WorksheetSettingsValidator.validate` が成功済み。
- Postconditions: 返却した各候補は設定と演算の不変条件を満たす。
- Invariants: 同じ設定で常に同じ順序の候補を返す。

#### WorksheetDocument

| Field | Detail |
|-------|--------|
| Intent | 問題生成の成功結果を、後続仕様が不変に消費できる値として表す。 |
| Requirements | 5.1, 5.3 |

```swift
struct WorksheetDocument: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    let settings: WorksheetSettings
    let problems: [ArithmeticProblem]
}

struct WorksheetDocumentMetadata: Sendable {
    let id: UUID
    let createdAt: Date
}
```

- `problems.count` は生成成功時に常に `settings.questionCount` と一致する。
- 保存・PDF・UI用の派生値は持たず、文書の意味を変更しない。

### Service

#### ProblemGenerator

| Field | Detail |
|-------|--------|
| Intent | 検証済み候補の選択と文書化を行う。 |
| Requirements | 1.2, 2.1, 4.4, 5.1–5.4 |

**Responsibilities & Constraints**

- `RandomNumberProviding` は候補インデックスを選ぶ唯一の非決定的入力である。
- 生成前に設定を検証し、候補が空なら問題を一つも返さず失敗する。
- 同じ設定、候補順、乱数列、メタデータであれば、文書全体が同じになる。
- `SystemRandomNumberProvider` はプロダクト用、テストは固定列プロバイダを使う。

##### Service Interface

```swift
protocol RandomNumberProviding: Sendable {
    mutating func next(in range: ClosedRange<Int>) -> Int
}

struct ProblemGenerator<R: RandomNumberProviding> {
    init(random: R)
    mutating func generateDocument(
        settings: WorksheetSettings,
        metadata: WorksheetDocumentMetadata
    ) throws -> WorksheetDocument
}
```

- Preconditions: `metadata` は呼び出し側が生成時点の値を渡す。デフォルト用の便利APIは内部で新規UUIDと現在時刻を作る。
- Postconditions: 成功時は完全な文書のみ、失敗時は `WorksheetGenerationError` のみを返す。
- Invariants: UI、PDF、データベース、ネットワークに依存しない。

## Data Models

### Domain Model

```mermaid
classDiagram
    class WorksheetSettings {
        +Int grade
        +ArithmeticOperation operation
        +Int questionCount
        +Int minValue
        +Int maxValue
        +Bool allowsNegativeAnswer
        +DivisionMode divisionMode
        +Bool? includesCarry
        +String studentName
        +String title
    }
    class ArithmeticProblem {
        +UUID id
        +Int left
        +Int right
        +ArithmeticOperation operation
        +Int answer
        +Int? remainder
    }
    class WorksheetDocument {
        +UUID id
        +Date createdAt
    }
    WorksheetDocument --> WorksheetSettings : one
    WorksheetDocument --> "1..*" ArithmeticProblem : problems
```

- `ArithmeticProblem.answer` は常に実際の演算結果である。
- 加減乗算の `remainder` は `nil`、除算の `remainder` は `exact` で `0`、`withRemainder` で正の値とする。
- `WorksheetSettings` は `Codable` と `Equatable`、`ArithmeticProblem` と `WorksheetDocument` は `Codable`、`Equatable`、`Identifiable`、`Sendable` とする。

## Error Handling

### Error Strategy

ドメインはエラーを表示しない。呼び出し側がUIで理由を変換できるよう、検証不能な状態を型付きの `WorksheetGenerationError` で返す。生成中に候補不足を補う再試行や、範囲を黙って変更する回復は行わない。

### Error Categories and Responses

| Category | Condition | Domain response | Caller expectation |
|----------|-----------|-----------------|-------------------|
| 設定エラー | 学年・問題数・範囲が不正 | 具体的な検証エラー | 入力箇所を案内する |
| 生成不能 | 桁条件または除算モードの候補が空 | `impossibleOperationCondition` | 条件変更を促す |
| 内部不変条件 | 候補外の乱数インデックス | テストで防止し、プロバイダ契約違反として失敗 | 本番では発生させない |

## Testing Strategy

### Unit Tests

- `WorksheetSettingsValidator` が学年、問題数、範囲、生成不能な除算条件を理由付きで拒否すること（1.1–1.4）。
- 固定乱数で加算・減算・乗算が指定件数、範囲、正解を満たすこと（2.1–2.4）。
- 加算の繰り上がり有無と減算の繰り下がり有無が、各返却問題の桁演算で確認できること（3.1–3.5）。
- 両除算モードで除数非0、被演算子範囲、商・余りの恒等式を満たすこと（4.1–4.4）。
- 同じ固定乱数列とメタデータで同じ `WorksheetDocument` を得て、失敗時に文書が返らないこと（5.1–5.4）。

### Integration Tests

- `ProblemGenerator` が検証器・候補工場・固定乱数を接続し、問題数30でも完全な文書を返すこと。
- 既存の生成器呼び出しを `generateDocument` へ移行した後、アプリターゲットがドメインにUI依存を持たずにコンパイルすること。

## Performance & Scalability

- 生成は端末内で同期的に完了し、問題数の上限は30である。
- 候補列挙はMVPの小学生向け数値範囲を対象とする。将来、非常に大きい範囲を許可する場合は、候補全列挙を維持せず契約を満たす構成法へ置換し、同じ不変条件テストを再実行する。

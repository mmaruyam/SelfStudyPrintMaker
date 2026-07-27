# Design Document: worksheet-pdf-output

## Overview

この仕様は、生成済みの`WorksheetDocument`を提出・印刷に使えるA4縦向きPDFへ変換し、保護者が共有・ファイル保存・AirPrintを選べる出力体験を提供する。PDFは問題用紙の後に、同じ問題順の解答用紙を含む。問題生成や設定検証は行わず、受け取った文書を不変のスナップショットとして扱う。

作成・プレビュー仕様は生成成功時にのみ、完成済みの不変な`WorksheetDocument`を保持する`WorksheetDocumentOutputAction`を構築する。PDF出力仕様はこのアクションを受け取り、標準共有UIまたは印刷UIへ進む。特定の作成Viewやルート遷移を置換・所有しない。PDF生成、共有提示、AirPrint不可、印刷失敗を別々の状態として扱い、失敗しても元の文書と再試行操作を保持する。

### Goals

- 問題・解答を含む同一内容のA4縦向きPDFを生成する。
- 20問・30問を含め、問題・解答をページ途中で切断しない。
- 共有・ファイル保存・AirPrintをOS標準UIで提供し、iPadアンカーと失敗を安全に扱う。
- PDF内容と出力状態をテスト可能にし、Viewへ描画・出力判断を置かない。

### Non-Goals

- 問題の生成、算術の検証、設定の編集、プレビューの設計。
- SwiftData履歴、PDFの永続保存、クラウド共有、メール送信。
- 購入状態、無料利用制限、独自のプリンタ探索または独自ファイルピッカー。

## Boundary Commitments

### This Spec Owns

- `WorksheetDocument`を変更せずに問題用紙・解答用紙を連続A4 PDFへ描画する`WorksheetPDFRenderer`の契約。
- 完成済みの`WorksheetDocument`を出力機能へ渡す`WorksheetDocumentOutputAction`と、そのアクションを受け取る出力画面の統合契約。
- PDF生成結果、共有・印刷の実行可否、キャンセル、失敗、再試行を表す出力状態。
- PDFをOS標準共有UIとAirPrint UIへ渡すSwiftUI/UIKitの表示ブリッジ、およびiPadのアンカー指定。
- 出力操作・状態のアクセシビリティラベルとエラー案内。

### Out of Boundary

- `WorksheetSettings`、`ArithmeticProblem`、`WorksheetDocument`、問題生成規則の定義・変更。
- プレビューでどの文書を選ぶか、アクションをどのSwiftUI遷移で提示するか、出力済みPDFを履歴へ保存するか、購入可否を判定すること。
- OS共有先・保存先・プリンタの独自実装または選択結果の保存。

### Allowed Dependencies

- 上流の`WorksheetDocument`、`WorksheetSettings`、`ArithmeticProblem`を読み取り専用で利用する（P0）。
- `Foundation`、`SwiftUI`、`UIKit`のiOS 17標準APIだけを利用する（P0）。
- `worksheet-creation-preview`は生成成功後に`WorksheetDocumentOutputAction(document:)`を構築し、任意のSwiftUI遷移から出力画面へ渡す（P1）。文書なしではアクションを構築しない。
- SwiftData、StoreKit、ネットワーク、外部ライブラリは導入・参照しない。

### Revalidation Triggers

- `WorksheetDocument`、問題表示、答え、余り、題名、児童名のフィールドまたは意味を変更する場合。
- 問題数候補、A4の向き、問題・解答のPDF順、余りの表記を変更する場合。
- 共有・印刷の起点画面またはiPadアンカー取得方式を変更する場合。
- AirPrintの利用可否・キャンセル・失敗の扱いを変更する場合。

## Architecture

### Existing Architecture Analysis

既存の`WorksheetPDFRenderer`はA4の`Data`を返すが、配列と`includeAnswers`を受け取り、ページ分割・余り・失敗を扱わない。作成・プレビュー仕様は生成成功時に`WorksheetDocument`をプレビュー状態として保持する。上流仕様は`WorksheetDocument`をPDF・UI・履歴がそのまま消費する不変のドメイン契約としている。

### Architecture Pattern & Boundary Map

描画、出力状態、OS提示を分離する「不変文書 → PDF Data → 標準UI提示」パイプラインを採用する。`WorksheetPDFRenderer`だけがPDFの内容とページ送りを決め、`PDFOutputViewModel`はDataとユーザーに見える状態を管理し、UIKitブリッジだけがOS UIを提示する。

```mermaid
flowchart LR
    Creation[worksheet-creation-preview] --> Action[WorksheetDocumentOutputAction]
    Action --> OutputView[WorksheetOutputView]
    Document[WorksheetDocument] --> Action
    Document --> Renderer[WorksheetPDFRenderer]
    Renderer --> PDF[PDF Data]
    PDF --> Output[PDFOutputViewModel]
    Output --> Share[PDFShareSheet]
    Output --> Print[PrintSheetPresenter]
    Share --> SystemShare[System share]
    Print --> SystemPrint[AirPrint]
```

- **Selected pattern**: 描画と提示を分けた出力パイプライン。PDF生成の失敗は提示前に状態化し、OS UIの完了結果も出力状態へ戻す。
- **Domain boundaries**: Domainは文書の正しさを所有し、ServicesはPDF内容、Featuresは操作状態、UIブリッジは標準UI提示だけを所有する。
- **Existing patterns preserved**: 値型のDomain入力、SwiftUI View、UIKitの既存PDF描画を維持する。
- **New components rationale**: 出力状態は描画の純粋性とOS UIのライフサイクルを分離し、共有・印刷ブリッジはiPad固有の提示条件をViewの業務ロジックから隔離する。
- **Dependency direction**: `Domain → worksheet-creation-preview → PDF output feature → UIKit bridges`。作成・プレビューは完成文書をアクション値へ渡すだけでPDF実装を所有しない。ServicesはFeatures/UIKitをimportせず、FeaturesはDomain/Servicesを参照し、ブリッジはFeaturesが渡す状態だけを使う。

### Technology Stack

| Layer | Choice / Version | Role in Feature | Notes |
|-------|------------------|-----------------|-------|
| Domain input | Swift / iOS 17 | `WorksheetDocument`を不変に消費 | 上流仕様が所有 |
| PDF service | UIKit `UIGraphicsPDFRenderer` / iOS 17 | A4 PDF Dataの描画 | 既存描画器を拡張 |
| Feature UI | SwiftUI / iOS 17 | 出力状態、操作、アクセシビリティ | 業務ロジックはViewModelへ限定 |
| System integration | UIKit / iOS 17 | 共有・AirPrint UI提示 | 新規依存なし |
| Tests | XCTest / iOS 17 | PDF内容、状態、提示前条件の検証 | ネットワーク不要 |

## File Structure Plan

### Directory Structure

```text
Sources/
├── Services/
│   └── WorksheetPDFRenderer.swift              # A4 PDFの唯一の描画責務
├── Features/
│   └── Output/
│       ├── PDFOutputContracts.swift           # 出力状態・エラー・UIKit提示結果の共有契約
│       ├── WorksheetDocumentOutputAction.swift # 完成文書を受け渡す安定した出力統合契約
│       ├── PDFOutputViewModel.swift            # PDF Dataと出力状態・再試行
│       ├── WorksheetOutputView.swift           # 出力操作とアクセシビリティ
│       ├── PDFShareSheet.swift                 # 共有UIのUIKitブリッジ
│       └── PrintSheetPresenter.swift           # AirPrint UIのUIKitブリッジ
Tests/
├── WorksheetPDFRendererTests.swift             # PDFのページ・内容・余りの回帰
└── PDFOutputViewModelTests.swift                # 状態、再試行、利用不可の回帰
```

### Modified Files

- `Sources/Services/WorksheetPDFRenderer.swift` — 文書入力、問題・解答ページ、余り表記、ページ分割、型付きエラーを追加する。
- `worksheet-creation-preview`が所有する既存のプレビュー遷移ファイル — 生成成功時に`WorksheetDocumentOutputAction(document:)`を構築して出力画面へ渡す。この仕様は具体的なファイル名・遷移方式を固定せず、設定・算術・PDF描画ロジックを追加しない。

### New Files

- `Sources/Features/Output/WorksheetDocumentOutputAction.swift` — 完成済み文書だけを保持する安定した出力統合契約を定義する。
- `Sources/Features/Output/PDFOutputViewModel.swift` — PDF生成・保持、操作可能状態、エラー文脈、再試行を所有する。
- `Sources/Features/Output/PDFOutputContracts.swift` — `PDFOutputState`、出力エラー、提示結果、iPadアンカーの共有値型を定義する。
- `Sources/Features/Output/WorksheetOutputView.swift` — `WorksheetDocumentOutputAction`を入力として、作成、共有、印刷、エラー表示を提供する。
- `Sources/Features/Output/PDFShareSheet.swift` — `UIActivityViewController`にPDFとiPadアンカーを渡す。
- `Sources/Features/Output/PrintSheetPresenter.swift` — AirPrint可否を確認し、`UIPrintInteractionController`にPDFとiPadアンカーを渡す。
- `Tests/WorksheetPDFRendererTests.swift` — A4ページと内容の回帰を検証する。
- `Tests/PDFOutputViewModelTests.swift` — 出力状態とエラー復帰を検証する。

## System Flows

```mermaid
sequenceDiagram
    participant Parent as Parent
    participant View as Output view
    participant Model as Output model
    participant Renderer as PDF renderer
    participant Bridge as UIKit bridge
    participant OS as System UI
    Parent->>View: Select output
    View->>Model: create PDF
    Model->>Renderer: render document
    alt render succeeds
        Renderer-->>Model: PDF data
        Model-->>View: ready
        View->>Bridge: share or print data anchor
        Bridge->>OS: present system UI
        OS-->>Bridge: completed cancelled or failed
        Bridge-->>Model: output result
    else render fails
        Renderer-->>Model: render error
        Model-->>View: retryable error
    end
```

キャンセルはエラーにせず、PDFを`ready`のまま保持する。共有・印刷の提示に失敗した場合だけ、ユーザーが読める再試行可能なエラーへ遷移する。

## Requirements Traceability

| Requirement | Summary | Components | Interfaces | Flows |
|-------------|---------|------------|------------|-------|
| 1.1 | 問題後に解答を含む単一PDF | `WorksheetPDFRenderer` | `render(document:)` | PDF生成 |
| 1.2 | A4縦向きの題名・児童名・問題表示 | `WorksheetPDFRenderer` | `PDFPageLayout` | PDF生成 |
| 1.3 | 20・30問のページ分割 | `WorksheetPDFRenderer` | `paginate` | PDF生成 |
| 1.4 | 余りの区別 | `WorksheetPDFRenderer` | `answerText(for:)` | PDF生成 |
| 1.5 | 入力文書を変更しない | `WorksheetPDFRenderer` | `render(document:)` | PDF生成 |
| 2.1 | PDFを共有へ渡す | `PDFOutputViewModel`、`PDFShareSheet` | `share(data:anchor:)` | 共有提示 |
| 2.2 | 標準共有先で保存可能 | `PDFShareSheet` | `UIActivityViewController` | 共有提示 |
| 2.3 | iPadアンカー | `PDFShareSheet` | `OutputPresentationAnchor` | 共有提示 |
| 2.4 | 共有失敗と再試行 | `PDFOutputViewModel`、`WorksheetOutputView` | `OutputState` | 共有提示 |
| 3.1 | AirPrint UI提示 | `PrintSheetPresenter` | `print(data:anchor:)` | 印刷提示 |
| 3.2 | AirPrint利用不可案内 | `PrintSheetPresenter`、`WorksheetOutputView` | `OutputError.printingUnavailable` | 印刷提示 |
| 3.3 | 印刷失敗案内 | `PDFOutputViewModel`、`WorksheetOutputView` | `OutputError.printFailed` | 印刷提示 |
| 3.4 | キャンセル後もPDFを保持 | `PDFOutputViewModel` | `OutputState.ready` | 印刷提示 |
| 4.1 | PDF生成失敗と再試行 | `PDFOutputViewModel`、`WorksheetOutputView` | `OutputError.renderingFailed` | PDF生成 |
| 4.2 | 文書なしの出力抑止 | `WorksheetDocumentOutputAction`、作成・プレビュー側 | `WorksheetDocumentOutputAction(document:)` | 出力開始 |
| 4.3 | エラーの確認・閉じる・再試行 | `WorksheetOutputView` | `OutputState.failed` | 全失敗分岐 |
| 5.1 | 操作ラベル | `WorksheetOutputView` | accessibility labels | 出力開始 |
| 5.2 | 状態変化の認識 | `WorksheetOutputView` | accessibility announcements | 全状態遷移 |
| 5.3 | 色以外のエラー提示 | `WorksheetOutputView` | text error presentation | 全失敗分岐 |

## Components and Interfaces

| Component | Domain/Layer | Intent | Req Coverage | Key Dependencies | Contracts |
|-----------|--------------|--------|--------------|------------------|-----------|
| `WorksheetPDFRenderer` | Service | 文書をA4の問題・解答PDFへ描画 | 1.1–1.5 | Domain (P0) | Service |
| `WorksheetDocumentOutputAction` | Feature integration contract | 完成済み文書を出力画面へ渡す | 4.2 | `worksheet-creation-preview` (P1) | State |
| `PDFOutputContracts` | Feature shared contract | 出力状態・失敗・OS提示結果の共通値を定義 | 2.3, 2.4, 3.2–3.4, 4.1–4.3 | None | State |
| `PDFOutputViewModel` | Feature state | PDFと出力状態・再試行を管理 | 2.1, 2.4, 3.3, 3.4, 4.1 | Renderer (P0) | Service, State |
| `PDFShareSheet` | UIKit bridge | 共有UIをアンカー付きで提示 | 2.1–2.4 | UIKit (P0) | Service |
| `PrintSheetPresenter` | UIKit bridge | AirPrint可否確認と印刷UI提示 | 3.1–3.4 | UIKit (P0) | Service |
| `WorksheetOutputView` | SwiftUI | 操作・エラー・アクセシビリティを表示 | 4.1–5.3 | ViewModel (P0) | State |

### Service

#### PDFOutputContracts

| Field | Detail |
|-------|--------|
| Intent | ViewModelとUIKitブリッジが共有する状態、失敗、提示結果、アンカーを型安全に定義する。 |
| Requirements | 2.3, 2.4, 3.2, 3.3, 3.4, 4.1, 4.2, 4.3 |

**Responsibilities & Constraints**

- `PDFOutputState`はPDF生成の進行・成功・失敗を、`PDFOutputError`は利用者へ変換可能な失敗理由を表す。
- `PDFSystemPresentationResult`は共有・印刷の完了、キャンセル、利用不可、失敗を区別する。
- `OutputPresentationAnchor`は操作開始元の矩形だけを表し、UIKit Viewなどの表示実装を保持しない。

**Dependencies**

- Inbound: `PDFOutputViewModel`、`PDFShareSheet`、`PrintSheetPresenter` — 共通状態・結果を利用する (P0)
- Outbound: None

**Contracts**: Service [ ] / API [ ] / Event [ ] / Batch [ ] / State [x]

##### State Management

```swift
enum PDFOutputError: Equatable, Sendable {
    case renderingFailed
    case sharingPresentationFailed
    case printingUnavailable
    case printingFailed
}

enum PDFOutputState: Equatable {
    case idle
    case creating
    case ready(data: Data)
    case failed(PDFOutputError)
}

struct OutputPresentationAnchor {
    let rect: CGRect
}

enum PDFSystemPresentationResult: Equatable {
    case completed
    case cancelled
    case unavailable
    case failed
}
```

- Persistence & consistency: 状態は画面の生存期間だけ保持し、PDF Dataは履歴へ保存しない。
- Concurrency strategy: 状態の変更は`PDFOutputViewModel`のMainActorでのみ行う。

#### WorksheetDocumentOutputAction

| Field | Detail |
|-------|--------|
| Intent | 作成・プレビューからPDF出力へ、生成済みの不変文書を渡す唯一の安定した統合入力を表す。 |
| Requirements | 4.2 |

**Responsibilities & Constraints**

- 作成・プレビューは`WorksheetCreationViewModel`が生成成功した後だけ、この値を構築する。文書がない状態を`nil`や空の代替値として出力機能へ渡さない。
- 出力画面はこの値を入力として表示され、PDF生成・共有・印刷は`action.document`だけを対象にする。
- どのView、ナビゲーション、sheet、popoverがアクションを提示するかは`worksheet-creation-preview`が所有する。PDF出力は作成側の具体的なViewや状態遷移を編集対象にしない。

**Dependencies**

- Inbound: `worksheet-creation-preview` — 生成成功した`WorksheetDocument` (P1)
- Outbound: `WorksheetOutputView`、`PDFOutputViewModel` — 不変の出力対象文書 (P0)

**Contracts**: Service [ ] / API [ ] / Event [ ] / Batch [ ] / State [x]

##### State Interface

```swift
struct WorksheetDocumentOutputAction: Equatable, Sendable {
    let document: WorksheetDocument
}

struct WorksheetOutputView: View {
    let action: WorksheetDocumentOutputAction
}
```

- Preconditions: 作成・プレビュー側で生成成功した完全な`WorksheetDocument`だけを渡す。
- Postconditions: 出力画面は常に同じ`action.document`をPDF生成・再試行に利用する。
- Invariants: 文書なしの案内とアクション表示の可否は作成・プレビュー側が所有し、PDF出力は入力文書を生成・置換しない。

#### WorksheetPDFRenderer

| Field | Detail |
|-------|--------|
| Intent | 生成済み文書の問題・解答を連続A4 PDF Dataとして描画する唯一のコンポーネント。 |
| Requirements | 1.1, 1.2, 1.3, 1.4, 1.5 |

**Responsibilities & Constraints**

- 問題用紙を先に、解答用紙を後に描く。各用紙種別は1ページ以上で、行が収まらなければ次の同種ページを開始する。
- A4縦向きの固定ページ領域から余白、ヘッダー、問題行の領域を算出し、問題行を分割しない。
- 問題用紙は`displayText`だけ、解答用紙は答えを含む。`remainder > 0`なら`あまり`と数値を明示する。
- `WorksheetDocument`、その設定、問題配列、各問題を変更しない。空の問題列または描画不能な文字列・コンテキストは`WorksheetPDFRenderingError`で失敗する。

**Dependencies**

- Inbound: `PDFOutputViewModel` — 出力を要求する (P0)
- Outbound: `WorksheetDocument`、`ArithmeticProblem` — 読み取り専用の描画入力 (P0)
- External: UIKit PDF renderer — PDF Data生成 (P0)

**Contracts**: Service [x] / API [ ] / Event [ ] / Batch [ ] / State [ ]

##### Service Interface

```swift
enum WorksheetPDFRenderingError: Error, Equatable, Sendable {
    case emptyDocument
    case renderingFailed
}

struct WorksheetPDFRenderer {
    func render(document: WorksheetDocument) throws -> Data
}
```

- Preconditions: `document.problems.count == document.settings.questionCount`である完全な文書が渡される。
- Postconditions: 成功時はA4縦向きで問題用紙・解答用紙を順に含む非空Dataを返す。
- Invariants: 入力文書を再生成・変更しない。PDFのレイアウト・文字列生成はこの型以外に置かない。

#### PDFOutputViewModel

| Field | Detail |
|-------|--------|
| Intent | PDFを一度生成・保持し、共有・印刷へ渡すための明示的なユーザー向け状態を提供する。 |
| Requirements | 2.1, 2.4, 3.3, 3.4, 4.1, 4.3 |

**Responsibilities & Constraints**

- `idle`、`creating`、`ready`、`failed`の状態を公開する。`ready`は同じ文書から得たPDF Dataを保持する。
- 生成失敗、共有提示失敗、AirPrint不可、印刷失敗を、再試行可能な`PDFOutputError`として状態化する。
- 共有・印刷のキャンセルは`ready`を保ち、エラーを表示しない。
- 同じ`WorksheetDocument`に対する再試行は前回の部分Dataを公開せず、成功したDataだけを共有・印刷へ渡す。

**Dependencies**

- Inbound: `WorksheetOutputView` — 出力開始・再試行・結果通知 (P0)
- Outbound: `WorksheetPDFRenderer` — PDF作成 (P0)
- Outbound: `PDFShareSheet`、`PrintSheetPresenter` — `ready`のPDFとアンカーを渡す (P1)

**Contracts**: Service [x] / API [ ] / Event [ ] / Batch [ ] / State [x]

##### Service Interface

```swift
@MainActor
final class PDFOutputViewModel: ObservableObject {
    @Published private(set) var state: PDFOutputState

    func createPDF(for action: WorksheetDocumentOutputAction)
    func handleShareResult(_ result: PDFSystemPresentationResult)
    func handlePrintResult(_ result: PDFSystemPresentationResult)
    func retry(for action: WorksheetDocumentOutputAction)
}
```

- Preconditions: 共有・印刷は`state`が`ready`のときだけ要求できる。
- Postconditions: 成功PDFは共有・印刷の間も保持し、失敗は利用者に表示できる型付き状態へ変換する。
- Invariants: UIKit型、問題生成、永続化、購入状態をこのViewModelに保持しない。文書なしを受け取る経路を持たない。

### UIKit bridge

#### PDFShareSheet

| Field | Detail |
|-------|--------|
| Intent | PDFを標準共有UIへ渡し、iPadで操作元アンカーを使用する。 |
| Requirements | 2.1, 2.2, 2.3, 2.4 |

**Responsibilities & Constraints**

- `ready`のPDFを一時ファイルURLとして共有UIへ渡し、利用可能なファイル保存先をOSに委ねる。
- `OutputPresentationAnchor`を必須入力とし、iPadではその領域を共有popoverの`sourceView`と`sourceRect`にする。
- 提示不能またはアンカー未解決は`failed`で返し、ユーザーが共有先を選んで取り消した場合は`cancelled`で返す。

**Dependencies**

- Inbound: `WorksheetOutputView` — PDFとアンカー (P0)
- Outbound: `PDFOutputViewModel` — 提示結果 (P0)
- External: `UIActivityViewController` — OS標準共有 (P0)

**Contracts**: Service [x] / API [ ] / Event [ ] / Batch [ ] / State [ ]

##### Service Interface

```swift
struct PDFShareSheet: UIViewControllerRepresentable {
    let fileURL: URL
    let anchor: OutputPresentationAnchor
    let onResult: (PDFSystemPresentationResult) -> Void
}
```

- Preconditions: `fileURL`は存在し読み取り可能で、iPadでは`anchor`が操作開始要素の座標である。
- Postconditions: 提示結果を一度だけ返す。共有先・保存先の選択内容は保存しない。
- Invariants: PDFを再描画せず、共有の業務判断を行わない。

#### PrintSheetPresenter

| Field | Detail |
|-------|--------|
| Intent | AirPrint可否を判定し、PDFを標準印刷UIに渡す。 |
| Requirements | 3.1, 3.2, 3.3, 3.4 |

**Responsibilities & Constraints**

- 印刷UIの提示前にAirPrint利用可否を判定する。利用不可ならプリンタUIを提示せず`unavailable`を返す。
- 利用可能時はPDF Dataを印刷対象に設定し、iPadでは`OutputPresentationAnchor`からpopoverを提示する。
- OSのキャンセル、提示失敗、印刷失敗を区別して返す。キャンセルは失敗ではない。

**Dependencies**

- Inbound: `WorksheetOutputView` — PDFとアンカー (P0)
- Outbound: `PDFOutputViewModel` — 利用可否と印刷結果 (P0)
- External: `UIPrintInteractionController` — OS標準印刷 (P0)

**Contracts**: Service [x] / API [ ] / Event [ ] / Batch [ ] / State [ ]

##### Service Interface

```swift
struct PrintSheetPresenter: UIViewControllerRepresentable {
    let data: Data
    let anchor: OutputPresentationAnchor
    let onResult: (PDFSystemPresentationResult) -> Void
}
```

- Preconditions: `data`は`WorksheetPDFRenderer`の成功結果であり、iPadでは`anchor`が解決済みである。
- Postconditions: `unavailable`は印刷失敗と区別される。キャンセルはPDFを破棄しない。
- Invariants: プリンタ選択・印刷設定・ジョブの保存をしない。

### Feature UI

#### WorksheetOutputView

| Field | Detail |
|-------|--------|
| Intent | PDF作成、共有、印刷、エラー回復を利用者に提示する。 |
| Requirements | 4.1, 4.2, 4.3, 5.1, 5.2, 5.3 |

**Responsibilities & Constraints**

- `creating`中は重複操作を防ぎ、`failed`では原因に応じて再試行または共有・保存という代替手段をテキストで提示する。
- 操作開始領域を`OutputPresentationAnchor`として共有・印刷ブリッジに渡す。
- 各ボタンに日本語のアクセシビリティラベルを付け、状態変化を支援技術へ通知する。色だけで状態を表さない。

**Implementation Notes**

- Integration: `WorksheetDocumentOutputAction`だけを受け取り、作成・プレビュー側は生成成功時にこの値を任意の遷移方式で渡す。問題生成APIは呼ばない。
- Validation: 作成・プレビュー側で文書なしにアクションが表示されないことと、PDF生成失敗、AirPrint不可、共有・印刷の失敗・キャンセルを状態ごとに表示確認する。
- Risks: UIKit提示の再入を防ぐため、表示中のブリッジは一つだけにする。

## Data Models

### Domain Model

```mermaid
classDiagram
    class WorksheetDocument {
        <<worksheet-domain-generation owned>>
        +id: UUID
        +createdAt: Date
        +settings: WorksheetSettings
        +problems: [ArithmeticProblem]
    }
    class ArithmeticProblem {
        <<worksheet-domain-generation owned>>
        +left: Int
        +right: Int
        +operation: ArithmeticOperation
        +answer: Int
        +remainder: Int?
    }
    class WorksheetDocumentOutputAction {
        +document: WorksheetDocument
    }
    class PDFOutputState {
        +idle
        +creating
        +ready PDF Data
        +failed PDFOutputError
    }
    WorksheetDocument --> ArithmeticProblem : contains many
    WorksheetDocumentOutputAction --> WorksheetDocument : passes unchanged
    PDFOutputState --> WorksheetDocumentOutputAction : derives from
```

- `WorksheetDocument`と`ArithmeticProblem`の正確な定義は上流の`worksheet-domain-generation`を参照する。この図は`problems: [ArithmeticProblem]`と`remainder: Int?`という消費上必要な契約だけを再掲する。
- `PDFOutputState.ready`のDataは端末内の一時出力で、履歴・SwiftDataへ保存しない。
- `PDFOutputError`は表示文言へ変換可能なケースを持ち、下位のUIKitエラー詳細や機密情報を保存しない。

## Error Handling

### Error Strategy

失敗は、再試行できるPDF生成失敗、共有提示失敗、AirPrint利用不可、印刷失敗、文書なしに分類する。PDF Dataがすでに成功している場合、共有・印刷の失敗でDataを失わない。共有・印刷のキャンセルは正常な中断として`ready`へ戻る。

### Error Categories and Responses

| Category | Condition | State / bridge response | User response |
|----------|-----------|-------------------------|---------------|
| 統合前入力なし | 作成・プレビュー側に生成済み文書がない | `WorksheetDocumentOutputAction`を構築しない | 作成・プレビュー側で先にプリントを生成する案内 |
| 描画失敗 | 空文書またはPDF生成不能 | `renderingFailed` | 内容は失われない旨と再試行 |
| 共有失敗 | アンカー未解決または共有提示不能 | `sharingPresentationFailed` | 共有できない旨と再試行 |
| 印刷不可 | AirPrint利用不可 | `printingUnavailable` | PDF共有・保存を代替手段として案内 |
| 印刷失敗 | 提示・ジョブ処理失敗 | `printingFailed` | 再試行または共有を案内 |
| キャンセル | OS UIをユーザーが閉じる | `cancelled` | エラーを出さずPDFを維持 |

### Monitoring

外部通信・分析ログは追加しない。実装時のデバッグ出力にはPDF内容、児童名、問題、保存先を記録しない。

## Testing Strategy

### Unit Tests

- `WorksheetPDFRendererTests`で、問題用紙の問題順、解答用紙の問題順と答え、余りあり除算の`あまり`表記を確認する（1.1, 1.4, 1.5）。
- 20問・30問の文書から非空PDFを作成し、問題・解答ページが存在し、問題行が用紙種別をまたいで混在しないことを検証する（1.2, 1.3）。
- `PDFOutputViewModelTests`で、完成済み文書を持つ`WorksheetDocumentOutputAction`だけが出力開始・再試行に使われ、描画失敗が再試行可能な`failed`になることを確認する（4.1, 4.3）。
- 共有・印刷の`completed`、`cancelled`、`failed`、`unavailable`を注入し、キャンセルが`ready`を維持し、失敗が正しいエラーへ変換されることを確認する（2.4, 3.2, 3.3, 3.4）。

### Integration Tests

- 生成済みの`WorksheetDocument`からPDFを作成し、一時ファイルURLを共有ブリッジへ渡せることを確認する（2.1, 2.2）。
- iPad相当のアンカーを渡した共有・印刷ブリッジが、アンカーなしでは提示失敗を返し、解決済みアンカーでは標準UI提示を要求することをテストダブルで確認する（2.3, 3.1）。

### UI Tests

- `WorksheetDocumentOutputAction`から「PDFを作成」「共有」「印刷」のラベルを操作でき、処理中の重複起動ができないことを確認する（5.1, 5.2）。
- 作成・プレビュー側の文書なし、PDF生成失敗、AirPrint不可、印刷失敗で、色に依存しない日本語の案内と利用可能な次操作を確認する（3.2, 3.3, 4.1, 4.2, 4.3, 5.3）。

## Performance & Scalability

- 対象の最大問題数は30であり、PDF生成は端末内で完結する。
- レイアウトは全問題を一度に1ページへ詰め込まず、計算済みの行単位でページ分割する。将来、問題数または文字サイズを増やす場合は、A4ページ分割とアクセシビリティの回帰テストを再実行する。

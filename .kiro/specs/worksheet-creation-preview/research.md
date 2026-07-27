# Research & Design Decisions

## Summary

- **Feature**: `worksheet-creation-preview`
- **Discovery Scope**: 既存アプリへの機能拡張
- **Key Findings**:
  - 現在は `HomeView` から `WorksheetGeneratorView` を開くSwiftUI構成で、画面内に設定状態が置かれている。
  - 上流仕様は `WorksheetSettings`、`WorksheetDocument`、`ProblemGenerator<R>.generateDocument(settings:metadata:)` を、UI非依存の契約として定義している。
  - 新規ライブラリは不要であり、SwiftUI標準の状態管理、`Form`、`NavigationStack`、`ContentUnavailableView` で要求を満たせる。

## Research Log

### 既存作成画面と統合点

- **Context**: 条件編集と生成状態をView外へ移す必要がある。
- **Sources Consulted**: `Sources/Features/Home/HomeView.swift`、`Sources/Features/Generator/WorksheetGeneratorView.swift`、`Sources/App/RootView.swift`。
- **Findings**: ホームはすでに作成画面へのナビゲーションを持ち、生成画面は演算と問題数だけを `@State` で直接編集している。
- **Implications**: 既存の遷移を維持しつつ、生成画面を `WorksheetCreationView` に置換し、入力・生成・表示状態を `WorksheetCreationViewModel` へ集約する。

### 上流Domain契約

- **Context**: UIが生成規則や算術条件を再実装しない必要がある。
- **Sources Consulted**: `.kiro/specs/worksheet-domain-generation/design.md`、`requirements.md`。
- **Findings**: Domainは `WorksheetSettingsValidator`、`WorksheetGenerationError`、`WorksheetDocument`、乱数注入可能な `ProblemGenerator<R>` を提供する。生成失敗では部分文書を返さない。
- **Implications**: フォームは表示用のドラフトを保持し、生成時だけ `WorksheetSettings` へ変換する。ViewModelはDomainエラーを日本語表示用の状態へ写像するが、算術検証を複製しない。

### 表示環境とアクセシビリティ

- **Context**: Dynamic Type、ダークモード、VoiceOver、キーボード操作が受け入れ条件である。
- **Sources Consulted**: プロジェクトのAGENTS.md、既存SwiftUI画面。
- **Findings**: SwiftUI標準コンポーネントは環境フォント・色・フォーカス順を利用できる。固定サイズや色値を導入する必要はない。
- **Implications**: セマンティックな `Form`、`Section`、`Picker`、`Button` を使い、明示的なアクセシビリティラベルは切替、数値入力、エラー、問題行に限定する。

## Architecture Pattern Evaluation

| Option | Description | Strengths | Risks / Limitations | Decision |
|--------|-------------|-----------|---------------------|----------|
| View内で直接生成 | 既存の `@State` からDomainを呼ぶ | ファイル数が少ない | 検証・状態遷移をテストしにくく、Viewに業務ロジックが残る | 不採用 |
| ViewModelとフォームドラフト | ViewModelが変換・生成・表示状態を持つ | Viewを宣言的に保ち、失敗を単体テストできる | 状態型が追加される | 採用 |
| 永続化を同時に行う | 生成成功時に履歴へ保存 | 次回利用が便利 | 履歴仕様との所有権が重複する | 不採用 |

## Design Decisions

### Decision: 表示用ドラフトをDomain設定から分離する

- **Rationale**: 入力途中の空文字や数値変換失敗は有効な `WorksheetSettings` ではないため、Domainの不変条件を保ったままフィールド単位の修正案内を出せる。
- **Trade-offs**: マッピング処理が必要になるが、入力不正をDomainへ漏らさず、Domainの検証を唯一の算術的真実として保てる。
- **Follow-up**: Domainの設定フィールド名・型を変更する場合、フォームマッパーと作成画面を再検証する。

### Decision: SwiftUI標準機能のみを採用する

- **Rationale**: 既存技術とiOS 17で要件を満たし、外部通信・依存ライブラリ追加禁止に従える。
- **Trade-offs**: カスタムフォーム部品は作らず、標準コントロールの組合せに限定する。

## Risks & Mitigations

- Domainの `includesCarry` 契約が未実装の間にUIを実装すると整合性が崩れる — 上流仕様完了後にその公開型とエラー列挙を基準にコンパイル・単体テストする。
- 数字入力の途中状態がエラー表示を過度に発生させる — 生成操作時に確定検証し、編集時は失敗メッセージを消去する。
- 大きな文字サイズで問題一覧が密集する — 固定高を使わず、縦スクロール可能な行と複数行ラベルにする。

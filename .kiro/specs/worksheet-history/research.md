# Research & Design Decisions

## Summary

- **Feature**: `worksheet-history`
- **Discovery Scope**: 既存アプリへの機能拡張
- **Key Findings**:
  - 現在の `WorksheetHistoryEntity` はSwiftDataの識別子、日時、題名、設定JSON、問題JSONを保持し、`HistoryView` は空状態を含む一覧だけを実装している。
  - 上流Domainは `WorksheetDocument` を `id`、`createdAt`、`WorksheetSettings`、`[ArithmeticProblem]` の不変かつ `Codable` な値として定義している。
  - 作成仕様は `WorksheetSettingsDraft` と `WorksheetCreationViewModel` を所有するため、履歴はフォームや問題生成規則を複製せず、復元済み設定／新規文書を境界の入力として渡す。

## Research Log

### 既存のSwiftData永続化

- **Context**: 履歴エンティティの既存フィールドを保持しつつ、安全な読み書きを設計する必要がある。
- **Sources Consulted**: `Sources/Infrastructure/WorksheetHistoryEntity.swift`、`Sources/App/StudyPrintMakerApp.swift`。
- **Findings**: `WorksheetHistoryEntity` はアプリの `modelContainer` に登録済みで、設定と問題を個別の `Data` として保持する。JSONエンコード／デコード境界は未実装である。
- **Implications**: `WorksheetHistoryRepository` がJSON境界と保存失敗を一元管理し、SwiftUI Viewはエンティティや`Data`を直接デコードしない。

### 上流文書と作成フロー

- **Context**: 保存内容の閲覧と同条件再生成を混同しない契約が必要である。
- **Sources Consulted**: `.kiro/specs/worksheet-domain-generation/design.md`、`.kiro/specs/worksheet-creation-preview/design.md`。
- **Findings**: `WorksheetDocument` は完全な問題スナップショットであり、`ProblemGenerator.generateDocument(settings:metadata:)` は新しいメタデータを受け取って文書を生成する。作成画面は設定ドラフトとプレビュー遷移を所有する。
- **Implications**: 閲覧は復元済み`WorksheetDocument`を読み取り専用でプレビューへ渡す。再生成は保存した`WorksheetSettings`から新しいメタデータで生成し、元の問題列を使わない。

## Architecture Pattern Evaluation

| Option | Description | Strengths | Risks / Limitations | Notes |
|--------|-------------|-----------|---------------------|-------|
| View内でJSONを復号 | 各画面がエンティティを直接読む | 実装量が少ない | 失敗処理が散在し、契約が壊れやすい | 不採用 |
| リポジトリ＋Feature状態 | 永続化変換をInfrastructureに閉じ、UIは結果型を消費 | 破損データと保存失敗を一元処理できる | 小さな変換層が必要 | 採用 |

## Design Decisions

### Decision: 文書スナップショットを正規の復元単位にする

- **Selected Approach**: 設定JSONと問題JSONを復号して`WorksheetDocument`として復元し、ID・日時・題名の整合を検査する。
- **Rationale**: 保存済み内容の表示では、現在の生成器を実行せずに当時の問題順と答えを再現できる。
- **Trade-offs**: JSONが破損した履歴は利用不能として扱う。部分的に修復や推測を行わない。

### Decision: 再生成は保存問題ではなく設定から行う

- **Selected Approach**: 再生成要求は保存済み`WorksheetSettings`だけを上流生成器へ渡し、新規`WorksheetDocumentMetadata`を供給する。
- **Rationale**: 保存内容の閲覧と新しい練習問題の作成を利用者にも実装にも明確に分離できる。
- **Follow-up**: 上流の`WorksheetSettings`または生成APIが変わる場合はこの仕様を再検証する。

## Risks & Mitigations

- JSON破損または旧形式 — 例外を画面へ漏らさず、利用不能状態と一覧への復帰を提供する。
- 保存失敗 — 既存履歴と現在のプレビューを変更せず、再試行できる状態を維持する。
- 同一文書の重複保存 — 文書IDを永続化の一意キーにし、同じIDの追加を拒否する。

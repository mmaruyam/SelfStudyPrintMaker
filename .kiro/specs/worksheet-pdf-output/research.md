# Research & Design Decisions

## Summary

- **Feature**: `worksheet-pdf-output`
- **Discovery Scope**: Extension
- **Key Findings**:
  - 既存の `WorksheetPDFRenderer` はA4サイズのPDF Dataを同期生成するが、`WorksheetDocument`、ページ分割、余り表記、失敗を表す契約を持たない。
  - 上流仕様は `WorksheetDocument` の `id`、`createdAt`、`settings`、`problems` と、`ArithmeticProblem` の `answer`／`remainder` を不変の入力契約として定義している。
  - 共有と印刷にはプラットフォーム標準UIを利用できるため、外部依存や独自保存機構は不要である。

## Research Log

### 既存PDF描画とドメイン契約

- **Context**: PDFに問題・解答を同一の生成済み内容で出す必要がある。
- **Sources Consulted**: `Sources/Services/WorksheetPDFRenderer.swift`、`Sources/Domain/ArithmeticProblem.swift`、上流仕様 `worksheet-domain-generation/design.md`。
- **Findings**:
  - 現在の描画器はA4縦向きのPDF Dataを返し、問題を2列に固定配置する。
  - `ArithmeticProblem.remainder` は余りあり除算で正、割り切れる除算では0、他の演算では`nil`となる。
  - 上流の文書は生成済みの問題列を正とし、出力側が設定から問題を再生成してはならない。
- **Implications**: 描画器の唯一の入力を`WorksheetDocument`とし、問題用紙・解答用紙とも同一の問題列をページ単位で描く。出力処理は算術・設定・文書を変更しない。

### iPad共有・印刷の表示条件

- **Context**: iPadで共有・印刷UIを安全に表示し、AirPrint不可を明示する必要がある。
- **Sources Consulted**: プロジェクトの`AGENTS.md`、`roadmap.md`、iOS標準UIKit APIの既存利用方針。
- **Findings**:
  - 共有と印刷はOS標準UIにPDF Dataを渡す。
  - iPadでは共有・印刷いずれも操作開始元をアンカーにする必要がある。
  - AirPrintの利用可否は印刷UIを出す前に判定し、不可時は印刷失敗ではなく利用不可として案内する。
- **Implications**: SwiftUIは出力状態とアンカーを提供し、UIKitブリッジだけが標準UIの提示を行う。キャンセルは成功・失敗のいずれにも遷移させない。

## Architecture Pattern Evaluation

| Option | Description | Strengths | Risks / Limitations | Notes |
|--------|-------------|-----------|---------------------|-------|
| 描画器へ共有・印刷を集約 | 描画、状態、UIKit提示を1型に集約 | ファイル数が少ない | 描画責務とUI提示責務が混在し、単体テストが難しい | 不採用 |
| PDF生成とOS提示を分離 | 描画器、出力状態、共有・印刷ブリッジを分ける | `WorksheetPDFRenderer` の責務を維持し、失敗とUIを検証可能 | 小さなブリッジが増える | 採用 |
| 独自の共有・印刷画面 | 保存先・プリンタを独自実装 | 画面を統一できる | OS機能の再実装と権限・互換性リスク | 不採用 |

## Design Decisions

### Decision: `WorksheetPDFRenderer`を唯一の描画責務にする

- **Context**: PDF内容の一貫性とページ境界の保証が必要である。
- **Alternatives Considered**:
  1. Viewでページ単位の描画を組み立てる。
  2. 描画器だけがPDF Dataを作る。
- **Selected Approach**: `WorksheetPDFRenderer` が`WorksheetDocument`から問題・解答のページ列を連続PDF Dataとして生成する。
- **Rationale**: 描画規則をUIや共有・印刷のライフサイクルから隔離し、問題数20・30と余り表示をXCTestで確認できる。
- **Trade-offs**: 描画用の行・ページ計算は描画器内に増えるが、責務はPDF描画に閉じる。
- **Follow-up**: A4境界と30問時のページ分割を画像またはPDFページ数で回帰確認する。

### Decision: OS標準の共有・印刷UIを薄く橋渡しする

- **Context**: ファイル保存を含む共有とAirPrintを、端末の利用可能な機能に従って提供する必要がある。
- **Alternatives Considered**:
  1. 外部ライブラリまたは独自UIを追加する。
  2. UIKitの標準共有・印刷UIをSwiftUIから提示する。
- **Selected Approach**: PDF Dataを一時ファイル化して共有に渡し、印刷にはPDF Dataを渡す。iPad用アンカーは操作元のSwiftUI領域からブリッジへ渡す。
- **Rationale**: 追加依存なしでOSのファイル保存先・プリンタ選択を利用でき、対応可否と失敗を標準の完了ハンドラで取得できる。
- **Trade-offs**: UIKitブリッジの提示中状態をMainActorで管理する必要がある。
- **Follow-up**: iPhone・iPad実機またはシミュレータでキャンセル、AirPrint不可、アンカー提示を確認する。

## Risks & Mitigations

- A4に収まらない文字列または30問の配置崩れ — 描画前にページ単位の行を決定し、文字列を省略せず次ページへ送るXCTestを追加する。
- iPadのpopoverアンカー未設定による表示失敗 — 共有・印刷ブリッジの入力契約でアンカーを必須にし、未取得時は提示せず共有・印刷エラーを状態化する。
- AirPrintキャンセルを失敗扱いするリスク — 完了結果を成功、キャンセル、失敗の3状態に分け、キャンセル時はPDFを保持する。

## References

- `Sources/Services/WorksheetPDFRenderer.swift` — 既存のPDF描画起点。
- `.kiro/specs/worksheet-domain-generation/design.md` — `WorksheetDocument` と `ArithmeticProblem` の上流契約。
- `.kiro/steering/roadmap.md` — iOS 17、外部依存なし、iPadアンカー、AirPrint可否のプロジェクト制約。

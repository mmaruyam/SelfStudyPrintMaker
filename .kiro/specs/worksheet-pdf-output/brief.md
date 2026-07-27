# Brief: worksheet-pdf-output

## Problem

保護者は生成した内容をそのまま提出・印刷に使えるA4形式で取得したいが、現状はプレビューやPDF出力、共有、印刷の導線がない。

## Current State

`WorksheetPDFRenderer` にA4固定レイアウトの骨格はあるが、問題用紙と解答用紙を含むPDFの契約、余り表示、共有、AirPrint、失敗時の利用者向け案内が未実装である。

## Desired Outcome

問題用紙と解答用紙を含む、文字がA4からはみ出さないPDFを生成し、共有・ファイル保存・AirPrintへ進める。出力できない場合や印刷不能な環境も利用者が理解できる。

## Approach

PDF描画を `WorksheetPDFRenderer` に集約し、`WorksheetDocument` から問題・解答の連続したPDF Dataを作る。SwiftUIからOS標準の共有・印刷UIを安全に表示し、iPadのpopoverアンカー、AirPrintの利用可否、失敗状態を扱う。

## Scope

- **In**: A4 PDF、問題用紙・解答用紙、20問でのレイアウト確認、余り表示、共有シート、ファイル保存導線、AirPrint、PDF・印刷エラー表示、アクセシビリティ。
- **Out**: 問題生成規則、履歴への保存、購入状態と無料制限、クラウド共有。

## Boundary Candidates

- PDF描画だけを担う `WorksheetPDFRenderer`
- PDF Dataを共有・印刷へ渡す出力ユースケース
- UIKitの共有・印刷UIをSwiftUIへ橋渡しする表示コンポーネント

## Out of Boundary

- `WorksheetSettings` の検証と問題の算術ロジック
- SwiftData履歴の保存・復元
- StoreKit 2の取引処理

## Upstream / Downstream

- **Upstream**: worksheet-domain-generation
- **Downstream**: なし

## Existing Spec Touchpoints

- **Extends**: なし
- **Adjacent**: `Sources/Services/WorksheetPDFRenderer`、Generatorプレビュー画面

## Constraints

PDF描画は `WorksheetPDFRenderer` に集約し、UIKit `UIGraphicsPDFRenderer` とOS標準共有・印刷UIを利用する。iPadではpopoverアンカーを指定し、AirPrint利用不可時は明示的に案内する。

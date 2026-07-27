# Brief: worksheet-domain-generation

## Problem

保護者は子どもの学年や理解度に合う計算問題をすぐ作れず、問題と解答の正しさを手作業で確かめる負担がある。後続の作成、PDF、履歴の機能も、正確で再現可能な問題生成に依存する。

## Current State

四則演算の基本的な値型と `ProblemGenerator` は存在するが、設定の網羅的な検証、生成ルールのテスト、`WorksheetDocument`、繰り上がり／繰り下がり・余りの明確な契約が不足している。

## Desired Outcome

有効な設定から指定数の正しい問題と解答を決定論的に生成でき、不正な設定を明示的に拒否できる。四則演算と除算の条件を単体テストで検証し、後続機能が利用できるワークシート文書を得られる。

## Approach

`WorksheetSettings` の妥当性検証と演算別の生成規則を Domain/Services に集約し、注入可能な乱数源で再現可能にする。生成結果を `WorksheetDocument` にまとめ、外部から観測できる算術的性質を XCTest で検証する。

## Scope

- **In**: 設定検証、四則演算の問題生成、除算の割り切れ・余り・0除算防止、繰り上がり／繰り下がりの契約、`WorksheetDocument`、決定論的な単体テスト。
- **Out**: SwiftUI画面、PDF描画、SwiftData保存、共有・印刷、購入判定。

## Boundary Candidates

- 生成設定を正規化・検証する Domain 型
- 演算別に正しい問題を生成する純粋な Service
- 問題・設定・作成日時をまとめる文書モデル

## Out of Boundary

- 画面上での入力制御やエラー表示
- PDFのレイアウトやファイル出力
- 履歴のJSON保存と課金状態

## Upstream / Downstream

- **Upstream**: なし
- **Downstream**: worksheet-creation-preview、worksheet-pdf-output、worksheet-history、entitlement-and-free-limit

## Existing Spec Touchpoints

- **Extends**: なし
- **Adjacent**: `Sources/Domain`、`Sources/Services/ProblemGenerator`、`Tests/ProblemGeneratorTests`

## Constraints

最低 iOS 17。ビジネスロジックを View に置かず、乱数生成器を注入可能な純粋 Swift 型とする。外部ネットワーク通信は行わない。

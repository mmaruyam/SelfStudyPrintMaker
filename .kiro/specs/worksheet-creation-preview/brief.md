# Brief: worksheet-creation-preview

## Problem

保護者は、子どもに合うプリント条件を設定し、印刷前に問題と解答の内容を確認する簡単な操作手段を必要としている。

## Current State

ホーム、演算と問題数だけを選ぶ設定画面、履歴タブの骨格はあるが、学年・数値範囲・難易度などの条件編集、生成、問題／解答プレビュー、入力エラーの表示は未実装である。

## Desired Outcome

保護者が1分程度で必要な条件を設定し、生成された問題用紙と解答用紙を切り替えて確認できる。無効な条件は分かりやすく修正でき、主要操作はアクセシブルである。

## Approach

Feature 層に画面状態と生成ユースケースを置き、検証と問題生成は domain-generation が提供する API を利用する。設定画面、プレビュー画面、エラー状態を明確に分け、画面文言を一箇所に集める方針を導入する。

## Scope

- **In**: ホームからの作成導線、学年・演算・問題数・数値範囲・難易度・余り・児童名・タイトルの入力、生成、問題／解答のプレビュー切替、空・入力エラー状態、主要操作のアクセシビリティラベル。
- **Out**: PDF共有・印刷、履歴保存と復元、StoreKit購入処理、AI文章題。

## Boundary Candidates

- 条件編集と入力検証結果を管理する画面状態
- 生成された `WorksheetDocument` を保持するプレビュー画面
- UI文言とアクセシビリティ識別子の局所化

## Out of Boundary

- 生成規則そのものの実装
- PDFレイアウトとOS共有UI
- 永続化、日次利用数、購入状態

## Upstream / Downstream

- **Upstream**: worksheet-domain-generation
- **Downstream**: worksheet-history、entitlement-and-free-limit

## Existing Spec Touchpoints

- **Extends**: なし
- **Adjacent**: `Sources/Features/Home`、`Sources/Features/Generator`、`Sources/App/RootView`

## Constraints

SwiftUI + iOS 17 を維持する。Viewへビジネスロジックを置かず、画面文言は日本語を基本に局所化する。Dynamic Type、Dark Mode、キーボード操作を考慮する。

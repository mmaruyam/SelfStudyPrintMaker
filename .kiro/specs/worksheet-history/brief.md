# Brief: worksheet-history

## Problem

保護者は、以前使った条件を再入力せずに同じ形式のプリントを再生成したいが、現状は履歴の空一覧だけで、保存・復元機能がない。

## Current State

SwiftDataの `WorksheetHistoryEntity` と空状態の履歴画面は存在するが、生成後の保存、設定と問題のJSON符号化・復号、履歴詳細、再生成は未実装である。

## Desired Outcome

プリント生成後に履歴が1件保存され、保護者は過去の条件を確認して同じ設定を復元・再生成できる。破損データなどの復元失敗は安全に扱われる。

## Approach

Infrastructure層で `WorksheetHistoryEntity` とドメイン文書の変換を担い、Feature層では一覧、詳細、復元・再生成を扱う。保存済み問題の再表示と、同じ設定で新しい問題を生成する操作の意味を明確に分ける。

## Scope

- **In**: 生成後の履歴保存、JSON符号化・復号、履歴一覧・空状態・詳細、設定復元、同条件での再生成、保存・復元失敗の表示、アクセシビリティ。
- **Out**: クラウド同期、履歴の共有、問題生成規則、PDF描画、購入処理。

## Boundary Candidates

- SwiftDataエンティティとドメイン文書を変換するリポジトリ
- 履歴一覧と詳細を扱うFeature画面
- 保存済み文書の表示と同条件再生成を区別するユースケース

## Out of Boundary

- 問題生成アルゴリズムの変更
- PDF出力・AirPrintの実装
- 無料回数や利用権の判定

## Upstream / Downstream

- **Upstream**: worksheet-domain-generation、worksheet-creation-preview
- **Downstream**: なし

## Existing Spec Touchpoints

- **Extends**: なし
- **Adjacent**: `Sources/Infrastructure/WorksheetHistoryEntity`、`Sources/Features/History`

## Constraints

SwiftDataを使い、設定と問題は端末内に保存する。デコード不能なデータでアプリがクラッシュしないようにし、履歴の空状態を維持する。

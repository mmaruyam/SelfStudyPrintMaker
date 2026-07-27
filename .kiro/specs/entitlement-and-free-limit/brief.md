# Brief: entitlement-and-free-limit

## Problem

無料利用者にも基本機能を確実に提供しつつ、全機能解除の購入を適切なタイミングで案内する必要がある。現状は無料範囲、日次制限、購入・復元のいずれも実装されていない。

## Current State

PRDは無料版を「1日1回、加算・減算、10問まで」、全機能解除を非消耗型課金として定義している。アプリ内にはStoreKit状態管理、制限判定、購入UIが存在しない。

## Desired Outcome

無料範囲は購入状態に依存せず利用でき、有料条件では生成前に購入導線を表示する。購入と復元後は検証済みの利用権を反映し、取引更新にも追従する。

## Approach

StoreKit 2をラップする利用権サービスと、日付単位の無料利用回数を保存する小さなストアを分離する。条件の有料判定を一箇所に集約し、作成フローは生成前にその結果を参照して購入シートへ遷移する。

## Scope

- **In**: 無料範囲の判定、日次1回制限、有料条件の生成前ゲート、非消耗型購入、購入復元、検証済み取引の反映、取引更新監視、購入失敗・保留時の案内、アクセシビリティ。
- **Out**: サーバー検証、サブスクリプション、複数の追加パック、広告、アカウント。

## Boundary Candidates

- StoreKit 2の状態と取引を扱う利用権サービス
- 日次無料利用数を扱うローカルストア
- `WorksheetSettings` から有料要件を判定するポリシー

## Out of Boundary

- 問題生成・PDF描画・履歴変換の実装
- 独自バックエンドやクラウド同期
- 課金価格・商品IDのApp Store Connect登録作業

## Upstream / Downstream

- **Upstream**: worksheet-creation-preview
- **Downstream**: なし

## Existing Spec Touchpoints

- **Extends**: なし
- **Adjacent**: Generator条件設定、生成開始導線、`Sources/App`

## Constraints

StoreKit 2を使用し、検証済みトランザクションのみを利用権に反映する。`Transaction.updates` を継続監視し、購入状態を安全に更新する。無料範囲は課金状態の取得失敗時にも利用可能にする。

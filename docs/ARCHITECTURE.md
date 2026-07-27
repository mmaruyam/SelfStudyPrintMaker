# アーキテクチャ

## 採用技術
- SwiftUI: UI
- SwiftData: 作成履歴・設定の保存
- UIKit `UIGraphicsPDFRenderer`: PDF生成
- StoreKit 2: 非消耗型課金
- OS標準共有シート・印刷UI

## レイヤー
- `Features`: 画面と画面状態
- `Domain`: 問題、生成条件、生成ルール
- `Services`: 問題生成、PDF生成、課金
- `Infrastructure`: SwiftData、ファイル保存

## 主要フロー
1. `WorksheetSettings` を入力する。
2. `ProblemGenerator` が `[ArithmeticProblem]` を返す。
3. `WorksheetDocument` に問題・解答・メタ情報をまとめる。
4. `WorksheetPDFRenderer` がPDF Dataを生成する。
5. 履歴には設定と生成日時を保存する。問題自体は必要に応じてJSON保存する。

## 設計原則
- 乱数生成器を注入できるようにし、テストを再現可能にする。
- 生成条件の妥当性検証をViewではなくDomainで行う。
- PDF生成失敗をユーザーへ明示する。
- 課金状態が取得できない場合でも無料機能は利用可能にする。

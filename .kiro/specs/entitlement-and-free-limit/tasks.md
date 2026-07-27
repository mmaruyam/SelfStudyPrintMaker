# Implementation Plan

- [ ] 1. 利用権機能の設定とテスト可能な基盤を整備する
- [ ] 1.1 全機能解除の商品IDと無料範囲の設定を一元化する
  - 非消耗型の全機能解除商品IDを一箇所で定義し、加減算・10問以下を無料候補とする設定を他の画面から独立させる。
  - 商品ID未設定または商品未取得時に購入を開始せず、無料範囲を利用可能にする前提を表現する。
  - 完成時には、利用権関連の実装が商品IDや無料条件を個別に重複定義しない。
  - _Requirements: 1.1, 1.2, 1.4, 4.1_
  - _Boundary: EntitlementConfiguration_

- [ ] 1.2 日付と日次記録を決定論的に検証できる境界を整える
  - 日次記録と日付供給を固定日付・メモリ保存で検証できるようにする。
  - 完成時には、無料枠のテストが端末時刻や既存の端末データに依存しない。
  - _Requirements: 2.1, 2.3, 2.4, 2.5_
  - _Boundary: DailyFreeUsageStore dependencies_

- [ ] 1.3 StoreKitの結果を決定論的に検証できる境界を整える
  - 商品取得、購入、現在利用権、取引更新、復元同期を実App Storeなしで検証できる境界を用意する。
  - 外部ライブラリを追加せず、実行時はStoreKit 2だけを使う。
  - 完成時には、後続テストが成功、保留、取消、未検証、同期失敗を偽の結果で再現できる。
  - _Requirements: 1.4, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6_
  - _Boundary: EntitlementStore dependencies_

- [ ] 2. 無料利用と日次上限を実装する
- [ ] 2.1 無料条件を設定から一貫して判定する
  - 加算・減算かつ10問以下を無料候補、乗除算または11問以上を全機能解除が必要な条件として、理由付きで判定する。
  - 問題生成の範囲・学年・難易度の検証を重複して実装しない。
  - 完成時には、設定だけから購入導線の理由を識別できる。
  - _Requirements: 1.1, 1.2_
  - _Boundary: FreeAccessPolicy_
  - _Depends: 1.1_

- [ ] 2.2 (P) 日次の無料成功回数を端末内に安全に記録する
  - ローカル暦日と成功回数だけを保存し、日付が変われば0回として扱う。
  - 児童名、タイトル、問題、解答、取引情報を保存しない。
  - 完成時には、固定した日付での記録と翌日のリセットを単体で確認できる。
  - _Requirements: 2.1, 2.3, 2.5, 5.4_
  - _Boundary: DailyFreeUsageStore_
  - _Depends: 1.2_

- [ ] 2.3 無料利用の判定から成功後記録までを直列化する
  - 購入済みなら無制限、未購入なら無料条件と当日残数を使い、許可・購入要求・処理中を区別する。
  - 無料で許可した生成だけに一回限りのチケットを付け、成功通知でのみ日次回数を記録する。失敗、取消、二重完了では記録しない。
  - 完成時には、同じ操作中の連続開始が拒否され、購入済み操作では無料回数が変化しない。
  - _Requirements: 1.1, 1.3, 1.4, 2.1, 2.2, 2.4, 2.5, 3.5_
  - _Boundary: WorksheetGenerationGate_
  - _Depends: 2.1, 2.2, 1.3_

- [ ] 3. StoreKit 2の利用権ライフサイクルを実装する
- [ ] 3.1 商品と現在利用権を読み込み、検証済み取引だけを反映する
  - 起動時に全機能解除商品と現在利用権を読み込み、対象商品IDの検証済み取引だけを購入済み状態へ反映する。
  - 商品取得または利用権確認に失敗しても、無料状態へ安全に戻す。
  - 完成時には、未検証取引や別商品の取引が利用権を付与しない。
  - _Requirements: 1.3, 1.4, 4.2, 4.5_
  - _Boundary: EntitlementStore_
  - _Depends: 1.1, 1.3_

- [ ] 3.2 購入結果を検証済み利用権と表示状態へ変換する
  - `purchaseFullAccess()` は購入成功時に検証済み対象取引だけを反映・完了し、保留、取消、未検証、失敗を `EntitlementActionState` と `EntitlementStatus` の識別可能な表示状態へ変換する。
  - 完成時には、購入失敗経路で誤って購入済みにならず、保留状態を利用者が認識できる。
  - _Requirements: 4.1, 4.2, 4.3_
  - _Boundary: EntitlementStore purchase_
  - _Depends: 3.1_

- [ ] 3.3 明示操作による復元と利用権再読込を実装する
  - `restorePurchases()` の明示操作でだけ同期を実行して現在利用権を再読込し、復元失敗または利用権なしでは `EntitlementStatus.fullAccess` を付与しない。
  - 完成時には、利用者が復元を選んだときだけ認証を伴う同期が実行され、検証済み対象取引だけが全機能解除へ反映される。
  - _Requirements: 4.2, 4.4, 4.5_
  - _Boundary: EntitlementStore restore_
  - _Depends: 3.1_

- [ ] 3.4 取引更新の継続監視と安全な終了を実装する
  - アプリ存続中に一つの監視Taskで取引更新を受け取り、検証済み対象取引を反映・完了する。未検証取引を付与も完了もさせない。
  - 完成時には、保留購入が更新で検証済みになった場合に全機能解除へ遷移し、監視停止時にTaskが確実に取り消される。
  - _Requirements: 4.2, 4.3, 4.6_
  - _Boundary: EntitlementStore updates lifecycle_
  - _Depends: 3.1_

- [ ] 4. 購入導線と作成フローを統合する
- [ ] 4.1 制限理由と購入操作をアクセシブルな購入導線として表示する
  - 有料条件・日次上限・商品取得不能・購入結果を一貫した日本語に変換し、購入、復元、閉じる、処理中を表示する。
  - VoiceOverで理由、操作、状態変化を読み上げ、大きな文字・ライト／ダークモードでも操作できる構成にする。
  - 検証済みの購入、復元、または更新で全機能解除になったときは、表示中の購入シートを閉じる。
  - 完成時には、購入導線が児童名、タイトル、問題、解答を受け取らず、処理中に操作が重複しない。
  - _Requirements: 3.2, 3.3, 3.5, 4.1, 4.2, 4.3, 4.4, 4.5, 5.1, 5.2, 5.3, 5.4_
  - _Boundary: EntitlementPurchaseSheet, EntitlementStrings_
  - _Depends: 3.2, 3.3, 3.4_

- [ ] 4.2 作成操作へ生成前ゲートと成功後通知を接続する
  - 作成仕様の `prepareGeneration()` が公開する `WorksheetCreationGenerationRequest` に対し、問題生成より前に `WorksheetGenerationGate.begin(settings:)` を実行し、有料条件・日次上限では `GenerationAuthorization.requiresPurchase` と購入導線を提示する。
  - `GenerationAuthorization.allowed` の操作だけを `continueAuthorizedGeneration(_:)` へ渡し、成功・失敗・取消を `complete(_:outcome:)` で必ず通知する。成功時だけ既存の完全なプレビューを表示する。
  - 完成時には、購入導線を閉じても入力条件を保持し、無料枠を消費せず条件設定画面に残る。
  - _Requirements: 2.1, 2.4, 3.1, 3.2, 3.3, 3.4, 3.5_
  - _Boundary: WorksheetCreationViewModel, WorksheetCreationView integration_
  - _Depends: 2.3, 3.2, 4.1_

- [ ] 4.3 アプリ起動と終了に利用権同期・監視を接続する
  - アプリ起動で現在利用権の同期と一つの更新監視を開始し、終了時または所有オブジェクト破棄時に監視Taskを取り消す。
  - 完成時には、アプリ利用中に受信した検証済み対象取引が次の生成操作を待たず購入済み状態を更新する。
  - _Requirements: 4.2, 4.6_
  - _Boundary: StudyPrintMakerApp, EntitlementStore lifecycle_
  - _Depends: 3.4_

- [ ] 5. 利用権・無料利用の回帰を検証する
- [ ] 5.1 無料条件、日次上限、生成成功時の消費を単体テストする
  - 加減算の5/10問、乗除算、20/30問、同日2回目、翌日、成功・失敗・取消・二重完了、購入済みを固定日付で検証する。
  - 完成時には、無料範囲と日次枠のすべての境界がネットワークなしで回帰検証される。
  - _Requirements: 1.1, 1.2, 1.3, 1.4, 2.1, 2.2, 2.3, 2.4, 2.5, 3.5_
  - _Boundary: FreeAccessPolicyTests, WorksheetGenerationGateTests_
  - _Depends: 2.3_

- [ ] 5.2 StoreKitの利用権・購入・復元・更新監視を単体テストする
  - 検証済み・未検証・別商品・商品取得失敗、成功・保留・取消・失敗、復元成功・失敗・利用権なし、更新監視を偽のStoreKit結果で検証する。
  - 完成時には、App Storeへ接続せず全取引分岐で利用権が正しく変化することを確認できる。
  - _Requirements: 1.3, 1.4, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6_
  - _Boundary: EntitlementStoreTests_
  - _Depends: 3.4_

- [ ] 5.3 作成フローの生成前ゲート統合をテストする
  - `prepareGeneration()` 後に `GenerationAuthorization` が判定され、有料条件が `continueAuthorizedGeneration(_:)` を呼ばず購入導線を出し、無料生成失敗が枠を消費せず、購入後の再試行がプレビューへ至ることを統合検証する。
  - 完成時には、利用権統合が設定変換、許可、認可済み継続、成功通知の順で契約を守る。
  - _Requirements: 2.1, 2.4, 3.1, 3.2, 3.3, 3.4, 3.5, 4.2_
  - _Boundary: WorksheetCreationViewModelTests_
  - _Depends: 4.2_

- [ ] 5.4 購入導線の画面状態とアクセシビリティを確認する
  - 日次上限・有料条件・購入保留・復元失敗・商品取得不能で、原因と次の操作が日本語で表示されることを確認する。
  - VoiceOver、大きな文字、ライト／ダークモード、キーボードフォーカスで購入、復元、閉じる、エラー状態を操作する。
  - 完成時には、検証済み購入・復元・更新が購入シートを閉じ、個人情報の入力を要求しない。
  - _Requirements: 3.2, 3.3, 3.5, 4.2, 4.3, 4.4, 4.5, 5.1, 5.2, 5.3, 5.4_
  - _Boundary: EntitlementPurchaseSheet UI validation_
  - _Depends: 4.1, 4.2, 4.3_

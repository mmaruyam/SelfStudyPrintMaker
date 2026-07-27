# Roadmap

## Overview

保護者が学年・単元・難易度を選び、短時間で提出・印刷可能な小学生向け自主学習プリントを作成できる iOS アプリを実現する。MVP では四則演算に限定し、問題と解答のプレビュー、A4 PDF の共有・印刷、作成履歴、無料利用制限と全機能解除を提供する。

責務を問題生成、作成体験、出力、履歴、利用権に分離し、利用者価値を届ける縦の流れを依存順に実装する。各仕様は SwiftUI、SwiftData、UIKit の標準 API と StoreKit 2 を使い、端末内で完結する。

## Approach Decision

- **Chosen**: 利用者の操作フローに沿って、問題生成基盤、作成・プレビュー、PDF出力、履歴、利用権を分ける縦切りの仕様構成。
- **Why**: 生成器を全機能のテスト可能な土台にし、作成・プレビューが確定した`WorksheetDocument`を出力アクションへ渡してからPDF出力を提供する。履歴と課金は独立した責務として後続・並行で進められる。
- **Rejected alternatives**: 全機能を一つの仕様にまとめる案はレビュー範囲が過大になる。レイヤーだけで分割する案は利用者が使える体験の完成を遅らせ、仕様間の調整を増やす。

## Scope

- **In**: 加算・減算・乗算・除算、5/10/20/30問、数値範囲・桁数・繰り上がり／繰り下がり・余りの設定、問題と解答のプレビュー、A4 PDF、共有・AirPrint、履歴からの再生成、任意の児童名、無料利用制限、非消耗型課金の購入・復元。
- **Out**: AIによる文章題生成、アカウント登録・独自クラウド同期、学校や教師とのオンライン共有、漢字・英語・理科・社会、学習効果を断定する表示。

## Constraints

SwiftUI と SwiftData を使用し、最低対応 OS は iOS 17 とする。問題生成は乱数注入可能な純粋 Swift 型として実装し、PDF 描画は `WorksheetPDFRenderer` に集約する。外部ネットワーク通信や新規依存ライブラリは追加しない。iPad の共有・印刷ではポップオーバーのアンカーを指定し、AirPrint の可否と失敗を利用者に明示する。StoreKit 2 は検証済みトランザクションのみを反映し、更新を継続監視する。

## Boundary Strategy

- **Why this split**: 問題生成をすべての利用者機能の共通ドメインとして安定させ、UI、出力、保存、収益化の変更が相互に波及しにくい構成にする。PDF出力と履歴は異なる失敗条件・受け入れ条件を持つため、個別仕様とする。
- **Shared seams to watch**: `WorksheetSettings` の妥当性検証と有料判定、`WorksheetDocument` の生成責務、作成・プレビューからPDF出力へ完成済み`WorksheetDocument`を渡す`WorksheetDocumentOutputAction`の契約、同一PDFに問題・解答を含める契約、履歴で設定を再生成するか保存済み問題を再現するかの契約。

## Specs (dependency order)

- [x] worksheet-domain-generation -- 問題設定の検証、四則演算の生成、ワークシート文書と決定論的テストを整備する。Dependencies: none
- [x] worksheet-creation-preview -- 条件編集、問題生成、問題・解答プレビュー、入力エラーとアクセシビリティを提供する。Dependencies: worksheet-domain-generation
- [x] worksheet-pdf-output -- 作成・プレビューが渡す完成済み文書の出力アクションから、A4の問題・解答PDF、共有、AirPrint、出力失敗の案内を提供する。Dependencies: worksheet-domain-generation, worksheet-creation-preview
- [x] worksheet-history -- SwiftDataでの保存、履歴表示、設定復元・再生成を提供する。Dependencies: worksheet-domain-generation, worksheet-creation-preview
- [x] entitlement-and-free-limit -- 無料利用範囲、日次制限、StoreKit 2の購入・復元導線を提供する。Dependencies: worksheet-creation-preview

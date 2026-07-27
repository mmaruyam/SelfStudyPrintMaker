# Research & Design Decisions

## Summary

- **Feature**: `worksheet-domain-generation`
- **Discovery Scope**: 既存の小規模な生成器を拡張する新規ドメイン機能
- **Key Findings**:
  - 現在の `ProblemGenerator` は乱数注入済みだが、設定検証が単一の汎用エラーに集約され、除算で被除数が設定範囲を超えうる。
  - iOS 17 の標準 Swift と XCTest だけで、外部依存なしに純粋・決定論的なドメインを実現できる。
  - 生成可能な候補集合を先に検証する設計にすると、範囲に存在しない繰り上がり・繰り下がり・除算条件を途中で失敗させずに拒否できる。

## Research Log

### 現在の生成器とドメイン境界

- **Context**: `Sources/Domain` と `Sources/Services/ProblemGenerator.swift` に既存骨格がある。
- **Sources Consulted**: `docs/ARCHITECTURE.md`、`docs/DATA_MODEL.md`、`docs/ACCEPTANCE_TESTS.md`、既存 Swift ソースと XCTest。
- **Findings**:
  - `WorksheetSettings`、`ArithmeticProblem`、`RandomNumberProviding` はすでに存在する。
  - 現行除算は被除数を `quotient * divisor` とするため、設定範囲外となる場合がある。
  - View、PDF、SwiftData は別仕様が所有する。
- **Implications**: 設定検証と候補構築をドメインに明示し、生成器は候補から乱数選択する責務に限定する。

### 依存関係とプラットフォーム適合性

- **Context**: プロジェクトは iOS 17、SwiftUI、SwiftData を採用するが、この仕様は純粋 Swift 型でなければならない。
- **Sources Consulted**: `project.yml`、`docs/ARCHITECTURE.md`。
- **Findings**: Foundation と XCTest 以外のランタイム機能は不要であり、ネットワーク、UI、永続化、外部ライブラリは必要ない。
- **Implications**: 生成器、検証器、候補判定を同期・副作用なしの値型として実装し、乱数源と文書メタデータ生成だけを注入可能にする。

## Architecture Pattern Evaluation

| Option | Description | Strengths | Risks / Limitations | Notes |
|--------|-------------|-----------|---------------------|-------|
| 既存生成器に条件分岐を追加 | `generate` 内に全検証と全演算規則を置く | 変更量が小さい | 検証不能な部分生成と規則の重複を招く | 不採用 |
| 候補構築＋選択の純粋ドメイン | 設定を検証し、演算別候補から注入乱数で選択 | すべての契約を事前確認でき、テスト可能 | 大きな範囲では候補数に注意が必要 | 採用 |
| 外部問題データベース | 問題を取得する | 問題バリエーションを増やせる | オフライン要件・依存追加に反する | 不採用 |

## Design Decisions

### Decision: 生成可能性を検証フェーズで確定する

- **Context**: 指定範囲と繰り上がり／除算モードの組合せには、問題を作れないものがある。
- **Alternatives Considered**:
  1. 生成中に再試行回数を設ける。
  2. 演算別の候補を先に構築し、空集合を検証失敗とする。
- **Selected Approach**: すべての演算で候補の存在を確認してから、候補インデックスだけを乱数で選ぶ。
- **Rationale**: 無限再試行を避け、生成成功時は必ず指定問題数を返せる。
- **Trade-offs**: 数値範囲が非常に大きい場合に候補列挙量が増えるため、MVPの小学生向け整数範囲を前提にする。
- **Follow-up**: 実装時に上限値を設ける場合は、後続仕様との契約を変更せず、明示的な検証失敗として扱う。

### Decision: 繰り上がり・繰り下がりは加減算のみの契約にする

- **Context**: データモデルの `includesCarry` は四則共通の設定だが、教育上の繰り上がり・繰り下がり判定は加減算にだけ明確に定義できる。
- **Alternatives Considered**:
  1. 全演算で同じフラグを解釈する。
  2. 加算は繰り上がり、減算は繰り下がりとして解釈し、乗除算では無視する。
- **Selected Approach**: 加減算ではフラグの真偽を必ず満たし、乗除算では対象外とする。
- **Rationale**: 設定の既存形を維持しつつ、曖昧な乗除算の繰り上がりをこの仕様に持ち込まない。
- **Trade-offs**: 将来、筆算段階の乗除算条件を扱う場合は別の明示的な設定と仕様が必要になる。

### Decision: 文書メタデータ生成を注入可能にする

- **Context**: 問題列は決定論的にテストする必要があり、UUID と時刻が比較を妨げる。
- **Alternatives Considered**:
  1. 文書全体の同一性をテストしない。
  2. 文書IDと作成日時の供給元を注入する。
- **Selected Approach**: 生成器の公開 API はID・時刻の供給クロージャを受け取れるようにし、既定値は現在の UUID と日時にする。
- **Rationale**: 利用時の簡潔さと完全な決定論的テストを両立する。
- **Trade-offs**: API引数が少し増えるが、UI・永続化をドメインに入れずに済む。
- **Follow-up**: 履歴仕様は生成時点の文書を保存し、設定からの再生成時は新しいメタデータを受け取る。

## Risks & Mitigations

- 設定範囲が繰り上がり・繰り下がりを満たさない — 候補が空であることを理由付きで返すテストを設ける。
- 除算で0除算または範囲外の被除数を作る — 候補構築の不変条件とプロパティ型テストで検証する。
- 乱数実装の差でテストが不安定になる — 固定列の乱数プロバイダをテスト専用に用意し、同じ入力と列の出力を比較する。

## References

- [プロジェクトアーキテクチャ](../../../docs/ARCHITECTURE.md) — Domain/Services境界と乱数注入の原則。
- [データモデル](../../../docs/DATA_MODEL.md) — `WorksheetSettings`、`ArithmeticProblem`、`WorksheetDocument` の基礎契約。
- [受け入れ条件](../../../docs/ACCEPTANCE_TESTS.md) — 四則演算と除算の観測可能な正しさ。

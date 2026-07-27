# データモデル

## WorksheetSettings
- `grade: Int`
- `operation: ArithmeticOperation`
- `questionCount: Int`
- `minValue: Int`
- `maxValue: Int`
- `allowsNegativeAnswer: Bool`
- `divisionMode: DivisionMode`
- `includesCarry: Bool?`
- `studentName: String?`
- `title: String`

## ArithmeticProblem
- `id: UUID`
- `left: Int`
- `right: Int`
- `operation: ArithmeticOperation`
- `answer: Int`
- `remainder: Int?`
- `displayText: String`

## WorksheetDocument
- `id: UUID`
- `createdAt: Date`
- `settings: WorksheetSettings`
- `problems: [ArithmeticProblem]`

## WorksheetHistoryEntity (SwiftData)
- `id: UUID`
- `createdAt: Date`
- `settingsJSON: Data`
- `problemsJSON: Data`
- `title: String`

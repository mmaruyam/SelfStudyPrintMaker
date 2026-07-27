import Foundation

protocol RandomNumberProviding: Sendable {
    mutating func next(in range: ClosedRange<Int>) -> Int
}

struct SystemRandomNumberProvider: RandomNumberProviding, Sendable {
    mutating func next(in range: ClosedRange<Int>) -> Int { Int.random(in: range) }
}

struct ProblemGenerator<R: RandomNumberProviding> {
    private var random: R
    init(random: R) { self.random = random }

    mutating func generateDocument(
        settings: WorksheetSettings,
        metadata: WorksheetDocumentMetadata
    ) throws -> WorksheetDocument {
        try WorksheetSettingsValidator.validate(settings)

        let candidates = ProblemCandidateFactory.candidates(for: settings)
        guard !candidates.isEmpty else {
            throw WorksheetGenerationError.impossibleOperationCondition
        }

        var problems: [ArithmeticProblem] = []
        problems.reserveCapacity(settings.questionCount)
        for _ in 0..<settings.questionCount {
            problems.append(candidates[random.next(in: 0...(candidates.count - 1))])
        }

        return WorksheetDocument(
            id: metadata.id,
            createdAt: metadata.createdAt,
            settings: settings,
            problems: problems
        )
    }

    mutating func generate(settings: WorksheetSettings) throws -> [ArithmeticProblem] {
        try generateDocument(
            settings: settings,
            metadata: WorksheetDocumentMetadata(id: UUID(), createdAt: Date())
        ).problems
    }
}

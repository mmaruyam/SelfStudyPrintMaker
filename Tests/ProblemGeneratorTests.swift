import XCTest
@testable import StudyPrintMaker

private struct FixedRandom: RandomNumberProviding, Sendable {
    var values: [Int]
    mutating func next(in range: ClosedRange<Int>) -> Int {
        let value = values.isEmpty ? range.lowerBound : values.removeFirst()
        return min(max(value, range.lowerBound), range.upperBound)
    }
}

final class ProblemGeneratorTests: XCTestCase {
    func testCandidateFactoryBuildsDeterministicallyOrderedArithmeticCandidates() {
        let settings = WorksheetSettings(
            operation: .addition,
            minValue: 1,
            maxValue: 12
        )

        let first = ProblemCandidateFactory.candidates(for: settings).map(candidateKey)
        let second = ProblemCandidateFactory.candidates(for: settings).map(candidateKey)

        XCTAssertFalse(first.isEmpty)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first, first.sorted { lhs, rhs in
            lhs.left == rhs.left ? lhs.right < rhs.right : lhs.left < rhs.left
        })
    }

    func testCandidateFactoryBuildsCorrectInRangeCandidatesForAdditionSubtractionAndMultiplication() {
        for operation in [ArithmeticOperation.addition, .subtraction, .multiplication] {
            let settings = WorksheetSettings(
                operation: operation,
                minValue: 2,
                maxValue: 12,
                allowsNegativeAnswer: false
            )

            let candidates = ProblemCandidateFactory.candidates(for: settings)

            XCTAssertFalse(candidates.isEmpty)
            for candidate in candidates {
                XCTAssertTrue((settings.minValue...settings.maxValue).contains(candidate.left))
                XCTAssertTrue((settings.minValue...settings.maxValue).contains(candidate.right))
                XCTAssertNil(candidate.remainder)
                switch operation {
                case .addition:
                    XCTAssertEqual(candidate.answer, candidate.left + candidate.right)
                case .subtraction:
                    XCTAssertEqual(candidate.answer, candidate.left - candidate.right)
                    XCTAssertGreaterThanOrEqual(candidate.answer, 0)
                case .multiplication:
                    XCTAssertEqual(candidate.answer, candidate.left * candidate.right)
                case .division:
                    XCTFail("除算はこのテストの対象外です")
                }
            }
        }
    }

    func testCandidateFactoryPreservesBothSubtractionOrdersWhenNegativeAnswersAreAllowed() {
        let settings = WorksheetSettings(
            operation: .subtraction,
            minValue: 1,
            maxValue: 2,
            allowsNegativeAnswer: true
        )

        let candidates = ProblemCandidateFactory.candidates(for: settings)

        XCTAssertTrue(candidates.contains { $0.left == 1 && $0.right == 2 && $0.answer == -1 })
        XCTAssertTrue(candidates.contains { $0.left == 2 && $0.right == 1 && $0.answer == 1 })
    }

    func testCandidateFactoryAppliesCarryAndBorrowConditionsDigitByDigit() {
        let additionWithCarry = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .addition,
            minValue: 1,
            maxValue: 19,
            includesCarry: true
        ))
        let additionWithoutCarry = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .addition,
            minValue: 1,
            maxValue: 19,
            includesCarry: false
        ))
        let unconstrainedAddition = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .addition,
            minValue: 1,
            maxValue: 19
        ))
        let subtractionWithBorrow = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .subtraction,
            minValue: 1,
            maxValue: 19,
            includesCarry: true
        ))
        let subtractionWithoutBorrow = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .subtraction,
            minValue: 1,
            maxValue: 19,
            includesCarry: false
        ))
        let unconstrainedSubtraction = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .subtraction,
            minValue: 1,
            maxValue: 19
        ))

        XCTAssertFalse(additionWithCarry.isEmpty)
        XCTAssertTrue(additionWithCarry.allSatisfy { hasAdditionCarry($0.left, $0.right) })
        XCTAssertFalse(additionWithoutCarry.isEmpty)
        XCTAssertTrue(additionWithoutCarry.allSatisfy { !hasAdditionCarry($0.left, $0.right) })
        XCTAssertTrue(unconstrainedAddition.contains { hasAdditionCarry($0.left, $0.right) })
        XCTAssertTrue(unconstrainedAddition.contains { !hasAdditionCarry($0.left, $0.right) })

        XCTAssertFalse(subtractionWithBorrow.isEmpty)
        XCTAssertTrue(subtractionWithBorrow.allSatisfy { hasSubtractionBorrow($0.left, $0.right) })
        XCTAssertFalse(subtractionWithoutBorrow.isEmpty)
        XCTAssertTrue(subtractionWithoutBorrow.allSatisfy { !hasSubtractionBorrow($0.left, $0.right) })
        XCTAssertTrue(unconstrainedSubtraction.contains { hasSubtractionBorrow($0.left, $0.right) })
        XCTAssertTrue(unconstrainedSubtraction.contains { !hasSubtractionBorrow($0.left, $0.right) })
    }

    func testCandidateFactoryTreatsCarrySettingAsNeutralForMultiplicationAndDivision() {
        let multiplicationWithCarry = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .multiplication,
            minValue: 1,
            maxValue: 4,
            includesCarry: true
        )).map(candidateKey)
        let multiplicationWithoutCarry = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .multiplication,
            minValue: 1,
            maxValue: 4,
            includesCarry: false
        )).map(candidateKey)
        let divisionWithCarry = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .division,
            minValue: 1,
            maxValue: 8,
            divisionMode: .exact,
            includesCarry: true
        )).map(candidateKey)
        let divisionWithoutCarry = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .division,
            minValue: 1,
            maxValue: 8,
            divisionMode: .exact,
            includesCarry: false
        )).map(candidateKey)

        XCTAssertEqual(multiplicationWithCarry, multiplicationWithoutCarry)
        XCTAssertEqual(divisionWithCarry, divisionWithoutCarry)
    }

    func testCandidateFactoryBuildsOnlyValidExactAndRemainderDivisionCandidates() {
        for divisionMode in [DivisionMode.exact, .withRemainder] {
            let settings = WorksheetSettings(
                operation: .division,
                minValue: 0,
                maxValue: 20,
                divisionMode: divisionMode
            )

            let candidates = ProblemCandidateFactory.candidates(for: settings)

            XCTAssertFalse(candidates.isEmpty)
            for candidate in candidates {
                XCTAssertTrue((settings.minValue...settings.maxValue).contains(candidate.left))
                XCTAssertTrue((settings.minValue...settings.maxValue).contains(candidate.right))
                XCTAssertGreaterThan(candidate.right, 0)
                XCTAssertEqual(candidate.answer, candidate.left / candidate.right)

                switch divisionMode {
                case .exact:
                    XCTAssertEqual(candidate.remainder, 0)
                    XCTAssertEqual(candidate.left, candidate.right * candidate.answer)
                case .withRemainder:
                    let remainder = try! XCTUnwrap(candidate.remainder)
                    XCTAssertGreaterThan(remainder, 0)
                    XCTAssertLessThan(remainder, candidate.right)
                    XCTAssertEqual(candidate.left, candidate.right * candidate.answer + remainder)
                }
            }
        }
    }

    func testCandidateFactoryReturnsNoCandidatesForImpossibleOperationCondition() {
        let candidates = ProblemCandidateFactory.candidates(for: WorksheetSettings(
            operation: .division,
            minValue: 0,
            maxValue: 1,
            divisionMode: .withRemainder
        ))

        XCTAssertTrue(candidates.isEmpty)
    }

    func testSettingsValidatorRejectsInvalidBasicSettingsWithIdentifiableReasons() {
        XCTAssertThrowsError(try WorksheetSettingsValidator.validate(
            WorksheetSettings(grade: 0)
        )) { error in
            XCTAssertEqual(error as? WorksheetGenerationError, .invalidGrade)
        }

        XCTAssertThrowsError(try WorksheetSettingsValidator.validate(
            WorksheetSettings(questionCount: 1)
        )) { error in
            XCTAssertEqual(error as? WorksheetGenerationError, .unsupportedQuestionCount)
        }

        XCTAssertThrowsError(try WorksheetSettingsValidator.validate(
            WorksheetSettings(minValue: -1)
        )) { error in
            XCTAssertEqual(error as? WorksheetGenerationError, .invalidValueRange)
        }

        XCTAssertThrowsError(try WorksheetSettingsValidator.validate(
            WorksheetSettings(minValue: 10, maxValue: 1)
        )) { error in
            XCTAssertEqual(error as? WorksheetGenerationError, .invalidValueRange)
        }
    }

    func testSettingsValidatorTreatsCarrySettingAsNeutralForMultiplicationAndDivision() throws {
        try WorksheetSettingsValidator.validate(
            WorksheetSettings(operation: .multiplication, includesCarry: true)
        )
        try WorksheetSettingsValidator.validate(
            WorksheetSettings(operation: .division, includesCarry: false)
        )
    }

    func testWorksheetDocumentRetainsMetadataSettingsAndProblems() {
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        let settings = WorksheetSettings(questionCount: 5, studentName: "花子")
        let problem = ArithmeticProblem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            left: 1,
            right: 2,
            operation: .addition,
            answer: 3
        )
        let problems = Array(repeating: problem, count: settings.questionCount)

        let document = WorksheetDocument(
            id: id,
            createdAt: createdAt,
            settings: settings,
            problems: problems
        )

        XCTAssertEqual(document.id, id)
        XCTAssertEqual(document.createdAt, createdAt)
        XCTAssertEqual(document.settings, settings)
        XCTAssertEqual(document.problems, problems)
        XCTAssertEqual(document.problems.count, document.settings.questionCount)
    }

    func testSubtractionDoesNotProduceNegativeAnswerByDefault() throws {
        var generator = ProblemGenerator(random: FixedRandom(values: [3, 9]))
        var settings = WorksheetSettings()
        settings.operation = .subtraction
        settings.questionCount = 5
        let problem = try XCTUnwrap(generator.generate(settings: settings).first)
        XCTAssertGreaterThanOrEqual(problem.answer, 0)
    }

    func testGenerateDocumentBuildsCompleteDocumentUsingInjectedRandomCandidates() throws {
        let metadata = WorksheetDocumentMetadata(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!,
            createdAt: Date(timeIntervalSince1970: 1_700_000_010)
        )
        let settings = WorksheetSettings(
            operation: .addition,
            questionCount: 5,
            minValue: 1,
            maxValue: 2
        )
        var generator = ProblemGenerator(random: FixedRandom(values: [0, 1, 2, 3, 0]))

        let document = try generator.generateDocument(settings: settings, metadata: metadata)

        XCTAssertEqual(document.id, metadata.id)
        XCTAssertEqual(document.createdAt, metadata.createdAt)
        XCTAssertEqual(document.settings, settings)
        XCTAssertEqual(document.problems.count, settings.questionCount)
        XCTAssertEqual(document.problems.map(problemSignature), [
            ProblemSignature(left: 1, right: 1, operation: .addition, answer: 2, remainder: nil),
            ProblemSignature(left: 1, right: 2, operation: .addition, answer: 3, remainder: nil),
            ProblemSignature(left: 2, right: 1, operation: .addition, answer: 3, remainder: nil),
            ProblemSignature(left: 2, right: 2, operation: .addition, answer: 4, remainder: nil),
            ProblemSignature(left: 1, right: 1, operation: .addition, answer: 2, remainder: nil)
        ])
    }

    func testGenerateDocumentIsDeterministicForFixedSettingsRandomAndMetadata() throws {
        let metadata = WorksheetDocumentMetadata(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!,
            createdAt: Date(timeIntervalSince1970: 1_700_000_011)
        )
        let settings = WorksheetSettings(
            operation: .division,
            questionCount: 5,
            minValue: 0,
            maxValue: 8,
            divisionMode: .withRemainder
        )

        var firstGenerator = ProblemGenerator(random: FixedRandom(values: [0, 2, 4, 1, 3]))
        var secondGenerator = ProblemGenerator(random: FixedRandom(values: [0, 2, 4, 1, 3]))

        let first = try firstGenerator.generateDocument(settings: settings, metadata: metadata)
        let second = try secondGenerator.generateDocument(settings: settings, metadata: metadata)

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(first.createdAt, second.createdAt)
        XCTAssertEqual(first.settings, second.settings)
        XCTAssertEqual(first.problems.map(problemSignature), second.problems.map(problemSignature))
    }

    func testGenerateDocumentFailsWithoutReturningPartialDocumentForInvalidOrImpossibleSettings() {
        let metadata = WorksheetDocumentMetadata(id: UUID(), createdAt: Date())
        var generator = ProblemGenerator(random: FixedRandom(values: []))

        XCTAssertThrowsError(try generator.generateDocument(
            settings: WorksheetSettings(grade: 0),
            metadata: metadata
        )) { error in
            XCTAssertEqual(error as? WorksheetGenerationError, .invalidGrade)
        }

        XCTAssertThrowsError(try generator.generateDocument(
            settings: WorksheetSettings(
                operation: .division,
                minValue: 0,
                maxValue: 1,
                divisionMode: .withRemainder
            ),
            metadata: metadata
        )) { error in
            XCTAssertEqual(error as? WorksheetGenerationError, .impossibleOperationCondition)
        }
    }
}

private struct CandidateKey: Equatable {
    let left: Int
    let right: Int
    let answer: Int
    let remainder: Int?
}

private struct ProblemSignature: Equatable {
    let left: Int
    let right: Int
    let operation: ArithmeticOperation
    let answer: Int
    let remainder: Int?
}

private func problemSignature(_ problem: ArithmeticProblem) -> ProblemSignature {
    ProblemSignature(
        left: problem.left,
        right: problem.right,
        operation: problem.operation,
        answer: problem.answer,
        remainder: problem.remainder
    )
}

private func candidateKey(_ problem: ArithmeticProblem) -> CandidateKey {
    CandidateKey(
        left: problem.left,
        right: problem.right,
        answer: problem.answer,
        remainder: problem.remainder
    )
}

private func hasAdditionCarry(_ left: Int, _ right: Int) -> Bool {
    var left = left
    var right = right
    var carry = 0

    repeat {
        let sum = left % 10 + right % 10 + carry
        if sum >= 10 { return true }
        carry = sum / 10
        left /= 10
        right /= 10
    } while left > 0 || right > 0

    return false
}

private func hasSubtractionBorrow(_ left: Int, _ right: Int) -> Bool {
    var left = left
    var right = right
    var borrow = 0

    repeat {
        if left % 10 - borrow < right % 10 { return true }
        borrow = 0
        left /= 10
        right /= 10
    } while left > 0 || right > 0

    return false
}

enum ProblemCandidateFactory {
    static func candidates(for settings: WorksheetSettings) -> [ArithmeticProblem] {
        let range = settings.minValue...settings.maxValue
        var candidates: [ArithmeticProblem] = []

        for left in range {
            for right in range {
                guard let candidate = candidate(left: left, right: right, settings: settings) else {
                    continue
                }
                candidates.append(candidate)
            }
        }

        return candidates
    }

    private static func candidate(
        left: Int,
        right: Int,
        settings: WorksheetSettings
    ) -> ArithmeticProblem? {
        switch settings.operation {
        case .addition:
            guard matchesDigitCondition(
                settings.includesCarry,
                hasCondition: hasAdditionCarry(left, right)
            ) else {
                return nil
            }
            return ArithmeticProblem(left: left, right: right, operation: .addition, answer: left + right)

        case .subtraction:
            guard settings.allowsNegativeAnswer || left >= right else { return nil }
            guard matchesDigitCondition(
                settings.includesCarry,
                hasCondition: hasSubtractionBorrow(left, right)
            ) else {
                return nil
            }
            return ArithmeticProblem(left: left, right: right, operation: .subtraction, answer: left - right)

        case .multiplication:
            return ArithmeticProblem(left: left, right: right, operation: .multiplication, answer: left * right)

        case .division:
            guard right > 0 else { return nil }
            let remainder = left % right

            switch settings.divisionMode {
            case .exact:
                guard remainder == 0 else { return nil }
                return ArithmeticProblem(
                    left: left,
                    right: right,
                    operation: .division,
                    answer: left / right,
                    remainder: 0
                )
            case .withRemainder:
                guard remainder > 0 else { return nil }
                return ArithmeticProblem(
                    left: left,
                    right: right,
                    operation: .division,
                    answer: left / right,
                    remainder: remainder
                )
            }
        }
    }

    private static func matchesDigitCondition(_ requested: Bool?, hasCondition: Bool) -> Bool {
        guard let requested else { return true }
        return requested == hasCondition
    }

    private static func hasAdditionCarry(_ left: Int, _ right: Int) -> Bool {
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

    private static func hasSubtractionBorrow(_ left: Int, _ right: Int) -> Bool {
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
}

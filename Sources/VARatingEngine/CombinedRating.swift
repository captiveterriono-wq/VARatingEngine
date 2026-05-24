import Foundation

// MARK: - VA Combined Rating Engine
//
// This file implements the math from 38 CFR §4.25 ("Combined ratings table")
// and §4.26 (the "bilateral factor"). It is intentionally PURE: no UI, no
// storage, no networking. That keeps it easy to unit-test and provably correct,
// which matters because this calculation is the feature veterans trust us on.
//
// WHY VA MATH IS COUNTERINTUITIVE
// Disability ratings do NOT add. Two 50% disabilities do not equal 100%. The
// VA uses "whole person" math: each additional disability applies only to the
// EFFICIENCY THE VETERAN HAS LEFT, not to the original 100%. So a 50% rating
// leaves 50% efficiency; a second 50% disability takes half of THAT remaining
// 50%, i.e. 25 points, for a combined 75% — then rounded.

/// A single disability and the body part it affects.
/// `extremity` is needed only so we can apply the bilateral factor correctly.
public struct Disability: Identifiable, Equatable {
    public let id = UUID()
    /// Whole-number VA rating, 0...100, normally in steps of 10 (and 0).
    public var percentage: Int
    /// Which limb this affects, if any. Drives the bilateral factor.
    public var extremity: Extremity

    public enum Extremity: Equatable {
        case none          // not a paired-limb disability (e.g. tinnitus, PTSD)
        case leftArm, rightArm
        case leftLeg, rightLeg
    }

    public init(percentage: Int, extremity: Extremity) {
        self.percentage = percentage
        self.extremity = extremity
    }

    /// True when the disability affects one of the four limbs, which is the
    /// precondition for the bilateral factor to *possibly* apply.
    public var isBilateralEligible: Bool { extremity != .none }
}

public enum CombinedRating {

    /// A single step in the combined-rating calculation, in human-readable form.
    public struct Step: Identifiable {
        public let id = UUID()
        public let title: String       // e.g. "Combine 50% with 40%"
        public let formula: String     // e.g. "50 + 40 × (100 − 50) / 100 = 70"
        public let result: Double      // the value after this step
    }

    /// Combine two ratings using the VA's "remaining efficiency" rule.
    /// Formula: combined = a + b·(100 − a)/100, where `a` is the larger value.
    public static func combineExact(_ a: Double, _ b: Double) -> Double {
        let larger = max(a, b)
        let smaller = min(a, b)
        return larger + smaller * (100.0 - larger) / 100.0
    }

    /// Combine a list of ratings (ignoring the bilateral factor).
    public static func combineExact(_ ratings: [Double]) -> Double {
        guard let first = ratings.max() else { return 0 }
        let rest = ratings.sorted(by: >).dropFirst()
        return rest.reduce(first) { running, next in
            combineExact(running, next)
        }
    }

    /// Round a combined value to the nearest 10, per VA convention.
    public static func roundToNearestTen(_ value: Double) -> Int {
        let rounded = (value / 10.0).rounded() * 10.0
        return Int(rounded)
    }

    /// THE PUBLIC ENTRY POINT.
    /// Computes the final, VA-rounded combined rating for a set of disabilities,
    /// correctly applying the bilateral factor when it is warranted.
    public static func finalRating(for disabilities: [Disability]) -> Int {
        let exact = exactCombinedValue(for: disabilities)
        return roundToNearestTen(exact)
    }

    /// Returns both the rounded final rating AND a step-by-step trace.
    public static func tracedFinalRating(for disabilities: [Disability]) -> (final: Int, steps: [Step]) {
        var steps: [Step] = []
        let exact = exactCombinedValue(for: disabilities, recordingSteps: &steps)
        let final = roundToNearestTen(exact)
        if !disabilities.isEmpty {
            steps.append(Step(
                title: "Round to the nearest 10%",
                formula: String(format: "%.2f → %d", exact, final),
                result: Double(final)
            ))
        }
        return (final, steps)
    }

    /// The unrounded combined value.
    public static func exactCombinedValue(for disabilities: [Disability]) -> Double {
        var ignored: [Step] = []
        return exactCombinedValue(for: disabilities, recordingSteps: &ignored)
    }

    private static func exactCombinedValue(for disabilities: [Disability], recordingSteps steps: inout [Step]) -> Double {
        let values = disabilities.map { Double($0.percentage) }
        guard !values.isEmpty else { return 0 }

        let arms = disabilities.filter {
            $0.extremity == .leftArm || $0.extremity == .rightArm
        }
        let legs = disabilities.filter {
            $0.extremity == .leftLeg || $0.extremity == .rightLeg
        }

        let armsQualify = arms.contains { $0.extremity == .leftArm }
            && arms.contains { $0.extremity == .rightArm }
        let legsQualify = legs.contains { $0.extremity == .leftLeg }
            && legs.contains { $0.extremity == .rightLeg }

        var effectiveValues: [Double] = []

        if armsQualify {
            let armValues = arms.map { Double($0.percentage) }
            let combined = combineExact(armValues)
            let bumped = combined * 1.10
            steps.append(Step(
                title: "Bilateral group: arms (§4.26)",
                formula: "Combine \(formatList(armValues))% → \(formatValue(combined))%, then ×1.10 = \(formatValue(bumped))%",
                result: bumped
            ))
            effectiveValues.append(bumped)
        }
        if legsQualify {
            let legValues = legs.map { Double($0.percentage) }
            let combined = combineExact(legValues)
            let bumped = combined * 1.10
            steps.append(Step(
                title: "Bilateral group: legs (§4.26)",
                formula: "Combine \(formatList(legValues))% → \(formatValue(combined))%, then ×1.10 = \(formatValue(bumped))%",
                result: bumped
            ))
            effectiveValues.append(bumped)
        }

        for d in disabilities {
            let inQualifyingArms = armsQualify &&
                (d.extremity == .leftArm || d.extremity == .rightArm)
            let inQualifyingLegs = legsQualify &&
                (d.extremity == .leftLeg || d.extremity == .rightLeg)
            if !inQualifyingArms && !inQualifyingLegs {
                effectiveValues.append(Double(d.percentage))
            }
        }

        return foldAndTrace(effectiveValues, steps: &steps)
    }

    private static func foldAndTrace(_ values: [Double], steps: inout [Step]) -> Double {
        let sorted = values.sorted(by: >)
        guard let first = sorted.first else { return 0 }
        if sorted.count == 1 {
            steps.append(Step(
                title: "Single value",
                formula: "\(formatValue(first))%",
                result: first
            ))
            return first
        }
        var running = first
        for next in sorted.dropFirst() {
            let result = combineExact(running, next)
            steps.append(Step(
                title: "Combine \(formatValue(running))% with \(formatValue(next))%",
                formula: String(format: "%@ + %@ × (100 − %@) / 100 = %.2f",
                                formatValue(running), formatValue(next), formatValue(running), result),
                result: result
            ))
            running = result
        }
        return running
    }

    private static func formatValue(_ v: Double) -> String {
        if v == v.rounded() { return "\(Int(v))" }
        return String(format: "%.1f", v)
    }

    private static func formatList(_ values: [Double]) -> String {
        values.map { formatValue($0) }.joined(separator: " + ")
    }
}

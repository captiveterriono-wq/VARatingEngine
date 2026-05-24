import XCTest
@testable import VARatingEngine

final class CombinedRatingTests: XCTestCase {

    func testTwoFiftiesCombineToSeventyFive() {
        let disabilities = [
            Disability(percentage: 50, extremity: .none),
            Disability(percentage: 50, extremity: .none),
        ]
        XCTAssertEqual(CombinedRating.exactCombinedValue(for: disabilities), 75, accuracy: 0.001)
        XCTAssertEqual(CombinedRating.finalRating(for: disabilities), 80)
    }

    func testThreeConditionFold() {
        let disabilities = [
            Disability(percentage: 40, extremity: .none),
            Disability(percentage: 20, extremity: .none),
            Disability(percentage: 10, extremity: .none),
        ]
        XCTAssertEqual(CombinedRating.exactCombinedValue(for: disabilities), 56.8, accuracy: 0.001)
        XCTAssertEqual(CombinedRating.finalRating(for: disabilities), 60)
    }

    func testRoundingHalfRoundsUp() {
        XCTAssertEqual(CombinedRating.roundToNearestTen(75), 80)
        XCTAssertEqual(CombinedRating.roundToNearestTen(74.4), 70)
        XCTAssertEqual(CombinedRating.roundToNearestTen(64.9), 60)
    }

    func testBilateralFactorOnArms() {
        let disabilities = [
            Disability(percentage: 10, extremity: .leftArm),
            Disability(percentage: 10, extremity: .rightArm),
        ]
        XCTAssertEqual(CombinedRating.exactCombinedValue(for: disabilities), 20.9, accuracy: 0.001)
    }

    func testBilateralFactorNotAppliedWithOneArm() {
        let disabilities = [
            Disability(percentage: 10, extremity: .leftArm),
            Disability(percentage: 10, extremity: .none),
        ]
        XCTAssertEqual(CombinedRating.exactCombinedValue(for: disabilities), 19, accuracy: 0.001)
    }

    func testEmptyIsZero() {
        XCTAssertEqual(CombinedRating.finalRating(for: []), 0)
    }
}

# VARatingEngine

A pure-Swift implementation of the U.S. Department of Veterans Affairs **combined disability rating** math (38 CFR §4.25) and the **bilateral factor** (38 CFR §4.26). No UI, no storage, no networking — just the math, with unit tests that verify it against the VA's published combined-ratings table.

This is the engine that powers the [VetCompass](https://github.com/captiveterriono-wq/VetCompass) iOS app. It is open-sourced separately so that any veteran (or their representative) can verify the math is correct.

## Why this exists separately

If you're charging veterans for a tool that computes their disability rating, "trust me, the math is right" isn't good enough. The math should be open and inspectable. The VetCompass app does that here.

The app's UI, journal, and other features are separate. Only the math engine is open source.

## What it does

```swift
import VARatingEngine

let disabilities = [
    Disability(percentage: 50, extremity: .none),       // PTSD
    Disability(percentage: 30, extremity: .leftLeg),     // knee L
    Disability(percentage: 30, extremity: .rightLeg),    // knee R
    Disability(percentage: 10, extremity: .none),        // tinnitus
]

let final = CombinedRating.finalRating(for: disabilities)
// → 80

// Or, with a step-by-step trace of the calculation:
let traced = CombinedRating.tracedFinalRating(for: disabilities)
for step in traced.steps {
    print("\(step.title): \(step.formula)")
}
// Bilateral group: legs (§4.26): Combine 30 + 30% → 51%, then ×1.10 = 56.1%
// Combine 56.1% with 50%: 56.1 + 50 × (100 − 56.1) / 100 = 78.05
// Combine 78.05% with 10%: 78.05 + 10 × (100 − 78.05) / 100 = 80.245
// Round to the nearest 10%: 80.25 → 80
```

## The math

VA disability ratings do **not** add. Two 50% ratings don't combine to 100% — they combine to 75% (which rounds to 80%). Each additional rating applies to the *remaining efficiency*, not to the original 100%.

**Formula** (38 CFR §4.25):

    combined = a + b × (100 − a) / 100      where a is the larger value

Multiple ratings are folded together in order, largest first.

**Bilateral factor** (38 CFR §4.26): when a veteran has compensable disabilities on both arms or both legs, you first combine the disabilities within that bilateral group, then add 10% of that combined value as an extra allowance, then combine the result with everything else.

**Rounding** (38 CFR §4.25): only at the very end, rounded to the nearest 10. 5 rounds up.

## Tests

```bash
swift test
```

The test suite includes worked examples that match the VA's published combined-ratings table. A passing test run means this code agrees with the VA's official math.

## Install

Add it to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/captiveterriono-wq/VARatingEngine", from: "1.0.0"),
]
```

## License

MIT. See `LICENSE`.

## Disclaimer

This is a calculation tool. It is **not** legal or claims advice, and the maintainers of this package are not affiliated with the U.S. Department of Veterans Affairs. For help filing a VA claim, work with a VA-accredited representative — find one at https://www.va.gov/ogc/apps/accreditation/. Free help is available.

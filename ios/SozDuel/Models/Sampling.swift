import Foundation

/// Weighted random sampling without replacement (Efraimidis–Spirakis).
/// Higher weight = more likely to be picked early. Items with weight <= 0 are never favoured but still can fill the tail.
func weightedOrder<T>(_ items: [T], weight: (T) -> Double, using rng: inout some RandomNumberGenerator) -> [T] {
    items
        .map { item -> (T, Double) in
            let w = max(0.0001, weight(item))
            let u = Double.random(in: Double.leastNonzeroMagnitude..<1, using: &rng)
            return (item, pow(u, 1.0 / w))
        }
        .sorted { $0.1 > $1.1 }
        .map(\.0)
}

func weightedOrder<T>(_ items: [T], weight: (T) -> Double) -> [T] {
    var g = SystemRandomNumberGenerator()
    return weightedOrder(items, weight: weight, using: &g)
}

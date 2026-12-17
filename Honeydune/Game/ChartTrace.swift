import Foundation

/// The saved chart is always a legal prefix. Undo history lasts until the
/// player puts the chart away. A reset or a multi-square hint is one undo.
struct ChartTrace {
    enum Response: Equatable {
        case ignored, step, back(Int), stuck, diagonal, crossing, reef, pickup(Treat), orders, atFlag
    }

    let trip: Voyage
    private(set) var path: [Int]
    private var history = [[Int]]()

    var puzzle: LagoonPuzzle { trip.puzzle }
    var current: Int { path.last ?? puzzle.start }
    var done: Bool { current == puzzle.finish }
    var withPearl: Bool { path.contains(puzzle.pearl) }
    var canUndo: Bool { !history.isEmpty || path.count > 1 }
    var delivered: Int { puzzle.pairs.filter { path.contains($0.guest) }.count }
    var options: [Int] {
        let n = puzzle.n
        return [current - n, current + 1, current + n, current - 1].filter { puzzle.canAdd($0, to: path) }
    }

    init(_ trip: Voyage, draft: [Int]) {
        self.trip = trip
        path = trip.puzzle.accepts(draft) ? draft : [trip.puzzle.start]
    }

    private mutating func replace(_ new: [Int]) {
        guard new != path else { return }
        if history.count >= 64 { history.removeFirst() }
        history.append(path)
        path = new
    }

    mutating func reset() { replace([puzzle.start]) }

    mutating func undo() {
        if let previous = history.popLast() {
            path = previous
        } else if path.count > 1 {
            path.removeLast()
        }
    }

    mutating func move(to cell: Int, tapping: Bool) -> Response {
        guard (0..<puzzle.n * puzzle.n).contains(cell), cell != current else { return .ignored }
        if let i = path.firstIndex(of: cell) {
            let rewind = path.count - i - 1
            guard tapping || rewind == 1 else { return .crossing }
            replace(Array(path.prefix(i + 1)))
            return .back(rewind)
        }
        guard !done else { return .atFlag }
        let n = puzzle.n
        let distance = abs(cell / n - current / n) + abs(cell % n - current % n)
        guard distance == 1 else { return .diagonal }
        guard !puzzle.reefs.contains(cell) else { return .reef }
        if cell == puzzle.finish && delivered < puzzle.pairs.count { return .orders }
        if let match = trip.deliveries.first(where: { $0.guest == cell && !path.contains($0.pickup) }) {
            return .pickup(match.food)
        }
        guard puzzle.canAdd(cell, to: path) else { return .crossing }
        replace(path + [cell])
        return !done && options.isEmpty ? .stuck : .step
    }

    /// Follow one step of the nearest solution. Rewind only as far as needed
    /// if the line has wandered into a cul-de-sac.
    mutating func hint(pearl: Bool) -> Response {
        let route = puzzle.suggestedRoute(extending: path, pearl: pearl)
        let matched = zip(path, route).prefix { $0 == $1 }.count
        guard matched < route.count else { return .ignored }
        let rewind = path.count - matched
        replace(Array(route.prefix(matched + 1)))
        return rewind == 0 ? .step : .back(rewind)
    }
}


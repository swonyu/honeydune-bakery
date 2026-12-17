import Foundation

struct LagoonPuzzle: Equatable, Sendable {
    struct Pair: Equatable, Sendable {
        let pickup: Int
        let guest: Int
    }

    let n: Int
    let start: Int
    let finish: Int
    let reefs: Set<Int>
    let pearl: Int
    let pairs: [Pair]

    func accepts(_ path: [Int]) -> Bool {
        visitedCells(on: path) != nil
    }

    func canAdd(_ cell: Int, to path: [Int]) -> Bool {
        guard let previous = path.last else { return accepts([cell]) }
        guard let visited = visitedCells(on: path) else { return false }
        return previous != finish && hasPassage(from: previous, to: cell)
            && canVisit(cell, after: visited)
    }

    func completed(_ path: [Int]) -> Bool {
        path.last == finish && accepts(path)
    }

    /// Prefer the longest surviving prefix, then the shortest trip from there.
    func suggestedRoute(extending path: [Int], pearl wantsPearl: Bool) -> [Int] {
        guard accepts([start]) else { return [] }
        let target = accepts(path) ? path : [start]
        if target.last == finish && (!wantsPearl || target.contains(pearl)) {
            return target
        }

        let passages = (0..<(n * n)).map { cell in
            [cell + 1, cell + n, cell - 1, cell - n].filter {
                hasPassage(from: cell, to: $0)
            }
        }

        var route = [start]
        var visited: Set<Int> = [start]
        var bestRoute: [Int] = []
        var bestKept = 0

        func explore(_ current: Int, kept: Int) {
            let couldKeepMore = kept == route.count && kept < target.count
            if !couldKeepMore, !bestRoute.isEmpty {
                if kept < bestKept || (kept == bestKept && route.count >= bestRoute.count) {
                    return
                }
            }

            if current == finish {
                if !wantsPearl || visited.contains(pearl) {
                    bestRoute = route
                    bestKept = kept
                }
                return
            }

            for next in passages[current] where canVisit(next, after: visited) {
                let keptNext = couldKeepMore && target[kept] == next
                visited.insert(next)
                route.append(next)
                explore(next, kept: keptNext ? kept + 1 : kept)
                route.removeLast()
                visited.remove(next)
            }
        }

        explore(start, kept: 1)
        return bestRoute
    }

    private func visitedCells(on path: [Int]) -> Set<Int>? {
        guard path.first == start, containsCell(start), !reefs.contains(start) else {
            return nil
        }
        var visited: Set<Int> = [start]
        var previous = start
        for cell in path.dropFirst() {
            guard previous != finish, hasPassage(from: previous, to: cell),
                  canVisit(cell, after: visited) else {
                return nil
            }
            visited.insert(cell)
            previous = cell
        }
        return visited
    }

    private func containsCell(_ cell: Int) -> Bool {
        n > 0 && cell >= 0 && cell / n < n
    }

    private func hasPassage(from current: Int, to next: Int) -> Bool {
        guard containsCell(next), !reefs.contains(next) else { return false }
        let rowDistance = abs(current / n - next / n)
        let columnDistance = abs(current % n - next % n)
        return rowDistance + columnDistance == 1
    }

    private func canVisit(_ cell: Int, after visited: Set<Int>) -> Bool {
        guard !visited.contains(cell) else { return false }
        if cell == finish {
            return pairs.allSatisfy { visited.contains($0.guest) }
        }
        return pairs.allSatisfy { $0.guest != cell || visited.contains($0.pickup) }
    }

    // Cells are numbered across each row, starting at the upper left.
    static let all: [LagoonPuzzle] = [
        // 1. Follow the southern shore to the first guest, or turn north for a pearl.
        LagoonPuzzle(
            n: 4, start: 12, finish: 11, reefs: [0, 1, 4], pearl: 9,
            pairs: [Pair(pickup: 13, guest: 14)]
        ),
        // 2. Cross the diagonal between two docks. The pearl sits beyond the bakery.
        LagoonPuzzle(
            n: 4, start: 0, finish: 15, reefs: [8, 9, 12, 13], pearl: 3,
            pairs: [Pair(pickup: 5, guest: 10)]
        ),
        // 3. The pearl lies on the coast opposite the pickup, above the guest's inlet.
        LagoonPuzzle(
            n: 4, start: 3, finish: 12, reefs: [5, 11, 15], pearl: 0,
            pairs: [Pair(pickup: 7, guest: 9)]
        ),
        // 4. Side-by-side bakeries introduce carrying both orders on one boat.
        LagoonPuzzle(
            n: 4, start: 0, finish: 15, reefs: [3, 7, 9], pearl: 1,
            pairs: [Pair(pickup: 4, guest: 14), Pair(pickup: 5, guest: 10)]
        ),
        // 5. The two guests share the upper shore. The pearl waits in the far southern corner.
        LagoonPuzzle(
            n: 5, start: 20, finish: 4, reefs: [0, 1, 12, 17], pearl: 24,
            pairs: [Pair(pickup: 11, guest: 9), Pair(pickup: 7, guest: 2)]
        ),
        // 6. The bakeries share the northern coast and their guests share the southern coast.
        LagoonPuzzle(
            n: 5, start: 0, finish: 22, reefs: [6, 8, 15, 20], pearl: 24,
            pairs: [Pair(pickup: 2, guest: 17), Pair(pickup: 4, guest: 16)]
        ),
        // 7. The eastern bakery and guest meet immediately below the starting dock.
        LagoonPuzzle(
            n: 5, start: 4, finish: 20, reefs: [7, 11, 18], pearl: 12,
            pairs: [Pair(pickup: 2, guest: 15), Pair(pickup: 9, guest: 14)]
        ),
        // 8. Reefs shelter the pearl west of the two bakeries, beside the departure lane.
        LagoonPuzzle(
            n: 5, start: 20, finish: 0, reefs: [5, 6, 12, 17], pearl: 10,
            pairs: [Pair(pickup: 22, guest: 4), Pair(pickup: 14, guest: 8)]
        ),
        // 9. Two central reefs divide the western pickup from its eastern guest.
        LagoonPuzzle(
            n: 5, start: 4, finish: 20, reefs: [7, 12, 15], pearl: 0,
            pairs: [Pair(pickup: 6, guest: 18), Pair(pickup: 13, guest: 22)]
        ),
        // 10. The flag sits next to the dock. Leave space to return after circling the bay.
        LagoonPuzzle(
            n: 5, start: 0, finish: 1, reefs: [6, 8, 17, 24], pearl: 20,
            pairs: [Pair(pickup: 5, guest: 12), Pair(pickup: 16, guest: 19)]
        ),
        // 11. The northern bakeries lie across the bay from the southwest pearl cove.
        LagoonPuzzle(
            n: 6, start: 35, finish: 0, reefs: [5, 13, 14, 22, 26, 32], pearl: 30,
            pairs: [Pair(pickup: 17, guest: 2), Pair(pickup: 10, guest: 20)]
        ),
        // 12. Cross the broken central reef line twice to serve both coasts.
        LagoonPuzzle(
            n: 6, start: 0, finish: 30, reefs: [7, 10, 15, 20, 25, 33], pearl: 35,
            pairs: [Pair(pickup: 4, guest: 17), Pair(pickup: 12, guest: 28)]
        ),
        // 13. Follow the upper coast with two parcels before visiting the third bakery inland.
        LagoonPuzzle(
            n: 6, start: 5, finish: 30, reefs: [8, 13, 21, 26, 34], pearl: 29,
            pairs: [Pair(pickup: 0, guest: 22), Pair(pickup: 4, guest: 18), Pair(pickup: 20, guest: 28)]
        ),
        // 14. Open channels admit four guest orders around the five reefs.
        LagoonPuzzle(
            n: 6, start: 0, finish: 34, reefs: [7, 10, 24, 26, 35], pearl: 29,
            pairs: [Pair(pickup: 12, guest: 28), Pair(pickup: 3, guest: 16), Pair(pickup: 20, guest: 31)]
        ),
        // 15. The western pearl inlet needs a careful crossing on the final three-order run.
        LagoonPuzzle(
            n: 6, start: 30, finish: 0, reefs: [7, 10, 15, 24, 28], pearl: 18,
            pairs: [Pair(pickup: 16, guest: 4), Pair(pickup: 23, guest: 13), Pair(pickup: 25, guest: 20)]
        ),
    ]
}

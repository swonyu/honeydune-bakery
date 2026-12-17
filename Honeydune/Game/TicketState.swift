import Foundation

enum TicketState: Equatable {
    case mystery, needsPrep, preparing, ready

    var description: Words {
        switch self {
        case .mystery: Words("Mystery order", "طلب غامض")
        case .needsPrep: Words("Needs prep", "يحتاج إلى تحضير")
        case .preparing: Words("Preparing", "قيد التحضير")
        case .ready: Words("Ready", "جاهز")
        }
    }

    var action: Words {
        switch self {
        case .mystery: Words("Read the clue", "اقرأ التلميح")
        case .needsPrep: Words("Prepare", "حضّر")
        case .preparing: Words("Show what’s cooking", "اعرض الأصناف قيد التحضير")
        case .ready: Words("Serve", "قدّم الطلب")
        }
    }
}

extension Bakery {
    // A timer means every missing item is already in progress. Even if one
    // item is cooking, the ticket still needs a tap to start any others.
    func state(of order: Order) -> TicketState {
        if order.isRiddle && !order.answered { return .mystery }
        let list = missing(order)
        if list.isEmpty { return .ready }
        return list.contains { plates[$0.id].batch == nil } ? .needsPrep : .preparing
    }
}

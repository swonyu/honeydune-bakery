import SwiftUI

/// Keeps gesture updates local to the moving tray. Guests and the counter
/// need not be laid out again each time the finger moves a pixel.
@MainActor @Observable
final class HandDelivery {
    struct Hold: Equatable {
        let food: Treat
        let point: CGPoint
    }
    nonisolated static let space = "honeydune.counter"
    var guests: [Int: CGRect] = [:]
    @ObservationIgnored private(set) var generation: UInt = 0

    /// A lift belongs to the coordinate space it started in. Do not let
    /// a continuing finger claim a new guest when the surface changes.
    func cancelDrag() {
        generation &+= 1
        hold = nil
    }

    @discardableResult
    func carry(_ food: Treat, at point: CGPoint, beganIn space: UInt) -> Bool {
        guard space == generation, hold == nil || hold?.food == food else { return false }
        hold = Hold(food: food, point: point)
        return true
    }

    private(set) var carriedFood: Treat?
    var hold: Hold? {
        didSet {
            // Dragging a plate can change a guest's expression. Moving
            // the same plate shouldn't invalidate the entire queue.
            if oldValue?.food != hold?.food { carriedFood = hold?.food }
        }
    }

    func hit(_ point: CGPoint) -> Int? {
        (0...2).first { guests[$0]?.contains(point) == true }
    }

    func matches(_ lane: Int, _ food: Treat, in desk: Counter) -> Bool {
        guard desk.sales[lane] == nil, !desk.game.awaitingChoice,
              desk.game.orders.indices.contains(lane) else { return false }
        let ticket = desk.game.orders[lane]
        return (!ticket.isRiddle || ticket.answered) && ticket.treats.contains(food)
    }

    func drop(_ food: Treat, at point: CGPoint, desk: Counter) {
        hold = nil
        guard desk.page == nil, let lane = hit(point), desk.game.known(food) else { return }
        if matches(lane, food, in: desk) {
            desk.serve(lane)
        } else if !desk.game.awaitingChoice && desk.sales[lane] == nil {
            desk.feedback(.tap)
            desk.say(desk.l("Try a matching order", "جرّب طلبًا مطابقًا"), food.art)
        }
    }
}

struct LiftFromPlate: ViewModifier {
    let delivery: HandDelivery
    let food: Treat
    let desk: Counter
    @GestureState private var engaged = false
    @State private var beganIn: UInt?

    func body(content: Content) -> some View {
        content
            .highPriorityGesture(
                DragGesture(minimumDistance: 14, coordinateSpace: .named(HandDelivery.space))
                    .updating($engaged) { _, active, _ in active = true }
                    .onChanged { event in
                        if beganIn == nil { beganIn = delivery.generation }
                        guard let beganIn, desk.page == nil, desk.diskStatus == .clean,
                              !desk.game.awaitingChoice, desk.game.known(food) else { return }
                        let lifted = delivery.hold == nil
                        if delivery.carry(food, at: event.location, beganIn: beganIn), lifted {
                            desk.feedback(.tap)
                        }
                    }
                    .onEnded { event in
                        defer { beganIn = nil }
                        guard beganIn == delivery.generation, delivery.hold?.food == food else { return }
                        delivery.drop(food, at: event.location, desk: desk)
                    }
            )
            .onChange(of: engaged) { _, engaged in
                if !engaged {
                    beganIn = nil
                    if delivery.hold?.food == food { delivery.hold = nil }
                }
            }
    }
}

struct CarriedOrder: View {
    let delivery: HandDelivery
    let desk: Counter

    var body: some View {
        GeometryReader { surface in
            if let hold = delivery.hold, desk.page == nil {
                let hover = delivery.hit(hold.point)
                let fits = hover.map { delivery.matches($0, hold.food, in: desk) } ?? false
                ForEach(0..<3) { lane in
                    if let bounds = delivery.guests[lane], delivery.matches(lane, hold.food, in: desk) {
                        let hot = hover == lane
                        RoundedRectangle(cornerRadius: 25)
                            .fill(Color.vanilla.opacity(hot ? 0.23 : 0.09))
                            .strokeBorder(hot ? Color.honey : Color.vanilla, lineWidth: hot ? 5 : 3)
                            .shadow(color: .cocoa.opacity(0.52), radius: 2, y: 1)
                            .frame(width: max(0, bounds.width - 2), height: max(0, bounds.height - 2))
                            .position(x: bounds.midX, y: bounds.midY)
                    }
                }
                ZStack(alignment: .bottom) {
                    Painting("plate").frame(width: 89, height: 47)
                    Painting(hold.food.art).frame(width: 78, height: 65).padding(.bottom, 10)
                }
                .shadow(color: .cocoa.opacity(0.42), radius: 5, y: 8)
                .overlay(alignment: .topTrailing) {
                    if fits {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 28, weight: .heavy))
                            .symbolRenderingMode(.palette).foregroundStyle(.white, Color.mintLeaf)
                    }
                }
                .position(x: max(44, min(surface.size.width - 44, hold.point.x)),
                          y: max(45, hold.point.y - 52))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}


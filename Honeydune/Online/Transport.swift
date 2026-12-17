import Foundation

/// Called in received order on the main actor. A pipe belongs to only one match.
enum PipeNote:Sendable {
    case data(Data)
    case disconnected
}

@MainActor
protocol RushTransport:AnyObject {
    /// Install once. Deliver any bounded early messages after installation.
    func listen(_ receive:@escaping @MainActor (PipeNote)->Void)
    /// Use reliability for control and compact batches of player actions.
    /// Short-lived heartbeats may be dropped.
    func send(_ data:Data, reliable:Bool)
    func disconnect()
}

@MainActor
enum GameCenterNote {
    case ready
    case searching
    case cancelled
    case unavailable(String)
    case invited
    case invitationEnded
    case matched(any RushTransport)
}

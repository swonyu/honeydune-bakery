import GameKit
import UIKit

/// GameKit hands these references to Objective-C callbacks without a Swift
/// isolation annotation. Forward the reference once, then use it on main only.
private nonisolated struct GameKitHandoff<Value>: @unchecked Sendable {
    let value: Value
}

@MainActor
final class GameCenterDock: NSObject, GKLocalPlayerListener, GKMatchmakerViewControllerDelegate {
    var note: (@MainActor (GameCenterNote) -> Void)?

    private enum Request {
        case quick, invite, join(GKInvite)
    }

    private var authGeneration: UUID?
    private var awaitingAuth = false
    private var registered = false
    private var login: UIViewController?
    private var presented: UIViewController?
    private var pendingInvite: GKInvite?
    private var attempt: UUID?
    private var waitingForAuth: Request?
    private var searchingProgrammatically = false
    private var connecting: GameCenterPipe?
    private var playing: GameCenterPipe?
    private var deadline: Task<Void, Never>?

    func bootstrap() {
        guard authGeneration == nil else { return }
        installAuthentication()
        if GKLocalPlayer.local.isAuthenticated { didAuthenticate() }
    }

    func quickMatch() { start(.quick) }
    func invite() { start(.invite) }

    func accept() {
        guard let pendingInvite, attempt == nil, playing == nil else {
            note?(.invitationEnded)
            note?(.unavailable("This invitation has expired. Try another match."))
            return
        }
        self.pendingInvite = nil
        guard pendingInvite.playerGroup == Int(KitchenWire.version) else {
            note?(.unavailable("Both players need a compatible version of the game."))
            return
        }
        start(.join(pendingInvite))
    }

    func decline() {
        guard pendingInvite != nil else { return }
        pendingInvite = nil
        if attempt == nil, playing == nil { note?(.cancelled) }
    }

    func cancel() {
        guard attempt != nil else { return }
        finishAttempt(.cancelled)
    }

    private func start(_ request: Request) {
        guard attempt == nil, playing == nil else { return }
        let id = UUID()
        attempt = id
        waitingForAuth = request
        note?(.searching)
        guard attempt == id else { return }
        if GKLocalPlayer.local.isAuthenticated {
            if authGeneration == nil { installAuthentication() }
            didAuthenticate()
        } else if let login {
            showLogin(login)
        } else if !awaitingAuth {
            installAuthentication()
        }
    }

    private func installAuthentication() {
        let generation = UUID()
        authGeneration = generation
        awaitingAuth = true
        GKLocalPlayer.local.authenticateHandler = Self.authenticationCallback(self, generation)
    }

    private nonisolated static func authenticationCallback(
        _ dock: GameCenterDock, _ generation: UUID
    ) -> (UIViewController?, Error?) -> Void {
        { [weak dock] controller, error in
            let cancelled = Self.wasCancelled(error)
            DispatchQueue.main.async {
                guard let dock, dock.authGeneration == generation else { return }
                dock.authenticationChanged(controller, cancelled: cancelled)
            }
        }
    }

    private func authenticationChanged(_ controller: UIViewController?, cancelled: Bool) {
        if GKLocalPlayer.local.isAuthenticated {
            didAuthenticate()
            return
        }
        if registered {
            GKLocalPlayer.local.unregisterListener(self)
            registered = false
            pendingInvite = nil
            note?(.invitationEnded)
            playing?.disconnect()
            if attempt != nil { finishAttempt(.unavailable("Game Center signed out")) }
        }
        login = controller
        awaitingAuth = controller != nil
        if let controller, waitingForAuth != nil {
            showLogin(controller)
        } else if controller == nil, attempt != nil {
            finishAttempt(cancelled ? .cancelled : .unavailable("Sign in to Game Center to play online"))
        }
    }

    private func showLogin(_ controller: UIViewController) {
        guard presented !== controller else { return }
        guard show(controller) else {
            finishAttempt(.unavailable("Game Center could not open sign in"))
            return
        }
    }

    private func didAuthenticate() {
        awaitingAuth = false
        login = nil
        let player = GKLocalPlayer.local
        let newlyAuthenticated = !registered
        if newlyAuthenticated {
            player.register(self)
            registered = true
        }
        guard let request = waitingForAuth, let id = attempt else {
            if newlyAuthenticated, attempt == nil, playing == nil, pendingInvite == nil {
                note?(.ready)
            }
            return
        }
        waitingForAuth = nil
        guard !player.isMultiplayerGamingRestricted else {
            finishAttempt(.unavailable("Multiplayer is restricted in Game Center"))
            return
        }
        dismissOwned { [weak self] in
            guard let self, self.attempt == id else { return }
            self.search(request, id: id)
        }
    }

    private func search(_ request: Request, id: UUID) {
        let settings = GKMatchRequest()
        settings.minPlayers = 2
        settings.maxPlayers = 2
        settings.defaultNumberOfPlayers = 2
        // Queue compatible builds together across countries and languages.
        settings.playerGroup = Int(KitchenWire.version)
        switch request {
        case .quick:
            searchingProgrammatically = true
            armDeadline(id)
            GKMatchmaker.shared().findMatch(for: settings, withCompletionHandler: Self.matchCallback(self, id))
        case .join(let invitation):
            searchingProgrammatically = true
            armDeadline(id)
            GKMatchmaker.shared().match(for: invitation, completionHandler: Self.matchCallback(self, id))
        case .invite:
            guard let controller = GKMatchmakerViewController(matchRequest: settings) else {
                finishAttempt(.unavailable("Game Center could not open invitations"))
                return
            }
            controller.matchmakerDelegate = self
            if !show(controller) { finishAttempt(.unavailable("Game Center could not open invitations")) }
        }
    }

    private nonisolated static func matchCallback(
        _ dock: GameCenterDock, _ id: UUID
    ) -> @Sendable (GKMatch?, Error?) -> Void {
        { [weak dock] match, error in
            let handoff = GameKitHandoff(value: match)
            let cancelled = Self.wasCancelled(error)
            DispatchQueue.main.async {
                guard let dock, dock.attempt == id else {
                    handoff.value?.disconnect()
                    return
                }
                if let match = handoff.value {
                    dock.attach(match, id: id)
                } else {
                    dock.finishAttempt(cancelled ? .cancelled : .unavailable("Game Center could not find a partner"))
                }
            }
        }
    }

    private nonisolated static func wasCancelled(_ error: Error?) -> Bool {
        guard let error = error as NSError? else { return false }
        return error.domain == GKErrorDomain && error.code == GKError.Code.cancelled.rawValue
    }

    private func attach(_ match: GKMatch, id: UUID) {
        let pipe = GameCenterPipe(match: match)
        connecting = pipe
        pipe.whenConnected = { [weak self, weak pipe] in
            guard let self, let pipe, self.attempt == id, self.connecting === pipe else { return }
            if self.searchingProgrammatically { GKMatchmaker.shared().finishMatchmaking(for: match) }
            self.searchingProgrammatically = false
            self.clearDeadline()
            self.attempt = nil
            self.connecting = nil
            self.playing = pipe
            self.note?(.matched(pipe))
        }
        pipe.whenClosed = { [weak self, weak pipe] in
            guard let self, let pipe else { return }
            if self.playing === pipe {
                self.playing = nil
                self.announcePendingInvite()
            } else if self.connecting === pipe {
                self.finishAttempt(.unavailable("The partner disconnected"))
            }
        }
        armDeadline(id)
        pipe.begin()
    }

    private func finishAttempt(_ result: GameCenterNote) {
        attempt = nil
        waitingForAuth = nil
        clearDeadline()
        if searchingProgrammatically || presented is GKMatchmakerViewController || connecting != nil {
            GKMatchmaker.shared().cancel()
        }
        searchingProgrammatically = false
        let pipe = connecting
        connecting = nil
        pipe?.disconnect()
        if presented === login, presented != nil {
            login = nil
            awaitingAuth = false
            authGeneration = nil
        }
        dismissOwned { [weak self] in
            guard let self, self.authGeneration == nil else { return }
            self.bootstrap()
        }
        note?(result)
        announcePendingInvite()
    }

    private func armDeadline(_ id: UUID) {
        clearDeadline()
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(120)) } catch { return }
            guard let self, self.attempt == id else { return }
            self.finishAttempt(.unavailable("The Game Center connection timed out"))
        }
    }

    private func clearDeadline() {
        deadline?.cancel()
        deadline = nil
    }

    private func show(_ controller: UIViewController) -> Bool {
        guard presented == nil else { return false }
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap(\.windows)
        guard var host = windows.first(where: \.isKeyWindow)?.rootViewController else { return false }
        while let child = host.presentedViewController { host = child }
        guard host.viewIfLoaded?.window != nil, !host.isBeingDismissed else { return false }
        controller.isModalInPresentation = true
        presented = controller
        host.present(controller, animated: true)
        return true
    }

    private func dismissOwned(_ completion: (@MainActor () -> Void)? = nil) {
        let controller = presented
        presented = nil
        if let controller, controller.presentingViewController != nil {
            controller.dismiss(animated: false, completion: completion)
        } else {
            completion?()
        }
    }

    private func announcePendingInvite() {
        guard attempt == nil, playing == nil, pendingInvite != nil else { return }
        note?(.invited)
    }

    nonisolated func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        let handoff = GameKitHandoff(value: invite)
        DispatchQueue.main.async { [weak self] in
            guard let self, GKLocalPlayer.local.isAuthenticated, self.pendingInvite == nil else { return }
            self.pendingInvite = handoff.value
            self.announcePendingInvite()
        }
    }

    nonisolated func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.presented === viewController else { return }
            self.finishAttempt(.cancelled)
        }
    }

    nonisolated func matchmakerViewController(
        _ viewController: GKMatchmakerViewController, didFailWithError error: Error
    ) {
        let cancelled = Self.wasCancelled(error)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.presented === viewController else { return }
            self.finishAttempt(cancelled ? .cancelled : .unavailable("Game Center could not connect"))
        }
    }

    nonisolated func matchmakerViewController(
        _ viewController: GKMatchmakerViewController, didFind match: GKMatch
    ) {
        let handoff = GameKitHandoff(value: match)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.presented === viewController, let id = self.attempt else {
                handoff.value.disconnect()
                return
            }
            self.dismissOwned()
            self.attach(handoff.value, id: id)
        }
    }
}

@MainActor
private final class GameCenterPipe: NSObject, RushTransport, GKMatchDelegate {
    let match: GKMatch
    var whenConnected: (@MainActor () -> Void)?
    var whenClosed: (@MainActor () -> Void)?
    private var receiver: (@MainActor (PipeNote) -> Void)?
    private var earlyPackets: [Data] = []
    private var earlyBytes = 0
    private var closed = false

    init(match: GKMatch) { self.match = match }

    func begin() {
        match.delegate = self
        checkConnection()
    }

    private func checkConnection() {
        guard !closed else { return }
        let remotes = match.players.count
        let waiting = match.expectedPlayerCount
        if remotes > 1 || waiting > 1 {
            disconnect()
        } else if remotes == 1, waiting == 0 {
            let connected = whenConnected
            whenConnected = nil
            connected?()
        }
    }

    func listen(_ receive: @escaping @MainActor (PipeNote) -> Void) {
        guard receiver == nil else { return }
        if closed { receive(.disconnected); return }
        receiver = receive
        let packets = earlyPackets
        earlyPackets.removeAll()
        earlyBytes = 0
        for packet in packets {
            guard !closed else { return }
            receive(.data(packet))
        }
    }

    func send(_ data: Data, reliable: Bool) {
        guard !closed else { return }
        do { try match.sendData(toAllPlayers: data, with: reliable ? .reliable : .unreliable) }
        catch { if reliable { disconnect() } }
    }

    func disconnect() {
        guard !closed else { return }
        closed = true
        match.delegate = nil
        match.disconnect()
        whenConnected = nil
        let didClose = whenClosed
        whenClosed = nil
        earlyPackets.removeAll()
        earlyBytes = 0
        let didReceive = receiver
        receiver = nil
        didReceive?(.disconnected)
        didClose?()
    }

    private func received(_ packet: Data) {
        guard !closed else { return }
        if let receiver {
            receiver(.data(packet))
        } else if earlyPackets.count < 32, packet.count <= 16_384, earlyBytes + packet.count <= 65_536 {
            earlyPackets.append(packet)
            earlyBytes += packet.count
        } else {
            disconnect()
        }
    }

    // Main-queue FIFO preserves callback order across the Objective-C boundary.
    nonisolated func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        DispatchQueue.main.async { [weak self] in self?.received(data) }
    }

    nonisolated func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        DispatchQueue.main.async { [weak self] in
            if state == .disconnected { self?.disconnect() }
            else if state == .connected { self?.checkConnection() }
        }
    }

    nonisolated func match(_ match: GKMatch, didFailWithError error: Error?) {
        DispatchQueue.main.async { [weak self] in self?.disconnect() }
    }
}

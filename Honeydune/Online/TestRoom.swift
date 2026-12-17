#if !HONEYDUNE_APP_STORE
import Foundation

/// A short-lived invitation issued by a separate Mac playtest kit.
/// No URL, key, device address or peer identifier is written into the save.
struct TestRoomInvite:Sendable {
    let endpoint:URL
    private let bearer:String

    init?(_ input:String) {
        let trimmed=input.trimmingCharacters(in:.whitespacesAndNewlines)
        guard (44...224).contains(trimmed.utf8.count),
              trimmed.utf8.allSatisfy({(33...126).contains($0)}),
              !trimmed.contains("%"),!trimmed.contains("\\"),
              let url=URLComponents(string:trimmed),
              url.user==nil,url.password==nil,url.query==nil,
              url.path=="/" || url.path.isEmpty,
              let host=url.host?.lowercased(),let key=url.fragment,
              key.utf8.count==32,
              key.utf8.allSatisfy({(65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0==45 || $0==95})
        else {return nil}

        var address=URLComponents()
        if url.scheme=="https",url.port==nil,host.hasSuffix(".trycloudflare.com") {
            let slug=host.dropLast(".trycloudflare.com".count)
            guard (1...63).contains(slug.count),!slug.hasPrefix("-"),!slug.hasSuffix("-"),
                  slug.utf8.allSatisfy({(97...122).contains($0) || (48...57).contains($0) || $0==45}) else {return nil}
            address.scheme="wss"
            address.host=host
        } else {
            #if DEBUG && (targetEnvironment(simulator) || os(macOS))
            guard url.scheme=="http",host=="127.0.0.1",
                  let port=url.port,(1024...65535).contains(port) else {return nil}
            address.scheme="ws"
            address.host=host
            address.port=port
            #else
            return nil
            #endif
        }
        address.path="/session/v1"
        guard let endpoint=address.url else {return nil}
        self.endpoint=endpoint
        bearer=key
    }

    func request() -> URLRequest {
        var r=URLRequest(url:endpoint,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:15)
        r.setValue("Bearer \(bearer)",forHTTPHeaderField:"Authorization")
        r.httpShouldHandleCookies=false
        return r
    }
}

/// Keep the handshake bound to the exact approved host.
private final class RoomPolicy:NSObject,URLSessionTaskDelegate {
    func urlSession(_ session:URLSession, task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest,completionHandler:@escaping @Sendable (URLRequest?)->Void) {
        completionHandler(nil)
    }
}

@MainActor final class TestRoom: RushTransport {
    enum Stage:Sendable {case pending,waiting,connected,closed}
    private(set) var stage:Stage = .pending
    private var observer:(@MainActor (Stage)->Void)?
    private var sink:(@MainActor (PipeNote)->Void)?
    private var waiting:[Data]=[]
    private var scheduled:[Data]=[]
    private var configuration:URLSession?
    private var socket:URLSessionWebSocketTask?
    private var listenTask:Task<Void,Never>?
    private var sendTask:Task<Void,Never>?
    private var expiry:Task<Void,Never>?

    func connect(_ invitation:TestRoomInvite, report:@escaping @MainActor (Stage)->Void) {
        guard stage == .pending,configuration==nil else {return}
        observer=report
        let settings=URLSessionConfiguration.ephemeral
        settings.httpCookieStorage=nil
        settings.urlCredentialStorage=nil
        settings.urlCache=nil
        settings.timeoutIntervalForRequest=18
        settings.timeoutIntervalForResource=1300
        settings.waitsForConnectivity=false
        settings.httpShouldSetCookies=false
        let session=URLSession(configuration:settings,delegate:RoomPolicy(),delegateQueue:nil)
        configuration=session
        let stream=session.webSocketTask(with:invitation.request())
        stream.maximumMessageSize=1_024
        socket=stream
        stream.resume()
        armTimeout(18)
        listenTask=Task { @MainActor [weak self,stream] in
            do {
                while !Task.isCancelled {
                    let data=try await stream.receive()
                    guard let self,self.socket===stream,!Task.isCancelled else {return}
                    self.handle(data)
                }
            } catch {
                if !Task.isCancelled,self?.socket===stream {self?.disconnect()}
            }
        }
    }

    func listen(_ receive:@escaping @MainActor (PipeNote)->Void) {
        guard sink==nil else {return}
        if stage == .closed {receive(.disconnected);return}
        sink=receive
        let packets=waiting
        waiting.removeAll()
        for bytes in packets where stage == .connected {receive(.data(bytes))}
    }

    private func handle(_ message:URLSessionWebSocketTask.Message) {
        switch message {
        case .string("WAIT") where stage == .pending:
            stage = .waiting
            armTimeout(600)
            observer?(.waiting)
        case .string("READY") where stage == .pending || stage == .waiting:
            stage = .connected
            expiry?.cancel()
            expiry=nil
            observer?(.connected)
        case .data(let bytes) where stage == .connected && (1...KitchenWire.maxSize).contains(bytes.count):
            if let sink {sink(.data(bytes))}
            else if waiting.count<32 {waiting.append(bytes)}
            else {disconnect()}
        default: disconnect()
        }
    }

    private func armTimeout(_ seconds:Int) {
        expiry?.cancel()
        expiry=Task { [weak self] in
            do {try await Task.sleep(for:.seconds(seconds))} catch {return}
            if !Task.isCancelled {self?.disconnect()}
        }
    }

    func send(_ data:Data,reliable:Bool) {
        guard stage == .connected,let socket else {return}
        guard (1...KitchenWire.maxSize).contains(data.count),scheduled.count<96 else {disconnect();return}
        if !reliable && scheduled.count>=12 {return}
        scheduled.append(data)
        guard sendTask==nil else {return}
        // One writer preserves command ordering, even if a send suspends.
        sendTask=Task { @MainActor [weak self, socket] in
            while !Task.isCancelled {
                guard let self,self.socket===socket else {return}
                guard !self.scheduled.isEmpty else {self.sendTask=nil;return}
                let packet=self.scheduled.removeFirst()
                do {try await socket.send(.data(packet))}
                catch {if self.socket===socket {self.disconnect()};return}
            }
        }
    }

    func disconnect() {
        guard stage != .closed else {return}
        stage = .closed
        let listener=sink
        let report=observer
        observer=nil
        sink=nil
        listenTask?.cancel();listenTask=nil
        sendTask?.cancel();sendTask=nil
        expiry?.cancel();expiry=nil
        socket?.cancel(with:.goingAway,reason:nil)
        socket=nil
        configuration?.invalidateAndCancel()
        configuration=nil
        scheduled.removeAll()
        waiting.removeAll()
        listener?(.disconnected)
        report?(.closed)
    }
}
#endif

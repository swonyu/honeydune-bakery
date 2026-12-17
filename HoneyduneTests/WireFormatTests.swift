import Foundation
import XCTest
@testable import Honeydune

final class WireFormatTests: XCTestCase {
    func testAllCookingCommandsUseCanonicalIntentBytes() throws {
        let fixtures: [(Command, [UInt8])] = [
            (.station(0), [1, 0, 0]), (.station(62), [1, 62, 0]),
            (.floor(0), [2, 0, 0]), (.floor(62), [2, 62, 0]),
            (.use, [3, 0, 0]), (.pass, [4, 0, 0]), (.dash, [5, 0, 0]),
            (.cancel, [6, 0, 0]),
            (.stick(.zero), [7, 63, 63]), (.stick(TilePoint(-1, 1)), [7, 0, 126])
        ]
        for (command, bytes) in fixtures {
            let input = try XCTUnwrap(CookInput(command))
            let expected = Data([0x48, 0x52, 1, 1, 5, 0x34, 0x12] + bytes)
            XCTAssertEqual(KitchenWire.intent(0x1234, input).encode(round: 1), expected)
            let (_, decoded) = try XCTUnwrap(KitchenWire.decode(expected))
            guard case .intent(let serial, let decodedInput) = decoded else {
                XCTFail("Expected intent for \(command)")
                continue
            }
            XCTAssertEqual(serial, 0x1234)
            XCTAssertEqual(decodedInput.command, command)
        }
    }

    func testStickQuantizationClampsAndRejectsNonfiniteAxes() throws {
        let clamped = try XCTUnwrap(CookInput(.stick(TilePoint(2, -2))))
        XCTAssertEqual(clamped.command, .stick(TilePoint(1, -1)))
        let rounded = try XCTUnwrap(CookInput(.stick(TilePoint(0.125, -0.125))))
        XCTAssertEqual(rounded.a, 71)
        XCTAssertEqual(rounded.b, 55)
        XCTAssertEqual(rounded.command, .stick(TilePoint(8.0 / 63, -8.0 / 63)))
        XCTAssertNil(CookInput(.stick(TilePoint(.nan, 0))))
        XCTAssertNil(CookInput(.stick(TilePoint(0, .infinity))))
        XCTAssertNil(CookInput(.stick(TilePoint(-.infinity, 0))))
        for cell in [-1, 63] {
            XCTAssertNil(CookInput(.station(cell)))
            XCTAssertNil(CookInput(.floor(cell)))
        }
    }

    func testEveryMessageRoundTripsAtItsAcceptedLimits() throws {
        let key = try XCTUnwrap(CookInput(.floor(62)))
        let reliable: [KitchenWire] = [
            .hello(1, 1), .hello(.max, 30), .agreed, .ready, .start,
            .intent(1, key), .intent(65_535, key),
            .action(.init(tick: 0, cook: 0, serial: 1, key: key)),
            .action(.init(tick: 18_000, cook: 1, serial: 65_535, key: key)),
            .confirm(0, 0), .confirm(18_000, .max), .ack(.max),
            .hold(false), .hold(true), .again, .leave
        ]
        let bestEffort: [KitchenWire] = [.ping(.max), .pong(0), .signal(0), .signal(4)]
        for message in reliable + bestEffort {
            XCTAssertEqual(message.priority, !bestEffort.contains(message), "\(message)")
            for round in [1, 12] {
                let (decodedRound, decodedMessage) = try XCTUnwrap(KitchenWire.decode(message.encode(round: round)))
                XCTAssertEqual(decodedRound, round)
                XCTAssertEqual(decodedMessage, message)
            }
        }
    }

    func testMultibyteFieldsMatchLittleEndianReferenceBytes() throws {
        let key = try XCTUnwrap(CookInput(.station(42)))
        let fixtures: [(KitchenWire, [UInt8])] = [
            (.hello(0x0123_4567_89AB_CDEF, 30), [1, 0xEF, 0xCD, 0xAB, 0x89, 0x67, 0x45, 0x23, 0x01, 30]),
            (.action(.init(tick: 0x1234, cook: 1, serial: 0xABCD, key: key)),
             [6, 0x34, 0x12, 1, 0xCD, 0xAB, 1, 42, 0]),
            (.confirm(0x1234, 0x89AB_CDEF), [7, 0x34, 0x12, 0xEF, 0xCD, 0xAB, 0x89]),
            (.ack(0x1234_ABCD), [8, 0xCD, 0xAB, 0x34, 0x12])
        ]
        for (message, payload) in fixtures {
            let expected = Data([0x48, 0x52, 0x01, 0x0C] + payload)
            XCTAssertEqual(message.encode(round: 12), expected)
            let (round, decoded) = try XCTUnwrap(KitchenWire.decode(expected))
            XCTAssertEqual(round, 12)
            XCTAssertEqual(decoded, message)
        }
    }

    func testDecoderRejectsWrongHeaderAndRecordLengths() {
        let valid = KitchenWire.hello(0xFEDC_BA98_7654_3210, 10).encode(round: 4)
        let invalidHeaderBytes: [(Int, UInt8)] = [(0, 0x49), (1, 0x53), (2, 2), (3, 0), (3, 13), (4, 255)]
        for (offset, byte) in invalidHeaderBytes {
            var malformed = valid
            malformed[offset] = byte
            XCTAssertNil(KitchenWire.decode(malformed), "Invalid byte at offset \(offset)")
        }
        for size in 0..<valid.count {
            XCTAssertNil(KitchenWire.decode(Data(valid.prefix(size))), "Truncated to \(size) bytes")
        }
        for size in [valid.count + 1, KitchenWire.maxSize, KitchenWire.maxSize + 1] {
            var malformed = valid
            malformed.append(Data(repeating: 0, count: size - valid.count))
            XCTAssertNil(KitchenWire.decode(malformed), "Padded to \(size) bytes")
        }
    }

    func testDecoderRejectsOutOfRangeFields() throws {
        let key = try XCTUnwrap(CookInput(.cancel))
        let malformed: [KitchenWire] = [
            .hello(0, 1), .hello(1, 0), .hello(1, 31), .intent(0, key),
            .action(.init(tick: 18_001, cook: 0, serial: 1, key: key)),
            .action(.init(tick: 0, cook: 2, serial: 1, key: key)),
            .action(.init(tick: 0, cook: 1, serial: 0, key: key)),
            .confirm(18_001, 0), .signal(5)
        ]
        for message in malformed {
            XCTAssertNil(KitchenWire.decode(message.encode(round: 1)), "\(message)")
        }
        XCTAssertNil(KitchenWire.decode(Data([0x48, 0x52, 1, 1, 9, 2])))
    }

    func testDecoderRejectsNoncanonicalIntentAndActionCommands() {
        let invalidCommands: [[UInt8]] = [
            [0, 0, 0], [8, 0, 0], [1, 63, 0], [2, 0, 1], [3, 1, 0], [6, 0, 1], [7, 127, 0], [7, 0, 127]
        ]
        for input in invalidCommands {
            XCTAssertNil(KitchenWire.decode(Data([0x48, 0x52, 1, 1, 5, 1, 0] + input)), "Intent \(input)")
            XCTAssertNil(KitchenWire.decode(Data([0x48, 0x52, 1, 1, 6, 0, 0, 0, 1, 0] + input)), "Action \(input)")
        }
    }

    func testFingerprintIgnoresPresentationButTracksSimulationState() throws {
        let kitchen = ServiceBook.kitchen(2)
        let original = Shift(kitchen: kitchen, seed: 4321, team: true)
        var otherSeat = Shift(kitchen: kitchen, seed: 4321, team: true)
        XCTAssertEqual(original.fingerprint, otherSeat.fingerprint)
        otherSeat.choose(1)
        let otherTicket = try XCTUnwrap(otherSeat.queue.dropFirst().first)
        otherSeat.select(otherTicket.id)
        XCTAssertNotEqual(original.chosen, otherSeat.chosen)
        XCTAssertNotEqual(original.activeOrder?.id, otherSeat.activeOrder?.id)
        XCTAssertEqual(original.fingerprint, otherSeat.fingerprint)

        var withTray = original
        withTray.chefs[0].hand = Platter(food: .raw(.dough), hands: 1)
        XCTAssertNotEqual(withTray.fingerprint, original.fingerprint)
        var afterTick = original
        afterTick.step()
        XCTAssertNotEqual(afterTick.fingerprint, original.fingerprint)
    }

    #if !HONEYDUNE_APP_STORE
    private let inviteKey = "Abcdefghijklmnopqrstuvwxyz0123-_"

    func testApprovedInviteCreatesAnExactEndpointAndBearerRequest() throws {
        let invite = try XCTUnwrap(TestRoomInvite(" \nhttps://Mixing-Tray9.trycloudflare.com/#\(inviteKey)\n"))
        XCTAssertEqual(invite.endpoint.absoluteString, "wss://mixing-tray9.trycloudflare.com/session/v1")
        let request = invite.request()
        XCTAssertEqual(request.url, invite.endpoint)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer \(inviteKey)")
        XCTAssertFalse(request.httpShouldHandleCookies)
    }

    func testInviteRejectsHostsAndURLComponentsOutsideAllowList() {
        let invalidBases = [
            "https://trycloudflare.com", "https://a.b.trycloudflare.com",
            "https://abc.trycloudflare.com.example.invalid", "https://abc.trycloudflare.com.",
            "https://-abc.trycloudflare.com", "https://abc-.trycloudflare.com",
            "https://\(String(repeating: "a", count: 64)).trycloudflare.com",
            "https://abc.trycloudflare.com:443", "https://name@abc.trycloudflare.com",
            "https://abc.trycloudflare.com/session/v1", "https://abc.trycloudflare.com?token=other",
            "https://a%62c.trycloudflare.com", "https://abc.trycloudflare.com\\",
            "http://abc.trycloudflare.com", "wss://abc.trycloudflare.com", "http://localhost:8765"
        ]
        for (index, base) in invalidBases.enumerated() {
            XCTAssertNil(TestRoomInvite("\(base)#\(inviteKey)"), "Invalid URL fixture \(index)")
        }
        for key in [String(inviteKey.dropLast()), inviteKey + "A", "!" + inviteKey.dropFirst(), "%41" + inviteKey.dropFirst()] {
            XCTAssertNil(TestRoomInvite("https://abc.trycloudflare.com#\(key)"))
        }
        XCTAssertNil(TestRoomInvite("https://abc.trycloudflare.com"))
    }

    func testLoopbackInvitesFollowTheBuildVariantAndPortBounds() throws {
        for port in [1024, 65_535] {
            let invitation = TestRoomInvite("http://127.0.0.1:\(port)#\(inviteKey)")
            #if DEBUG && (targetEnvironment(simulator) || os(macOS))
            XCTAssertEqual(try XCTUnwrap(invitation).endpoint.absoluteString, "ws://127.0.0.1:\(port)/session/v1")
            #else
            XCTAssertNil(invitation)
            #endif
        }
        for port in [1023, 65_536] {
            XCTAssertNil(TestRoomInvite("http://127.0.0.1:\(port)#\(inviteKey)"))
        }
    }
    #endif
}

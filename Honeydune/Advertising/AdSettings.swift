import Foundation

struct AdSettings: Equatable, Sendable {
    enum Mode: String, Sendable {
        case sample
        case live
    }

    let mode: Mode
    let appID: String
    let rewardID: String
    let breakID: String
    let bannerID: String

    init?(info: [String: Any], allowLive: Bool) {
        guard let modeValue = info["HoneyduneAdMode"] as? String,
              let mode = Mode(rawValue: modeValue),
              let appID = info["GADApplicationIdentifier"] as? String,
              let rewardID = info["HoneyduneRewardID"] as? String,
              let breakID = info["HoneyduneBreakID"] as? String,
              let bannerID = info["HoneyduneBannerID"] as? String else {
            return nil
        }

        let samplePublisher = "3940256099942544"
        switch mode {
        case .sample:
            let samplePrefix = "ca-app-pub-\(samplePublisher)"
            guard appID == "\(samplePrefix)~1458002511",
                  rewardID == "\(samplePrefix)/1712485313",
                  breakID == "\(samplePrefix)/4411468910",
                  bannerID == "\(samplePrefix)/2435281174" else {
                return nil
            }
        case .live:
            let unitIDs = [rewardID, breakID, bannerID]
            guard allowLive,
                  let publisher = Self.publisher(in: appID, separator: UInt8(ascii: "~")),
                  publisher != samplePublisher,
                  unitIDs.allSatisfy({ Self.publisher(in: $0, separator: UInt8(ascii: "/")) == publisher }),
                  Set(unitIDs).count == unitIDs.count else {
                return nil
            }
        }

        self.mode = mode
        self.appID = appID
        self.rewardID = rewardID
        self.breakID = breakID
        self.bannerID = bannerID
    }

    private static func publisher(in identifier: String, separator: UInt8) -> String? {
        let prefix = "ca-app-pub-".utf8
        let publisherLength = 16
        let suffixLength = 10
        let bytes = identifier.utf8
        guard bytes.count == prefix.count + publisherLength + 1 + suffixLength,
              bytes.starts(with: prefix) else {
            return nil
        }

        let fields = bytes.dropFirst(prefix.count)
        let publisher = fields.prefix(publisherLength)
        let trailingField = fields.dropFirst(publisherLength)
        let digits = UInt8(ascii: "0")...UInt8(ascii: "9")
        guard trailingField.first == separator,
              publisher.allSatisfy(digits.contains),
              trailingField.dropFirst().allSatisfy(digits.contains) else {
            return nil
        }

        return String(decoding: publisher, as: UTF8.self)
    }
}

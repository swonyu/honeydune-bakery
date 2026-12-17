<img src="Honeydune/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Honeydune Bakery app icon" width="104">

# Honeydune Bakery

Run a bakery in a desert oasis or take a timed shift in Honeydune Rush. In the bakery, fill pastry orders, decorate cookies and hire staff as you open new shops. Rush takes you through 30 kitchens across five districts. Pass plates between counters, work around moving stations and ring the bell before the shift ends.

## Play in the simulator

1. Open `Honeydune.xcodeproj` in Xcode with an iOS Simulator runtime installed. The project uses Swift 6 and targets iOS 17 or later.
2. Let Swift Package Manager resolve the Google Mobile Ads and User Messaging Platform dependencies pinned in `Package.resolved`.
3. Select the `Honeydune` scheme, choose an iPhone or iPad simulator and press **Run**. Start with solo play. The game stores progress locally.

The Xcode project is checked in. If you change its structure, edit `project.yml` and regenerate the project with XcodeGen.

## Run the tests

Use **Product → Test** with `Honeydune` for the game logic, save data and interface tests. Select `HoneyduneLocalStore` on a simulator to exercise the Remove Ads flow with the bundled StoreKit test configuration.

## Optional services

`Sponsorship.xcconfig` uses sample ad units. Game Center matches require a team, an eligible App ID and a matching provisioning profile. The private playtest option expects a separate room server. This repository includes the client only.

The source package contains no signed builds or publisher credentials. The Google SDKs are fetched separately and retain their own terms.

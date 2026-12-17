<img src="Honeydune/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Honeydune Bakery app icon" width="104">

# Honeydune Bakery

Run a bakery in a desert oasis or take a timed shift in Honeydune Rush. In **My bakery**, fill pastry orders, decorate cookies and hire staff as you open new shops. Rush takes you through 30 kitchens across five districts.

Try saving a shift halfway through an order. Honeydune [records the controls](Honeydune/Game/SoloSave.swift) and replays them through the kitchen rules when you return. The [replay tests](HoneyduneTests/SoloReplayTests.swift) check that the first croissant earns points exactly once, even after two reloads.

## Play in the simulator

1. Open [Honeydune.xcodeproj](Honeydune.xcodeproj) in Xcode with an iOS 17 or newer simulator installed. The project uses Swift 6.
2. Let Swift Package Manager resolve Google Mobile Ads and User Messaging Platform. If resolution fails, check access to the package sources and compare the versions with [Package.resolved](Honeydune.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved).
3. Select the `Honeydune` scheme, choose an iPhone or iPad simulator and press **Run**.

The Xcode project is checked in. If you change its structure, edit [project.yml](project.yml) and regenerate the project with XcodeGen.

## Serve one croissant

On a fresh game, choose **Play solo** and start **First bell** with **Start shift**. Tap the dough on the left, the oven on the right and the bell at the top. You can queue all three taps. Wait for the served count to reach one.

Tap **Swap** to switch to Inky, then **Pause → Save & exit**. Relaunch the game and choose **Resume solo**. The pause screen should show **Welcome back** and **1 served**. Tap **Resume** and check that Inky is still selected.

If **Save & exit** is missing, check the mode. **Practice** lets you learn the route without a timer, stars or tips. It does not create a solo save.

## Run the tests

With the `Honeydune` scheme selected, choose **Product → Test**. For a shorter check, run these cases from the Xcode test navigator.

- [KitchenReplayTests](HoneyduneTests/KitchenReplayTests.swift) walks every menu in [all 30 kitchens](Honeydune/Kitchen/Kitchens.swift) and checks that practice pays no coins.
- [CounterFlow](HoneyduneUITests/CounterFlow+Rush.swift) includes `testServeSaveAndResumeASoloShift`. It drives the first order above, relaunches the app and checks the selected chef and served count.
- [ShiftStorageTests](HoneyduneTests/ShiftStorageTests.swift) checks retries after a failed save and recovery after an unexpected exit. The [local store](Honeydune/Game/SaveGame.swift) alternates between two JSON files and reads the newest valid revision. It stops before overwriting a file it cannot read or one from a newer version.

## Optional services

Select `HoneyduneLocalStore` on a simulator for the Remove Ads flow. The [StoreKit tests](HoneyduneStoreKitTests/PatronPassTests.swift) use the [bundled test catalog](HoneyduneStoreKitTests/Honeydune.storekit) to check purchase, cancellation, refund and restore.

[Sponsorship.xcconfig](Sponsorship.xcconfig) uses sample ad units. The Google SDKs are fetched separately and retain their own terms. Game Center matches require a team, an eligible App ID and a matching provisioning profile. The private playtest option expects a separate room server. This repository includes the client only.

The source package contains no signed builds or publisher credentials.

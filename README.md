# FinalTake Lite

A public prototype iPhone app - this is the light version in the FinalTake app series. Give it a series of group photos and it builds one picture in which everyone looks their best, using each person's own face from another shot.

The app is in `FinalTakeApp/`, the engine is the `FinalTakeCore` Swift package, and the behavior is described in `finaltake_lite_spec_v1.2.md`.

---
## Sample photos for the Simulator

Five of the UI tests open the system photo picker, which shows the Simulator's own photo library. They need at least 4 photos there and skip themselves otherwise. A skipped test is not a failure, so a green run can hide them. To load the six sample photos:

1. Start the Simulator you test on: open Device Hub and start the device (for example iPhone 18 Pro), or run the app in Xcode with that device as the destination.
2. From the repo root, run `scripts/load-sample-photos.sh`.
3. If more than one Simulator is running, the script lists them and stops. Run it again with the id in parentheses: `scripts/load-sample-photos.sh <device id>`.

Do this once for each Simulator you test on. Running it again adds a second copy of the photos, which does no harm. The photos come from `design/sample-images/`. Debug builds also carry a copy of the six group photos, so the UI tests work on a real iPhone too. Release builds exclude them, and `scripts/check-release-has-no-photos.sh` builds Release and fails if any photo file is inside.

---
## Running on your own iPhone

You need **Xcode 27 or later** and an Apple Developer account (a free account works for your own device).

The Simulator and `swift test` need none of this. Only a real iPhone does, because signing and bundle IDs are tied to a developer account.

1. Clone the repo into a folder named `finaltake-lite`, which is the default. The project finds the engine package through the path `../../finaltake-lite`.
2. Copy `FinalTakeApp/Config/Signing.local.xcconfig.example` to `FinalTakeApp/Config/Signing.local.xcconfig`. Git ignores the copy, so your details never reach the repo.
3. In your copy, replace `YOUR_TEAM_ID_HERE` with your Team ID. Find it at [developer.apple.com/account](https://developer.apple.com/account) under Membership details. It is 10 letters and digits.
4. In your copy, uncomment `APP_BUNDLE_PREFIX` and set a reverse-domain prefix that is yours, for example `com.yourname`. Bundle IDs are unique across all Apple developer accounts, so the project's default prefix will not work for you.
5. Open `FinalTake Lite.xcworkspace`, choose your iPhone as the run destination, and press Run.
6. The first time, turn on **Developer Mode** on the iPhone (Settings → Privacy & Security → Developer Mode). If iOS says the developer is untrusted, approve it under Settings → General → VPN & Device Management.

Don't choose a team in Xcode's Signing & Capabilities tab. Xcode would write your Team ID into the project file, and it would end up in the public repo. Never commit `Signing.local.xcconfig`.



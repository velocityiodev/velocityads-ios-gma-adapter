# Changelog

## [0.15.0.0] - Unreleased

### Fixed

* Interstitial and rewarded ads now always release their Velocity ad once they finish: after a no-fill or a dismissal, and when the Google Mobile Ads SDK releases the adapter before the ad finishes.

### Changed

* A failed show no longer destroys the Velocity ad. The ad is released when it is dismissed, so a failed show that still opened the ad surface closes normally. Google is not told the ad was dismissed after it failed to present.

## [0.14.0.0] - 2026-12-14

### Changed

* Wraps Velocity Ads iOS SDK 0.14.0.
* VelocityAdsGmaAdapter is now distributed through Swift Package Manager only. CocoaPods trunk became read-only on 2026-12-02, so `VelocityAdsGmaAdapter 0.13.0.0` is the last version published to CocoaPods; it remains installable. See **Migrating from CocoaPods** in the README.

## [0.13.0.0] - 2026-11-22

### Changed

* Wraps Velocity Ads iOS SDK 0.13.0.
* Raised the minimum supported Google Mobile Ads SDK version to 13.3.0.

## [0.12.0.0] - 2026-11-09

### Changed

* Wraps Velocity Ads iOS SDK 0.12.0.
* Added support for SKAdNetwork and AdAttributionKit. Action required: add Velocity’s IDs to `Info.plist` under `SKAdNetworkItems` and `AdNetworkIdentifiers`. See [SKAdNetwork](https://docs.velocity.io/ios/skadnetwork) for more info.

## [0.11.0.0] - 2026-10-04

### Breaking Changes

* Raised minimum iOS deployment target to iOS 15.0.

### Changed

* Wraps Velocity Ads iOS SDK 0.11.0.

## [0.10.1.0] - 2026-09-17

### Added

* Initial release of the Velocity Ads Google Mobile Ads (AdMob / Ad Manager) custom event adapter for iOS.
* Supported ad formats: interstitial, rewarded, and banner — the banner format also serves MREC, leaderboard, and adaptive banner sizes.
* Wraps Velocity Ads iOS SDK 0.10.1.
* Supports Google Mobile Ads SDK 13.x.
* Requires iOS 13.0 or later.
* CocoaPods (`VelocityAdsGmaAdapter`) and Swift Package Manager distribution.

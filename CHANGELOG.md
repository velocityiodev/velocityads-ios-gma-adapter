# Changelog

## [0.14.0.0] - 2026-12-13

### Changed

* Wraps Velocity Ads iOS SDK 0.14.0.
* VelocityAdsGmaAdapter is now distributed through Swift Package Manager only. CocoaPods trunk became read-only on 2026-12-02, so `VelocityAdsGmaAdapter 0.13.0.0` is the last version published to CocoaPods; it remains installable. See **Migrating from CocoaPods** in the README.

### Fixed

* Interstitial and rewarded ads: when an earlier ad finished after a newer one had loaded on the same adapter instance, the adapter released the newer ad. The newer ad could then stop reporting its callbacks. The adapter now releases only the ad that finished.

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

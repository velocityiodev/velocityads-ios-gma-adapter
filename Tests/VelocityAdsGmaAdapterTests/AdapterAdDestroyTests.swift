import GoogleMobileAds
import UIKit
import VelocityAdsSDK
import XCTest

@testable import VelocityAdsGmaAdapter

// MARK: - Velocity ad spies

/// Stands in for a Velocity fullscreen ad: counts `destroy()` calls and holds the load
/// delegate weakly, as the Velocity SDK does.
private class FullscreenAdSpy: VelocityFullscreenAd {
    var isReady = false
    private(set) var destroyCount = 0

    func destroy() { destroyCount += 1 }
    func show() {}
}

private final class InterstitialAdSpy: FullscreenAdSpy, VelocityInterstitialAdControlling {
    weak var delegate: (any VelocityInterstitialAdDelegate)?
    func load(delegate: any VelocityInterstitialAdDelegate) { self.delegate = delegate }
}

private final class RewardedAdSpy: FullscreenAdSpy, VelocityRewardedAdControlling {
    weak var delegate: (any VelocityRewardedAdDelegate)?
    func load(delegate: any VelocityRewardedAdDelegate) { self.delegate = delegate }
}

// MARK: - Google event delegate stubs

/// Runs `onDidDismiss` inside `didDismissFullScreenView()`, where Google may drop its references,
/// and counts the presentation failures and dismissals Google receives.
private class DismissHook: NSObject, MediationAdEventDelegate {
    var onDidDismiss: () -> Void = {}
    private(set) var failToPresentCount = 0
    private(set) var dismissCount = 0

    func reportImpression() {}
    func reportClick() {}
    func willPresentFullScreenView() {}
    func didFailToPresentWithError(_ error: Error) { failToPresentCount += 1 }
    func willDismissFullScreenView() { dismissCount += 1 }
    func didDismissFullScreenView() {
        dismissCount += 1
        onDidDismiss()
    }
}

private final class InterstitialDismissHook: DismissHook, MediationInterstitialAdEventDelegate {
    func willBackgroundApplication() {}
}

private final class RewardedDismissHook: DismissHook, MediationRewardedAdEventDelegate {
    func didRewardUser() {}
    func didStartVideo() {}
    func didEndVideo() {}
}

private let noFill = VelocityAdsError(code: VelocityAdsErrorCode.noFill, message: "no fill")
private let showError = VelocityAdsError(code: VelocityAdsErrorCode.internalError, message: "show failed")

// MARK: - Interstitial

/// Every interstitial load ends in exactly one `destroy()` of the Velocity ad, never on a show failure,
/// including when Google drops every reference to the adapter and the mediation ad inside its
/// own callback.
@MainActor
final class InterstitialAdDestroyTests: XCTestCase {

    func test_noFill_ownersDroppedInsideTheCompletionHandler_destroysOnce() {
        let spy = InterstitialAdSpy()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        var mediationAd: VelocityGmaInterstitialAd?
        mediationAd = VelocityGmaInterstitialAd(ad: spy) { _, _ in
            adapter = nil
            mediationAd = nil
            return nil
        }
        weak var weakMediationAd: VelocityGmaInterstitialAd?
        weakMediationAd = mediationAd
        adapter?.retainInterstitialAd(mediationAd!)
        mediationAd?.load()

        spy.delegate?.onAdFailedToLoad(ad: spy, error: noFill)

        XCTAssertNil(weakMediationAd)
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_dismiss_ownersDroppedInsideDidDismiss_destroysOnceAndReleasesTheMediationAd() {
        let spy = InterstitialAdSpy()
        let hook = InterstitialDismissHook()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        var googleHeldAd: (any MediationInterstitialAd)?
        weak var weakMediationAd: VelocityGmaInterstitialAd?
        autoreleasepool {
            let mediationAd = VelocityGmaInterstitialAd(ad: spy) { ad, _ in
                googleHeldAd = ad
                return hook
            }
            weakMediationAd = mediationAd
            adapter?.retainInterstitialAd(mediationAd)
            mediationAd.load()
        }
        spy.delegate?.onAdLoaded(ad: spy)
        hook.onDidDismiss = {
            adapter = nil
            googleHeldAd = nil
        }

        spy.delegate?.onAdShown(ad: spy)
        spy.delegate?.onAdDismissed(ad: spy)

        XCTAssertNil(googleHeldAd)
        XCTAssertNil(weakMediationAd)
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_dismiss_destroysOnceAndDeinitDoesNotDestroyAgain() {
        let spy = InterstitialAdSpy()
        let hook = InterstitialDismissHook()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        autoreleasepool {
            let mediationAd = VelocityGmaInterstitialAd(ad: spy) { _, _ in hook }
            adapter?.retainInterstitialAd(mediationAd)
            mediationAd.load()
        }
        spy.delegate?.onAdLoaded(ad: spy)

        spy.delegate?.onAdDismissed(ad: spy)
        XCTAssertEqual(spy.destroyCount, 1)
        XCTAssertNil(adapter?.interstitialAd)

        adapter = nil
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_failedShow_doesNotDestroy() {
        let spy = InterstitialAdSpy()
        let hook = InterstitialDismissHook()
        let mediationAd = VelocityGmaInterstitialAd(ad: spy) { _, _ in hook }
        mediationAd.load()
        spy.delegate?.onAdLoaded(ad: spy)

        spy.delegate?.onAdFailedToShow(ad: spy, error: showError)

        XCTAssertEqual(hook.failToPresentCount, 1)
        XCTAssertEqual(spy.destroyCount, 0)
    }

    func test_dismissAfterFailedShow_destroysOnceWithoutDismissingForGoogle() {
        let spy = InterstitialAdSpy()
        let hook = InterstitialDismissHook()
        var mediationAd: VelocityGmaInterstitialAd? = VelocityGmaInterstitialAd(ad: spy) { _, _ in hook }
        mediationAd?.load()
        spy.delegate?.onAdLoaded(ad: spy)

        spy.delegate?.onAdFailedToShow(ad: spy, error: showError)
        spy.delegate?.onAdDismissed(ad: spy)

        XCTAssertEqual(hook.failToPresentCount, 1)
        XCTAssertEqual(hook.dismissCount, 0)
        XCTAssertEqual(spy.destroyCount, 1)

        mediationAd = nil
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_presentWhenNotReady_destroysOnlyWhenReleased() {
        let spy = InterstitialAdSpy()
        let hook = InterstitialDismissHook()
        var mediationAd: VelocityGmaInterstitialAd? = VelocityGmaInterstitialAd(ad: spy) { _, _ in hook }
        mediationAd?.load()
        spy.delegate?.onAdLoaded(ad: spy)

        mediationAd?.present(from: UIViewController())
        XCTAssertEqual(hook.failToPresentCount, 1)
        XCTAssertEqual(spy.destroyCount, 0)

        mediationAd = nil
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_releasedWithoutAnyCallback_destroysOnceInDeinit() {
        let spy = InterstitialAdSpy()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        autoreleasepool {
            let mediationAd = VelocityGmaInterstitialAd(ad: spy) { _, _ in nil }
            adapter?.retainInterstitialAd(mediationAd)
            mediationAd.load()
        }
        XCTAssertEqual(spy.destroyCount, 0)

        adapter = nil

        XCTAssertEqual(spy.destroyCount, 1)
        XCTAssertNil(spy.delegate, "The delegate is owned by the mediation ad and goes with it")
    }
}

// MARK: - Rewarded

/// Every rewarded load ends in exactly one `destroy()` of the Velocity ad, never on a show failure,
/// including when Google drops every reference to the adapter and the mediation ad inside its
/// own callback.
@MainActor
final class RewardedAdDestroyTests: XCTestCase {

    func test_noFill_ownersDroppedInsideTheCompletionHandler_destroysOnce() {
        let spy = RewardedAdSpy()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        var mediationAd: VelocityGmaRewardedAd?
        mediationAd = VelocityGmaRewardedAd(ad: spy) { _, _ in
            adapter = nil
            mediationAd = nil
            return nil
        }
        weak var weakMediationAd: VelocityGmaRewardedAd?
        weakMediationAd = mediationAd
        adapter?.retainRewardedAd(mediationAd!)
        mediationAd?.load()

        spy.delegate?.onAdFailedToLoad(ad: spy, error: noFill)

        XCTAssertNil(weakMediationAd)
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_dismiss_ownersDroppedInsideDidDismiss_destroysOnceAndReleasesTheMediationAd() {
        let spy = RewardedAdSpy()
        let hook = RewardedDismissHook()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        var googleHeldAd: (any MediationRewardedAd)?
        weak var weakMediationAd: VelocityGmaRewardedAd?
        autoreleasepool {
            let mediationAd = VelocityGmaRewardedAd(ad: spy) { ad, _ in
                googleHeldAd = ad
                return hook
            }
            weakMediationAd = mediationAd
            adapter?.retainRewardedAd(mediationAd)
            mediationAd.load()
        }
        spy.delegate?.onAdLoaded(ad: spy)
        hook.onDidDismiss = {
            adapter = nil
            googleHeldAd = nil
        }

        spy.delegate?.onAdShown(ad: spy)
        spy.delegate?.onUserRewarded(ad: spy)
        spy.delegate?.onAdDismissed(ad: spy)

        XCTAssertNil(googleHeldAd)
        XCTAssertNil(weakMediationAd)
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_dismiss_destroysOnceAndDeinitDoesNotDestroyAgain() {
        let spy = RewardedAdSpy()
        let hook = RewardedDismissHook()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        autoreleasepool {
            let mediationAd = VelocityGmaRewardedAd(ad: spy) { _, _ in hook }
            adapter?.retainRewardedAd(mediationAd)
            mediationAd.load()
        }
        spy.delegate?.onAdLoaded(ad: spy)

        spy.delegate?.onAdDismissed(ad: spy)
        XCTAssertEqual(spy.destroyCount, 1)
        XCTAssertNil(adapter?.rewardedAd)

        adapter = nil
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_failedShow_doesNotDestroy() {
        let spy = RewardedAdSpy()
        let hook = RewardedDismissHook()
        let mediationAd = VelocityGmaRewardedAd(ad: spy) { _, _ in hook }
        mediationAd.load()
        spy.delegate?.onAdLoaded(ad: spy)

        spy.delegate?.onAdFailedToShow(ad: spy, error: showError)

        XCTAssertEqual(hook.failToPresentCount, 1)
        XCTAssertEqual(spy.destroyCount, 0)
    }

    func test_dismissAfterFailedShow_destroysOnceWithoutDismissingForGoogle() {
        let spy = RewardedAdSpy()
        let hook = RewardedDismissHook()
        var mediationAd: VelocityGmaRewardedAd? = VelocityGmaRewardedAd(ad: spy) { _, _ in hook }
        mediationAd?.load()
        spy.delegate?.onAdLoaded(ad: spy)

        spy.delegate?.onAdFailedToShow(ad: spy, error: showError)
        spy.delegate?.onAdDismissed(ad: spy)

        XCTAssertEqual(hook.failToPresentCount, 1)
        XCTAssertEqual(hook.dismissCount, 0)
        XCTAssertEqual(spy.destroyCount, 1)

        mediationAd = nil
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_presentWhenNotReady_destroysOnlyWhenReleased() {
        let spy = RewardedAdSpy()
        let hook = RewardedDismissHook()
        var mediationAd: VelocityGmaRewardedAd? = VelocityGmaRewardedAd(ad: spy) { _, _ in hook }
        mediationAd?.load()
        spy.delegate?.onAdLoaded(ad: spy)

        mediationAd?.present(from: UIViewController())
        XCTAssertEqual(hook.failToPresentCount, 1)
        XCTAssertEqual(spy.destroyCount, 0)

        mediationAd = nil
        XCTAssertEqual(spy.destroyCount, 1)
    }

    func test_releasedWithoutAnyCallback_destroysOnceInDeinit() {
        let spy = RewardedAdSpy()
        var adapter: VelocityAdsGmaAdapter? = VelocityAdsGmaAdapter()
        autoreleasepool {
            let mediationAd = VelocityGmaRewardedAd(ad: spy) { _, _ in nil }
            adapter?.retainRewardedAd(mediationAd)
            mediationAd.load()
        }
        XCTAssertEqual(spy.destroyCount, 0)

        adapter = nil

        XCTAssertEqual(spy.destroyCount, 1)
        XCTAssertNil(spy.delegate, "The delegate is owned by the mediation ad and goes with it")
    }
}

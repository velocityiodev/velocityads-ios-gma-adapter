import GoogleMobileAds
import VelocityAdsSDK
import XCTest

@testable import VelocityAdsGmaAdapter

/// Tests for how the adapter keeps its current fullscreen ad: the reference is released when
/// that ad finishes, and a late callback from an earlier ad never releases a newer one.
@MainActor
final class AdapterAdRetentionTests: XCTestCase {

    private let sdkError = VelocityAdsError(code: VelocityAdsErrorCode.internalError, message: "show failed")

    private func makeInterstitialAd() -> VelocityGmaInterstitialAd {
        let request = VelocityInterstitialAdRequest.Builder(adUnitId: "unit-1").build()
        return VelocityGmaInterstitialAd(ad: VelocityInterstitialAd(request)) { _, _ in nil }
    }

    private func makeRewardedAd() -> VelocityGmaRewardedAd {
        let request = VelocityRewardedAdRequest.Builder(adUnitId: "unit-1").build()
        return VelocityGmaRewardedAd(ad: VelocityRewardedAd(request)) { _, _ in nil }
    }

    private func makeVelocityInterstitial() -> VelocityInterstitialAd {
        VelocityInterstitialAd(VelocityInterstitialAdRequest.Builder(adUnitId: "unit-1").build())
    }

    private func makeVelocityRewarded() -> VelocityRewardedAd {
        VelocityRewardedAd(VelocityRewardedAdRequest.Builder(adUnitId: "unit-1").build())
    }

    // MARK: Interstitial

    func test_interstitial_dismissReleasesTheCurrentAd() {
        let adapter = VelocityAdsGmaAdapter()
        let ad = makeInterstitialAd()
        adapter.retainInterstitialAd(ad)

        ad.delegate?.onAdDismissed(ad: makeVelocityInterstitial())

        XCTAssertNil(adapter.interstitialAd)
    }

    func test_interstitial_lateDismissOfAnEarlierAd_keepsTheNewerAd() {
        let adapter = VelocityAdsGmaAdapter()
        let first = makeInterstitialAd()
        let second = makeInterstitialAd()
        adapter.retainInterstitialAd(first)
        adapter.retainInterstitialAd(second)

        first.delegate?.onAdDismissed(ad: makeVelocityInterstitial())

        XCTAssertTrue(adapter.interstitialAd === second, "A finish from an earlier ad must not release a newer one")

        second.delegate?.onAdDismissed(ad: makeVelocityInterstitial())

        XCTAssertNil(adapter.interstitialAd)
    }

    func test_interstitial_lateShowFailureOfAnEarlierAd_keepsTheNewerAd() {
        let adapter = VelocityAdsGmaAdapter()
        let first = makeInterstitialAd()
        let second = makeInterstitialAd()
        adapter.retainInterstitialAd(first)
        adapter.retainInterstitialAd(second)

        first.delegate?.onAdFailedToShow(ad: makeVelocityInterstitial(), error: sdkError)

        XCTAssertTrue(adapter.interstitialAd === second)
    }

    // MARK: Rewarded

    func test_rewarded_dismissReleasesTheCurrentAd() {
        let adapter = VelocityAdsGmaAdapter()
        let ad = makeRewardedAd()
        adapter.retainRewardedAd(ad)

        ad.delegate?.onAdDismissed(ad: makeVelocityRewarded())

        XCTAssertNil(adapter.rewardedAd)
    }

    func test_rewarded_lateDismissOfAnEarlierAd_keepsTheNewerAd() {
        let adapter = VelocityAdsGmaAdapter()
        let first = makeRewardedAd()
        let second = makeRewardedAd()
        adapter.retainRewardedAd(first)
        adapter.retainRewardedAd(second)

        first.delegate?.onAdDismissed(ad: makeVelocityRewarded())

        XCTAssertTrue(adapter.rewardedAd === second, "A finish from an earlier ad must not release a newer one")

        second.delegate?.onAdDismissed(ad: makeVelocityRewarded())

        XCTAssertNil(adapter.rewardedAd)
    }

    func test_rewarded_lateShowFailureOfAnEarlierAd_keepsTheNewerAd() {
        let adapter = VelocityAdsGmaAdapter()
        let first = makeRewardedAd()
        let second = makeRewardedAd()
        adapter.retainRewardedAd(first)
        adapter.retainRewardedAd(second)

        first.delegate?.onAdFailedToShow(ad: makeVelocityRewarded(), error: sdkError)

        XCTAssertTrue(adapter.rewardedAd === second)
    }
}

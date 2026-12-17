import GoogleMobileAds
import VelocityAdsSDK

/// Bridges `VelocityInterstitialAdDelegate` callbacks to the Google Mobile Ads SDK.
///
/// Load-phase events go to the load completion handler; once the SDK accepts the ad the
/// returned `MediationInterstitialAdEventDelegate` receives every display-phase event.
///
/// The Velocity SDK delivers all callbacks on the main thread (the protocol is
/// `@MainActor`), so no additional dispatching is required before forwarding.
@MainActor
final class VelocityInterstitialAdapterDelegate: NSObject, VelocityInterstitialAdDelegate {

    // MARK: - Properties

    /// The ad object handed to the Google Mobile Ads SDK on success. Weak: the ad object
    /// owns this delegate.
    private weak var mediationAd: (any MediationInterstitialAd)?
    private var completionHandler: GADMediationInterstitialLoadCompletionHandler?

    /// Set once the Google Mobile Ads SDK accepts the loaded ad via the completion handler.
    private(set) var eventDelegate: MediationInterstitialAdEventDelegate?

    /// Called once the creative is no longer usable (load failed, show failed, or the ad was
    /// dismissed) so the owner can release it.
    ///
    /// Terminal callbacks run it before notifying the Google Mobile Ads SDK: Google may drop its
    /// last reference to the ad object (and so to this delegate) inside that notification. The
    /// Google callbacks are made through local references so they are delivered either way.
    var onAdFinished: (@MainActor () -> Void)?

    init(
        mediationAd: any MediationInterstitialAd,
        completionHandler: @escaping GADMediationInterstitialLoadCompletionHandler
    ) {
        self.mediationAd = mediationAd
        self.completionHandler = completionHandler
    }

    // MARK: - VelocityInterstitialAdDelegate / VelocityFullscreenAdDelegate

    func onAdLoaded(ad: any VelocityFullscreenAd) {
        guard let mediationAd else {
            _ = completionHandler?(nil, VelocityAdsErrorMapper.adapterReleased())
            completionHandler = nil
            return
        }
        eventDelegate = completionHandler?(mediationAd, nil)
        completionHandler = nil
    }

    func onAdFailedToLoad(ad: any VelocityFullscreenAd, error: VelocityAdsError) {
        let completionHandler = completionHandler
        self.completionHandler = nil
        onAdFinished?()
        _ = completionHandler?(nil, VelocityAdsErrorMapper.map(error))
    }

    func onAdShown(ad: any VelocityFullscreenAd) {
        eventDelegate?.willPresentFullScreenView()
    }

    func onAdImpression(ad: any VelocityFullscreenAd) {
        eventDelegate?.reportImpression()
    }

    func onAdFailedToShow(ad: any VelocityFullscreenAd, error: VelocityAdsError) {
        // A failed show is terminal — no dismiss will follow — so release the creative here
        // to avoid leaking a loaded Velocity ad into the next request for this ad unit.
        let eventDelegate = eventDelegate
        onAdFinished?()
        eventDelegate?.didFailToPresentWithError(VelocityAdsErrorMapper.map(error))
    }

    func onAdClicked(ad: any VelocityFullscreenAd) {
        eventDelegate?.reportClick()
    }

    func onAdDismissed(ad: any VelocityFullscreenAd) {
        let eventDelegate = eventDelegate
        onAdFinished?()
        eventDelegate?.willDismissFullScreenView()
        eventDelegate?.didDismissFullScreenView()
    }
}

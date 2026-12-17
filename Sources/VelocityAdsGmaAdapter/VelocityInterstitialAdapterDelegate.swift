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

    /// Called once the creative is no longer usable (load failed or the ad was dismissed) so the
    /// owner can release it.
    ///
    /// Never called on a show failure: destroying the Velocity ad there would close a surface
    /// that is still on screen and suppress its dismissal. When the Velocity SDK reports a failed
    /// show it still sends `onAdDismissed` if the ad surface was opened; that dismissal releases
    /// the creative but is not forwarded, because Google must not be told the ad was dismissed
    /// after it failed to present.
    ///
    /// Terminal callbacks run it before notifying the Google Mobile Ads SDK: Google may drop its
    /// last reference to the ad object (and so to this delegate) inside that notification. The
    /// Google callbacks are made through local references so they are delivered either way.
    var onAdFinished: (@MainActor () -> Void)?

    /// Set once the Velocity SDK reports a failed show; the dismissal that may follow is not forwarded.
    private var showFailed = false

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
        showFailed = true
        eventDelegate?.didFailToPresentWithError(VelocityAdsErrorMapper.map(error))
    }

    func onAdClicked(ad: any VelocityFullscreenAd) {
        eventDelegate?.reportClick()
    }

    func onAdDismissed(ad: any VelocityFullscreenAd) {
        let eventDelegate = showFailed ? nil : eventDelegate
        onAdFinished?()
        eventDelegate?.willDismissFullScreenView()
        eventDelegate?.didDismissFullScreenView()
    }
}

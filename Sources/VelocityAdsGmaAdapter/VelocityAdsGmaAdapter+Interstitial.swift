import GoogleMobileAds
import UIKit
import VelocityAdsSDK

// MARK: - Interstitial load

extension VelocityAdsGmaAdapter {

    @MainActor
    func loadInterstitialOnMain(
        for adConfiguration: MediationInterstitialAdConfiguration,
        completionHandler: @escaping GADMediationInterstitialLoadCompletionHandler
    ) {
        let parameters = VelocityAdsServerParameters.parse(credentials: adConfiguration.credentials)
        guard let adUnitId = parameters.adUnitId else {
            _ = completionHandler(nil, VelocityAdsErrorMapper.invalidServerParameters())
            return
        }

        VelocityAdsGmaAdapter.ensureInitialized(with: parameters) { [weak self] initialized in
            guard let self else {
                _ = completionHandler(nil, VelocityAdsErrorMapper.adapterReleased())
                return
            }
            guard initialized else {
                _ = completionHandler(nil, VelocityAdsErrorMapper.sdkNotInitialized())
                return
            }

            let request = VelocityInterstitialAdRequest.Builder(adUnitId: adUnitId).build()
            let mediationAd = VelocityGmaInterstitialAd(ad: VelocityInterstitialAd(request), completionHandler: completionHandler)
            self.retainInterstitialAd(mediationAd)
            mediationAd.load()
        }
    }

    /// Keeps `mediationAd` as this adapter's current interstitial until it finishes.
    ///
    /// The reference is cleared only if it still points to the ad that finished, so a late
    /// callback from an earlier ad never drops a newer one.
    @MainActor
    func retainInterstitialAd(_ mediationAd: VelocityGmaInterstitialAd) {
        mediationAd.onAdFinished = { [weak self, weak mediationAd] in
            guard let self, let mediationAd, self.interstitialAd === mediationAd else { return }
            self.interstitialAd = nil
        }
        interstitialAd = mediationAd
    }
}

// MARK: - VelocityGmaInterstitialAd

/// Handles the `MediationInterstitialAd` contract for `VelocityAdsGmaAdapter`.
///
/// Owns the `VelocityInterstitialAd` and its `VelocityInterstitialAdapterDelegate` for one
/// load cycle. A fullscreen ad is single-use: the creative is released as soon as the load
/// fails or the ad is dismissed. Main-actor-confined: both SDKs deliver every callback on
/// the main thread.
@MainActor
final class VelocityGmaInterstitialAd: NSObject, MediationInterstitialAd {

    private let ad: VelocityInterstitialAd
    private(set) var delegate: VelocityInterstitialAdapterDelegate?

    /// Called once the creative has been released so the owning adapter can drop its reference.
    var onAdFinished: (@MainActor () -> Void)?

    init(ad: VelocityInterstitialAd, completionHandler: @escaping GADMediationInterstitialLoadCompletionHandler) {
        self.ad = ad
        super.init()
        let delegate = VelocityInterstitialAdapterDelegate(mediationAd: self, completionHandler: completionHandler)
        delegate.onAdFinished = { [weak self] in
            self?.ad.destroy()
            self?.onAdFinished?()
        }
        self.delegate = delegate
    }

    func load() {
        guard let delegate else { return }
        ad.load(delegate: delegate)
    }

    // MARK: MediationInterstitialAd

    /// Google's protocol is not actor-annotated, so the requirement is satisfied as
    /// `nonisolated` and re-enters the main actor explicitly; the Google Mobile Ads SDK
    /// documents that it calls `present(from:)` on the main thread.
    ///
    /// The view controller is deliberately not forwarded: the Velocity SDK's own
    /// topmost-view-controller resolution handles presentation.
    nonisolated func present(from viewController: UIViewController) {
        MainActor.assumeIsolated {
            guard ad.isReady else {
                delegate?.eventDelegate?.didFailToPresentWithError(VelocityAdsErrorMapper.adNotReady())
                // Show can never succeed for this creative — release it so a stale loaded ad
                // does not block the next request for this ad unit.
                delegate?.onAdFinished?()
                return
            }
            ad.show()
        }
    }
}

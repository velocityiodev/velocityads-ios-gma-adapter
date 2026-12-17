import GoogleMobileAds
import UIKit
import VelocityAdsSDK

// MARK: - Rewarded load

extension VelocityAdsGmaAdapter {

    @MainActor
    func loadRewardedOnMain(
        for adConfiguration: MediationRewardedAdConfiguration,
        completionHandler: @escaping GADMediationRewardedLoadCompletionHandler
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

            let request = VelocityRewardedAdRequest.Builder(adUnitId: adUnitId).build()
            let mediationAd = VelocityGmaRewardedAd(ad: VelocityRewardedAd(request), completionHandler: completionHandler)
            self.retainRewardedAd(mediationAd)
            mediationAd.load()
        }
    }

    /// Keeps `mediationAd` as this adapter's current rewarded ad until it finishes.
    ///
    /// The reference is cleared only if it still points to the ad that finished, so a late
    /// callback from an earlier ad never drops a newer one.
    @MainActor
    func retainRewardedAd(_ mediationAd: VelocityGmaRewardedAd) {
        mediationAd.onAdFinished = { [weak self, weak mediationAd] in
            guard let self, let mediationAd, self.rewardedAd === mediationAd else { return }
            self.rewardedAd = nil
        }
        rewardedAd = mediationAd
    }
}

// MARK: - VelocityRewardedAdControlling

/// The part of `VelocityRewardedAd` that `VelocityGmaRewardedAd` drives. Lets tests observe
/// `destroy()` without loading a real creative.
protocol VelocityRewardedAdControlling: VelocityFullscreenAd {
    func load(delegate: any VelocityRewardedAdDelegate)
    @MainActor func show()
}

extension VelocityRewardedAd: VelocityRewardedAdControlling {}

// MARK: - VelocityGmaRewardedAd

/// Handles the `MediationRewardedAd` contract for `VelocityAdsGmaAdapter`.
///
/// Owns the `VelocityRewardedAd` and its `VelocityRewardedAdapterDelegate` for one load
/// cycle. A fullscreen ad is single-use: the creative is released as soon as the load fails
/// or the ad is dismissed. Main-actor-confined: both SDKs deliver every callback on the
/// main thread.
@MainActor
final class VelocityGmaRewardedAd: NSObject, MediationRewardedAd {

    private let ad: any VelocityRewardedAdControlling
    private let destroyer: VelocityFullscreenAdDestroyer
    private(set) var delegate: VelocityRewardedAdapterDelegate?

    /// Called once the creative has been released so the owning adapter can drop its reference.
    var onAdFinished: (@MainActor () -> Void)?

    init(ad: any VelocityRewardedAdControlling, completionHandler: @escaping GADMediationRewardedLoadCompletionHandler) {
        self.ad = ad
        let destroyer = VelocityFullscreenAdDestroyer(ad: ad)
        self.destroyer = destroyer
        super.init()
        let delegate = VelocityRewardedAdapterDelegate(mediationAd: self, completionHandler: completionHandler)
        // The destroyer is captured strongly so the creative is released even when this object
        // has already been deallocated. No cycle: the Velocity SDK holds its delegate weakly.
        delegate.onAdFinished = { [weak self, destroyer] in
            destroyer.destroy()
            self?.onAdFinished?()
        }
        self.delegate = delegate
    }

    /// The Google Mobile Ads SDK has no destroy call for mediation ads, so an ad released before
    /// it finished (for example while still loading) is destroyed here.
    deinit {
        destroyer.destroy()
    }

    func load() {
        guard let delegate else { return }
        ad.load(delegate: delegate)
    }

    // MARK: MediationRewardedAd

    /// Google's protocol is not actor-annotated, so the requirement is satisfied as
    /// `nonisolated` and re-enters the main actor explicitly; the Google Mobile Ads SDK
    /// documents that it calls `present(from:)` on the main thread.
    ///
    /// The view controller is deliberately not forwarded: the Velocity SDK's own
    /// topmost-view-controller resolution handles presentation.
    nonisolated func present(from viewController: UIViewController) {
        MainActor.assumeIsolated {
            guard ad.isReady else {
                // Show can never succeed for this creative — release it so a stale loaded ad
                // does not block the next request for this ad unit. Release before telling
                // Google, which may drop its last reference to this object in the callback.
                let eventDelegate = delegate?.eventDelegate
                delegate?.onAdFinished?()
                eventDelegate?.didFailToPresentWithError(VelocityAdsErrorMapper.adNotReady())
                return
            }
            ad.show()
        }
    }
}

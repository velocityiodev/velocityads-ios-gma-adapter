import Foundation
import VelocityAdsSDK

/// Calls `destroy()` on a Velocity fullscreen ad exactly once.
///
/// A fullscreen ad is destroyed when it finishes (load failure, show failure or dismissal) and,
/// as a fallback, when the object that owns it is deallocated without finishing. Both paths go
/// through this type so the ad is destroyed once, whichever comes first.
///
/// `@unchecked Sendable` because the owning ad object calls it from its `deinit`, which is
/// nonisolated. The flag is lock-protected and the ad is only used for `destroy()`, which the
/// Velocity SDK documents as safe to call from any thread.
final class VelocityFullscreenAdDestroyer: @unchecked Sendable {

    private let ad: any VelocityFullscreenAd
    private let lock = NSLock()
    private var isDestroyed = false

    init(ad: any VelocityFullscreenAd) {
        self.ad = ad
    }

    func destroy() {
        lock.lock()
        let alreadyDestroyed = isDestroyed
        isDestroyed = true
        lock.unlock()
        guard !alreadyDestroyed else { return }
        ad.destroy()
    }
}

/// Single source of truth for the adapter version string reported to the Google Mobile Ads SDK.
///
/// Four segments: the wrapped SDK's 3-segment semver plus a trailing adapter-build
/// segment. The top `CHANGELOG.md` heading must carry the same value — bump both
/// together when releasing.
internal let velocityAdsGmaAdapterVersion = "0.14.0.0"

/// Mediation name reported to the Velocity SDK.
internal let velocityAdsMediationName = "gma"

# ADR 0004: Hybrid Monetization Resolver & AdMob Architecture

- **Status**: Accepted
- **Date**: 2026-07-28
- **Deciders**: Core Engineering Team

---

## Context & Problem Statement
To maximize platform revenue while providing a seamless user experience, Livora requires a flexible monetization strategy that balances free ad-supported usage with paid membership tiers.

---

## Decision Outcome
Chosen Option: **Hybrid Monetization Strategy managed via `MonetizationResolver`**.

1. **Free Tier Users**: Display AdMob banner and interstitial ads (`google_mobile_ads`); restrict free listing publications via `FreeListingService`.
2. **Premium Tier Users**: Ad Mob ads are automatically suppressed; listing quotas are increased dynamically based on active membership tier stored in `/user_membership/{userId}`.
3. **Platform Independence**: Wrap all `google_mobile_ads` SDK calls with `if (!kIsWeb)` to guarantee Web compatibility.

---

## Consequences
- **Positive**: Flexible revenue model; clean separation of monetization rules from UI widgets.
- **Tradeoffs**: Requires maintaining platform guards for Web and Mobile build targets.

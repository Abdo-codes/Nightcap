# Nightcap Awake — Code-Truth Fact Sheet (`origin/main` @ `50eca3f`)

- **Platform / Version:** macOS only `14.0+` (`com.abdocodes.nightcap`, `MARKETING_VERSION: 1.1`, build `4`, `project.yml:6,47-48,99-101`).
- **Monetization:** **100% FREE, open-source MIT**, zero IAPs, zero paywalls, zero subscriptions (`StoreKit` used solely for `SKStoreReviewController.requestReview()`).
- **Core Features (Exact Code Truth):**
  - Event-driven **per-app awake rules** (`NSWorkspace` launch/terminate/wake notifications; starts with **empty** watched-apps list on first launch).
  - **Idle SYSTEM sleep ONLY** (`kIOPMAssertionTypePreventUserIdleSystemSleep`, `PowerAssertionClient.swift:42-46`) — does **NOT** prevent display sleep or lid-close sleep!
  - Menu-bar-only app (`LSUIElement: true`, `cup.and.saucer` / `cup.and.saucer.fill`), `Add Running App` submenu, `Add App…` picker, Pause/Resume/Remove per app, Launch at login (`SMAppService.mainApp`).
  - **NOT present:** NO countdown timers, NO duration limits, NO Codex code integration (`Ghostty` is only a README/test example).
- **UI Languages (1):** English only (`en`).
- **Privacy / Offline:** App Sandbox + read-only user-selected file entitlement, Hardened Runtime, **100% offline, zero analytics, zero telemetry, zero collected data** (`PrivacyInfo.xcprivacy:4-28`).
- **URLs:** Privacy `https://github.com/Abdo-codes/Nightcap/blob/main/PRIVACY.md`, Support `https://github.com/Abdo-codes/Nightcap/issues`.

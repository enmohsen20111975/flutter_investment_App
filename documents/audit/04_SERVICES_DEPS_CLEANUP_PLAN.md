# 04 — Services, Dependencies & Cleanup Plan

## 1. Services Inventory (`lib/services/`)

| Service | File | Start trigger | Timer.periodic? | Network calls on startup? |
|---|---|---|---|---|
| NotificationService | `notification_service.dart` | `init()` (called at app boot) | No (uses `periodicallyShow` daily) | No |
| PollingService | `polling_service.dart` | `startDashboardPolling()` | No (uses `Timer` one-shot reschedule) | Yes — `getMarketStatus()` + `getDashboard()` immediately |
| PortfolioAlertService | `portfolio_alert_service.dart` | `start()` | Yes ×3 (5/5/4 min) | Yes — after 15s delay: alerts + whales + price alerts (N extra `/api/stocks/$ticker` calls) |
| RequestThrottleService | `request_throttle_service.dart` | (inspect separately) | likely none | throttle layer |
| SubscriptionService | `subscription_service.dart` | lazy | No | cached 5-min TTL |
| VersionService | `version_service.dart` | boot check | No | version endpoint |

### Startup load analysis (Skipped frames root causes)
1. `PollingService.startDashboardPolling()` runs `_runPoll()` synchronously on first frame → two awaited network calls (`getMarketStatus`, `getDashboard`) compete with first paint; `getDashboard` parses a large JSON on the main isolate.
2. `PortfolioAlertService.start()` schedules a 15s delayed chain that then fires 3 timers; `_checkPriceAlerts()` issues one HTTP request **per alert symbol** in a loop → request storm on main thread.
3. `NotificationService.init()` awaits channel creation + `periodicallyShow` during boot.
4. `flutter_local_notifications` init + `SharedPreferences` reads on main thread.
5. Heavy JSON decoding for dashboard happens on the UI isolate (no `compute`).

Mitigations: defer polling until after first frame (`WidgetsBinding.instance.addPostFrameCallback`), move JSON parsing to `compute`, batch price-alert checks, gate polling behind market-open flag.

## 2. Dependency Audit (`pubspec.yaml`)

Usage counts (files importing `package:<name>/` under `lib/`):

| Package | Files | Status |
|---|---|---|
| go_router | 0 | UNUSED |
| flutter_riverpod | 6 | USED |
| dio | 3 | USED |
| shared_preferences | 26 | USED |
| google_sign_in | 1 | USED |
| sqflite | 1 | USED |
| path_provider | 1 | USED |
| path | 1 | USED |
| flutter_animate | 1 | USED |
| lottie | 0 | UNUSED |
| confetti | 1 | USED |
| flutter_staggered_animations | 0 | UNUSED |
| animated_text_kit | 0 | UNUSED |
| flutter_bounce | 0 | UNUSED |
| animated_bottom_navigation_bar | 0 | UNUSED |
| fl_chart | 4 | USED |
| webview_flutter | 4 | USED |
| intl | 0 | UNUSED |
| url_launcher | 3 | USED |
| connectivity_plus | 0 | UNUSED |
| package_info_plus | 1 | USED |
| flutter_local_notifications | 1 | USED |
| timezone | 0 | UNUSED |
| flutter_switch | 0 | UNUSED |
| provider | 0 | UNUSED |
| shimmer | 1 | USED |
| cached_network_image | 0 | UNUSED |
| share_plus | 1 | USED |

Safe to remove (UNUSED): go_router, lottie, flutter_staggered_animations, animated_text_kit, flutter_bounce, animated_bottom_navigation_bar, intl, connectivity_plus, timezone, flutter_switch, provider, cached_network_image.

## 3. Android & Tests

- `android/app/src/main/AndroidManifest.xml` — review permissions (notifications, internet).
- `android/app/build.gradle.kts` — minSdk/targetSdk, ProGuard rules.
- `test/` — check coverage; many screens lack widget tests.

## 4. Safe Cleanup Roadmap

### Phase A — Immediate safe removal (100% safe)
- Delete unused packages from `pubspec.yaml` (list above).
- Remove dead assets if any unreferenced under `assets/`.
- Remove dead files identified (none auto-deleted here; manual review).

### Phase B — Consolidation
- Trim `client.dart` god-object: split into domain clients.
- Deduplicate screens (e.g., repeated list screens).
- Unify Theme (single source).

### Phase C — Performance
- Defer polling start to post-frame.
- Move JSON parsing to `compute`.
- Batch price-alert HTTP calls.
- Avoid synchronous SharedPreferences on main thread during boot.
`;
New-Item -ItemType File -Path "D:\My WebStie Applications\Flutter\investment\documents\audit\04_SERVICES_DEPS_CLEANUP_PLAN.md" -Value $content -Force | Out-Null
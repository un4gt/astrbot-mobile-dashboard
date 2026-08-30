# AGENTS.md — AstrBot Mobile Dashboard

Flutter (Dart ^3.12) Android app: mobile companion for managing an AstrBot
server (dashboard, config editing, providers/platforms/plugins, personas,
WebChat, live console, self-update). Server API is reverse-engineered from
AstrBot **v4.7.1**; `refrence/AstrBot` holds the reference server repo
(not committed) — check it when touching API field parsing.

## Commands

```bash
flutter pub get
flutter analyze            # must be clean; CI enforces it
flutter test               # full suite; focused: flutter test test/<file>.dart
flutter run                # device debugging
flutter build apk --release
```

No codegen, no build_runner. State management is hand-written Riverpod 2.x.

## Layout & layering

- `lib/core/` — dio client + interceptors, i18n, router, storage (secure +
  prefs + ProfileStore), theme, utils.
- `lib/shared/providers/` — top-level Riverpod providers (profiles, baseUrl,
  token, locale, theme). Everything downstream derives from these.
- `lib/features/<domain>/{data,application,ui}` — feature-sliced; data calls
  the dio client, ui never touches dio directly.

### Networking rules

- Single `apiClientProvider` dio instance; it rebuilds when the active
  profile's baseUrl changes — never cache a dio/service instance across
  profile switches.
- Interceptors: `_AuthInterceptor` attaches the Bearer token (skips
  `/api/auth/login`); `_EnvelopeInterceptor` unwraps AstrBot's
  `{status, message, data}` envelope (call sites get the inner `data`
  directly; `status=='error'` becomes a rejected DioException);
  `_UnauthorizedInterceptor` clears the saved token and marks
  `sessionExpiredProvider` on 401 outside the login endpoint — this is what
  routes the user back to `/login`. Keep that 401 behavior intact.
- Services map DioException → `ApiException` (kinds: network / unauthorized /
  server / unknown); screens catch ApiException and show `e.message`.
- GoRouter redirect gates on baseUrl (→ `/setup`) and token (→ `/login`);
  `_GoRouterRefreshNotifier` re-runs it whenever auth/profile providers
  change. Local-debug mode (`localDebugProvider`) bypasses all gates and
  answers requests from `LocalDebugInterceptor` mock data.

## i18n

- Assets in `assets/i18n/{zh-CN,en-US}/` are **verbatim copies of the web
  dashboard's locale files** — do not reword keys outside `features/mobile.json`.
- All mobile-specific strings live in `features/mobile.json` under **both
  locales** (update them together) and are read via
  `context.trM('ns.key')` (= `features.mobile.ns.key`); plain keys use
  `context.tr('core.common.save')`. Missing keys silently return the dotted
  key itself — grep for `'` in widget code to catch hardcoded UI strings.
- User-facing error/success text must be localized, never hardcoded English.

## Testing & conventions

- Tests are plain `flutter_test` with hand-written fakes (see
  `test/profile_store_test.dart`, `test/session_expiry_test.dart`); no
  mockito/codegen. New behavior ships with a regression test — that is the
  established repo pattern.
- Conventional Commits (`fix(scope): ...`, `feat: ...`).
- **Versioning**: `pubspec.yaml` `version` = semver `x.y.z` + `+n` build
  number (Android versionCode). A "patch" release bumps z, e.g.
  `1.3.3+8` → `1.3.4+9` (also bumping n by convention). Update detection
  compares versionName only (`UpdateService.compareVersions`), and
  over-install is gated by the signing key — but Android's installer
  refuses an APK whose versionCode is LOWER than the installed one
  (`INSTALL_FAILED_VERSION_DOWNGRADE`), so never ship a release whose `+n`
  is below an already-released build number (equal is allowed; +1 each
  release is the simple habit that avoids the trap).
- **Release flow**: bump the version in its own
  `chore: bump version to x.y.z+n` commit, tag `vx.y.z`, push main + tag.
  The tag triggers `.github/workflows/release.yml` (analyze → test → sign →
  GitHub Release with `astrbot-mobile-x.y.z.apk`). Local test builds do NOT
  need a version bump. Don't cut a release tag with no changes since the
  previous one.
- Release keystore lives under `android/` (gitignored); CI injects it via
  secrets. Signing mismatch = users can't install over an old build.

## Gotchas

- Dev machine is Windows + Git Bash; "LF will be replaced by CRLF" warnings
  are normal noise.
- Widgets above the Router (e.g. `MaterialApp.builder` wrappers such as
  `StartupUpdateGate`) have NO Navigator ancestor — `showDialog` from their
  own context throws and the error is swallowed. Use `rootNavigatorKey`
  (app_router.dart) for dialogs there.
- ota_update's install step requires the FileProvider declared in the app
  manifest (authority `${applicationId}.ota_update_provider` +
  `res/xml/ota_update_filepaths.xml`). Without it the app crashes right
  after the APK download completes — no installer UI, just an exit.
- `flutter analyze` in CI runs on the pushed commit only — uncommitted WIP in
  the working tree isn't validated, so verify locally before pushing.
- Token/baseUrl are per-server-profile (ProfileStore + flutter_secure_storage);
  legacy single-server fallback exists — cover both paths in storage changes.

# BiletFlow — Mobile Ticket Verification

Flutter app for event staff: sign in, pick the event you are working, scan
tickets at the door.

This repository is currently a **skeleton**. Routing, state management,
configuration, networking and error handling are wired end to end; the screens
are deliberately unstyled and the repositories return stubbed data. It exists
to be the reference the rest of the team builds features into.

---

## Setup

```bash
# 1. Configuration — required before the first build.
cp .env.example .env      # then fill in real values

# 2. Dependencies
flutter pub get

# 3. Run
flutter run
```

> `.env` is git-ignored and declared as a Flutter asset. If you skip step 1 the
> build fails with `asset not found: .env` — that is intentional, it is better
> than booting against an unknown backend.

### Checks

```bash
flutter analyze     # must be clean; CI treats warnings as failures
flutter test
dart format lib test
```

### Platform requirements

| | Minimum | Why |
|---|---|---|
| Android | `minSdk 24` | Flutter default; `mobile_scanner` needs 23+ |
| iOS | `15.0` | Flutter default; satisfies `mobile_scanner` |

Camera permission is already declared in `AndroidManifest.xml`
(`android.permission.CAMERA`, camera marked *not* required so camera-less
tablets can still use manual entry) and in `ios/Runner/Info.plist`
(`NSCameraUsageDescription`).

---

## Stack

| Concern | Choice | Notes |
|---|---|---|
| State management | **Riverpod 3** (`flutter_riverpod`) | No codegen — plain `Notifier` / `AsyncNotifier`, so there is no `build_runner` step. |
| Routing | **go_router 18** | Single `GoRouter`, auth enforced in one `redirect`. |
| HTTP | **dio** | One configured client in `core/network`. |
| Config | **flutter_dotenv** | All access funnelled through `Env`. |
| Secrets at rest | **flutter_secure_storage** | Keychain / Keystore, behind a `TokenStorage` interface. |
| Scanning | **mobile_scanner 7** | Real camera preview; manual entry field for simulators. |

### Riverpod 3 notes

Riverpod 3 dropped some v2 APIs the team may be used to. In this codebase:

- `StateProvider` / `StateNotifierProvider` / `ChangeNotifierProvider` are gone.
  Use `Notifier` + `NotifierProvider`, or `AsyncNotifier` for async state.
- `FamilyNotifier` and `arg` do not exist without codegen. Scope by watching
  another provider instead — `ScannerController` watches `selectedEventProvider`
  and resets when the selection changes.
- `Override` is not exported; in tests just write
  `overrides: [someProvider.overrideWithValue(x)]` and let inference type it.

---

## Structure

Feature-first. Anything used by two or more features moves up into `core/`
(infrastructure) or `shared/` (UI).

```
lib/
├── main.dart                  # entry point, delegates to bootstrap()
├── bootstrap.dart             # env load, error handlers, runApp
├── app.dart                   # MaterialApp.router + startup-failure fallback
│
├── core/                      # cross-cutting infrastructure, no UI
│   ├── config/env.dart        # typed access to .env — the ONLY dotenv reader
│   ├── logging/app_logger.dart
│   ├── network/
│   │   ├── api_client.dart    # configured Dio + auth/logging interceptors
│   │   └── api_exception.dart # the only error type repositories throw
│   ├── router/
│   │   ├── app_router.dart    # GoRouter + auth redirect guard
│   │   └── app_routes.dart    # every path & name, one place
│   └── storage/token_storage.dart
│
├── features/                  # one folder per feature, three layers each
│   ├── auth/
│   │   ├── data/              # repositories — talk to the network
│   │   ├── domain/            # models & value types — no Flutter imports
│   │   └── presentation/      # controllers + screens
│   ├── events/
│   └── scanner/
│
└── shared/                    # reusable UI
    ├── screens/               # splash, route-error
    └── widgets/               # AsyncValueView, ...
```

**Dependency rule:** `presentation → domain ← data`, and everything may depend
on `core`. `domain` imports nothing from `data` or `presentation`, and no
feature imports another feature's `data` layer.

### Adding a feature

1. `lib/features/<name>/{data,domain,presentation}/`
2. Model in `domain/`, repository in `data/` taking `Dio` from
   `apiClientProvider`, controller in `presentation/` as a `Notifier`.
3. Add the path and name to `AppRoutes`, then the `GoRoute` in `app_router.dart`.
4. Tests in `test/features/<name>/`.

---

## App flow

```
  splash (/)                 auth status == unknown, restoring token
     │
     ├── no token ──────────▶ login (/login)
     │                            │  signIn() → token → secure storage
     ▼                            ▼
  event selection (/events) ◀─────┘
     │  tap a row → selectedEventProvider + navigate
     ▼
  scanner (/events/:eventId/scan)
```

Navigation is **never** performed by the auth screens. `LoginScreen` only calls
`signIn()`; the router's `redirect` observes `AuthStatus` through
`refreshListenable` and moves the user. That keeps "who may see what" in exactly
one function.

The scanner route carries `:eventId` so it is deep-linkable, while
`selectedEventProvider` holds the full `Event` for in-app state.

### Trying it without a backend

The repositories are stubbed. Credentials: any email containing `@` with a 4+
character password. On the scanner screen, use the manual-entry field:

| Code | Outcome |
|---|---|
| `TCK-1001` | `admitted` |
| `TCK-USED` | `alreadyUsed` |
| `TCK-OTHER` | `wrongEvent` |
| `ABC` (< 6 chars) | `invalid` |

---

## Wiring up the real API

Each repository has the real Dio call written out and commented directly above
its stub, so replacing one is a local change:

- `features/auth/data/auth_repository.dart` → `POST /auth/login`
- `features/events/data/event_repository.dart` → `GET /events`
- `features/scanner/data/ticket_repository.dart` → `POST /events/{id}/check-in`

The client already injects `X-Api-Key` and `Authorization: Bearer <token>`, and
maps every `DioException` to an `ApiException` with a user-safe message, so
controllers only ever `catch (ApiException)`.

---

## Known gaps (deliberate)

These are left for the team rather than guessed at:

- **No design system.** Standard widgets only, `ThemeData(useMaterial3: true)`.
- **No runtime camera-permission prompt.** `mobile_scanner` surfaces a denial
  through `errorBuilder`; a proper pre-permission flow (e.g.
  `permission_handler`) is a product decision.
- **No token refresh.** A 401 maps to `isUnauthorized`, but nothing yet forces
  a sign-out or retries with a refreshed token.
- **`ENABLE_OFFLINE_SCAN` is declared but unimplemented** — offline queueing
  needs a storage and conflict-resolution decision first.
- **No CI workflow, crash reporting, or localisation.**

# BiletFlow mobile check-in app

A Flutter iOS/Android app for the whole BiletFlow platform. It talks to the BiletFlow backend (`/api/v1`) and has every web role in one app:

| Role | Where in the app | What it covers |
| --- | --- | --- |
| Attendee (everyone) | Discover, My tickets, Account | Public catalog and search, event page with ticket types, promo codes and seat holds, checkout (test payment), tickets with an offline QR, orders, cancel/refund requests, notifications, support cases, language, register / verify email / reset password |
| Event Admin (door staff) | Check-in tab (appears when you are assigned to events) | Assigned events, camera + manual QR scan, server-side verdicts, attendee search, totals, undo, activity |
| Organizer | Organize tab | Dashboard and analytics, create/edit/publish/cancel/duplicate events, ticket types, orders and refunds, attendees (CSV copy), staff, campaigns (+QR), audit timeline, paid-sales activation, organizer profile and payout accounts |
| Platform admin | Admin tab | Users and events (suspend/reinstate), orders, payments, activation records, settings, CSV reports |

The look follows the web app (Roboto font, warm borders, orange gradient from the logo). Which tabs appear depends on the signed-in account's roles and event assignments.

## Run against the backend

```sh
cp .env.example .env        # API_BASE_URL=http://localhost:8000, USE_STUB_DATA=false
flutter pub get
flutter run -d chrome --web-port 3000   # 3000 and 5173 are in the backend default CORS_ORIGINS (macOS uses 5000 for AirPlay)
```

Demo accounts (password `demo12345`): `attendee@`, `organizer@`, `eventadmin@`, `admin@` + `biletflow.kz`. On an Android emulator use `API_BASE_URL=http://10.0.2.2:8000`.

Set `USE_STUB_DATA=true` for the old offline door-staff demo (described below). Only the check-in flow exists in demo mode.

Live contract tests (need the backend running): `flutter test test/live --dart-define=LIVE_API=http://localhost:8000`.

## Links and dev networking

- **Deep links:** `biletflow://app/verify-email?token=…`, `/reset-password?token=…`, `/events/<id>?c=<campaign token>`, `/orders/<id>`, `/tickets/<id>`. A link opened while signed out is shown after sign-in. Web-style paths inside the app (e.g. `/events/<id>?c=…`) map to the same pages.
- **Plain http:// to a dev backend:** allowed in Android debug builds and for local-network addresses on iOS; release builds stay https-only. Use `API_BASE_URL=http://10.0.2.2:8000` (Android emulator) or `http://<laptop LAN IP>:8000` (real phone).

## Door-staff demo mode (`USE_STUB_DATA=true`)

The sections below describe the offline demo of the Event Admin flow. It does not authenticate real staff or validate ticket signatures.

## Implemented mobile work

| Requirement | Available now without a backend |
| --- | --- |
| Brand design | White `#FFFFFF`, primary orange `#F05123`, warm orange `#EE6830`; consistent cards, forms, navigation, buttons, readable dark button labels, icons and explicit status text. |
| Staff sign-in / sign-out | Email/password validation, password visibility, autofill, submit progress, duplicate-submit protection, secure demo-session persistence, restored demo identity and session error handling. |
| Password recovery | Validated email form with an explicit notice that no recovery email is sent before backend integration. |
| Assigned events | Search, pull-to-refresh, retry/loading/empty states, Active/Upcoming/Completed/Cancelled filters, event details, dates, venue and permission summary. |
| Protected navigation | Auth redirects and route event-ID validation against the assigned-event list. Unknown event links fail closed. Legacy unscoped attendee links return to event selection. |
| Event workspace | Overview, Scan, Attendees and Activity tabs. Completed/cancelled events remain inspectable with check-in actions disabled. |
| QR scanner | QR-only camera scanning, flashlight and camera controls, lifecycle pause/resume, explicit next-ticket action, haptic result feedback, camera-error/permission guidance and manual code entry for camera-less simulators. |
| Verification outcomes | Admitted, invalid, already used, wrong event, cancelled, refunded, campaign QR rejected, and verification unavailable. Unknown strings never grant entry. |
| Campaign QR rejection | URLs and explicit PROMO/CAMPAIGN demo codes cannot grant admission. No promotional link is opened by the scanner. Real opaque QR classification remains a server responsibility. |
| Shared check-in state | Scanning, manual entry, attendee actions, totals and history use one session store. A duplicate ticket, including an alias of the same ticket, cannot be admitted twice within this app session. |
| Attendee search | Event-scoped search by name, email or ticket identifier, status filters, ticket type, assigned section/row/seat and check-in timestamp. |
| Authorized reversal | Undo appears only where allowed, requires confirmation, restores local ticket eligibility, updates counts and records a reversal. Store-level checks enforce demo event scope and permissions too. |
| Attendance totals | Registered tickets, checked-in attendees, remaining eligible attendees and attendance percentage update immediately. Registered includes all issued demo tickets; attendance and remaining exclude cancelled/refunded tickets. |
| Activity | Read-only, event-scoped, newest-first check-in/reversal records with actor, timestamp and ticket. Filters cover action type and Today/all dates. Seeded used tickets have no fabricated historical audit entry. |
| Connection failure | Explicit demo connection-failure switch. Verification and undo fail without changing admission; manual check-in controls are disabled. This switch simulates a scenario and does not monitor the real network. |
| Localization / accessibility | Kazakh, Russian and English primary workflows, platform localization delegates, scrollable keyboard-safe forms, tooltips, status icons plus labels, live scanner results and enlarged-text layout tests. Event names, attendee names and ticket-type data are left as supplied. |

### Demo scenarios

Open **Autumn Indie Night** for scan/check-in/undo. **Tech Summit — Day 2** allows check-in but denies undo. Completed and cancelled events are read-only. These are fixture permissions; they do not establish real authorization.

| Input in the scanner | Initial outcome |
| --- | --- |
| `BF-1001` or `TCK-1001` | Valid, General, section A / row 3 / seat 12; records a demo check-in |
| `BF-1002` | Valid VIP; records a demo check-in |
| `BF-1003` or `TCK-USED` | Already used, with timestamp |
| `BF-1004` or `TCK-CANCELLED` | Cancelled |
| `BF-1005` or `TCK-REFUNDED` | Refunded |
| `TCK-OTHER` or `evt-002:BF-1001` while in event 001 | Wrong event |
| `PROMO-DEMO`, `CAMPAIGN-123`, or any URL | Cannot grant admission |
| Any unknown code | Invalid |

Each event has five separate fixture tickets. Short `BF-1001` identifiers are intentionally event-relative in the demo; real ticket QR payloads must identify a unique, server-issued ticket. After an admission, both scanner and attendee list report it as checked in. Undo makes it eligible again. Go to Overview and enable **Simulate connection failure** to test failure without admitting anyone.

## Backend integration still required

The following are proposed contract responsibilities, not claims that endpoints exist. Agree names, schemas, status codes and permission semantics with the backend team before replacing adapters.

1. **Real authentication and account recovery (4.1, 4.8).** Replace simulated credential exchange and demo identity restoration with login/current-user/logout endpoints, access-token expiry/refresh/revocation, verified Event Admin roles, invited staff and real password-reset delivery. Enforce assignment/role authorization on every endpoint. Client checks alone cannot protect data. Clear all user-specific providers when real account sessions change.
2. **Assigned events and permissions (4.8).** Fetch only authorized events, their lifecycle/check-in window, venue/timezone and independent check-in/reversal permissions. Refresh revoked assignments and suspended/cancelled event status. Replace hardcoded fixture permission rules.
3. **Authoritative ticket verification (4.7, 4.8, 4.14).** Submit the raw admission QR payload and selected event ID. The server verifies authenticity/signature, token purpose, event, ticket status and staff assignment. Reject campaign tokens at the admission endpoint even if they are opaque and cannot be recognized by the client. Return canonical ticket ID, holder, type, seating, outcome and server timestamp.
4. **Atomic check-in and reversal (4.8, UC4).** The server must atomically admit once across multiple devices, provide idempotency/retry behavior, enforce reversal permission and maintain check-in IDs/versions. A local store cannot prevent two devices from admitting the same ticket. A timeout is ambiguous: reconcile server state rather than assuming failure means no mutation. Re-check cancelled/refunded status at the mutation, not only at search time.
5. **Attendee search, counts and central synchronization (4.8).** Replace fixture filtering with authorized, paginated event search and status filters. Fetch canonical totals and refresh/poll them and ticket state after mutations, app resume and conflicts. Add loading/error/retry UI around those real asynchronous reads and mutations. No offline admission queue is implemented.
6. **Durable audit data (4.8, 4.16).** Store server-side, immutable check-in/reversal records with actor, event, ticket, timestamp and reason as agreed. Retrieve authorized, paginated history. The local activity view is a demo of the operational trail, not a durable or complete organizer audit log.
7. **Transport and error integration (7).** Use HTTPS and bearer-token authorization; the bundled API key is not an authorization boundary. Map expired session, denied assignment, invalid QR, duplicate admission, cancellation, refund, timeout and server failure into the existing UI states. Remove demo fixtures/scenario controls from the connected release, with an explicit environment switch that fails closed if configuration is incomplete.
8. **Integration verification.** Test two-device races, retry after an ambiguous timeout, expired/revoked tokens, assignment revocation, refunded/cancelled tickets, opaque campaign QR codes, server clock/timezone, pagination and a representative attendee list size. Check the two-second online-verification target using the real endpoint and venue connectivity.

### Work outside this native app

SRS section 8 excludes native attendee and organizer mobile apps. Registration/purchase checkout, event authoring, ticket issuance/PDF printing, promo creation, payouts/refunds, organizer revenue analytics, event duplication, platform moderation and calendar export belong to the web/backend deliverables. Support cases in section 4.13 are scoped to attendees, organizers and authorized support staff; a support inbox is not added to this Event Admin app without a defined mobile role/permission contract. The app does display assigned seating on tickets, but seat selection is an attendee checkout feature. Offline synchronization is explicitly deferred by 4.8.

## Validation and remaining device checks

```sh
flutter analyze
flutter test
```

Tests cover sign-in/session routing, event selection, every demo verification outcome, unknown/campaign-code rejection, duplicate admission across aliases, event isolation, reversal permissions, connection failure, shared workspace counts/history, manual scanning without a camera, unassigned deep links and enlarged-text localized sign-in layouts. Legacy attendee tests are under `test/`, not production application code.

The iOS simulator build and launch succeeded on iPhone 17 Pro (iOS 26.5). The earlier signing failure (`resource fork, Finder information, or similar detritus not allowed`) was caused by Desktop/file-provider metadata on the generated Flutter framework. On this machine, the generated `build` directory now links to `/Users/umidaturmaganbet/Library/Caches/BiletFlow/swe-biletflow-mobile-app-build`; moving the generated artifacts to that cache and clearing their metadata resolved signing. The build symlink is ignored by Git. No Xcode signing settings or Flutter SDK internals were changed. If `flutter clean` removes the link and this Desktop-specific issue recurs, recreate a build-directory link to a local cache before running again.

Still verify on physical iOS and Android devices: first camera-permission grant/denial, returning from system settings, torch/camera switching, scanning digital and grayscale printed tickets, vibration, background/foreground transitions and secure-storage behavior. Android packaging and physical-device checks have not been run in this environment. Password recovery email, real security, server persistence and central synchronization remain unavailable until the backend is connected.

## Code map

- [Theme and palette](lib/core/design/app_theme.dart)
- [Interface translations](lib/core/l10n/app_strings.dart)
- [Routing and auth guards](lib/core/router/app_router.dart)
- [Shared demo admission store](lib/features/check_in/data/demo_admission_store.dart)
- [Ticket/scan result models](lib/features/check_in/domain/admission_ticket.dart)
- [Event workspace](lib/features/events/presentation/event_workspace.dart)
- [Event attendee list](lib/features/events/presentation/event_attendees.dart)
- [Scanner controller](lib/features/scanner/presentation/scanner_controller.dart)
- [Verification repository interface](lib/features/scanner/data/ticket_repository.dart)
- [Existing API client](lib/core/network/api_client.dart)
- [Secure session storage](lib/core/storage/token_storage.dart)


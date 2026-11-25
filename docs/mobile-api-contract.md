# BiletFlow Mobile App — API Contract (Draft v0.1)

What the Event Admin mobile app needs from the backend (SRS §4.8). This is a
**proposal**: rename paths or fields if it suits the backend, just tell the
mobile team so both sides match.

## Conventions

- **Base URL:** one per environment, e.g. `https://api.dev.biletflow.example.com`.
- **Format:** JSON request and response bodies; field names in `snake_case`.
- **Dates:** ISO 8601 with timezone, e.g. `2026-11-25T19:42:00Z`.
- **Auth:** every request except login sends `Authorization: Bearer <access_token>`.
- **Errors:** any non-2xx response has a body of `{ "message": "Human-readable reason" }`.
  The app shows this message to staff, so keep it short and safe to display.

| Status | Meaning for the app |
|---|---|
| `401` | Token missing or expired. The app signs the user out. |
| `403` | Signed in, but not allowed (not assigned to this event, or no undo permission). |
| `404` | Event or ticket not found. |
| `409` | Conflict, e.g. undoing a ticket that is not checked in. |
| `5xx` | Server problem. The app says so and lets staff retry. |

---

## 1. Sign in

`POST /auth/login`

```json
{ "email": "staff@example.com", "password": "secret" }
```

**200**

```json
{
  "access_token": "eyJhbGciOi...",
  "user": { "id": "usr_123", "email": "staff@example.com", "name": "Aruzhan S." }
}
```

- `401` for wrong email or password.
- Any user may sign in; the events list (§4) decides what they can scan.

## 2. Current user

`GET /auth/me` → **200** with the same `user` object as login.

Used when the app reopens with a saved token. `401` if the token is no longer valid.

## 3. Sign out

`POST /auth/logout` → **204**. Revokes the token server-side.

## 4. Assigned events

`GET /events`

Returns **only events the signed-in user is assigned to as Event Admin**.

**200**

```json
[
  {
    "id": "evt_001",
    "name": "Autumn Indie Night",
    "venue": "Hall A",
    "address": "12 Abay Ave, Almaty",
    "starts_at": "2026-11-25T19:00:00+05:00",
    "phase": "active",
    "tickets_issued": 480,
    "tickets_checked_in": 112,
    "can_check_in": true,
    "can_undo": true
  }
]
```

- `phase`: `upcoming` | `active` | `completed` | `cancelled`.
- `can_check_in`: whether scanning is open for this event.
- `can_undo`: whether this user may reverse check-ins (SRS: "undo where authorized").

## 5. Verify and check in a ticket

`POST /events/{event_id}/check-in`

```json
{ "code": "<raw text read from the QR code>" }
```

The app sends the QR content **exactly as scanned** and makes no decisions itself.

**200** (always 200 when the server reached a verdict, including rejections)

```json
{
  "outcome": "admitted",
  "message": "Checked in.",
  "ticket_id": "tkt_9f3a",
  "holder_name": "Aigerim Sadykova",
  "ticket_type": "General",
  "seat": "A / 3 / 12",
  "checked_in_at": "2026-11-25T19:42:00Z"
}
```

| `outcome` | When | Admit? |
|---|---|---|
| `admitted` | Valid ticket for this event; check-in recorded now. | ✅ |
| `alreadyUsed` | Valid, but already checked in. `checked_in_at` = the earlier time. | ❌ |
| `invalid` | Unknown code, or QR signature fails. | ❌ |
| `wrongEvent` | Genuine ticket for a different event. | ❌ |
| `cancelled` | Ticket was cancelled. | ❌ |
| `refunded` | Ticket was refunded. | ❌ |
| `campaign` | Code is a Campaign/promo QR, not a ticket. | ❌ |

**Required server behaviour**

- **Atomic:** two devices scanning the same ticket at once → exactly one `admitted`,
  the other `alreadyUsed`.
- **Campaign QR codes must never admit** (SRS §4.14), whatever the app sends.
- **Tamper-resistant:** a guessed or edited code must return `invalid`.
- **Fast:** normally responds within 2 seconds (SRS §7).
- Fields other than `outcome` and `message` may be `null` when unknown.
- Every check-in is recorded in the audit log with the acting user.

## 6. Undo a check-in

`POST /events/{event_id}/check-ins/{ticket_id}/undo`

**200** → the updated attendee (same shape as one item in §7).

- `403` if the user is not allowed to undo for this event.
- `409` if the ticket is not currently checked in.
- Recorded in the audit log as a reversal.

## 7. Search attendees

`GET /events/{event_id}/attendees?q=<text>`

`q` matches attendee name, email, or ticket ID (case-insensitive). Without `q`,
returns everyone for the event (paginate if large: `?page=1&page_size=50`).

**200**

```json
[
  {
    "ticket_id": "tkt_9f3a",
    "name": "Aigerim Sadykova",
    "email": "aigerim@example.com",
    "ticket_type": "General",
    "seat": "A / 3 / 12",
    "status": "valid",
    "checked_in_at": null
  }
]
```

- `status`: `valid` | `cancelled` | `refunded`.
- `checked_in_at`: `null` if not checked in.
- Staff can check someone in from this list; the app does it by calling §5 with
  that attendee's ticket code.

## 8. Event totals

`GET /events/{event_id}/stats`

```json
{ "tickets_issued": 480, "tickets_checked_in": 113 }
```

Polled while the event screen is open, so it should be cheap.

## 9. Check-in activity

`GET /events/{event_id}/check-ins?limit=50`

Most recent first.

```json
[
  {
    "ticket_id": "tkt_9f3a",
    "name": "Aigerim Sadykova",
    "actor": "Aruzhan S.",
    "at": "2026-11-25T19:42:00Z",
    "reversed": false
  }
]
```

`reversed: true` marks an undo.

---

## Open questions for the backend team

1. **QR content:** what string is inside a ticket QR? (A signed token is ideal;
   the printed PDF and the digital ticket must contain the same one.)
2. **Manual check-in:** in §7, should the app send the ticket's QR code to §5, or
   should there be a separate check-in-by-`ticket_id` endpoint?
3. **Undo rule:** who gets `can_undo`? Only the organizer, or chosen staff too?
4. **Deployment:** when will a dev URL be available, and is it `https://`?
5. **CORS:** please allow the web origin used for testing the app in Chrome.
6. **Token lifetime:** how long does an `access_token` last? Is there a refresh token?

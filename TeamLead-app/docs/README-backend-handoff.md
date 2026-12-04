# FieldForce Team Lead — Backend handoff

**Status:** Proposed `/api/v1` contract for frontend integration. Confirm payloads, policies and ownership against the shared backend's OpenAPI specification before wiring the app. The Android debug APK is a frontend demo. It accepts a fake Team Lead ID, allows a blank test password, captures a real camera preview and simulates face results. It uses sample team data and device-local shift and visit records. It has no API client, server-side authentication, uploads, push delivery or payroll integration. The distributed debug APK will need to be rebuilt after integration.

**Scope:** Team Lead mobile screens, their upstream dependencies on the Market Executive and Admin workflows, and production integration requirements. The proposed stack in the SRS is FastAPI, PostgreSQL and private image storage. Reuse the shared backend and existing routes where available. Do not create a separate identity or attendance system for Team Leads.

## 1. API conventions

| Item | Proposed contract |
| --- | --- |
| Base URL | HTTPS environment URL ending in `/api/v1`. All paths below are relative to it. |
| Authentication | Bearer access token except login, pre-login face completion, refresh and password recovery. Pre-login face completion uses an expiring challenge credential. Derive user, role, organization and team scope on the server. |
| Body and response | JSON with `snake_case` fields. Multipart for live face evidence and visit photos. A successful single record returns its fields, and list responses return `items`, `next_cursor` and any summary fields stated below. Null indicates unavailable data. |
| Identifiers | Stable opaque IDs for resources. Keep human-facing codes such as `TL-2041` and `FV-2290` separate from primary IDs. |
| Time and reporting | RFC 3339 UTC timestamps for events. Return an IANA reporting time zone and local `work_date`. Date filters `from` and `to` are inclusive local dates. Monthly screens use `period=YYYY-MM`. Calculate worked time and the reporting date for overnight shifts on the server. |
| Lists | `cursor` and `limit` with stable ordering and bounded page size. Filters and counts respect the same authorization scope. |
| Units | Money in integer minor units with `currency` (for example, INR paise). Distance and accuracy in metres. Duration in seconds. Return numbers for targets and achievement so Flutter can format them. |
| Mobile writes | `Idempotency-Key` for attendance, visit creation, photo upload, visit submit, review decisions and payroll verification. The same key and payload return the prior result. Reusing a key with a different payload returns a conflict. Derive ownership from the authenticated actor. |
| Concurrent changes | Return a `version` on visits and monthly performance snapshots. Require the version on review, edit, resubmit and recommendation writes. Reject stale versions with `409` and let the client refresh. |

## 2. Identity, face verification and profile

| Method and path | Request | Response or behavior |
| --- | --- | --- |
| `POST /auth/login` | `team_lead_code`, `password`, and an installation ID if device registration is enabled | Validate credentials and active Team Lead role. Return a short-lived `challenge_id`, scoped challenge token, expiry and approved capture instructions. Issue an app session only after successful face verification. |
| `POST /auth/face/verify` | Multipart `challenge_id` and live capture or an approved provider transaction reference | Validate liveness, identity match and any required registered-device policy. On success return access and refresh tokens, expiries and profile. On failure return a retryable or blocked outcome without issuing a session. |
| `POST /auth/refresh` | `refresh_token` | Rotate the refresh token and return a new access token. Define revoked or expired session behavior. |
| `POST /auth/logout` | Current session or refresh token, as defined by the backend | Revoke the session. Flutter clears local credentials and stops foreground tracking. Sign-out leaves attendance state intact, so the lead can recover an open shift after sign-in. |
| `GET /auth/me` | Current session | `user_id`, `team_lead_code`, `display_name`, `role`, authorized `team_ids`, team names and headcounts, territory, masked mobile, permissions and reporting time zone. |
| `POST /auth/forgot-password`, `POST /auth/reset-password` | Login identifier, then a reset token/code and new password | Recovery flow from the shared SRS. Keep the first response generic. Issue reset tokens through the approved identity channel. |
| `POST /auth/change-password` | Current and new passwords, if the prototype profile action is restored | Shared identity-service action. Define session revocation after a change. |
| `POST /face/challenges` | Authenticated `purpose=attendance_check_in` or `attendance_check_out`, plus `shift_id` for checkout | Return a fresh expiring challenge and liveness instructions. Bind it to user, session/device, purpose and checkout shift. |
| `POST /face/enrollment/initiate`, `POST /face/enrollment/complete` | Authorized HR/Admin or trusted enrollment flow | Required upstream to provision an enrolled face for each real Team Lead. Store a protected template or provider reference, and audit replacement and revocation. |

The identity team owns credential issuance, password rules, account activation, device registration and provider selection. The demo `Match` button and client-side flags such as `demoMatch` are never evidence for production. Keep enrollment images, provider scores and biometric templates out of general profile, report and employee APIs.

## 3. Team Lead attendance and live GPS

| Method and path | Request | Response or behavior |
| --- | --- | --- |
| `GET /attendance/active` | Current user | `shift` or null, `tracking_session_id` when applicable, and tracking policy. Load after login and resume so the app recovers a shift across restarts and devices. |
| `POST /attendance/check-in/face` | Multipart `metadata` with `challenge_id` and fresh `location`, plus live capture or provider reference | Verify face and location, then create one open shift. Return the saved shift and authorized tracking session. |
| `POST /attendance/check-out/face` | Same format with a new checkout challenge and `shift_id` | Verify face and location, close the active shift, calculate duration, and stop tracking. A failure leaves the shift open. |
| `GET /attendance/my-history` | `from`, `to`, `cursor`, `limit`. Omit dates for All history. | Own shifts ordered newest first. A `summary` returns completed shift count and worked duration across the selected range, independent of pagination. Return open shifts separately or mark them `open`. |
| `POST /tracking/location` | `tracking_session_id` and `points[]` with a unique `client_event_id`, location fields and optional sequence | Accept batches from the active session. Return accepted, duplicate and rejected point IDs with reason codes. Deduplicate and keep latest position ordered by capture time. For queued delivery, enforce capture within the authorized window and the approved late-arrival policy. |
| `GET /tracking/live` | `team_id` | Authorized, on-duty employee markers with employee ID, permitted area or coordinates, accuracy, capture time, last-update time and freshness status. Return visibility reasons such as off duty, leave, unavailable or stale. Flutter can poll initially. Agree on cadence and stale thresholds. |
| `GET /tracking/history/{employee_id}` | Date/time filters and cursor | SRS extension for a future route-history view, subject to explicit policy and permission. Current Team Map needs latest points only. |
| `GET /attendance/verification-status`, `POST /attendance/exception-requests` | Own verification history, or authorized request with work date, action and reason | SRS exception workflow for failed or unavailable verification. HR/Admin reviews with an audit record. Requires separate UI integration. |

The SRS also lists `POST /tracking/start` and `POST /tracking/stop`. Prefer starting and stopping the tracking session in the same transaction as attendance. If the shared backend exposes separate routes, bind them to the verified shift and make them idempotent. They must never extend tracking beyond the authorized shift. The current Flutter app tracks only while signed in and in the foreground. Use the configured schedule and disclosure policy. The prototype map text lists Mon–Sat, 09:00–19:00 as an example, so confirm which schedule applies per team and time zone.

Example `metadata` JSON part for checkout. The live provider result or media goes in a companion multipart part as agreed with the provider.

```json
{
  "shift_id": "shift_01",
  "challenge_id": "face_checkout_01",
  "location": {
    "latitude": 17.4968,
    "longitude": 78.3614,
    "accuracy_m": 8.0,
    "captured_at": "2026-12-02T13:09:52Z"
  }
}
```

Shared location fields are `latitude`, `longitude`, `accuracy_m`, `captured_at`. The server also records `received_at`. Validate coordinate bounds, GPS freshness, future clock skew and the organization's accuracy policy. The current UI accepts a fix within two minutes. Confirm the production window and keep client and server settings aligned. A shift response includes ID, actor, status, local work date, check-in/out server timestamps, permitted evidence or verification summaries, and `worked_seconds`. Use a database constraint to enforce a single open shift per employee. Consume a successful face challenge and commit the attendance write atomically, with idempotent replay of an already committed request.

## 4. Dashboard, team and attendance history

| Method and path | Request | Response or behavior |
| --- | --- | --- |
| `GET /dashboard/team-lead` | Optional `team_id` and `date` | Display date and time zone, team headcount, present/late/leave/absent counts, scheduled vs completed visits, pending review and warning counts, target progress, open payroll recommendation count, and attention items with linked record IDs. |
| `GET /teams/{id}/members` | `date`, optional `attendance_status`, cursor | Assigned employee IDs and codes, names, role, status, check-in time, visit counts, area and permission-filtered latest update. Return headcount and status totals. The UI's Not in filter includes leave and absent. |
| `GET /employees/{id}` | Optional date context | Employee detail header, role, territory and attendance summary with permitted verification status and latest location. Compose visit summary and target progress from the shared visit and performance services. |
| `GET /attendance/team` | `team_id`, optional `employee_id`, `from`, `to`, cursor | Employee attendance history. Return status, work date, check-in/out, worked time, late or early indicators, and verification status when authorized. Use scheduled workdays, holidays, leave and approved exceptions when computing status. |

Return explicit missing or stale location state. Once a shift or allowed time window closes, omit its coordinates from the live map response. Validate current assignments and any permitted historical access at the record level. A lead must be unable to fetch an out-of-team employee, their visits, photos or history by guessing an ID.

## 5. Field visits, evidence and decisions

Both Market Executives and Team Leads can submit their own visits. The Team Lead screen captures a selfie, location, customer/outlet, purpose and notes. It does not run a separate face match for a visit. Use a server-controlled purpose enum with `order_booking`, `follow_up`, `collections`, `new_outlet` and `other`.

| Method and path | Request | Response or behavior |
| --- | --- | --- |
| `POST /visits` | `client_visit_id`, `outlet_id` or `outlet_name`, `purpose`, `description`, location, `started_at` and optional shift ID where available | Create a draft owned by the caller. Return visit ID/code, version and routing hints. Accept free-text outlets for the current Flutter flow. Require a canonical outlet or reviewed coordinates before computing a distance mismatch. |
| `POST /visits/{id}/photos` | Multipart file, `kind` (`selfie`, `shop_front`, `invoice`, etc.), `captured_at` and evidence location when applicable | Authorize submission ownership and validate files. Return `evidence_id`, kind and processing state. Require a stored selfie for Team Lead visits before submission. |
| `GET /visits/{id}/photos/{photo_id}/access` | Authorized owner or reviewer | Return an expiring download URL and expiry. Check record scope on every URL issuance. The app refreshes an expired URL on demand. |
| `PUT /visits/{id}` | Updated draft or correction fields and expected version | Allow updates by the author in draft or correction state. Preserve prior submitted revisions and relevant evidence. |
| `POST /visits/{id}/submit` | Expected version and evidence IDs if the server requires a manifest | Validate required evidence, record server submission time, route to the authorized reviewer and transition draft or correction to pending. Return submitted record and version. |
| `GET /visits` | `scope=mine` or `scope=team`, optional team, employee, status and date range | My visits, an employee's visit summaries and review history for approved, correction, rejected and escalated visits. Return counts per review status where needed. |
| `GET /visits/{id}` | Authorized caller | Visit and employee details, time and GPS evidence, distance to outlet when calculable, mismatch reasons, evidence IDs and timestamps, current status and version, allowed actions and immutable audit events. |
| `GET /approvals/pending` | Team, employee and date filters, cursor | Assigned pending visits with counts, photo counts and warning flags. |
| `POST /approvals/{id}/approve` | `expected_version` | Only eligible, unflagged pending visits. Return updated visit, audit event and eligibility outcome. |
| `POST /approvals/{id}/request-correction` | `expected_version`, `reason_code`, `notes` | Send the record back to the author. Allow resubmission into the review queue. |
| `POST /approvals/{id}/reject` | Same decision fields | Mark rejected and exclude it from targets. The current design does not allow the author to resubmit a rejected visit. |
| `POST /approvals/{id}/escalate` | Same decision fields | Route a flagged pending visit to Admin. Return the escalation reference. Admin resolution takes place outside this app and should appear in visit history. |

For the current UI, checkout and field visits both capture fresh GPS, while check-in and checkout also require independent face verification. The team should decide whether an active shift is mandatory to submit a lead visit. The prototype allows visits without an active shift. Never let callers approve their own visits. Route a lead's own visit to Admin or the configured supervisor.

Supported review reasons should map to stable backend codes rather than display strings.

| Action | Reason codes |
| --- | --- |
| Correction | `photo_unclear`, `photo_missing`, `details_incorrect`, `other` |
| Rejection | `outside_assigned_area`, `duplicate_visit`, `unverifiable_visit`, `other` |
| Escalation | `location_mismatch`, `suspicious_photo`, `disputed_decision`, `other` |

Use `draft → pending → approved / correction / rejected / escalated`. A corrected revision can return to `pending`. An eligible approval affects targets once, even if a decision is retried. Store the actor, timestamp, previous/new status, reason, notes and immutable revision references for audit events. Do not count visits while pending, in correction, rejected or escalated. Compute outlet distance and geofence flags on the backend from valid coordinates and configured rules. Record unknown distance when an outlet has no verified coordinates. Include `allowed_actions` so both UI button states and server checks reflect the current policy.

## 6. Targets, performance and payroll recommendations

| Method and path | Request | Response or behavior |
| --- | --- | --- |
| `GET /targets/achievement` | `team_id`, `period`, optional `employee_id` | Actual, assigned target, remaining, achievement percentage, unit and period dates for sales, eligible field visits, new outlets and collections. Support team totals and per-employee breakdowns. |
| `GET /reports/performance` | `team_id`, `period`, cursor | Monthly employee list with sales achievement, verification state, recommendation status and team totals submitted/required. Return a stable recommendation record ID when available. |
| `GET /employees/{id}/performance` | `period` | Employee snapshot with attendance and paid/scheduled days, target metrics, approved/countable and rejected/excluded visits, and current recommendation if submitted. Return a `snapshot_version` for the write below. |
| `POST /payroll/{id}/verify` | `choice`, `remarks`, `snapshot_version` | Store one lead recommendation per employee/payroll period. Return ID, choice, remarks, reviewer, submission time and status. Reject a stale snapshot or duplicate recommendation without rewriting history. |

Use `calculated`, `changed` or `hold` for the recommendation choice. Require trimmed remarks for change or hold. The current UI caps remarks at 500 characters. A changed recommendation currently records remarks only. Admin owns payroll calculation, overrides, approval and payment. The Team Lead response should exclude salary statements, banking details and disbursement controls. Derive metrics from eligible approvals and versioned rules on the server. Use the actual reporting period in the API and replace the prototype's fixed month labels in Flutter.

## 7. Notifications, errors and mobile behavior

- Emit visit outcomes and correction requests to the author, escalate flagged visits to authorized Admin staff, and notify the lead when Admin resolves an escalation. Support pending-review and payroll workflow notifications where configured. Persist events with the state change and retry delivery independently, so a push failure does not undo the action. If an inbox or FCM support is included, expose `GET /notifications`, `PATCH /notifications/{id}` (read state), and device token registration/removal under `/notifications/devices`. Push payloads should contain generic text and scoped record IDs, without precise locations or face data.
- Use predictable error codes. Examples include `FACE_NOT_MATCHED`, `LIVENESS_FAILED`, `CHALLENGE_EXPIRED`, `LOCATION_STALE`, `ACTIVE_SHIFT_EXISTS`, `NO_ACTIVE_SHIFT`, `VISIT_NOT_REVIEWABLE` and `VERSION_CONFLICT`. Suggested HTTP status mapping is `401` expired/invalid session, `403` denied action, `404` missing or concealed out-of-scope record, `409` conflicting state, `422` validation or verification failure, `429` rate limit and `503` temporary service failure.
- Return `error.code`, safe `error.message`, optional `error.field_errors`, optional `error.retryable` and `request_id`. Example `409`: `{"error":{"code":"VERSION_CONFLICT","message":"Reload the visit and try again.","retryable":false},"request_id":"req_01"}`.
- On a timeout, retry eligible requests with the same idempotency key or reload server state. Never show attendance as saved before the server confirms. If staging supports offline visits or tracking, use an encrypted queue and resume uploads after reconnection. Keep an offline draft clearly pending. Online verification is required for normal attendance. An exception requires separate authorized review.
- Use secure token storage on Android. Remove the demo identity and Match/No match controls from production builds. Inject environment base URLs and keep service credentials on the server. Add `android.permission.INTERNET` to the app's **main** manifest for Android release networking, since the current main manifest declares camera and location only. If the web runner is integrated, configure approved origins and HTTPS. Keep camera and location permission prompts tied to their user-facing flows.

## 8. Backend delivery and acceptance

| Area | Handoff requirement |
| --- | --- |
| API documentation | Share the OpenAPI definition, staging HTTPS base URL, allowed frontend origins, auth flow, error catalog, version and filter rules, and sample request/response data for each group. |
| Test access | Provide a staging lead with an authorized enrolled test identity, two in-scope employees and one out-of-scope employee. Seed attendance, visits in every review state, and one open monthly performance period. Share credentials through the approved channel. |
| Operational dependencies | Configure face provider and device policy, private photo storage, outlet coordinates/geofence rules, work schedules and time zone, the approved lookback/retention settings, reviewer routing and notification delivery. Define accepted image formats and upload limits. |
| Data integrity | Use durable tables for identities and effective-dated team assignments, face challenges and verification references, shifts and GPS points, versioned visit/evidence/review records, target/performance snapshots, recommendations and notification events. Use transactional uniqueness and indexes for active shifts, point IDs, decisions and recommendation period keys. |
| Privacy and security | Enforce scoped access centrally. Rate-limit auth, verification and uploads. Encrypt sensitive data in transit and at rest, use short-lived signed media URLs and agree on separate retention and deletion policies for selfies, biometric references, GPS points and audit trails. Exclude passwords, tokens, biometric data, raw selfies and exact GPS from application logs. Obtain organizational approval for face and location policies before rollout. |
| Acceptance tests | Cover successful login and face mismatch, duplicate check-in, checkout with a reused check-in challenge, GPS permission/freshness errors, no off-duty location exposure, denied cross-team read/photo/write, interrupted and retried visit uploads, correction and resubmit, flagged escalation, concurrent review, counted-once target updates, and recommendation remarks and stale snapshot handling. |

**Decisions to confirm in kickoff:** credential and device policy, biometric provider and challenge format, mandatory shift rule for visits, lead visit reviewer, GPS cadence/freshness/accuracy and permitted hours, attendance exception ownership, target eligibility rules, and monthly snapshot and notification behavior.

**Frontend integration map:** `lib/auth.dart` and `lib/face_camera.dart` → identity and capture. `lib/field_work.dart` and `lib/field_work_data.dart` → attendance, tracking and own visits. `lib/overview.dart` → dashboard, team, map, employee detail and profile. `lib/reviews.dart` → review and evidence. `lib/performance.dart` → targets and recommendations. Replace mock state in `lib/models.dart` with typed server models and repository calls. Do not import device-local demo records into staging or production.

**Reference inputs:** The 23-screen [Team Lead prototype PDF](Prototype-of-team-lead-app.pdf), the current Flutter project with added Team Lead field work, and the Market Executive Tracking & BDE SRS/PRD shared with the project team, especially sections 5, 8, 11, 12 and 20.

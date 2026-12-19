# Employee App API Integration Status

Branch: `feature/attendance-verification`

## Connected in the Flutter employee app

- Employee login: `POST /api/v1/auth/login`; employee JWT is stored in secure storage.
- Employee profile: `GET /api/v1/employees/me`.
- Employee visit history: `GET /api/v1/visit-history/me`, including resolved customer/retailer names and evidence counts.
- Customer and retailer directories: `GET /api/v1/customers` and `GET /api/v1/retailers`.
- Visit creation: `POST /api/v1/visits`.
- Visit editing: `PATCH /api/v1/visits/{visit_id}`.
- Visit evidence: `POST /api/v1/visits/{visit_id}/evidence` (multipart upload).
- Visit submission/resubmission: `POST /api/v1/visits/{visit_id}/submit`.
- Attendance history: `GET /api/v1/attendance/my-history`.
- Employee targets and progress: `GET /api/v1/targets/my` and `GET /api/v1/performance/me`.
- Dashboard visit count and target achievement use API-backed data.
- Logout clears the token, profile cache, visit cache, and attendance cache.

## Deliberately unavailable / backend work still required

- **Check-in and check-out:** the backend face verification provider is not configured. The app must continue to block attendance writes; a camera capture is not biometric verification.
- **Salary statements:** connected to `GET /api/v1/payroll/me/statements`; the screen displays only the authenticated employee's approved and paid records, with earnings, deductions and net pay. No sample salary values are generated.
- **Visit order value:** the current `VisitCreate` / `VisitUpdate` schemas do not accept order value. The employee form does not submit or pretend to save it.
- **Visit approval timeline and photo display:** the history API returns evidence counts, but a complete approval timeline and image viewer still need dedicated client-side retrieval/rendering.
- **GPS background collection:** server endpoints exist, but automatic background scheduling, consent UX, platform permissions, and device lifecycle handling require local device testing and platform configuration.
- **Production evidence storage:** the current backend evidence router stores files on the API server filesystem. Production deployment should use durable private object storage and retention controls.

## Local verification required

From `Employee-app/` run:

```powershell
flutter pub get
flutter analyze
flutter run -d chrome
```

Test login, profile loading, customer/retailer loading, saving a draft, submitting a visit with a photo, visit refresh, attendance history, target progress, and logout. Also test camera and GPS on a supported physical device; browser testing does not validate Android/iOS permissions or background behavior.


## Payroll update

The salary screen now reads paid statements from the backend. It does not allow employees to edit payroll data or view another employee's statement. Verify empty state, populated statement, and cross-account privacy during QA.

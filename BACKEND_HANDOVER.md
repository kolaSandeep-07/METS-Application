# FieldForce: backend handover

FieldForce is the employee app (Flutter, Android first) of the Marketing Executive Tracking System. All 11 screens work, but with sample data: **the app does not call any server yet.**

We need three things from the backend team:

1. A test server address (HTTPS) and a test login.
2. The API documentation (FastAPI's `/docs` page).
3. Answers to the [questions](#questions-for-the-backend-team) below.

The field names in this document are our guesses. If yours are different, tell us and we will change the app.

## Data the app reads

The app already has code to read the JSON below. Every field is required unless marked optional.

- Send whole numbers for money, in rupees: `12500`, not `12500.0` or `"12500"`.
- Send times in UTC with a `Z`: `2026-12-03T03:52:00Z`. The app converts them to local time.
- Send dates without a time: `2026-12-03`.

### Employee

Used on Home, Profile and the face check.

```json
{
  "employee_id": "BDE-10427",
  "name": "Ravi Kumar",
  "role": "Market Executive",
  "mobile": "+91 98XXX XX210",
  "joined": "12 Mar 2025",
  "team_lead": "Priya Sharma",
  "territory": "Hyderabad West",
  "shift_start": "9:30 AM",
  "shift_end": "6:30 PM"
}
```

### Visit

Used on Home, Visits and Visit detail.

```json
{
  "id": "FV-2291",
  "outlet_name": "Sri Sai Traders",
  "area": "Kukatpally",
  "outlet_type": "Retailer",
  "status": "correction",
  "time_label": "Today 11:05 AM",
  "location": "KPHB Colony, Kukatpally",
  "purpose": "Order booking",
  "contact_person": "Mr. Srinivas",
  "notes": "Will reorder next week.",
  "team_lead_comment": "Please add a shop-front photo.",
  "photos": ["Shelf display", "Counter"],
  "order_value": 12500,
  "history": [
    {
      "title": "Correction requested",
      "by": "Priya Sharma",
      "time": "Today 12:30 PM",
      "status": "correction",
      "note": null
    }
  ]
}
```

- `status` is `draft`, `pending`, `approved`, `correction` or `rejected`.
- Optional: every field from `location` down, and `status` and `note` inside `history`.
- `history` is newest first.
- **Two fields should change.** `photos` holds only names today, so we need image links. `time_label` and the history `time` are ready-made text, so real timestamps would be better. We will update the app once you confirm the format.

### Attendance day

Used on Home and Attendance.

```json
{
  "date": "2026-12-03",
  "status": "present",
  "check_in": "2026-12-03T03:52:00Z",
  "check_out": null,
  "details": "6 visits · GPS verified"
}
```

- `status` is `present`, `late`, `leave` or `absent`, in lowercase.
- Optional: `check_in`, `check_out` and `details`.
- The Attendance screen also needs the month's total for each status. The app has no code to read those totals yet.

### Target

Used on Performance and Home.

```json
{
  "label": "Sales value",
  "achieved": 310000,
  "goal": 500000,
  "is_money": true,
  "unit": ""
}
```

- Optional: `is_money` and `unit` (for example `days`).
- Performance also shows the number of visits per week, and Home shows today's completed and planned visits. The app has no code to read these yet.

### Payslip

Used on Salary statements.

```json
{
  "month": "2026-11-01",
  "credited_on": "1 Dec",
  "account_ending": "4417",
  "earnings": { "Basic + HRA": 22000, "Target incentive": 4000 },
  "deductions": { "PF": 1800, "Professional tax": 200 },
  "paid_days": 25,
  "working_days": 26
}
```

- The app calculates net pay as earnings minus deductions.
- Send only the last 4 digits of the account number.

## Data the app will send

The app collects all of this today, but the code to send it is not written.

| Action | Data |
|---|---|
| Log in | Employee ID or mobile number, password |
| Face check | Selfie |
| Check in | Selfie, GPS reading |
| Check out | Nothing except the request itself |
| Save or submit a visit | Outlet name, outlet type, purpose, contact person, order value, notes, photos, GPS reading, and whether it is a draft or submitted |

- **GPS reading:** latitude, longitude, accuracy in meters, time, short place name and full address. The address is missing when the phone is offline; the app then uses the coordinates as text.
- **Photos:** up to 1280 pixels wide. A submitted visit has 1 to 5.
- **Drafts** can have no GPS reading and no photos.

## Suggested endpoints

These are only a starting point. Use your own design if you have one.

| Method and path | Purpose |
|---|---|
| `POST /auth/login` | Check the password |
| `POST /auth/face` | Check the selfie, then return the login token |
| `GET /me` | Employee |
| `GET /visits` | The employee's visits |
| `POST /visits` | Create a visit |
| `PUT /visits/{id}` | Edit a draft, or resubmit a correction |
| `GET /attendance?month=2026-12` | Totals and daily log |
| `POST /attendance/check-in` | Check in |
| `POST /attendance/check-out` | Check out |
| `GET /targets?month=2026-12` | Targets and weekly visits |
| `GET /payslips` | Payslips |
| `GET /payslips/{id}/pdf` | Payslip download |

## What the server must decide

The app must not be trusted with these, because a changed app could fake them.

- Whether the password and face are correct. **Today the app accepts any password, and the tester picks the face result.**
- Whether the person is a real one in front of the camera, and whether the phone is registered to the employee. The app shows both checks but does not perform them.
- The official check-in and check-out times, and whether a check-in is late. The app currently counts anything after 9:30 AM as late.
- Visit numbers such as `FV-2291`.
- Who may change a visit. Only a Team Lead approves, and only drafts and corrections can be edited.

## Questions for the backend team

1. How does the app stay logged in: how long does the token last, and how is it renewed?
2. How are photos uploaded: to your API, or straight to AWS S3 with a signed link?
3. What does an error response look like, for example for a wrong password?
4. Where do the outlet types and visit purposes come from? The app has fixed lists: Retailer, Distributor, Wholesaler; and Order booking, Follow-up, New outlet, Collection.
5. Are drafts stored on the server or only on the phone?
6. The design says location is recorded every 5 minutes between check-in and check-out. Is that needed for the first release? The app does not do it yet.
7. The design says check-in works offline and syncs later. Is that needed for the first release? The app does not do it yet.
8. Who provides "Forgot password", "Change password" and the tracking policy text? These buttons only show a message today.

## For whoever connects the app

- `lib/models/`: the JSON reading code (`fromJson`).
- `lib/services/mock_data.dart`: all sample data, to be replaced by server calls.
- `lib/services/visit_store.dart` and `attendance_store.dart`: where visits and check-ins are saved, in memory only.
- `lib/services/device_service.dart`: camera and GPS.
- Add the `INTERNET` permission to `android/app/src/main/AndroidManifest.xml`. Without it, the installed app cannot reach a server.
- On log out, delete the token and clear both stores.

# METS payroll lifecycle — API contract

All paths are mounted under `/api/v1`. Payroll policy is data-driven; no statutory rates, attendance proration, leave deductions, rounding policy beyond currency cents, or incentive thresholds are hard-coded. Configure approved incentive eligibility in each salary structure component.

## Admin workflow
1. `POST /payroll/salary-structures` — create effective-dated components. An incentive component must include `eligibility.metric` and `eligibility.minimum_achievement_percentage`; optional `cap_amount` is enforced.
2. `POST /payroll/salary-assignments` — assign the structure and base salary to an employee for effective dates.
3. `POST /payroll/periods` — create a payroll period.
4. `POST /payroll/periods/{period_id}/calculate` — create immutable draft records. Captures salary, attendance, approved visits and applicable visit targets. Employees without an effective assignment or with invalid component references are returned in `skipped`; no fake amount is generated.
5. `GET /payroll/periods/{period_id}/records` — review calculated records and exceptions.
6. `POST /payroll/periods/{period_id}/approve` — approve only after every generated record has Team Lead verification.
7. `POST /payroll/records/{record_id}/hold` and `DELETE /payroll/records/{record_id}/hold` — place/release a payment hold with a reason.
8. `POST /payroll/records/{record_id}/payment` — record the exact approved net amount and unique payment reference.
9. `POST /payroll/records/{record_id}/reverse` — reverse an existing payment with a reason; original payment remains in the ledger.
10. `GET /payroll/periods/{period_id}/report.csv` — download an Admin-only period export.

## Team Lead workflow
- `GET /payroll/team/pending` — list pending verification records for the Team Lead's assigned active team. The response exposes attendance/performance snapshots only, not salary amounts or deductions.
- `POST /payroll/records/{record_id}/verify` — verify only records belonging to the Team Lead's assigned active team.

## Employee workflow
- `GET /payroll/me/statements` and `GET /payroll/me/statements/{record_id}` — employees can view only their own approved, paid statements.

## Calculation semantics and policy boundaries
- Base salary is the assignment's monthly base amount for the period; no attendance or leave proration is inferred.
- Fixed and percentage components are calculated from the configured component references. Overrides replace configured component values.
- Incentives are applied only when the configured metric's achievement reaches the configured threshold. Current supported incentive metric snapshot is approved visits against employee-assigned visit targets; team targets are captured separately for review and are not divided or double-counted during the payroll period. An unsupported or missing achievement does not qualify.
- Attendance and performance inputs are stored in the snapshot for review. They do not change pay unless an approved salary component rule explicitly uses them.
- All money is stored to two decimal places using half-up currency rounding. Statutory deductions must be configured only after finance/legal approval.
- Calculation is one-time per period; a second calculation is rejected to protect the original snapshot. Create a new draft period if recalculation is required before approval.
- Payroll lifecycle tables are registered in SQLAlchemy metadata. A reviewed database migration is still required for an existing database; do not assume `create_tables.py` upgrades existing schemas.


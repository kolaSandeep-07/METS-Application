# Employee app backend handover — superseded

This document contains the original pre-integration handoff questions and sample payloads. It is retained as historical context only and is not the current API contract.

Use these current sources instead:
- `Backend/API_CONTRACT_STATUS.md` for canonical API routes.
- `Backend/PAYROLL_API_GUIDE.md` for payroll request/response workflow.
- `Employee-app/INTEGRATION_STATUS.md` for actual Employee app connections and remaining gaps.
- `Backend/TESTING_HANDOVER.md` for local setup and step-by-step QA.

The current Employee app has live API integration for login, employee profile, customer/retailer lookup, visit creation/edit/submission, evidence upload, visit history, attendance history, targets/performance and paid salary statements. Face/liveness provider integration remains unavailable; attendance writes must stay blocked until the approved provider is connected.
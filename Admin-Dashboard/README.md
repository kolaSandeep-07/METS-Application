# METS Admin Console

A responsive React, TypeScript, and Vite prototype for the Market Exec Tracking System (METS), based on the supplied 16-screen dashboard prototype.

## What is included

- Dashboard overview with activity charts, KPI cards, team performance, and items needing attention.
- Navigation for employees, teams and territories, attendance and leave, live tracking, field visits, targets, performance, salary and incentives, payroll, reports, notifications, audit logs, and settings.
- Responsive sidebar, global search, sample employee data, filters, charts, and interactive prototype controls.
- Demo sign-in screen shown after logging out; any valid email and non-empty password returns to the dashboard.
- Add employee and create team dialogs with required fields; submitted records appear in the current session's employee or team list.
- Profile details page available from the profile card and top bar; the profile three-dot menu opens a logout option that returns to sign-in.
- Source code in `src/`, Vite configuration, and the original wireframe SVG references in `prototype/`.

This is a front-end prototype. It uses sample data and does not connect to a production API, authentication provider, payroll system, or live location service.

## Requirements

- Node.js LTS (npm is included)
- Visual Studio Code (recommended)

## Run in VS Code

1. Extract the ZIP file to a regular folder.
2. In VS Code, select **File → Open Folder…** and choose the extracted project folder (the one containing `package.json`).
3. Select **Terminal → New Terminal**.
4. Install dependencies:

   ```powershell
   npm.cmd install
   ```

5. Start the development server:

   ```powershell
   npm.cmd run dev
   ```

6. Open the local URL printed by Vite, usually `http://localhost:5173/`.

Keep the terminal open while using the app. Press **Ctrl+C** in that terminal to stop the server.

## Build for production

```powershell
npm.cmd run build
```

The generated site is written to `dist/`.

## Main files

- `src/App.tsx` — dashboard screens, sample data, navigation, charts, and interactions
- `src/styles.css` — responsive layout and visual styling
- `src/main.tsx` — React app entry point
- `package.json` — dependencies and run/build commands
- `prototype/` — wireframe SVG reference files

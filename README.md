# i4MatrixHR

The HR system for i4Matrix: a Flutter app (Android, iOS, Web), a Node.js API, and Firebase Firestore.
Screens update live: when an employee checks in, the admin dashboard changes instantly.

```
HR Mobile App/
├── mobile/    Flutter app
└── backend/   Node.js REST + WebSocket API (Express, firebase-admin)
```

## What it does

### Employees
- **Home**: a live clock with one-tap **Check in / Check out**. Today's status is shown: present, late, not checked in, on leave or holiday.
- **Attendance**: a month calendar coloured by status, with attendance %, hours worked, overtime and a day-by-day list.
  **Absent days are detected automatically.** A working day counts as absent when it has no check-in and no approved leave.
  Office hours are 9:00 AM to 5:00 PM: checking in after 9:00 counts as late (editable in Settings). Days before the company started using the app (Settings → Attendance tracked from) are never counted as absent.
- **Leave**: balances for annual, casual and sick leave, plus a request form. Unpaid leave is also available.
  Requests are checked against overlapping dates and the remaining balance. Pending requests can be cancelled.
- **Payslips**: monthly payslips with the full breakdown, shown once HR publishes them.
- **Letters**: fill a short form and get an appointment or service letter as a PDF on the company letterhead, ready to view, share or print.
- **Employment type**: permanent (paid monthly) or intern (unpaid, 6 months from the join date). Interns get no payslips; the app shows their internship end date.
- **Real join date**: sign-up asks when you joined i4Matrix (it may be before the app existed); people who signed up earlier are asked once after they sign in.
- **Profile photo**: tap your picture on My profile to take a photo or pick one (like WhatsApp); it shows everywhere: menu, people list, directory, check-ins and chat.
- **Team chat**: one live group chat for everyone at i4Matrix, with phone notifications for new messages.
- **Company calendar**: weekly days off (Saturday and Sunday by default), public holidays and full moon (Poya) days. Only HR/admins can change it; HR adds a holiday by tapping a day, or every Poya day of a year in one tap.
- **Notifications**: a bell with a live unread count, and phone notifications (Firebase Cloud Messaging) that appear even when the app is closed: leave decisions, payslips, letters, announcements, holidays and attendance corrections. HR is notified of new leave requests, letters and new employees.
- **Profile**: edit your details, change your password, see the team directory, company holidays and announcements.

### Admin (HR)
- **Dashboard**: who's in today, late, absent or on leave; a 7-day chart; live check-ins; department headcount; payroll status; pending actions.
- **People**: search and filter employees, add employees, and edit job, pay, role and status.
  You can also reset passwords and deactivate accounts. People who sign up in the app appear here as soon as they verify their email; add their job title and salary.
- **Attendance**: a board of everyone's status for any date, plus a month absence calendar (how many were absent each day). Tap a person to correct their times or mark them absent.
- **Leave**: approve or reject requests, with an optional note.
- **Payroll**: generate payslips from attendance, edit salaries, adjust bonus and other deductions, then publish to employees. Interns are skipped.
- **Letters**: every appointment and service letter issued, with its reference number.
- **Side menu** (menu button): attendance, leave, remote work, letters, announcements, holidays, directory and company settings (letterhead, hours, late threshold, working days, overtime, EPF/ETF, tax bands, leave allowances).

### Account security
- **Verified sign-ups.** Registration emails a 6-digit code to the address entered. The account stays blocked until that code is entered in the app.
- **Two sides.** Sign-up offers Employee or Admin. Admin sign-up needs the company admin code (`ADMIN_SIGNUP_CODE` in `backend/.env`; leave it empty to turn admin sign-up off).
  Verifying the code activates the account straight away (no HR approval); admins get an email that a new employee joined.
- **Real contact details.** Email domains that can't receive mail (typos like `gmail.con`) are rejected using a live DNS check.
  Mobile numbers are validated with libphonenumber (`077 123 4567` or `+94 77 123 4567`) and stored as `+94771234567`.
- **Forgot password.** The emailed code expires after 10 minutes and allows 5 attempts, with a 60-second wait before resending.
  The response never reveals whether an email is registered.
- **Sign-out everywhere.** Any password change or reset signs out every other device.
- **Lockout.** After 5 wrong passwords the account locks for 15 minutes and the owner is emailed.
- **Sign-in alerts.** Every successful sign-in emails the owner the time, device and IP address (`LOGIN_ALERTS=true`).
- **Stored safely.** Codes are stored only as HMAC hashes. Passwords use bcrypt.

### Payroll maths (per employee, per month)

| Item | Formula |
|---|---|
| Daily rate | basic ÷ working days in the month (weekends and holidays excluded) |
| No-pay | daily rate × (absent days + unpaid-leave days + days before joining) |
| Overtime | (basic ÷ (working days × standard hours)) × OT multiplier × overtime hours |
| EPF / ETF | % of (basic − no-pay): employee 8%, employer 12%, ETF 3% |
| Income tax | progressive monthly APIT bands above the tax-free amount |
| Net pay | basic + allowances + overtime + bonus − no-pay − EPF − tax − other deductions |

The defaults follow Sri Lankan practice (LKR, EPF/ETF, APIT), and all of them can be edited in **Settings**.
**Confirm the statutory rates with your accountant.**
Each payslip stores the rates it was calculated with, so changing settings later never alters past payslips.

---

## 1. Backend

### One-time setup
1. Create a Firebase project and enable **Firestore** (production mode).
2. Go to **Project settings → Service accounts → Generate new private key**.
   Save the file as `backend/serviceAccountKey.json`. It's excluded from git.
3. Paste the contents of [backend/firestore.rules](backend/firestore.rules) into **Firestore → Rules**.
   These rules block all direct client access, so only the API can reach the data.
4. Install and configure:

```bash
cd backend
npm install
cp .env.example .env          # set JWT_SECRET; DB_DRIVER=firestore
npm run create-admin -- --email you@i4matrix.com --name "Your Name"
npm run dev                   # http://localhost:4000  (live updates: ws://localhost:4000/ws)
```

### Email (verification codes, password reset, security alerts)
With `MAIL_DRIVER=console`, emails are only printed in the backend terminal; nothing is sent.
To send real email with Gmail:
1. Turn on 2-Step Verification on the Gmail account that will send the emails.
2. Create an App Password at <https://myaccount.google.com/apppasswords>.
3. Run `npm run setup-email` in `backend/` and enter the address and App Password (input is hidden).
   It checks the login with Gmail, saves the settings to `.env`, and sends you a test email.
4. The running backend restarts by itself and prints `✓ Email ready`.

To set it up by hand instead, put these lines in `backend/.env`:
```
MAIL_DRIVER=smtp
SMTP_HOST=smtp.gmail.com
SMTP_PORT=465
SMTP_SECURE=true
SMTP_USER=the.account@gmail.com
SMTP_PASS=<16-character app password>
MAIL_FROM=i4Matrix <the.account@gmail.com>
```

Any other SMTP provider (Outlook, Brevo, Amazon SES, your company mail server) works the same way.

`create-admin` prints a generated password; change it in the app (**Profile → Change password**).
Run it on an existing email to promote that account to admin.

Run the tests with `npm test`. They use an in-memory database and a controllable clock:
a whole month of attendance, leave, a holiday, payroll and live updates.
Email is tested through a real SMTP conversation with a local mail server: registration and reset codes arrive and work.

### Firestore collections

| Collection | Document id | Contents |
|---|---|---|
| `users` | auto | profile, role (`employee`/`admin`), status (`pending` until the email is verified, then `active`; `inactive` when deactivated), salary, bcrypt password hash |
| `userEmails` | sha256(email) | unique-email guard |
| `attendance` | `{userId}_{YYYY-MM-DD}` | check-in / check-out (company time), late flag, worked and overtime minutes |
| `leaves` | auto | type, dates, working days, status, reviewer |
| `payslips` | `{userId}_{YYYY-MM}` | inputs, earnings, deductions, employer contributions, net pay, draft/published |
| `holidays` | `YYYY-MM-DD` | name |
| `announcements` | auto | title, body, author |
| `avatars` | userId | profile photo (small JPEG) |
| `chatMessages` | auto | team chat: author, text, time |
| `notifications` | auto | userId, title, body, type, read |
| `deviceTokens` | sha256(token) | a phone's push token and its user |
| `letters` | auto | type, reference number, purpose, and a frozen snapshot of the employee and letterhead |
| `settings` | `company` | hours, payroll rates, leave policy |
| `verificationCodes` | `{purpose}_{sha256(email)}` | HMAC of the latest emailed code, attempts, expiry |

Every query uses single-field filters or document-id ranges, so **no composite indexes are needed**.

### API

| Area | Endpoints |
|---|---|
| Auth | `POST /api/auth/register` (emails a code) · `/verify-email` · `/resend-verification` · `/login` · `/forgot-password` · `/reset-password` · `GET /api/auth/me` |
| Employee | `GET /api/me/dashboard` · `POST /api/me/attendance/check-in`, `/check-out` · `GET /api/me/attendance?month=` · `GET/POST /api/me/leaves` · `POST /api/me/leaves/:id/cancel` · `GET /api/me/payslips[/:month]` · `PATCH /api/me/profile` · `POST /api/me/change-password` · `GET/POST /api/me/letters` · `POST /api/me/join-date` · `GET /api/me/notifications`, `POST …/read` · `POST /api/me/devices`, `/devices/remove` |
| Company | `GET /api/settings` · `/api/holidays?year=` · `/api/announcements` · `/api/directory` |
| Admin | `GET /api/admin/dashboard` · employees CRUD, reset-password · `GET /api/admin/attendance?date=` · `PUT /api/admin/attendance/:userId/:date` · leave approve/reject · `GET /api/admin/payroll/:month`, `POST …/generate`, `PATCH …/:userId`, `POST …/publish` · holidays · announcements · `GET /api/admin/letters` · `PUT /api/admin/settings` |
| Live | `ws://host/ws?token=<jwt>` sends `{type, userId}` events: attendance, leave, employee, payroll, payslip, announcement, holiday, settings |

## 2. Mobile app

```bash
cd mobile
flutter pub get
flutter run -d chrome          # or an emulator / device
```

| Where the app runs | API URL |
|---|---|
| Android emulator | `http://10.0.2.2:4000` (default) |
| iOS simulator / Chrome | `http://localhost:4000` (default) |
| Physical phone (same Wi-Fi) | `flutter run --dart-define=API_BASE_URL=http://<PC-IP>:4000` |

Release builds need an HTTPS API URL. Plain HTTP is allowed only in Android debug builds and on local networks on iOS.

### Hosting (free, no PC needed)

The API runs on **Vercel** (free Hobby plan, no card) as one serverless function in Mumbai (`bom1`, next to Firestore in `asia-south1`):

- Entry: [`backend/api/index.js`](backend/api/index.js), config: [`backend/vercel.json`](backend/vercel.json). Secrets (`.env` values and the Firebase key as base64 `FIREBASE_SERVICE_ACCOUNT_JSON`) are Vercel environment variables; [`backend/.vercelignore`](backend/.vercelignore) keeps them out of the upload.
- Serverless functions cannot hold WebSockets, so live updates go out as **silent FCM data messages** ([`push-hub.js`](backend/src/realtime/push-hub.js)). `/api/health` reports `live: "push"` and the app switches to listening for them; it also refreshes when brought back to the screen.
- Emails and pushes sent after a response are kept alive with Vercel's `waitUntil` ([`background.js`](backend/src/utils/background.js)).

Deploy and build the APK:

```bash
cd backend
npx vercel@latest deploy --prod
cd ../mobile
flutter build apk --release --dart-define=API_BASE_URL=https://i4matrixhr-api.vercel.app
```

The normal server (`npm run dev` / `npm start`) still works for local development with WebSocket live updates. As a fallback host, [`backend/scripts/qa-server.ps1`](backend/scripts/qa-server.ps1) runs the API on a PC behind a free ngrok link.

Vercel's Hobby plan is meant for non-commercial use; for day-to-day company use move to Vercel Pro or Google Cloud Run (same code, `npm start`).

### Code map

```
lib/
├── app/          router (role-based homes), app shell
├── core/         theme & brand colours, AppIcons (the one icon set: Phosphor), constants, formatters, validators
├── data/         models, ApiClient, HrApi, RealtimeService (WebSocket), secure session storage
├── state/        AuthController
└── ui/
    ├── screens/employee/   home, attendance, leave, payslips
    ├── screens/admin/      dashboard, people, employee detail/form, attendance, leave, payroll, settings
    ├── screens/common/     payslip detail, profile, directory, holidays, announcements
    └── widgets/            UI kit, LiveLoader (auto-refresh on live events), calendar, charts
```

## Keep in sync
- Departments: `Departments.all` in [constants.dart](mobile/lib/core/constants.dart) and `DEPARTMENTS` in [schemas.js](backend/src/validation/schemas.js).
- Form validation in [validators.dart](mobile/lib/core/utils/validators.dart) mirrors the backend schemas.
- Look and feel: icons come only from `AppIcons` in [app_icons.dart](mobile/lib/core/theme/app_icons.dart) (never Material `Icons.*`).
  Text uses the bundled Poppins font through the theme, so don't set other font families.

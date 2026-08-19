# PumpDistributor

A next-generation Flutter application for managing pump warranties, stock transfers, sales records, and dealer/distributor interactions. The app is designed to run seamlessly with an in-memory fallback or a live Supabase backend.

---

## Quick Start

### 1. Prerequisites & Setup
Make sure you have Flutter installed and configured on your machine.
```bash
# Fetch dependencies
flutter pub get

# Run tests
flutter test
```

### 2. Configure Environment Keys
To run the application with a live Supabase database, copy the example environment template and add your credentials:
```bash
# Copy example env template to .env
cp .env.example .env
```
Open the newly created `.env` file and populate it with your Supabase URL and keys:
```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_PUBLISHABLE_KEY=your-publishable-key
```

### 3. Run the App with `.env`
Run the app using Flutter's native `--dart-define-from-file` flag to automatically load all environment variables:
```bash
flutter run --dart-define-from-file=.env
```
*(If no `.env` file is provided, the application automatically falls back to secure, offline in-memory mock data to keep test and local execution painless).*

### 4. Set up SMTP in Supabase using Gmail
To allow Supabase to send authentication emails (like password resets or invites) using your Gmail account, you need to configure custom SMTP:

1. **Generate a Google App Password**:
   - Turn ON 2-Step Verification on your Google Account (`myaccount.google.com/security`).
   - Visit `myaccount.google.com/apppasswords`.
   - Generate a 16-character App Password.

2. **Configure Supabase**:
   - Go to your Supabase Dashboard: **Project Settings → Auth → SMTP**.
   - **Enable Custom SMTP**.
   - **Host**: `smtp.gmail.com`
   - **Port**: `465` (or `587`)
   - **Username**: Your full Gmail address (e.g., `your-email@gmail.com`).
   - **Password**: The 16-character App Password generated above.
   - **Sender email**: Your full Gmail address.
   - **Sender name**: e.g., `Sai Pumps` (or your app's name).

*(Note: If you are deploying the custom `invite-org` edge function, you will also need to set these as edge function secrets. See [supabase/README.md](supabase/README.md) for details.)*

---

## Detailed Guides

* For detailed platform-specific setup (Android, iOS, Web) and troubleshooting, see **[RUNNING.md](RUNNING.md)**.
* For database schema design, Row-Level Security (RLS) policies, and setting up your Supabase project, see **[supabase/README.md](supabase/README.md)**.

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

---

## Detailed Guides

* For detailed platform-specific setup (Android, iOS, Web) and troubleshooting, see **[RUNNING.md](RUNNING.md)**.
* For database schema design, Row-Level Security (RLS) policies, and setting up your Supabase project, see **[supabase/README.md](supabase/README.md)**.

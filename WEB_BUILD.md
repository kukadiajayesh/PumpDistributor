# Web build — what it takes

Status: **not started.** The web target already runs (`flutter run -d web-server`),
with the same UI and the live Supabase data. This file lists what is left to ship
it as a real website. Rough total: **half a day** for sign-in, stock and
transfers; **1–2 days** with push notifications and the web set-password flow.

## 1. Build

```bash
flutter build web --release --dart-define-from-file=.env
```

Output goes to `build/web`. Passing the whole `.env` is safe: only keys the app
reads via `String.fromEnvironment` (`SUPABASE_URL` and the Supabase key) are
compiled in; the DB password and tooling keys are dropped by the compiler.

Already handled in code: Firebase web options (`lib/firebase_options.dart`),
`kIsWeb` guards, photo crop skipped on web (`app_state.dart`), biometrics and the
app-upgrade check disabled on web.

## 2. Task list

| # | Task | Effort | Needed? |
|---|------|--------|---------|
| 1 | **Hosting.** `firebase.json` has no `hosting` block. Add one that serves `build/web` and rewrites every path to `/index.html`, then `firebase deploy --only hosting`. Firebase project `vedarya-221a8` and its web app already exist. Any static host also works. | ~30 min | Yes |
| 2 | **Supabase URL settings.** Add the live web origin to Authentication → URL Configuration (Site URL / allowed redirect URLs) so sign-in and password reset work from it. | ~10 min | Yes |
| 3 | **Set-password link.** Emailed links open the phone app through the `vedarya://` scheme (`open-link` function, `link-page/index.html`, `INVITE_LINK_SCHEME`). On web the link page must open the web app instead, and the web app must pick up the token on load. See `supabase/README.md` for how the links are built. | 2–4 h + testing | Only if web users set passwords |
| 4 | **Photos and page shell.** Check that picking, compressing and uploading a photo works on web (`lib/util/image_compress.dart` uses `flutter_image_compress`, which may need its web script in `web/index.html`). Replace the placeholder description, loading screen and title in `web/index.html` / `web/manifest.json`. | 1–2 h | Recommended |
| 5 | **Push notifications.** Needs `web/firebase-messaging-sw.js` and a Firebase web push (VAPID) key, plus handling in `lib/services/notification_service.dart`. Until then web users get no push; the app does not crash. | 2–3 h | Optional |
| 6 | **Wide screens.** The UI is a phone-width column. Check it on a desktop browser and decide whether to centre it with a max width. | 1–2 h | Recommended |

## 3. Suggested order

1. Tasks 1 and 2 — get a working site up.
2. Task 4 and 6 — polish.
3. Task 3 — only if web users need to set passwords themselves.
4. Task 5 — if push on web matters.

## 4. Notes for whoever picks this up

- The live database is shared with the mobile apps. A web deploy needs no schema
  changes.
- Dev preview for web is configured in `.claude/launch.json`
  (`web-demo`, port 8080, passes `--dart-define-from-file=.env`).
- `flutter run -d web-server` does not hot reload on its own; press `R` in the
  terminal that runs it, or restart it.

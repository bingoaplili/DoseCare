# DoseCare — Weeks 5 & 6 update

Medicine & Prescription Organiser (Flutter + FastAPI + PostgreSQL).
This ZIP is your existing project with **Week 5 (Prescription Entry & Medicine Schedule)** and
**Week 6 (Medicine Stock Tracker & Refill Reminder)** added. Week 3 auth and the Week 4 UI are unchanged.

```
DoseCare-GitHub/
  backend/          FastAPI + SQLAlchemy (run with uvicorn)
  dosecare_app/     Flutter app
```

## 1. Backend setup (macOS, zsh)

```zsh
cd "backend"
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # then open .env and set JWT_SECRET_KEY to a long random value
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

* No new Python packages were added.
* **Database:** on startup `create_all()` creates the new tables (`medical_fields`, `doctors`,
  `prescriptions`, `medicines`, `medicine_schedules`, `medicine_stocks`, `stock_movements`,
  `dose_logs`). The existing `users` table and its rows are not touched, so no migration is needed.
* Check: open http://127.0.0.1:8000/docs — you should see `catalog`, `prescriptions`, `stocks`,
  `doses` and `dashboard` groups next to `auth`.

Run the logic unit tests (no database needed):

```zsh
cd backend
python3 -m unittest discover -s tests -t . -v      # expect: Ran 32 tests ... OK
```

## 2. Flutter setup

```zsh
cd dosecare_app
flutter pub get
flutter analyze
flutter test
flutter run                                   # Android emulator (uses http://10.0.2.2:8000)
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000        # iOS simulator / macOS
flutter run --dart-define=API_BASE_URL=http://<your-mac-ip>:8000    # physical iPhone
```

No new Flutter packages were added.

## 3. Manual test walkthrough

1. Log in (or register, then log in).
2. **Medicines** tab → **+** → *New prescription*. Pick/add a doctor, pick/add a medical field.
3. **Add medicine**: name (e.g. Metformin), strength, form, amount per dose, *Twice daily*, *After food*,
   course length 7, tick *Enter current stock* and enter 14. Watch the **Schedule preview** update
   (Morning 8:00 AM, Night 9:00 PM). Tap a time to customise it. Add the medicine → **Save prescription**.
4. **Today** tab: the doses appear with *Upcoming/Pending*; the next dose card and “Active medicines” update.
5. Tap the ✓ on a dose → it becomes *Taken* and the stock drops by one dose. Tap undo to restore it.
6. **Rx Stocks** tab: quantity, “About N days left”, status chip. Tap a medicine:
   *Update stock*, *Add refill*, *Snooze reminder*, and the stock history list.
7. Refill reminder: set stock to a small number (e.g. 3) → *Low stock / Refill soon*, the Today tab shows the
   refill banner. *Snooze* hides it for 1/3/7 days; *Add refill* ends the snooze.
8. **Save as draft** (Medicines → Drafts): no reminders until you **Activate** it from the ⋮ menu.

### Quick API check with curl (optional)

```zsh
TOKEN=$(curl -s -X POST http://127.0.0.1:8000/auth/login -H 'Content-Type: application/json' \
  -d '{"email":"you@example.com","password":"yourpassword"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')
curl -s http://127.0.0.1:8000/dashboard/today -H "Authorization: Bearer $TOKEN"
curl -s http://127.0.0.1:8000/stocks          -H "Authorization: Bearer $TOKEN"
```

## 4. New API endpoints (all require `Authorization: Bearer <token>`)

| Method | Path | Purpose |
|---|---|---|
| GET/POST | `/fields`, `/doctors` | medical fields and doctors for prescription linking |
| GET/POST | `/prescriptions` | list; create (generates schedules, optional initial stock) |
| GET/DELETE | `/prescriptions/{id}` | read; delete (removes its medicines, schedules, stock) |
| PATCH | `/prescriptions/{id}/status` | draft→active, active→completed, completed→active |
| GET | `/stocks` | stock + refill status for every active medicine |
| PUT | `/stocks/{medicine_id}` | set up / update quantity, unit, low-stock level, reminder days, expiry |
| POST | `/stocks/{medicine_id}/refill`, `/snooze` | add refill; snooze reminder (1–14 days) |
| GET | `/stocks/{medicine_id}/history` | stock history |
| POST/DELETE | `/doses/take`, `/doses/{id}` | mark dose taken (auto-deducts stock) / undo |
| GET | `/dashboard/today` | today's doses, counts, recent activity for the Today tab |

The app sends its local date as `?on=YYYY-MM-DD`, so "today" is right for the user's time zone.

## 5. Notes and limits

* Refill reminders are **in-app** (Today banner, Rx Stocks tab). Phone push/local notifications and the
  Notification Centre are Week 11.
* Marking a dose *taken* is what lowers stock. Skipped/missed logging and the adherence charts are Weeks 9–10
  (the `dose_logs` table is ready for them).
* Prescription photos, medicine search/info, doctor organizer pages and field folders are Weeks 7–10 and not built.
* The older `CareStore`-based screens (`medicines_screen.dart`, `rx_docs_screen.dart`, …) were not wired in
  before and were left untouched.
* Secrets: `backend/.env` is **not** in this ZIP; copy `.env.example` yourself.

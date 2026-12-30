# Deployment – Komu koľko (PWA)

## What's in this project

| File | Purpose |
|---|---|
| `pwa/index.html` | The app (backend URLs per environment, password auth, settings sync, `APP_VERSION`) |
| `pwa/manifest.json` | PWA manifest (name, colors, icons) |
| `pwa/sw.js` | Service worker – offline support + auto-updates |
| `pwa/icon-192.png`, `pwa/icon-512.png` | App icons |
| `backend/Code.gs` | Apps Script backend (`SERVER_VERSION`) |
| `backend/appsscript.json` | Apps Script manifest (time zone, web-app access) |
| `backend/clasp-test.json`, `backend/clasp-prod.json` | Which Apps Script project each environment deploys to |
| `scripts/deploy-backend.sh` | Pushes the backend and updates the existing deployment |

## Two environments

| | **prod** – the family | **test** – you |
|---|---|---|
| App | <https://stanislavgazda.github.io/money_splitter/pwa/> (GitHub Pages, branch `main`) | <http://localhost:8010/> (`npm run dev`) |
| Sheet | the family Sheet | **[Test] Money Splitter** (a copy) |
| Backend deploy | `npm run release` | `npm run deploy:test` |

The app picks its backend from where it is opened (`IS_PROD` in
`pwa/index.html`): only `stanislavgazda.github.io` talks to the family Sheet.
Localhost – or your laptop's IP opened on a phone – always uses the test Sheet
and shows a red **TEST** badge in the header. There is no URL to paste and
nothing to switch back before merging.

**⚙️ Nastavenia** shows `Verzia aplikácie 2.1.0 · servera 2.1.0`. If the two
differ, the backend was not deployed for that release.

## Once per computer

```bash
npm install
npx clasp login
```

Also turn on **Google Apps Script API** at
<https://script.google.com/home/usersettings> (clasp cannot push without it).

## Everyday work

1. Branch: `git switch -c feat/...`. GitHub Pages only serves `main`, so
   nothing on a branch reaches anyone's phone.
2. `npm run dev` → open <http://localhost:8010/>, F12 → device toolbar
   (Ctrl+Shift+M) for phone layout. Enter the **test** password when asked.
3. Changed `backend/Code.gs`? `npm run deploy:test` – it pushes the code and
   moves the test deployment to it (same `/exec` URL, new Apps Script version).
   Uncommitted changes are fine here.

What localhost cannot cover: real camera capture (desktop opens a file picker),
iOS Safari, and installed-PWA behaviour. Worth one pass on a real phone after
merging, before telling anyone the feature exists.

## Releasing to the family

1. Bump `APP_VERSION` in `pwa/index.html` **and** `SERVER_VERSION` in
   `backend/Code.gs` to the same number (the deploy refuses mismatched ones).
   Patch `2.1.1` for fixes, minor `2.2.0` for features.
2. Run the review loop on the branch, in this order (Claude Code commands):
   1. `/simplify` – first, because it rewrites code.
   2. `/code-review` – looks for bugs in the simplified code.
   3. `/security-review` and `npm audit` – last, on the code that will ship.

   If a step changes code, review that change again. Then
   `npm run deploy:test` and try the app on localhost once more.
3. Merge the PR into `main` – GitHub Pages publishes the app in ~1 minute;
   phones pick it up the next time the app is opened online.
4. `git switch main && git pull`, then `npm run release`. It refuses unless
   you are on a clean `main` equal to `origin/main` and the version is not
   released yet; then it deploys the backend and creates the git tag `vX.Y.Z`.
5. `git push origin vX.Y.Z`.

Run step 4 for every release, even when only the app changed – that keeps the
two versions in Nastavenia equal.

**History and rollback:** releases are git tags (`git tag`); every backend
deploy is a numbered version with the description `vX.Y.Z (commit)`
(script.google.com → Deploy → Manage deployments). To roll the backend back,
pick an older version there under ✏️ edit.

Don't edit code in the Apps Script editor – the next deploy overwrites it.
Script properties (below) are not code and are never touched by a deploy.

## Script properties

Per-Sheet settings live in the Apps Script editor → ⚙️ **Project Settings →
Script properties**, not in the code:

| Property | prod | test |
|---|---|---|
| `TOKEN` | family password | a different password, just as strong (the test Sheet holds a copy of real family data) |
| `GEMINI_API_KEY` | key from <https://aistudio.google.com/apikey> | same key is fine |
| `PHOTO_FOLDER` | *not set* (uses `Komu koľko – účtenky`) | `Komu koľko – účtenky TEST` |

Without `TOKEN` the script refuses every request. Without `PHOTO_FOLDER` the
test Sheet saves entries without their photos; it never touches the family
folder, although both scripts run as your account and share one Drive. The
backend knows the family Sheet by its script id (`FAMILY_SCRIPT_ID` in
`backend/Code.gs`).

Password change = edit `TOKEN`, no redeploy; then enter the new password on
each phone (Settings tab or the prompt).

## Setting up the test Sheet (once)

Already done for **[Test] Money Splitter**; repeat only if you ever recreate it.

1. Open the family Sheet → **File → Make a copy**. A copy rather than an empty
   sheet means schema changes run against real data, at zero risk to the original.
2. In the copy: **Extensions → Apps Script**, set the three script properties
   from the table above (copies do **not** inherit them).
3. ⚙️ Project Settings → copy the **Script ID** into `backend/clasp-test.json`.
4. `npm run deploy:test` fails the first time because there is no deployment
   yet – instead push once with
   `npx clasp -P "$PWD/backend/clasp-test.json" push --force`, then in the editor
   **Deploy → New deployment** → gear → **Web app**, Execute as **Me**, access
   **Anyone**. Put the web app URL into `TEST_SYNC_URL` in `pwa/index.html`;
   the deploy script reads the deployment id from it.
5. Run **`testDrive`** in the editor (function dropdown → Run) and authorize
   (*Advanced → Go to … (unsafe)* is expected for your own script). The log
   must show the **TEST** folder.

## GitHub Pages (set up once)

This repo is public and published from **Settings → Pages** → *Deploy from a
branch* → `main`, folder `/ (root)`. The app is the `pwa/` folder, so it lives at
<https://stanislavgazda.github.io/money_splitter/pwa/>. If the repo ever moves
to another account or a custom domain, update `IS_PROD` in `pwa/index.html`, or
the published app will talk to the test Sheet.

## Installing on a phone (~1 min)

1. Open the URL in **Chrome** (Android) or **Safari** (iPhone).
2. Enter the family password when prompted (once per device – it's remembered).
3. Install:
   - **Android/Chrome:** menu ⋮ → **Install app** (or the "Add to home screen" banner).
   - **iPhone/Safari:** Share □↑ → **Add to Home Screen**.

The app now has its own icon, opens fullscreen, and works offline (entries queue and sync when back online).

## Bill scanning (Skenovať účet)

The third split mode photographs a receipt and lets you tag each item with a family.
Extraction runs through Gemini, called server-side by the Apps Script, so the API
key never appears in the public repo. It needs the `GEMINI_API_KEY` script
property; free-tier limits are far above family usage. If a scan fails, the app
shows the server's error message (e.g. missing key, unreadable photo).
`testGemini` in the editor checks the key.

## Comments and saved receipts

Every entry can carry a short note ("za čo to bolo") and a photo of the bill.
Both appear in the app's history and in the Sheet.

- **Poznámka** – free text, all three split modes plus settlements.
- **Účtenka** – in *Skenovať účet* the scanned photo is attached automatically;
  in *Na porcie* and *Konkrétne sumy* there's a **📷 Priložiť účtenku** button
  (no Gemini call – it's just a reminder of what the bill was).

Photos go to a Drive folder **"Komu koľko – účtenky"** in the sheet owner's
account; the entry stores only the file id and link, so syncs stay small
(~150 KB per receipt, roughly 30 MB a year). Deleting an entry also trashes its
photo. Files are shared *anyone with the link* so the link opens from the app
and straight from the Sheet — the link itself is unguessable, but note the photo
is not behind the family password.

Run **`testDrive`** once per Sheet and authorize – this grants the Drive
permission and creates the folder. Skipping it means entries still save but
photos silently don't.

The `Ledger` sheet gains two columns (`Poznámka`, `Účtenka`) automatically on
the first entry saved after the update. Existing rows are preserved.

## How settings sync works

- Families, meal prices, and currency now live in the Sheet's **Settings** tab and sync to all devices.
- Newest change wins (timestamped); syncs on app open, when opening Zostatky, and when tapping the badge.
- The password and the backend URL never sync – the password stays on each
  device, the URL comes from the environment.

## Notes

- The page is public but useless without the password; `noindex` keeps it out of search engines.
- Don't commit `Link na synchronizáciu.txt` or the password anywhere public. The
  `/exec` URLs and script IDs in the repo grant nothing without the password.

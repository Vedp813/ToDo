# Google Play Store CI/CD Setup Guide (`To-Done`)

The automated GitHub Actions pipeline is already wired in:
- **Workflow:** `.github/workflows/playstore-cicd.yml`
- **Gradle Release Signing:** `android/app/build.gradle.kts` (gracefully builds even before secrets are added, and switches to production signing automatically once secrets or `android/key.properties` exist)
- **Local Template:** `android/key.properties.example`

While your **Google Play Console** account is still being verified, every push to `main` already runs `flutter analyze`, runs all 16 unit/E2E tests, and builds downloadable `.aab` + `arm64` `.apk` artifacts in GitHub Actions without failing.

Once your Play Console account is active, complete the 5 one-time steps below (~10 minutes) to turn on 1-click / git-tag deployments straight to Google Play.

---

## Step 1 — Check Your Package Name (`applicationId`)

Right now `android/app/build.gradle.kts` and `.github/workflows/playstore-cicd.yml` use:
```text
com.todone.habit
```
> **Important:** Google Play package IDs are globally unique across all Android apps. When you create your app in Play Console and upload your first `.aab`, if Play Console says `com.todone.habit` is already taken by another developer:
> 1. Change `applicationId` (and `namespace` if desired) in `android/app/build.gradle.kts` + `packageName` in `.github/workflows/playstore-cicd.yml` to a unique domain like `com.vedpatel.todone`.
> 2. In Firebase Console, add an Android app for `com.vedpatel.todone` and replace `android/app/google-services.json`.

---

## Step 2 — Generate Your Production Upload Keystore (Keep Safe!)

Run this once inside `ToDo-Frontend/`:

```bash
keytool -genkey -v \
  -keystore android/app/upload-keystore.jks \
  -storetype JKS \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias upload
```

*(Back up `upload-keystore.jks` + its password somewhere safe like 1Password / iCloud Drive; `*.jks` and `key.properties` are already `.gitignore`d so they are never committed to Git.)*

For local signed builds on your Mac, create `android/key.properties`:
```properties
storePassword=YOUR_CHOSEN_PASSWORD
keyPassword=YOUR_CHOSEN_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

---

## Step 3 — Upload the Very First `.aab` Manually Once in Play Console

Google Play requires the **first** App Bundle of any brand-new app to be uploaded manually in the browser so Google can initialize **Play App Signing**:

1. Build your first signed bundle locally:
   ```bash
   flutter build appbundle --release
   ```
2. In **Google Play Console** → **Create app** (`To-Done`).
3. Go to **Testing → Internal testing → Create new release**.
4. Drag and drop `build/app/outputs/bundle/release/app-release.aab` and click **Save / Rollout to Internal testing**.
   *(If your store screenshots/privacy policy aren't filled out yet, saving it as a **Draft** release on Internal testing is enough to unlock the Google Play Developer API — just pick `release_status: draft` when triggering CI until your store listing is complete!)*

---

## Step 4 — Create a Google Play Service Account JSON Key

1. Open [Google Cloud Console](https://console.cloud.google.com/) (create or select your project) → enable the **Google Play Android Developer API**.
2. Go to **IAM & Admin → Service Accounts → + Create Service Account** (e.g. `playstore-cicd`).
3. Open the new Service Account → **Keys → Add Key → Create new key → JSON** → download the `.json` file.
4. Copy the Service Account's email address (`playstore-cicd@....iam.gserviceaccount.com`).
5. In **Google Play Console → Users and permissions → Invite new users**:
   - Paste the Service Account email.
   - Under **App permissions**, add **To-Done** and check:
     - *View app information and download bulk reports (read-only)*
     - *Releases: Release to production, exclude devices, and use Play App Signing*
     - *Releases: Release apps to testing tracks*
   - Click **Invite user → Send invite** (Service accounts accept automatically).

---

## Step 5 — Add the 5 GitHub Repository Secrets

Copy the base64 string of your keystore onto your Mac clipboard:
```bash
base64 -i android/app/upload-keystore.jks | tr -d '\n' | pbcopy
```

Then go to your GitHub repo (`https://github.com/Vedp813/ToDo` → **Settings → Secrets and variables → Actions → New repository secret**) and add:

| Secret Name | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Output of the `base64` command above |
| `ANDROID_KEYSTORE_PASSWORD` | Your keystore password from Step 2 |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | Your key password from Step 2 |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | Full raw contents of the downloaded Service Account `.json` file |

---

## How to Trigger Automated Play Store Releases

- **Via Git Tag (Recommended):**
  ```bash
  git tag v1.0.1
  git push origin v1.0.1
  ```
  Automatically runs `flutter analyze` + `flutter test`, stamps `versionName` (`1.0.1`) and incremental `versionCode` (`GITHUB_RUN_NUMBER`), signs the `.aab`, deploys to Google Play **Internal Testing**, and publishes a GitHub Release with attached `.aab` & `arm64` `.apk`.

- **Via 1-Click Manual Trigger (Any Track):**
  Open **GitHub → Actions → Android CI & Google Play Store CD → Run workflow**, choose `internal`, `alpha`, `beta`, or `production`, and click **Run workflow**.

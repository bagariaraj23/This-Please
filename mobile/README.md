# Uphaar app

Flutter client for Android, iOS, and the web. It talks to the Next.js API in the repo root.

```bash
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:3847
```

A release build uses `https://uphaar.apps.grok.bot` unless `API_BASE_URL` is set. Create an account on the sign-in screen. It is the same account as the website.

## Phone builds

The package id is `app.uphaar.uphaar`. GitHub Actions workflow **Mobile distribution** builds on demand from the Actions tab. It does not run on every pull request.

Android goes to Firebase App Distribution. iOS goes to TestFlight. Until the secrets below exist, Android still produces a debug APK as a workflow artifact, and the iOS job logs that Apple signing is missing and finishes without failing the Android job.

### Android, once

1. The Firebase project is [uphaar-3f85b](https://console.firebase.google.com/project/uphaar-3f85b/overview). The Android app package is `app.uphaar.uphaar`. Put the downloaded `google-services.json` at `mobile/android/app/google-services.json`. That client file is safe to commit. Copy the App ID (`1:…:android:…`) for the distribution secret below.
2. App Distribution: create a tester group named `testers` and add the people who should install the build.
3. Google Cloud: a service account with the **Firebase App Distribution Admin** role. Download its JSON key.
4. An upload keystore, kept private:

```bash
keytool -genkeypair -v -keystore uphaar-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias uphaar
base64 -i uphaar-upload.jks | pbcopy
```

5. In the GitHub repo settings, Actions secrets:

| Secret | What it is |
| --- | --- |
| `FIREBASE_SERVICE_ACCOUNT` | The service-account JSON, the whole file |
| `FIREBASE_ANDROID_APP_ID` | The Firebase Android app id |
| `FIREBASE_TESTER_GROUPS` | Optional. Defaults to `testers` |
| `ANDROID_KEYSTORE_BASE64` | The keystore, base64 |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | `uphaar`, or the alias you chose |
| `ANDROID_KEY_PASSWORD` | Key password |
| `GOOGLE_CLIENT_ID` | The web OAuth client id from Firebase/Google Cloud, used by the app to request an ID token |
| `MOBILE_API_BASE_URL` | Optional. Defaults to `https://uphaar.apps.grok.bot` |

6. For Google sign-in on a signed release, add that keystore’s SHA-1 in the Firebase Android app settings (and the matching OAuth client in Google Cloud). The app's `GOOGLE_CLIENT_ID` must be accepted by the production API: set it to the same web client ID as the API's `GOOGLE_CLIENT_ID`, or add it to the API's comma-separated `GOOGLE_ADDITIONAL_CLIENT_IDS`. If these differ, Google can return a token that the API rejects.

Do not commit the upload keystore or the App Distribution service-account JSON. The Android client file `google-services.json` belongs in `mobile/android/app/`. The project Gradle file declares the Google services plugin 4.6.0, and the app module applies it. Firebase Analytics comes from BoM 35.2.0. The Android build reads that config file, so the downloaded `google-services.json` has to be in that folder.

### iOS and TestFlight, once

An Apple Developer Program membership is required.

1. App Store Connect: an app with bundle id `app.uphaar.uphaar`.
2. A distribution certificate, exported as a `.p12`, and an App Store provisioning profile for that bundle id.
3. An App Store Connect API key (`.p8`), plus its key id, issuer id, and the Apple team id.

| Secret | What it is |
| --- | --- |
| `APPLE_CERTIFICATE_P12_BASE64` | The `.p12`, base64 |
| `APPLE_CERTIFICATE_PASSWORD` | Password for that `.p12` |
| `APPLE_PROVISIONING_PROFILE_BASE64` | The App Store `.mobileprovision`, base64 |
| `APPLE_TEAM_ID` | The 10-character team id |
| `APP_STORE_CONNECT_API_KEY_BASE64` | The `.p8`, base64 |
| `APP_STORE_CONNECT_API_KEY_ID` | The key id |
| `APP_STORE_CONNECT_ISSUER_ID` | The issuer id |
| `KEYCHAIN_PASSWORD` | Optional. When empty, the job generates a throwaway password for its temporary keychain |

After the upload, open TestFlight and add internal testers. The app declares that it only uses standard HTTPS, so export compliance should not ask again.

Run the workflow from Actions → Mobile distribution. Pick Android, iOS, or both, and write the note testers see.

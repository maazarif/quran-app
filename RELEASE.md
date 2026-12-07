# Release checklist — Mushaf Reader 1.0

## What has been verified

- **Quran text**: both editions (Madani and IndoPak) are checked word for word against the official King Fahd Complex text, and an automated test confirms it. The app never changes the text; text size and zoom only rescale it.
- **Automated tests**: 145 browser tests pass. They cover reading, page turns, juz and quarter markers, bookmarks, highlights, translations, recitation (including background play and moving to the next surah), settings, offline use, pinch zoom on both editions, and release details (version number, privacy page, source credits, native build settings).
- **Screen sizes**: phones down to 320 px wide, tablet and desktop, in both editions and while reciting. There are no errors, nothing runs off the side of the screen, and every control has a label.
- **Native builds**: CI builds the Android APK and AAB and the iOS device and simulator apps. It takes emulator and simulator screenshots, checks the Android asset links, checks that the iOS build number matches the run, confirms the privacy manifest is present, and checks that the debug inspector is off in release builds.

## Still on you (cannot be done from here)

### Android (Google Play)
1. Add the upload key to the repository secrets as `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. The last CI build reported that it could not find them, so the AAB is unsigned. **Never commit the upload key.**
2. Create the app in Play Console and turn on Play App Signing.
3. Copy the **app signing key** SHA-256 from Play Console → Setup → App signing. Add it to `maazarif.github.io/.well-known/assetlinks.json`, keeping the two fingerprints already there. If you skip this, the store build shows a browser address bar.
4. New personal developer accounts must run a closed test with **12 testers for 14 days** before going to production.
5. Fill in the store listing (the graphics are in `native-assets/`), the Data safety form ("no data collected"), the content rating, and the privacy policy URL: `https://maazarif.github.io/quran-app/privacy.html`.

### iOS (App Store)
1. You need an Apple Developer Program membership ($99 a year).
2. On a Mac, open the project in Xcode and pick your team under Signing & Capabilities. Then choose Product → Archive → Distribute App → App Store Connect. The steps are in `ios/README.md`. Test the build through TestFlight first.
3. Under App Privacy, choose "Data not collected" and use the same privacy URL. The background-audio mode is justified as Quran recitation playback.

## Decisions to make before release

- **Translation licences**:
  - The Tanzil translations (8 languages) are for **non-commercial use only**. Keep the app free, with no ads and no in-app purchases, or replace these translations.
  - QuranEnc (Indonesian and Chinese) asks you to credit them (done), show the version, leave the text unchanged and keep it updated. Either confirm the versions and recheck them now and then, or remove these two translations.
- **Recitation audio**: it streams from third-party hosts (EveryAyah, mp3quran.net, QuranicAudio). Check that their terms allow use in a free app.
- **CarPlay stutter**: we're still waiting for your test of the last fix. Settings has a "Background helper" switch to try either way.

## Releasing an update

Updates to the web app (text, features or fixes) reach both store apps automatically. To ship one, push to `main`: the tests must pass before the site is published. Raise `APP_VERSION` in `app.js` and `VERSION` in `sw.js` together; a test checks that they match. Release a new store version only when the native shell itself changes.

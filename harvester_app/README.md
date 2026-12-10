# HydroReap Flutter app

`harvester_app/` is the maintained mobile client. It uses Flutter, Riverpod,
GoRouter, the root Node.js API, secure token storage, and `mobile_scanner`.

## Local setup

Install Flutter 3.35.7 or a compatible later stable version, Android Studio,
Android SDK Platform 36, Android SDK Build-Tools, and Android SDK Command-line
Tools. Use JDK 17 or 21 for Gradle with the current Android Gradle Plugin 8.9.1;
JDK 25 is not verified. This workspace uses JDK 21. Keep `local.properties`
machine-local; do not commit SDK paths.

```powershell
flutter config --android-sdk "C:\Android\Sdk"
flutter config --jdk-dir "C:\Program Files\Eclipse Adoptium\jdk-21"
flutter doctor --android-licenses
flutter doctor -v
cd harvester_app
flutter pub get
flutter analyze
flutter test
```

Replace the example SDK/JDK paths with the installed locations. Accept the
Android SDK licenses when prompted. The main manifest requires Internet and
camera permissions; camera access is used for QR pairing.

If `flutter doctor --android-licenses` reports that the flag is unsupported
because the installed Android CLI replaced `sdkmanager`, use Android Studio's
SDK Manager to review/accept the installed SDK licenses, then rerun
`flutter doctor -v`.

## Production Android release

Do not use the example application ID or debug signing key for distribution.
Obtain the organization-owned Android package ID and create a private upload
keystore using the Android `keytool` utility. Back up the keystore securely;
the signing key cannot be recovered if lost. The repository ignores common
keystore extensions.

Set these variables in the build environment (use your secret manager in CI;
do not place the passwords in source control):

```powershell
$env:HYDROREAP_APPLICATION_ID = "com.your-company.hydroreap"
$env:HYDROREAP_UPLOAD_STORE_FILE = "C:\secure\hydroreap-upload.jks"
$env:HYDROREAP_UPLOAD_STORE_PASSWORD = "<from-secret-manager>"
$env:HYDROREAP_UPLOAD_KEY_ALIAS = "<your-key-alias>"
$env:HYDROREAP_UPLOAD_KEY_PASSWORD = "<from-secret-manager>"
flutter build appbundle --release
```

Release builds fail closed if the package ID or signing values are missing.
The application ID shown above is an example only; replace it with an ID owned
by the publisher. Keep the same keystore for all updates to the installed app.
Verify the signed artifact and test it on a physical Android device before
distribution.

## Current functionality and limits

Registration/login, token persistence, fleet sync, machine pairing, history,
and isolated simulated Demo Mode are implemented. The server API has no
verified physical telemetry/command protocol, so Demo Mode controls and
emergency stop are simulated only. No local SQLite offline cache or conflict
resolution is implemented.

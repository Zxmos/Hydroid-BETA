# Local test APK

`HydroReap-test.apk` is an optimized test build for installing on an Android
emulator. It is not production-signed and must not be published.

- Package: `com.company.hydroreap.test`
- Signing: standard Android debug key
- API endpoint: `http://10.0.2.2:3000` (the host machine from the Android
  emulator)
- Backend: start `scripts/start_local_web_test.ps1` on the host first.

The local test build allows cleartext HTTP only so the emulator can reach the
loopback-only local API. The Gradle default remains cleartext-disabled when
`HYDROREAP_LOCAL_TEST_ALLOW_CLEARTEXT` is not set to `true`.

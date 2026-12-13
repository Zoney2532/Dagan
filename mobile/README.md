# Dagan mobile

Flutter client for the Dagan PHP API. Create an account on the website, then sign in here.

Run on the Android emulator from this directory:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2/Dagan/api/v1
```

For a physical device or another server, set `API_BASE_URL` to the reachable server's `/api/v1` URL. Use HTTPS beyond local development.

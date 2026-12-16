# Dagan mobile

Flutter client for the Dagan PHP API. Create an account in the app or on the website, then sign in. Edit your profile and change your password from the account button. Use Explore to find athletes or view live activities. GPS recording shows a live route map and shares the route only with the selected audience; saving or discarding ends sharing. Activity distances are entered and shown in meters. You can delete your own activities from the activity menu.

The mobile map uses OpenStreetMap tiles. The tile provider receives requests for the approximate map area displayed, not the route coordinates.

Run on the Android emulator from this directory:

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2/Dagan/api/v1
```

For a physical device or another server, set `API_BASE_URL` to the reachable server's `/api/v1` URL. Use HTTPS beyond local development.

# Dagan

Dagan is a locally hosted fitness activity tracking application consisting of a custom PHP MVC website/API and a native Flutter mobile application for Android.
The platform allows users to create accounts, record fitness activities, track GPS routes, manage activity visibility, follow other users, view activity feeds, give kudos, and post comments.
Dagan is designed to work across two platforms:
Website: Accessible through a web browser using PHP, HTML, CSS, JavaScript, and MariaDB.
Android Mobile Application: Built with Flutter and Dart, connecting to the same PHP REST API and database used by the website.
The initial implementation focuses on essential Strava-style fitness and social features.kudos, and comments.

## Database review

`fitness_tracker.sql` defines 21 MariaDB tables and their primary keys, indexes, and foreign keys. The activity/social area includes `activities`, ordered GPS `activity_points`, `follows`, `activity_kudos`, and `activity_comments`; the same schema also has strength-training, nutrition, goals, sleep, hydration, body-measurement, and daily-activity data. The dump seeds muscle groups, but contains no user, activity, or workout samples.

Privacy is enforced in application queries: private activities are visible only to their owner; followers-only activities are visible to the owner and followers; public activities appear in feeds. GPS points are accepted by the API on activity creation and returned only when the viewer can access that activity.

The existing schema is preserved. It does not currently include tables for password resets, email verification, route segments/leaderboards, challenges, or device integrations. Those are follow-on features, not implemented in this initial slice.

## Local setup

Requirements: XAMPP with PHP 8.3+ (`pdo_mysql` enabled), MariaDB/MySQL, and Flutter 3.22+ with an Android or iOS toolchain.

1. Copy `.env.example` to `.env`. Set the local database host, name, username, and password. Keep `.env` private.
2. In phpMyAdmin, create/import the `fitness_tracker` database from `fitness_tracker.sql`. The dump creates its tables; do not import it over a database containing data you need to keep.
3. Ensure Apache `mod_rewrite` and `.htaccess` overrides are enabled. Open `http://localhost/Dagan/` (or update `APP_BASE_PATH` if the project is mounted elsewhere).
4. Create an account on the website. Its login can also be used in the mobile client.
5. From `mobile`, run `flutter pub get` and then:

   ```powershell
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2/Dagan/api/v1
   ```

   `10.0.2.2` points to the host machine from the Android emulator. For a physical device, use the computer's LAN address instead, ensure Apache is reachable on the network, and use HTTPS outside a trusted local development setup. The API base URL can be changed at build/run time; no server secret is embedded in the app.

Run the PHP checks with `C:\xampp\php\php.exe tests\ActivityInputTest.php`, `C:\xampp\php\php.exe tests\LiveSessionInputTest.php`, and `C:\xampp\php\php.exe tests\DatabaseIntegrationTest.php`. The database integration test creates temporary accounts and removes them when finished. Run `flutter analyze` from `mobile`; build Android with `flutter build apk --debug` when the Android SDK is installed.

## Available features

- Website registration, sign-in/sign-out, responsive activity feed, and manual activity logging.
- Website and Flutter profile editing for username, email, first/last name, and password changes.
- Activity distance is entered and displayed in meters; elevation gain and average heart rate are no longer part of activity logging.
- Public, followers-only, and private activity visibility.
- Discover/follow athletes, toggle kudos, post comments, and delete your own activities from the website feed.
- JSON API under `/api/v1` for authentication, activity feed/create/detail and owner-only deletion, kudos/comments, athlete discovery/following, and privacy-filtered live GPS sessions.
- Flutter account creation and sign-in, personalized activity feed, athlete discovery and following, kudos and comments, activity deletion, manual activity logging, and foreground GPS recording with live route maps.
- GPS recordings can be shared live with the same public/followers/private audience selected for the activity. Sharing ends atomically when the activity is saved, or immediately when recording is discarded. Website and mobile live maps use OpenStreetMap tiles; route coordinates are served by Dagan, while tile requests reveal the approximate map area being viewed.

For an existing database, run `database/migrations/20260302_create_live_sessions.sql` once in phpMyAdmin or the MariaDB client before using live tracking. Fresh installs include these tables in `fitness_tracker.sql`.

The mobile app records GPS while it is open; it does not yet track in the background. Android and iOS development settings permit HTTP for local servers; configure HTTPS and tighten cleartext/transport-security settings before distributing a production build. Nutrition, training plans/workout logging, goals, sleep, hydration, measurements, notifications, and advanced Strava features are represented in parts of the database but are not yet exposed in the application.

## Project layout

```text
app/
  Controllers/  Web/API request handling
  Core/         Router, views, environment and PDO connection
  Models/       Database queries
  Services/     Activity input validation
  Views/        Server-rendered pages
public/         Apache document root, assets, front controller
routes/         Web and API route registration
mobile/         Flutter Android/iOS client
fitness_tracker.sql
```

## Configuration and security

The application loads local configuration from `.env`; `.env.example` documents the supported settings. The root `.htaccess` routes requests to `public/` and denies direct access to application/configuration/database files. Use HTTPS for any deployment beyond a trusted local network. The mobile app uses a session cookie and requires network access to the configured Dagan server.

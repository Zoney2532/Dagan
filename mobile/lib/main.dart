import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2/Dagan/api/v1',
);

void main() {
  runApp(const DaganApp());
}

class DaganApi {
  final HttpClient _client = HttpClient();
  final Map<String, String> _cookies = {};

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$apiBaseUrl$path');
    final request = await _client.openUrl(method, uri);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    for (final entry in _cookies.entries) {
      request.cookies.add(Cookie(entry.key, entry.value));
    }

    final response = await request.close();
    for (final cookie in response.cookies) {
      if (cookie.value.isEmpty || cookie.expires?.isBefore(DateTime.now()) == true) {
        _cookies.remove(cookie.name);
      } else {
        _cookies[cookie.name] = cookie.value;
      }
    }

    final text = await response.transform(utf8.decoder).join();
    final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map<String, dynamic>
          ? decoded['error']?.toString()
          : null;
      throw HttpException(message ?? 'Request failed (${response.statusCode}).');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The server returned an invalid response.');
    }
    return decoded;
  }

  Future<void> login(String login, String password) async {
    await _request('POST', '/auth/login', body: {
      'login': login,
      'password': password,
    });
  }

  Future<List<Map<String, dynamic>>> activities() async {
    final response = await _request('GET', '/activities');
    final items = response['activities'];
    if (items is! List) {
      throw const FormatException('The server returned an invalid activity feed.');
    }
    return items.cast<Map<String, dynamic>>();
  }

  Future<void> addActivity({
    required String title,
    required String sport,
    required double distanceMeters,
    required int seconds,
    required String startedAt,
    required List<Map<String, dynamic>> points,
  }) async {
    await _request('POST', '/activities', body: {
      'title': title,
      'sport_type': sport,
      'distance_m': distanceMeters,
      'moving_time_seconds': seconds,
      'privacy': 'followers',
      'started_at': startedAt,
      'points': points,
    });
  }

  Future<void> kudos(int activityId) async {
    await _request('POST', '/activities/$activityId/kudos');
  }

  Future<void> logout() async {
    await _request('POST', '/auth/logout');
    _cookies.clear();
  }

  void close() => _client.close(force: true);
}

class DaganApp extends StatelessWidget {
  const DaganApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dagan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFC4C02),
          surface: const Color(0xFFF6F7F4),
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F7F4),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF17211F),
        ),
      ),
      home: const DaganHomePage(),
    );
  }
}

class DaganHomePage extends StatefulWidget {
  const DaganHomePage({super.key});

  @override
  State<DaganHomePage> createState() => _DaganHomePageState();
}

class _DaganHomePageState extends State<DaganHomePage> {
  final DaganApi _api = DaganApi();
  final TextEditingController _login = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _signedIn = false;
  bool _passwordVisible = false;
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _activities = [];

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _api.login(_login.text.trim(), _password.text);
      final activities = await _api.activities();
      if (!mounted) return;
      setState(() {
        _signedIn = true;
        _activities = activities;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    try {
      final activities = await _api.activities();
      if (mounted) setState(() => _activities = activities);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _showActivityForm() async {
    final result = await showModalBottomSheet<_NewActivity>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const _ActivityForm(),
    );
    if (result == null) return;
    setState(() => _loading = true);
    try {
      await _api.addActivity(
        title: result.title,
        sport: result.sport,
        distanceMeters: result.distanceKm * 1000,
        seconds: result.seconds,
        startedAt: DateTime.now().toUtc().toIso8601String(),
        points: const [],
      );
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _trackActivity() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => GpsTrackPage(api: _api)),
    );
    if (saved == true) await _refresh();
  }

  Future<void> _giveKudos(Map<String, dynamic> activity) async {
    try {
      await _api.kudos(int.parse(activity['activity_id'].toString()));
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _signOut() async {
    try {
      await _api.logout();
      if (mounted) {
        setState(() {
          _signedIn = false;
          _activities = [];
          _password.clear();
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _api.close();
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/dagan-logo.jpg',
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
            const Text('Dagan', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          if (_signedIn)
            IconButton(
              tooltip: 'Record GPS activity',
              onPressed: _trackActivity,
              icon: const Icon(Icons.gps_fixed),
            ),
          if (_signedIn)
            IconButton(
              tooltip: 'Sign out',
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: _signedIn ? _feed() : _signInForm(),
      floatingActionButton: _signedIn
          ? FloatingActionButton.extended(
              onPressed: _loading ? null : _showActivityForm,
              icon: const Icon(Icons.add),
              label: const Text('Log activity'),
            )
          : null,
    );
  }

  Widget _signInForm() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Welcome back',
                      style:
                          TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('Sign in to your local Dagan server.'),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _login,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email or username',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _password,
                    onSubmitted: (_) => _signIn(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: _passwordVisible ? 'Hide password' : 'Show password',
                        onPressed: () => setState(
                          () => _passwordVisible = !_passwordVisible,
                        ),
                        icon: Icon(
                          _passwordVisible
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                    obscureText: !_passwordVisible,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _loading ? null : _signIn,
                    child: Text(_loading ? 'Connecting…' : 'Sign in'),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Create an account on your Dagan website first.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _feed() {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          Text('Your activity feed',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  )),
          const SizedBox(height: 12),
          if (_loading && _activities.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (_activities.isEmpty)
            const Card(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Your feed is ready. Log your first activity or follow an athlete.'),
              ),
            )
          else
            ..._activities.map(_activityCard),
        ],
      ),
    );
  }

  Widget _activityCard(Map<String, dynamic> activity) {
    final distance =
        (double.tryParse(activity['distance_m'].toString()) ?? 0) / 1000;
    final seconds =
        int.tryParse(activity['moving_time_seconds'].toString()) ?? 0;
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    final time =
        '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
    final viewerKudos = activity['viewer_kudos'] == 1 ||
        activity['viewer_kudos'] == true ||
        int.tryParse(activity['viewer_kudos'].toString()) == 1;
    final kudosCount =
        int.tryParse(activity['kudos_count'].toString()) ?? 0;

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('@${activity['username']} · ${activity['sport_type']}',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text(activity['title'].toString(),
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            if ((activity['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(activity['description'].toString()),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                _stat('${distance.toStringAsFixed(2)} km', 'DISTANCE'),
                const SizedBox(width: 26),
                _stat(time, 'MOVING TIME'),
                const Spacer(),
                IconButton(
                  tooltip: 'Give kudos',
                  onPressed: () => _giveKudos(activity),
                  icon: Icon(viewerKudos ? Icons.favorite : Icons.favorite_border,
                      color: viewerKudos
                          ? Theme.of(context).colorScheme.primary
                          : null),
                ),
                Text('$kudosCount'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text(label,
            style: const TextStyle(fontSize: 10, color: Colors.black54)),
      ],
    );
  }
}

class _NewActivity {
  const _NewActivity(this.title, this.sport, this.distanceKm, this.seconds);

  final String title;
  final String sport;
  final double distanceKm;
  final int seconds;
}

class _ActivityForm extends StatefulWidget {
  const _ActivityForm();

  @override
  State<_ActivityForm> createState() => _ActivityFormState();
}

class _ActivityFormState extends State<_ActivityForm> {
  final _title = TextEditingController();
  final _distance = TextEditingController();
  final _time = TextEditingController();
  String _sport = 'run';

  @override
  void dispose() {
    _title.dispose();
    _distance.dispose();
    _time.dispose();
    super.dispose();
  }

  void _save() {
    final distance = double.tryParse(_distance.text) ?? 0;
    final seconds = int.tryParse(_time.text) ?? 0;
    if (_title.text.trim().isEmpty || distance < 0 || seconds < 0) return;
    Navigator.pop(
      context,
      _NewActivity(_title.text.trim(), _sport, distance, seconds),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        24,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Log an activity',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Activity name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _sport,
            decoration: const InputDecoration(
              labelText: 'Sport',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'run', child: Text('Run')),
              DropdownMenuItem(value: 'ride', child: Text('Ride')),
              DropdownMenuItem(value: 'walk', child: Text('Walk')),
              DropdownMenuItem(value: 'hike', child: Text('Hike')),
              DropdownMenuItem(value: 'workout', child: Text('Workout')),
            ],
            onChanged: (value) => setState(() => _sport = value ?? 'run'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _distance,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Distance (km)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _time,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Time (seconds)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: _save, child: const Text('Save activity')),
        ],
      ),
    );
  }
}

class GpsTrackPage extends StatefulWidget {
  const GpsTrackPage({required this.api, super.key});

  final DaganApi api;

  @override
  State<GpsTrackPage> createState() => _GpsTrackPageState();
}

class _GpsTrackPageState extends State<GpsTrackPage> {
  final TextEditingController _title = TextEditingController(text: 'Outdoor activity');
  final Stopwatch _stopwatch = Stopwatch();
  final List<Map<String, dynamic>> _points = [];
  StreamSubscription<Position>? _positionSubscription;
  Timer? _timer;
  DateTime? _startedAt;
  String _sport = 'run';
  String? _error;
  double _distanceMeters = 0;
  int _elapsedSeconds = 0;
  bool _recording = false;
  bool _readyToSave = false;
  bool _saving = false;

  Future<void> _startRecording() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Turn on device location services to record a route.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError(
          'Dagan needs location permission while the app is open to record GPS.',
        );
      }

      _startedAt = DateTime.now().toUtc();
      _stopwatch
        ..reset()
        ..start();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _elapsedSeconds = _stopwatch.elapsed.inSeconds);
      });
      setState(() {
        _recording = true;
        _readyToSave = false;
        _saving = false;
      });
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        ),
      ).listen(
        _onPosition,
        onError: (Object error) {
          if (mounted) setState(() => _error = 'Unable to read GPS location: $error');
        },
      );
    } catch (error) {
      _stopwatch.stop();
      _timer?.cancel();
      if (mounted) {
        setState(() {
          _recording = false;
          _saving = false;
          _error = error.toString().replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  void _onPosition(Position position) {
    if (!_recording || position.accuracy > 50) return;
    if (_points.length >= 5000) {
      if (_error == null) {
        setState(() => _error = 'Route point limit reached. Finish and save this activity.');
      }
      return;
    }
    final point = <String, dynamic>{
      'latitude': position.latitude,
      'longitude': position.longitude,
      'altitude_m': position.altitude,
      'recorded_at': position.timestamp.toUtc().toIso8601String(),
    };
    if (_points.isNotEmpty) {
      final previous = _points.last;
      _distanceMeters += Geolocator.distanceBetween(
        (previous['latitude'] as num).toDouble(),
        (previous['longitude'] as num).toDouble(),
        position.latitude,
        position.longitude,
      );
    }
    setState(() => _points.add(point));
  }

  Future<void> _finishAndSave() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    if (_recording) {
      await _positionSubscription?.cancel();
      _positionSubscription = null;
      _timer?.cancel();
      _stopwatch.stop();
      setState(() {
        _recording = false;
        _readyToSave = true;
        _elapsedSeconds = _stopwatch.elapsed.inSeconds;
      });
    }
    if (_points.isEmpty || _startedAt == null) {
      setState(() {
        _saving = false;
        _error = 'No GPS points were recorded. Wait for a location fix and try again.';
      });
      return;
    }

    try {
      await widget.api.addActivity(
        title: _title.text.trim().isEmpty ? 'Outdoor activity' : _title.text.trim(),
        sport: _sport,
        distanceMeters: _distanceMeters,
        seconds: _elapsedSeconds,
        startedAt: _startedAt!.toIso8601String(),
        points: _points,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_positionSubscription?.cancel());
    _stopwatch.stop();
    _title.dispose();
    super.dispose();
  }

  String get _formattedTime {
    final hours = _elapsedSeconds ~/ 3600;
    final minutes = (_elapsedSeconds % 3600) ~/ 60;
    final seconds = _elapsedSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GPS activity')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _title,
            enabled: !_recording && !_readyToSave,
            decoration: const InputDecoration(
              labelText: 'Activity name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _sport,
            decoration: const InputDecoration(
              labelText: 'Sport',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'run', child: Text('Run')),
              DropdownMenuItem(value: 'ride', child: Text('Ride')),
              DropdownMenuItem(value: 'walk', child: Text('Walk')),
              DropdownMenuItem(value: 'hike', child: Text('Hike')),
            ],
            onChanged: _recording || _readyToSave
                ? null
                : (value) => setState(() => _sport = value ?? 'run'),
          ),
          const SizedBox(height: 35),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
              child: Column(
                children: [
                  Text(
                    (_distanceMeters / 1000).toStringAsFixed(2),
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const Text('KILOMETERS'),
                  const SizedBox(height: 24),
                  Text(_formattedTime,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const Text('ELAPSED TIME'),
                  const SizedBox(height: 20),
                  Text('${_points.length} GPS points recorded'),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 20),
          if (!_recording && !_readyToSave)
            FilledButton.icon(
              onPressed: _saving ? null : _startRecording,
              icon: const Icon(Icons.play_arrow),
              label: Text(_saving ? 'Checking location…' : 'Start recording'),
            )
          else
            FilledButton.icon(
              onPressed: _saving ? null : _finishAndSave,
              icon: Icon(_readyToSave ? Icons.cloud_upload : Icons.stop),
              label: Text(_saving
                  ? 'Saving activity…'
                  : _readyToSave
                      ? 'Save activity'
                      : 'Finish and save'),
            ),
        ],
      ),
    );
  }
}

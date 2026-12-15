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
      if (cookie.value.isEmpty ||
          cookie.expires?.isBefore(DateTime.now()) == true) {
        _cookies.remove(cookie.name);
      } else {
        _cookies[cookie.name] = cookie.value;
      }
    }

    final text = await response.transform(utf8.decoder).join();
    final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message =
          decoded is Map<String, dynamic> ? decoded['error']?.toString() : null;
      throw HttpException(
          message ?? 'Request failed (${response.statusCode}).');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The server returned an invalid response.');
    }
    return decoded;
  }

  Future<Map<String, dynamic>> login(String login, String password) async {
    final response = await _request('POST', '/auth/login', body: {
      'login': login,
      'password': password,
    });
    final user = response['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException(
          'The server returned an invalid user profile.');
    }
    return user;
  }

  Future<List<Map<String, dynamic>>> activities() async {
    final response = await _request('GET', '/activities');
    final items = response['activities'];
    if (items is! List) {
      throw const FormatException(
          'The server returned an invalid activity feed.');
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

  Future<void> comment(int activityId, String body) async {
    await _request(
      'POST',
      '/activities/$activityId/comments',
      body: {'body': body},
    );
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
  final Map<int, TextEditingController> _commentInputs = {};
  final Set<int> _commentSubmitting = {};
  bool _signedIn = false;
  bool _passwordVisible = false;
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _user;
  List<Map<String, dynamic>> _activities = [];

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await _api.login(_login.text.trim(), _password.text);
      final activities = await _api.activities();
      if (!mounted) return;
      setState(() {
        _signedIn = true;
        _user = user;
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

  Future<void> _postComment(Map<String, dynamic> activity) async {
    final activityId = int.parse(activity['activity_id'].toString());
    final controller = _commentInputs.putIfAbsent(
      activityId,
      TextEditingController.new,
    );
    final body = controller.text.trim();
    if (body.isEmpty || _commentSubmitting.contains(activityId)) return;

    setState(() {
      _commentSubmitting.add(activityId);
      _error = null;
    });
    try {
      await _api.comment(activityId, body);
      controller.clear();
      await _refresh();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _commentSubmitting.remove(activityId));
      }
    }
  }

  Future<void> _signOut() async {
    try {
      await _api.logout();
      if (mounted) {
        setState(() {
          _signedIn = false;
          _user = null;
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
    for (final controller in _commentInputs.values) {
      controller.dispose();
    }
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
                        tooltip: _passwordVisible
                            ? 'Hide password'
                            : 'Show password',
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
          const Text(
            'YOUR COMMUNITY',
            style: TextStyle(
              color: Color(0xFFFC4C02),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Good to see you, ${_greetingName()}.',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          const Text(
            "Here's what your crew has been up to.",
            style: TextStyle(color: Color(0xFF75807B)),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _loading ? null : _showActivityForm,
            icon: const Icon(Icons.add),
            label: const Text('Log activity'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFC4C02),
              foregroundColor: Colors.white,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          ),
          const SizedBox(height: 20),
          if (_loading && _activities.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (_activities.isEmpty)
            _emptyFeedCard()
          else
            ..._activities.map(_activityCard),
          const SizedBox(height: 4),
          _dashboardTip(),
        ],
      ),
    );
  }

  String _greetingName() {
    final firstName = (_user?['first_name'] ?? '').toString().trim();
    if (firstName.isNotEmpty) return firstName;
    final username = (_user?['username'] ?? '').toString().trim();
    return username.isEmpty ? 'there' : username;
  }

  Widget _emptyFeedCard() {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE6E9E4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.north_east, color: Color(0xFFFC4C02), size: 30),
            const SizedBox(height: 12),
            Text(
              'Your feed starts here',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            const Text(
              'Log your first activity or follow an athlete to see their public and followers-only activities.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF75807B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dashboardTip() {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE6E9E4)),
      ),
      child: const Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'KEEP MOVING',
              style: TextStyle(
                color: Color(0xFFFC4C02),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Make today count.',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 6),
            Text(
              'Every logged activity adds to your story. Your visibility is always in your control.',
              style: TextStyle(color: Color(0xFF75807B)),
            ),
          ],
        ),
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
    final kudosCount = int.tryParse(activity['kudos_count'].toString()) ?? 0;
    final activityId = int.parse(activity['activity_id'].toString());
    final username = (activity['username'] ?? '').toString();
    final privacy = (activity['privacy'] ?? '').toString();
    final elevation = double.tryParse(activity['elevation_gain_m'].toString());
    final comments = activity['comments'] is List
        ? (activity['comments'] as List)
            .whereType<Map<String, dynamic>>()
            .toList()
        : <Map<String, dynamic>>[];
    final commentCount =
        int.tryParse(activity['comments_count'].toString()) ?? comments.length;
    final commentController = _commentInputs.putIfAbsent(
      activityId,
      TextEditingController.new,
    );

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE6E9E4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: const Color(0xFFE8F3EE),
                  child: Text(
                    username.isEmpty ? '?' : username[0].toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFF146B55),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        username,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        _formatActivityDate(activity['started_at']),
                        style: const TextStyle(
                          color: Color(0xFF75807B),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (privacy.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F4F1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      privacy,
                      style: const TextStyle(
                        color: Color(0xFF69736E),
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              activity['sport_type'].toString().toUpperCase(),
              style: const TextStyle(
                color: Color(0xFFFC4C02),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              activity['title'].toString(),
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if ((activity['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                activity['description'].toString(),
                style: const TextStyle(color: Color(0xFF5D6862)),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _stat(distance.toStringAsFixed(2), 'KM'),
                ),
                Expanded(child: _stat(time, 'TIME')),
                if (elevation != null)
                  Expanded(
                    child: _stat(elevation.toStringAsFixed(0), 'METERS UP'),
                  ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: Color(0xFFEDF0EC)),
            ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _giveKudos(activity),
                  icon: Icon(
                    viewerKudos ? Icons.favorite : Icons.favorite_border,
                    color: viewerKudos ? const Color(0xFFFC4C02) : null,
                    size: 19,
                  ),
                  label: Text('Kudos $kudosCount'),
                  style: TextButton.styleFrom(
                    foregroundColor:
                        viewerKudos ? const Color(0xFFFC4C02) : null,
                    padding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(width: 20),
                Icon(
                  Icons.mode_comment_outlined,
                  size: 17,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 5),
                Text(
                  '$commentCount comments',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                ),
              ],
            ),
            for (final comment in comments)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: RichText(
                  text: TextSpan(
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF58635E),
                        ),
                    children: [
                      TextSpan(
                        text: '${comment['username']} ',
                        style: const TextStyle(
                          color: Color(0xFF17211F),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: comment['body']?.toString() ?? ''),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: commentController,
              maxLength: 1000,
              onSubmitted: (_) => _postComment(activity),
              decoration: InputDecoration(
                hintText: 'Leave some encouragement…',
                counterText: '',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                suffixIcon: IconButton(
                  tooltip: 'Post comment',
                  onPressed: _commentSubmitting.contains(activityId)
                      ? null
                      : () => _postComment(activity),
                  icon: const Icon(Icons.send, size: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatActivityDate(dynamic value) {
    final raw = value?.toString() ?? '';
    if (raw.isEmpty) return '';
    var normalized = raw.replaceFirst(' ', 'T');
    if (!RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(normalized)) {
      normalized = '${normalized}Z';
    }
    final date = DateTime.tryParse(normalized)?.toUtc();
    if (date == null) return raw;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '${months[date.month - 1]} ${date.day}, ${date.year} · '
        '$hour:$minute $period UTC';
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
        if (mounted) {
          setState(() => _elapsedSeconds = _stopwatch.elapsed.inSeconds);
        }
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
          if (mounted) {
            setState(() => _error = 'Unable to read GPS location: $error');
          }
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

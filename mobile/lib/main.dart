import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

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
    if (_cookies.isNotEmpty) {
      request.headers.set(
        HttpHeaders.cookieHeader,
        _cookies.entries
            .map((entry) => '${entry.key}=${entry.value}')
            .join('; '),
      );
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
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

  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final response = await _request('POST', '/auth/register', body: {
      'username': username,
      'email': email,
      'password': password,
    });
    final user = response['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException(
          'The server returned an invalid user profile.');
    }
    return user;
  }

  Future<Map<String, dynamic>> updateProfile({
    required String username,
    required String email,
    required String firstName,
    required String lastName,
    required String currentPassword,
    required String newPassword,
    required String passwordConfirmation,
  }) async {
    final response = await _request('PUT', '/me', body: {
      'username': username,
      'email': email,
      'first_name': firstName,
      'last_name': lastName,
      'current_password': currentPassword,
      'new_password': newPassword,
      'password_confirmation': passwordConfirmation,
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
    required String privacy,
    required double distanceMeters,
    required int seconds,
    required String startedAt,
    required List<Map<String, dynamic>> points,
    int? liveSessionId,
  }) async {
    final body = <String, dynamic>{
      'title': title,
      'sport_type': sport,
      'distance_m': distanceMeters,
      'moving_time_seconds': seconds,
      'privacy': privacy,
      'started_at': startedAt,
      'points': points,
    };
    if (liveSessionId != null) body['live_session_id'] = liveSessionId;
    await _request('POST', '/activities', body: body);
  }

  Future<int> startLiveSession({
    required String title,
    required String sport,
    required String privacy,
    required String startedAt,
  }) async {
    final response = await _request('POST', '/live', body: {
      'title': title,
      'sport_type': sport,
      'privacy': privacy,
      'started_at': startedAt,
    });
    final sessionId = response['live_session_id'];
    if (sessionId is! int) {
      throw const FormatException(
          'The server returned an invalid live session.');
    }
    return sessionId;
  }

  Future<void> appendLivePoints(
    int sessionId,
    List<Map<String, dynamic>> points,
  ) async {
    await _request('POST', '/live/$sessionId/points', body: {
      'points': points,
    });
  }

  Future<void> stopLiveSession(int sessionId) async {
    await _request('POST', '/live/$sessionId/stop');
  }

  Future<List<Map<String, dynamic>>> liveSessions() async {
    final response = await _request('GET', '/live');
    final sessions = response['sessions'];
    if (sessions is! List) {
      throw const FormatException(
          'The server returned an invalid live activity list.');
    }
    return sessions.cast<Map<String, dynamic>>();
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

  Future<void> deleteActivity(int activityId) async {
    await _request('DELETE', '/activities/$activityId');
  }

  Future<List<Map<String, dynamic>>> athletes() async {
    final response = await _request('GET', '/athletes');
    final items = response['athletes'];
    if (items is! List) {
      throw const FormatException(
          'The server returned an invalid athlete list.');
    }
    return items.cast<Map<String, dynamic>>();
  }

  Future<void> toggleFollow(int athleteId) async {
    await _request('POST', '/athletes/$athleteId/follow');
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
  final TextEditingController _registerUsername = TextEditingController();
  final TextEditingController _registerEmail = TextEditingController();
  final TextEditingController _registerPassword = TextEditingController();
  final Map<int, TextEditingController> _commentInputs = {};
  final Set<int> _commentSubmitting = {};
  bool _signedIn = false;
  bool _isRegistering = false;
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

  Future<void> _createAccount() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await _api.register(
        username: _registerUsername.text.trim(),
        email: _registerEmail.text.trim(),
        password: _registerPassword.text,
      );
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

  void _switchAuthMode(bool registering) {
    setState(() {
      _isRegistering = registering;
      _error = null;
      _passwordVisible = false;
    });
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
        privacy: result.privacy,
        distanceMeters: result.distanceMeters,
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

  Future<void> _openAthletes() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _AthletesPage(api: _api)),
    );
    if (mounted) await _refresh();
  }

  Future<void> _openLiveMap() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _LiveSessionsPage(api: _api)),
    );
  }

  Future<void> _openProfile() async {
    final user = _user;
    if (user == null) return;
    final updatedUser = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _ProfilePage(api: _api, user: user),
      ),
    );
    if (updatedUser != null && mounted) {
      setState(() => _user = updatedUser);
    }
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

  Future<void> _confirmDeleteActivity(
    Map<String, dynamic> activity,
  ) async {
    final activityId = int.parse(activity['activity_id'].toString());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete activity?'),
        content: const Text(
          'This will permanently delete the activity and its comments. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFC4C02),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _api.deleteActivity(activityId);
      if (!mounted) return;
      setState(() {
        _activities.removeWhere(
          (item) => item['activity_id'].toString() == activityId.toString(),
        );
      });
      _commentInputs.remove(activityId)?.dispose();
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
    _registerUsername.dispose();
    _registerEmail.dispose();
    _registerPassword.dispose();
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
              tooltip: 'Edit profile',
              onPressed: _openProfile,
              icon: const Icon(Icons.account_circle_outlined),
            ),
          if (_signedIn)
            PopupMenuButton<String>(
              tooltip: 'Explore',
              onSelected: (value) {
                if (value == 'athletes') {
                  unawaited(_openAthletes());
                } else {
                  unawaited(_openLiveMap());
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'athletes',
                  child: Text('Find athletes'),
                ),
                PopupMenuItem(
                  value: 'live',
                  child: Text('Live activities'),
                ),
              ],
              icon: const Icon(Icons.explore_outlined),
            ),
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
                  Text(
                    _isRegistering ? 'Create your account' : 'Welcome back',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isRegistering
                        ? 'Join your local Dagan fitness community.'
                        : 'Sign in to your local Dagan server.',
                  ),
                  const SizedBox(height: 24),
                  if (_isRegistering) ...[
                    TextField(
                      controller: _registerUsername,
                      textCapitalization: TextCapitalization.none,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _registerEmail,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else ...[
                    TextField(
                      controller: _login,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email or username',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    controller: _isRegistering ? _registerPassword : _password,
                    onSubmitted: (_) =>
                        _isRegistering ? _createAccount() : _signIn(),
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
                  if (_isRegistering) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Password must be at least 10 characters.',
                      style: TextStyle(color: Colors.black54, fontSize: 12),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _loading
                        ? null
                        : _isRegistering
                            ? _createAccount
                            : _signIn,
                    child: Text(
                      _loading
                          ? 'Connecting…'
                          : _isRegistering
                              ? 'Create account'
                              : 'Sign in',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => _switchAuthMode(!_isRegistering),
                    child: Text(
                      _isRegistering
                          ? 'Already have an account? Sign in'
                          : 'New to Dagan? Create an account',
                    ),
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
    final distance = double.tryParse(activity['distance_m'].toString()) ?? 0;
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
    final isOwner =
        activity['user_id'].toString() == (_user?['user_id'] ?? '').toString();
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
                if (privacy.isNotEmpty || isOwner)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (privacy.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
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
                      if (isOwner)
                        PopupMenuButton<String>(
                          tooltip: 'Activity options',
                          padding: EdgeInsets.zero,
                          onSelected: (value) {
                            if (value == 'delete') {
                              _confirmDeleteActivity(activity);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline),
                                  SizedBox(width: 8),
                                  Text('Delete activity'),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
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
                  child: _stat(distance.toStringAsFixed(0), 'M'),
                ),
                Expanded(child: _stat(time, 'TIME')),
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

class _AthletesPage extends StatefulWidget {
  const _AthletesPage({required this.api});

  final DaganApi api;

  @override
  State<_AthletesPage> createState() => _AthletesPageState();
}

class _AthletesPageState extends State<_AthletesPage> {
  List<Map<String, dynamic>> _athletes = [];
  final Set<int> _busyAthletes = {};
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAthletes());
  }

  Future<void> _loadAthletes() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final athletes = await widget.api.athletes();
      if (mounted) setState(() => _athletes = athletes);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow(Map<String, dynamic> athlete) async {
    final athleteId = int.parse(athlete['user_id'].toString());
    if (_busyAthletes.contains(athleteId)) return;
    setState(() {
      _busyAthletes.add(athleteId);
      _error = null;
    });
    try {
      await widget.api.toggleFollow(athleteId);
      await _loadAthletes();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busyAthletes.remove(athleteId));
    }
  }

  bool _isFollowing(Map<String, dynamic> athlete) {
    final value = athlete['is_following'];
    return value == true || value == 1 || int.tryParse(value.toString()) == 1;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find athletes')),
      body: RefreshIndicator(
        onRefresh: _loadAthletes,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'YOUR LOCAL COMMUNITY',
              style: TextStyle(
                color: Color(0xFFFC4C02),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Find athletes',
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Follow people to see their followers-only activities in your feed.',
              style: TextStyle(color: Color(0xFF75807B)),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            if (_loading && _athletes.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_athletes.isEmpty)
              const Card(
                color: Colors.white,
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    "You're the first one here. Invite friends to join Dagan and build your local fitness community.",
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ..._athletes.map(_athleteCard),
          ],
        ),
      ),
    );
  }

  Widget _athleteCard(Map<String, dynamic> athlete) {
    final athleteId = int.parse(athlete['user_id'].toString());
    final username = athlete['username'].toString();
    final name = [
      (athlete['first_name'] ?? '').toString().trim(),
      (athlete['last_name'] ?? '').toString().trim(),
    ].where((part) => part.isNotEmpty).join(' ');
    final following = _isFollowing(athlete);

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xFFE6E9E4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            CircleAvatar(
              radius: 23,
              backgroundColor: const Color(0xFFE8F3EE),
              child: Text(
                username.isEmpty ? '?' : username[0].toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF146B55),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isEmpty ? username : name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '@$username',
                    style: const TextStyle(
                      color: Color(0xFF75807B),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: _busyAthletes.contains(athleteId)
                  ? null
                  : () => _toggleFollow(athlete),
              style: OutlinedButton.styleFrom(
                foregroundColor: following
                    ? const Color(0xFF146B55)
                    : const Color(0xFFFC4C02),
                side: BorderSide(
                  color: following
                      ? const Color(0xFF146B55)
                      : const Color(0xFFFC4C02),
                ),
              ),
              child: Text(
                _busyAthletes.contains(athleteId)
                    ? '…'
                    : following
                        ? 'Following'
                        : 'Follow',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage({required this.api, required this.user});

  final DaganApi api;
  final Map<String, dynamic> user;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  late final TextEditingController _username;
  late final TextEditingController _email;
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  final TextEditingController _currentPassword = TextEditingController();
  final TextEditingController _newPassword = TextEditingController();
  final TextEditingController _passwordConfirmation = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _username = TextEditingController(
      text: (widget.user['username'] ?? '').toString(),
    );
    _email = TextEditingController(
      text: (widget.user['email'] ?? '').toString(),
    );
    _firstName = TextEditingController(
      text: (widget.user['first_name'] ?? '').toString(),
    );
    _lastName = TextEditingController(
      text: (widget.user['last_name'] ?? '').toString(),
    );
  }

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _passwordConfirmation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final user = await widget.api.updateProfile(
        username: _username.text.trim(),
        email: _email.text.trim(),
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        currentPassword: _currentPassword.text,
        newPassword: _newPassword.text,
        passwordConfirmation: _passwordConfirmation.text,
      );
      if (mounted) Navigator.of(context).pop(user);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _username,
            autocorrect: false,
            textCapitalization: TextCapitalization.none,
            decoration: const InputDecoration(
              labelText: 'Username',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _firstName,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'First name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _lastName,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Last name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 26),
          Text(
            'Change password',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Leave password fields blank to keep your current password.',
            style: TextStyle(color: Color(0xFF75807B)),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _currentPassword,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(
              labelText: 'Current password',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _newPassword,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'New password (at least 10 characters)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _passwordConfirmation,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirm new password',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFC4C02),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: Text(_saving ? 'Saving…' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}

class _NewActivity {
  const _NewActivity(
    this.title,
    this.sport,
    this.privacy,
    this.distanceMeters,
    this.seconds,
  );

  final String title;
  final String sport;
  final String privacy;
  final double distanceMeters;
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
  String _privacy = 'followers';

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
      _NewActivity(_title.text.trim(), _sport, _privacy, distance, seconds),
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
          DropdownButtonFormField<String>(
            initialValue: _privacy,
            decoration: const InputDecoration(
              labelText: 'Who can see this?',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'public', child: Text('Everyone')),
              DropdownMenuItem(
                value: 'followers',
                child: Text('Followers'),
              ),
              DropdownMenuItem(
                value: 'private',
                child: Text('Only me (Private)'),
              ),
            ],
            onChanged: (value) =>
                setState(() => _privacy = value ?? 'followers'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _distance,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Distance (m)',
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
  final TextEditingController _title =
      TextEditingController(text: 'Outdoor activity');
  final Stopwatch _stopwatch = Stopwatch();
  final List<Map<String, dynamic>> _points = [];
  final List<Map<String, dynamic>> _pendingLivePoints = [];
  StreamSubscription<Position>? _positionSubscription;
  Timer? _timer;
  Timer? _liveHeartbeat;
  Future<void>? _liveFlush;
  DateTime? _startedAt;
  int? _liveSessionId;
  String _sport = 'run';
  String _privacy = 'followers';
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
      _liveSessionId = await widget.api.startLiveSession(
        title: _title.text.trim().isEmpty
            ? 'Outdoor activity'
            : _title.text.trim(),
        sport: _sport,
        privacy: _privacy,
        startedAt: _startedAt!.toIso8601String(),
      );
      _stopwatch
        ..reset()
        ..start();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _elapsedSeconds = _stopwatch.elapsed.inSeconds);
        }
      });
      _liveHeartbeat = Timer.periodic(
        const Duration(seconds: 5),
        (_) => unawaited(_flushLivePoints()),
      );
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
      _liveHeartbeat?.cancel();
      final sessionId = _liveSessionId;
      _liveSessionId = null;
      var message = error.toString().replaceFirst('Bad state: ', '');
      if (sessionId != null) {
        try {
          await widget.api.stopLiveSession(sessionId);
        } catch (cleanupError) {
          message = '$message Live sharing cleanup failed: $cleanupError';
        }
      }
      if (mounted) {
        setState(() {
          _recording = false;
          _saving = false;
          _error = message;
        });
      }
    }
  }

  void _onPosition(Position position) {
    if (!_recording || position.accuracy > 50) return;
    if (_points.length >= 5000) {
      if (_error == null) {
        setState(() => _error =
            'Route point limit reached. Finish and save this activity.');
      }
      return;
    }
    final point = <String, dynamic>{
      'sequence_no': _points.length + 1,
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
    setState(() {
      _points.add(point);
      _pendingLivePoints.add(point);
    });
  }

  Future<void> _flushLivePoints() async {
    final sessionId = _liveSessionId;
    if (sessionId == null) return;
    final activeFlush = _liveFlush;
    if (activeFlush != null) {
      await activeFlush;
      return;
    }

    final batch = List<Map<String, dynamic>>.of(_pendingLivePoints);
    _pendingLivePoints.clear();
    final request = _sendLiveBatch(sessionId, batch);
    _liveFlush = request;
    await request;
    _liveFlush = null;
  }

  Future<void> _sendLiveBatch(
    int sessionId,
    List<Map<String, dynamic>> batch,
  ) async {
    try {
      await widget.api.appendLivePoints(sessionId, batch);
    } catch (error) {
      _pendingLivePoints.insertAll(0, batch);
      if (mounted) {
        setState(() => _error = 'Live map update failed: $error');
      }
    }
  }

  Future<void> _discardRecording() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard recording?'),
        content: const Text(
          'This recording will not be saved, and live sharing will stop.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep recording'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFC4C02),
              foregroundColor: Colors.white,
            ),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final sessionId = _liveSessionId;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _timer?.cancel();
    _liveHeartbeat?.cancel();
    _stopwatch.stop();
    try {
      if (sessionId != null) await widget.api.stopLiveSession(sessionId);
      _liveSessionId = null;
      if (mounted) Navigator.of(context).pop(false);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not stop live sharing: $error');
      }
    }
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
      _liveHeartbeat?.cancel();
      final sessionId = _liveSessionId;
      if (sessionId != null) {
        try {
          await widget.api.stopLiveSession(sessionId);
        } catch (error) {
          if (mounted) {
            setState(() => _error = 'Could not stop live sharing: $error');
          }
        }
        _liveSessionId = null;
      }
      setState(() {
        _saving = false;
        _error =
            'No GPS points were recorded. Wait for a location fix and try again.';
      });
      return;
    }

    try {
      await _flushLivePoints();
      await widget.api.addActivity(
        title: _title.text.trim().isEmpty
            ? 'Outdoor activity'
            : _title.text.trim(),
        sport: _sport,
        privacy: _privacy,
        distanceMeters: _distanceMeters,
        seconds: _elapsedSeconds,
        startedAt: _startedAt!.toIso8601String(),
        points: _points,
        liveSessionId: _liveSessionId,
      );
      _liveHeartbeat?.cancel();
      _liveSessionId = null;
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
    _liveHeartbeat?.cancel();
    unawaited(_positionSubscription?.cancel());
    _stopwatch.stop();
    final liveSessionId = _liveSessionId;
    if (liveSessionId != null) {
      unawaited(_stopLiveInBackground(liveSessionId));
    }
    _title.dispose();
    super.dispose();
  }

  Future<void> _stopLiveInBackground(int sessionId) async {
    try {
      await widget.api.stopLiveSession(sessionId);
    } catch (error) {
      debugPrint('Unable to stop live session during page cleanup: $error');
    }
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
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _privacy,
            decoration: const InputDecoration(
              labelText: 'Who can see this?',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'public', child: Text('Everyone')),
              DropdownMenuItem(
                value: 'followers',
                child: Text('Followers'),
              ),
              DropdownMenuItem(
                value: 'private',
                child: Text('Only me (Private)'),
              ),
            ],
            onChanged: _recording || _readyToSave
                ? null
                : (value) => setState(() => _privacy = value ?? 'followers'),
          ),
          const SizedBox(height: 35),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
              child: Column(
                children: [
                  Text(
                    _distanceMeters.toStringAsFixed(0),
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const Text('METERS'),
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
          if (_points.isNotEmpty) ...[
            const SizedBox(height: 16),
            _RouteMap(
              points: _points,
              height: 280,
              followLatest: _recording,
            ),
          ],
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: _saving ? null : _finishAndSave,
                  icon: Icon(_readyToSave ? Icons.cloud_upload : Icons.stop),
                  label: Text(_saving
                      ? 'Saving activity…'
                      : _readyToSave
                          ? 'Save activity'
                          : 'Finish and save'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _discardRecording,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Discard recording'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LiveSessionsPage extends StatefulWidget {
  const _LiveSessionsPage({required this.api});

  final DaganApi api;

  @override
  State<_LiveSessionsPage> createState() => _LiveSessionsPageState();
}

class _LiveSessionsPageState extends State<_LiveSessionsPage> {
  Timer? _refreshTimer;
  List<Map<String, dynamic>> _sessions = [];
  String? _error;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_refresh()),
    );
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final sessions = await widget.api.liveSessions();
      if (mounted) {
        setState(() {
          _sessions = sessions;
          _error = null;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _openSession(Map<String, dynamic> session) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _LiveSessionMapPage(api: widget.api, session: session),
      ),
    );
    if (mounted) await _refresh();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live activities')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  if (_sessions.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No live activities are visible right now.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  for (final session in _sessions)
                    Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.directions_run),
                        ),
                        title: Text(
                          '${session['username']} · ${session['title']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${session['sport_type']} · ${session['privacy']} · ${(session['points'] as List?)?.length ?? 0} points',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openSession(session),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _LiveSessionMapPage extends StatefulWidget {
  const _LiveSessionMapPage({
    required this.api,
    required this.session,
  });

  final DaganApi api;
  final Map<String, dynamic> session;

  @override
  State<_LiveSessionMapPage> createState() => _LiveSessionMapPageState();
}

class _LiveSessionMapPageState extends State<_LiveSessionMapPage> {
  Timer? _refreshTimer;
  late Map<String, dynamic> _session = widget.session;
  bool _ended = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_refresh()),
    );
  }

  Future<void> _refresh() async {
    try {
      final sessions = await widget.api.liveSessions();
      final sessionId = widget.session['live_session_id'].toString();
      final matches = sessions.where(
        (item) => item['live_session_id'].toString() == sessionId,
      );
      if (!mounted) return;
      if (matches.isEmpty) {
        setState(() => _ended = true);
      } else {
        setState(() {
          _session = matches.first;
          _ended = false;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final points = _session['points'] is List
        ? (_session['points'] as List)
            .whereType<Map<String, dynamic>>()
            .toList()
        : <Map<String, dynamic>>[];
    return Scaffold(
      appBar:
          AppBar(title: Text(_session['username']?.toString() ?? 'Live route')),
      body: Column(
        children: [
          if (_ended)
            const MaterialBanner(
              content: Text('This activity is no longer being shared live.'),
              actions: [SizedBox.shrink()],
            ),
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              actions: [
                TextButton(onPressed: _refresh, child: const Text('Retry'))
              ],
            ),
          Expanded(
            child: _RouteMap(
              points: points,
              height: double.infinity,
              followLatest: !_ended,
            ),
          ),
          ListTile(
            title: Text(_session['title']?.toString() ?? 'Live activity'),
            subtitle: Text(
              '${_session['sport_type']} · ${_session['privacy']} · ${points.length} points',
            ),
            trailing: _ended
                ? null
                : const Icon(Icons.radio_button_checked, color: Colors.red),
          ),
        ],
      ),
    );
  }
}

class _RouteMap extends StatefulWidget {
  const _RouteMap({
    required this.points,
    this.height = 300,
    this.followLatest = false,
  });

  final List<Map<String, dynamic>> points;
  final double height;
  final bool followLatest;

  @override
  State<_RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<_RouteMap> {
  final MapController _mapController = MapController();
  bool _mapReady = false;

  double? _coordinateValue(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  List<LatLng> _coordinates() {
    final coordinates = <LatLng>[];
    for (final point in widget.points) {
      final latitude = _coordinateValue(point['latitude']);
      final longitude = _coordinateValue(point['longitude']);
      if (latitude == null ||
          longitude == null ||
          latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180) {
        continue;
      }
      coordinates.add(LatLng(latitude, longitude));
    }
    return coordinates;
  }

  @override
  void didUpdateWidget(covariant _RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSequence = oldWidget.points.isEmpty
        ? null
        : oldWidget.points.last['sequence_no']?.toString();
    final newSequence = widget.points.isEmpty
        ? null
        : widget.points.last['sequence_no']?.toString();
    if (widget.followLatest &&
        (widget.points.length != oldWidget.points.length ||
            newSequence != oldSequence) &&
        _mapReady) {
      _centerOnLatest();
    }
  }

  void _centerOnLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) return;
      final coordinates = _coordinates();
      if (coordinates.isEmpty) return;
      _mapController.move(coordinates.last, _mapController.camera.zoom);
    });
  }

  @override
  Widget build(BuildContext context) {
    final coordinates = _coordinates();
    if (coordinates.isEmpty) {
      return SizedBox(
        height: widget.height.isFinite ? widget.height : null,
        child: const Center(child: Text('Waiting for GPS location…')),
      );
    }

    return SizedBox(
      height: widget.height.isFinite ? widget.height : null,
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: coordinates.last,
          initialZoom: 15,
          onMapReady: () {
            _mapReady = true;
            if (widget.followLatest) _centerOnLatest();
          },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.dagan.dagan_mobile',
          ),
          if (coordinates.length > 1)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: coordinates,
                  color: const Color(0xFFFC4C02),
                  strokeWidth: 5,
                ),
              ],
            ),
          MarkerLayer(
            markers: [
              Marker(
                point: coordinates.last,
                width: 40,
                height: 40,
                child: const Icon(
                  Icons.location_on,
                  color: Color(0xFF146B55),
                  size: 38,
                ),
              ),
            ],
          ),
          ExpandableAttributionLayer(
            adjacentPersistentChild: GestureDetector(
              onTap: () => unawaited(
                launchUrl(
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                ),
              ),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Text('© OpenStreetMap contributors'),
              ),
            ),
            expandedBuilder: (context) => const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Map data © OpenStreetMap contributors'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }
}

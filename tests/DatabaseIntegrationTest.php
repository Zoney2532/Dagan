<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use App\Core\Database;
use App\Models\Activity;
use App\Models\LiveSession;
use App\Models\User;
use App\Services\ActivityInput;
use App\Services\LiveSessionInput;
use App\Services\ProfileInput;

$pdo = Database::connection();
$suffix = bin2hex(random_bytes(8));
$username = 'dagan_test_' . $suffix;
$email = 'dagan.' . $suffix . '@example.test';
$userId = User::create($username, $email, 'temporary-test-password');
$viewerId = null;

try {
    $user = User::findById($userId);
    $login = User::findForLogin($email);
    if ($user === null || $login === null || !password_verify('temporary-test-password', $login['password_hash'])) {
        throw new RuntimeException('User creation or lookup failed.');
    }

    $profile = ProfileInput::validate([
        'username' => $username,
        'email' => $email,
        'first_name' => 'Test',
        'last_name' => 'Athlete',
    ]);
    User::updateProfile($userId, $profile);
    $updatedUser = User::findById($userId);
    if ($updatedUser === null
        || $updatedUser['first_name'] !== 'Test'
        || $updatedUser['last_name'] !== 'Athlete') {
        throw new RuntimeException('Profile information was not updated.');
    }

    $passwordChange = ProfileInput::validate([
        'username' => $username,
        'email' => $email,
        'first_name' => 'Test',
        'last_name' => 'Athlete',
        'current_password' => 'incorrect-current-password',
        'new_password' => 'new-temporary-password',
        'password_confirmation' => 'new-temporary-password',
    ]);
    try {
        User::updateProfile($userId, $passwordChange);
        throw new RuntimeException('An incorrect current password was accepted.');
    } catch (InvalidArgumentException $error) {
        if ($error->getMessage() !== 'Your current password is incorrect.') {
            throw $error;
        }
    }

    $passwordChange['current_password'] = 'temporary-test-password';
    User::updateProfile($userId, $passwordChange);
    $updatedLogin = User::findForLogin($username);
    if ($updatedLogin === null
        || !password_verify('new-temporary-password', $updatedLogin['password_hash'])) {
        throw new RuntimeException('The password was not changed successfully.');
    }

    $viewerId = User::create(
        'dagan_viewer_' . $suffix,
        'dagan.viewer.' . $suffix . '@example.test',
        'temporary-test-password'
    );
    $liveSessionId = LiveSession::start(
        $userId,
        'Private live route',
        'run',
        'private',
        gmdate('Y-m-d H:i:s')
    );
    $livePoints = LiveSessionInput::validatePoints([
        [
            'sequence_no' => 1,
            'latitude' => 14.5995,
            'longitude' => 120.9842,
            'recorded_at' => gmdate('Y-m-d\TH:i:s\Z'),
        ],
    ]);
    LiveSession::appendPoints($liveSessionId, $userId, $livePoints);
    $livePoints[0]['latitude'] = 14.5996;
    LiveSession::appendPoints($liveSessionId, $userId, $livePoints);
    $ownerSessions = LiveSession::visibleTo($userId);
    $viewerSessions = LiveSession::visibleTo($viewerId);
    if (!in_array($liveSessionId, array_map(
        static fn (array $session): int => (int) $session['live_session_id'],
        $ownerSessions
    ), true) || in_array($liveSessionId, array_map(
        static fn (array $session): int => (int) $session['live_session_id'],
        $viewerSessions
    ), true)) {
        throw new RuntimeException('Private live session visibility was not enforced.');
    }
    $ownedLiveSession = null;
    foreach ($ownerSessions as $session) {
        if ((int) $session['live_session_id'] === $liveSessionId) {
            $ownedLiveSession = $session;
            break;
        }
    }
    $visibleLivePoints = $ownedLiveSession['points'] ?? [];
    if (count($visibleLivePoints) !== 1
        || (float) $visibleLivePoints[0]['latitude'] !== 14.5996) {
        throw new RuntimeException('Retrying a live location update duplicated its route point.');
    }
    if (LiveSession::deleteOwned($liveSessionId, $viewerId)) {
        throw new RuntimeException('Another user was able to stop a live session.');
    }

    $validated = ActivityInput::validate([
        'sport_type' => 'run',
        'title' => 'Temporary database test',
        'description' => 'This row is removed automatically.',
        'distance_m' => 1200,
        'moving_time_seconds' => 420,
        'privacy' => 'private',
        'started_at' => gmdate('Y-m-d\TH:i:s\Z'),
        'points' => [
            ['latitude' => 14.5995, 'longitude' => 120.9842],
        ],
    ]);
    $activityId = Activity::create(
        $userId,
        $validated['activity'],
        $validated['points'],
        $liveSessionId
    );
    if (in_array($liveSessionId, array_map(
        static fn (array $session): int => (int) $session['live_session_id'],
        LiveSession::visibleTo($userId)
    ), true)) {
        throw new RuntimeException('Saving an activity did not stop its live session.');
    }

    if (Activity::findAccessible($activityId, $userId) === null
        || Activity::findAccessible($activityId, $userId + 1) !== null) {
        throw new RuntimeException('Private activity visibility was not enforced.');
    }
    if (!in_array($activityId, array_map(
        static fn (array $activity): int => (int) $activity['activity_id'],
        Activity::feedFor($userId)
    ), true)) {
        throw new RuntimeException('The owner activity feed did not include its activity.');
    }
    if (count(Activity::pointsFor($activityId)) !== 1) {
        throw new RuntimeException('Activity route points were not stored.');
    }

    $publicLiveId = LiveSession::start(
        $userId,
        'Public live route',
        'ride',
        'public',
        gmdate('Y-m-d H:i:s')
    );
    LiveSession::appendPoints($publicLiveId, $userId, []);
    $viewerSessions = LiveSession::visibleTo($viewerId);
    if (!in_array($publicLiveId, array_map(
        static fn (array $session): int => (int) $session['live_session_id'],
        $viewerSessions
    ), true)) {
        throw new RuntimeException('Public live session was not visible to another user.');
    }
    LiveSession::deleteOwned($publicLiveId, $userId);

    $followersLiveId = LiveSession::start(
        $userId,
        'Followers live route',
        'walk',
        'followers',
        gmdate('Y-m-d H:i:s')
    );
    LiveSession::appendPoints($followersLiveId, $userId, []);
    if (in_array($followersLiveId, array_map(
        static fn (array $session): int => (int) $session['live_session_id'],
        LiveSession::visibleTo($viewerId)
    ), true)) {
        throw new RuntimeException('Followers-only live session was visible to a non-follower.');
    }
    $follow = $pdo->prepare(
        'INSERT INTO follows (user_id, followed_user_id) VALUES (?, ?)'
    );
    $follow->execute([$viewerId, $userId]);
    $viewerSessions = LiveSession::visibleTo($viewerId);
    if (!in_array($followersLiveId, array_map(
        static fn (array $session): int => (int) $session['live_session_id'],
        $viewerSessions
    ), true)) {
        throw new RuntimeException('Followers-only live session was hidden from a follower.');
    }
    LiveSession::deleteOwned($followersLiveId, $userId);
    $pdo->prepare('DELETE FROM follows WHERE user_id = ? AND followed_user_id = ?')
        ->execute([$viewerId, $userId]);

    $expiredLiveId = LiveSession::start(
        $userId,
        'Expired live route',
        'hike',
        'public',
        gmdate('Y-m-d H:i:s')
    );
    $pdo->prepare(
        'UPDATE live_sessions SET updated_at = CURRENT_TIMESTAMP - INTERVAL 31 SECOND
         WHERE live_session_id = ?'
    )->execute([$expiredLiveId]);
    LiveSession::visibleTo($userId);
    $expiredCount = $pdo->prepare(
        'SELECT COUNT(*) FROM live_sessions WHERE live_session_id = ?'
    );
    $expiredCount->execute([$expiredLiveId]);
    if ((int) $expiredCount->fetchColumn() !== 0) {
        throw new RuntimeException('An abandoned live session was not removed.');
    }
    if (!Activity::toggleKudos($activityId, $userId)
        || Activity::toggleKudos($activityId, $userId)) {
        throw new RuntimeException('Kudos toggle did not add and remove correctly.');
    }

    Activity::addComment($activityId, $userId, 'Nice run!');
    $comments = Activity::commentsForActivities([$activityId]);
    if (count($comments[$activityId] ?? []) !== 1) {
        throw new RuntimeException('Activity comments could not be loaded.');
    }
    if (Activity::deleteOwned($activityId, $userId + 1)
        || Activity::findAccessible($activityId, $userId) === null) {
        throw new RuntimeException('An activity was deleted by someone other than its owner.');
    }
    if (!Activity::deleteOwned($activityId, $userId)
        || Activity::findAccessible($activityId, $userId) !== null
        || Activity::pointsFor($activityId) !== []
        || Activity::commentsFor($activityId) !== []) {
        throw new RuntimeException('Owner activity deletion did not remove the activity and related data.');
    }

    echo "Database integration tests passed.\n";
} finally {
    if ($viewerId !== null) {
        $deleteViewer = $pdo->prepare('DELETE FROM users WHERE user_id = ?');
        $deleteViewer->execute([$viewerId]);
    }
    $delete = $pdo->prepare('DELETE FROM users WHERE user_id = ?');
    $delete->execute([$userId]);
}

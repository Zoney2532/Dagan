<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use App\Core\Database;
use App\Models\Activity;
use App\Models\User;
use App\Services\ActivityInput;

$pdo = Database::connection();
$suffix = bin2hex(random_bytes(8));
$username = 'dagan_test_' . $suffix;
$email = 'dagan.' . $suffix . '@example.test';
$userId = User::create($username, $email, 'temporary-test-password');

try {
    $user = User::findById($userId);
    $login = User::findForLogin($email);
    if ($user === null || $login === null || !password_verify('temporary-test-password', $login['password_hash'])) {
        throw new RuntimeException('User creation or lookup failed.');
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
    $activityId = Activity::create($userId, $validated['activity'], $validated['points']);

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
    if (!Activity::toggleKudos($activityId, $userId)
        || Activity::toggleKudos($activityId, $userId)) {
        throw new RuntimeException('Kudos toggle did not add and remove correctly.');
    }

    Activity::addComment($activityId, $userId, 'Nice run!');
    $comments = Activity::commentsForActivities([$activityId]);
    if (count($comments[$activityId] ?? []) !== 1) {
        throw new RuntimeException('Activity comments could not be loaded.');
    }

    echo "Database integration tests passed.\n";
} finally {
    $delete = $pdo->prepare('DELETE FROM users WHERE user_id = ?');
    $delete->execute([$userId]);
}

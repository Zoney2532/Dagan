<?php
declare(strict_types=1);

namespace App\Models;

use App\Core\Database;

final class Activity
{
    public static function feedFor(int $viewerId, int $limit = 50): array
    {
        $limit = max(1, min($limit, 100));
        $statement = Database::connection()->prepare(
            'SELECT a.activity_id, a.user_id, a.sport_type, a.title, a.description,
                    a.distance_m, a.moving_time_seconds, a.elevation_gain_m, a.avg_heart_rate,
                    a.privacy, a.started_at, u.username,
                    (SELECT COUNT(*) FROM activity_kudos k WHERE k.activity_id = a.activity_id) AS kudos_count,
                    (SELECT COUNT(*) FROM activity_comments c WHERE c.activity_id = a.activity_id) AS comments_count,
                    EXISTS(SELECT 1 FROM activity_kudos k WHERE k.activity_id = a.activity_id AND k.user_id = ?) AS viewer_kudos
             FROM activities a JOIN users u ON u.user_id = a.user_id
             WHERE u.is_active = 1 AND (
                 a.user_id = ? OR a.privacy = \'public\' OR
                 (a.privacy = \'followers\' AND EXISTS(
                     SELECT 1 FROM follows f WHERE f.user_id = ? AND f.followed_user_id = a.user_id
                 ))
             )
             ORDER BY a.started_at DESC LIMIT ' . $limit
        );
        $statement->execute([$viewerId, $viewerId, $viewerId]);
        return $statement->fetchAll();
    }

    public static function findAccessible(int $activityId, int $viewerId): ?array
    {
        $statement = Database::connection()->prepare(
            'SELECT a.*, u.username,
                    (SELECT COUNT(*) FROM activity_kudos k WHERE k.activity_id = a.activity_id) AS kudos_count,
                    (SELECT COUNT(*) FROM activity_comments c WHERE c.activity_id = a.activity_id) AS comments_count,
                    EXISTS(SELECT 1 FROM activity_kudos k WHERE k.activity_id = a.activity_id AND k.user_id = ?) AS viewer_kudos
             FROM activities a JOIN users u ON u.user_id = a.user_id
             WHERE a.activity_id = ? AND u.is_active = 1 AND (
                 a.user_id = ? OR a.privacy = \'public\' OR
                 (a.privacy = \'followers\' AND EXISTS(
                     SELECT 1 FROM follows f WHERE f.user_id = ? AND f.followed_user_id = a.user_id
                 ))
             ) LIMIT 1'
        );
        $statement->execute([$viewerId, $activityId, $viewerId, $viewerId]);
        $activity = $statement->fetch();
        return $activity === false ? null : $activity;
    }

    public static function pointsFor(int $activityId): array
    {
        $statement = Database::connection()->prepare(
            'SELECT sequence_no, latitude, longitude, altitude_m, recorded_at
             FROM activity_points WHERE activity_id = ? ORDER BY sequence_no'
        );
        $statement->execute([$activityId]);
        return $statement->fetchAll();
    }

    public static function commentsFor(int $activityId): array
    {
        $statement = Database::connection()->prepare(
            'SELECT c.comment_id, c.body, c.created_at, u.username
             FROM activity_comments c JOIN users u ON u.user_id = c.user_id
             WHERE c.activity_id = ? ORDER BY c.created_at ASC LIMIT 100'
        );
        $statement->execute([$activityId]);
        return $statement->fetchAll();
    }

    public static function commentsForActivities(array $activityIds): array
    {
        if ($activityIds === []) {
            return [];
        }

        $placeholders = implode(',', array_fill(0, count($activityIds), '?'));
        $statement = Database::connection()->prepare(
            'SELECT c.activity_id, c.body, c.created_at, u.username
             FROM activity_comments c JOIN users u ON u.user_id = c.user_id
             WHERE c.activity_id IN (' . $placeholders . ')
             ORDER BY c.activity_id, c.created_at DESC LIMIT 500'
        );
        $statement->execute($activityIds);
        $comments = [];
        foreach ($statement->fetchAll() as $comment) {
            $activityId = (int) $comment['activity_id'];
            if (!isset($comments[$activityId])) {
                $comments[$activityId] = [];
            }
            if (count($comments[$activityId]) < 3) {
                $comments[$activityId][] = $comment;
            }
        }
        foreach ($comments as &$activityComments) {
            $activityComments = array_reverse($activityComments);
        }
        unset($activityComments);
        return $comments;
    }

    public static function create(
        int $userId,
        array $activity,
        array $points = [],
        ?int $liveSessionId = null
    ): int
    {
        $pdo = Database::connection();
        $pdo->beginTransaction();
        try {
            $statement = $pdo->prepare(
                'INSERT INTO activities
                 (user_id, sport_type, title, description, distance_m, moving_time_seconds,
                  elevation_gain_m, avg_heart_rate, privacy, started_at)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
            );
            $statement->execute([
                $userId,
                $activity['sport_type'],
                $activity['title'],
                $activity['description'],
                $activity['distance_m'],
                $activity['moving_time_seconds'],
                $activity['elevation_gain_m'],
                $activity['avg_heart_rate'],
                $activity['privacy'],
                $activity['started_at'],
            ]);
            $activityId = (int) $pdo->lastInsertId();

            if ($points !== []) {
                $pointStatement = $pdo->prepare(
                    'INSERT INTO activity_points
                     (activity_id, sequence_no, latitude, longitude, altitude_m, recorded_at)
                     VALUES (?, ?, ?, ?, ?, ?)'
                );
                foreach ($points as $index => $point) {
                    $pointStatement->execute([
                        $activityId,
                        $index + 1,
                        $point['latitude'],
                        $point['longitude'],
                        $point['altitude_m'],
                        $point['recorded_at'],
                    ]);
                }
            }

            if ($liveSessionId !== null) {
                $endLiveSession = $pdo->prepare(
                    'DELETE FROM live_sessions WHERE live_session_id = ? AND user_id = ?'
                );
                $endLiveSession->execute([$liveSessionId, $userId]);
            }

            $pdo->commit();
            return $activityId;
        } catch (\Throwable $error) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $error;
        }
    }

    public static function deleteOwned(int $activityId, int $userId): bool
    {
        $statement = Database::connection()->prepare(
            'DELETE FROM activities WHERE activity_id = ? AND user_id = ?'
        );
        $statement->execute([$activityId, $userId]);
        return $statement->rowCount() > 0;
    }

    public static function toggleKudos(int $activityId, int $userId): bool
    {
        $pdo = Database::connection();
        $pdo->beginTransaction();
        try {
            $lock = $pdo->prepare('SELECT activity_id FROM activities WHERE activity_id = ? FOR UPDATE');
            $lock->execute([$activityId]);
            if ($lock->fetchColumn() === false) {
                throw new \OutOfBoundsException('Activity not found.');
            }

            $delete = $pdo->prepare('DELETE FROM activity_kudos WHERE activity_id = ? AND user_id = ?');
            $delete->execute([$activityId, $userId]);
            if ($delete->rowCount() > 0) {
                $pdo->commit();
                return false;
            }

            $insert = $pdo->prepare('INSERT INTO activity_kudos (activity_id, user_id) VALUES (?, ?)');
            $insert->execute([$activityId, $userId]);
            $pdo->commit();
            return true;
        } catch (\Throwable $error) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $error;
        }
    }

    public static function addComment(int $activityId, int $userId, string $body): int
    {
        $statement = Database::connection()->prepare(
            'INSERT INTO activity_comments (activity_id, user_id, body) VALUES (?, ?, ?)'
        );
        $statement->execute([$activityId, $userId, $body]);
        return (int) Database::connection()->lastInsertId();
    }
}

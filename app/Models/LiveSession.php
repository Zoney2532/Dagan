<?php
declare(strict_types=1);

namespace App\Models;

use App\Core\Database;
use InvalidArgumentException;
use PDO;

final class LiveSession
{
    public static function start(
        int $userId,
        string $title,
        string $sport,
        string $privacy,
        string $startedAt
    ): int {
        $pdo = Database::connection();
        $pdo->beginTransaction();
        try {
            $delete = $pdo->prepare('DELETE FROM live_sessions WHERE user_id = ?');
            $delete->execute([$userId]);

            $insert = $pdo->prepare(
                'INSERT INTO live_sessions (user_id, title, sport_type, privacy, started_at)
                 VALUES (?, ?, ?, ?, ?)'
            );
            $insert->execute([$userId, $title, $sport, $privacy, $startedAt]);
            $sessionId = (int) $pdo->lastInsertId();
            $pdo->commit();
            return $sessionId;
        } catch (\Throwable $error) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $error;
        }
    }

    public static function appendPoints(int $sessionId, int $userId, array $points): void
    {
        $pdo = Database::connection();
        $pdo->beginTransaction();
        try {
            $lock = $pdo->prepare(
                'SELECT live_session_id FROM live_sessions
                 WHERE live_session_id = ? AND user_id = ?
                   AND updated_at >= CURRENT_TIMESTAMP - INTERVAL 30 SECOND
                 FOR UPDATE'
            );
            $lock->execute([$sessionId, $userId]);
            if ($lock->fetchColumn() === false) {
                throw new \OutOfBoundsException('Live session not found.');
            }

            $lastSequence = $pdo->prepare(
                'SELECT COALESCE(MAX(sequence_no), 0) FROM live_session_points
                 WHERE live_session_id = ?'
            );
            $lastSequence->execute([$sessionId]);
            $nextSequence = (int) $lastSequence->fetchColumn() + 1;

            $insert = $pdo->prepare(
                'INSERT INTO live_session_points
                 (live_session_id, sequence_no, latitude, longitude, recorded_at)
                 VALUES (?, ?, ?, ?, ?)
                 ON DUPLICATE KEY UPDATE
                     latitude = VALUES(latitude),
                     longitude = VALUES(longitude),
                     recorded_at = VALUES(recorded_at)'
            );
            foreach ($points as $index => $point) {
                $sequence = $point['sequence_no'] ?? ($nextSequence + $index);
                if ($sequence < 1 || $sequence > 5000) {
                    throw new InvalidArgumentException('Live route point limit reached.');
                }
                $insert->execute([
                    $sessionId,
                    $sequence,
                    $point['latitude'],
                    $point['longitude'],
                    $point['recorded_at'],
                ]);
            }

            $touch = $pdo->prepare(
                'UPDATE live_sessions SET updated_at = CURRENT_TIMESTAMP
                 WHERE live_session_id = ? AND user_id = ?'
            );
            $touch->execute([$sessionId, $userId]);
            $pdo->commit();
        } catch (\Throwable $error) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $error;
        }
    }

    public static function visibleTo(int $viewerId): array
    {
        Database::connection()->exec(
            'DELETE FROM live_sessions
             WHERE updated_at < CURRENT_TIMESTAMP - INTERVAL 30 SECOND'
        );
        $statement = Database::connection()->prepare(
            'SELECT s.live_session_id, s.user_id, s.title, s.sport_type, s.privacy,
                    s.started_at, s.updated_at, u.username
             FROM live_sessions s JOIN users u ON u.user_id = s.user_id
             WHERE u.is_active = 1
               AND s.updated_at >= CURRENT_TIMESTAMP - INTERVAL 30 SECOND
               AND (
                   s.user_id = ? OR s.privacy = \'public\' OR
                   (s.privacy = \'followers\' AND EXISTS(
                       SELECT 1 FROM follows f
                       WHERE f.user_id = ? AND f.followed_user_id = s.user_id
                   ))
               )
             ORDER BY s.updated_at DESC LIMIT 50'
        );
        $statement->execute([$viewerId, $viewerId]);
        $sessions = $statement->fetchAll();

        foreach ($sessions as &$session) {
            $points = Database::connection()->prepare(
                'SELECT sequence_no, latitude, longitude, recorded_at
                 FROM live_session_points
                 WHERE live_session_id = ?
                 ORDER BY sequence_no DESC LIMIT 1000'
            );
            $points->execute([(int) $session['live_session_id']]);
            $session['points'] = array_reverse($points->fetchAll());
        }
        unset($session);

        return $sessions;
    }

    public static function deleteOwned(int $sessionId, int $userId): bool
    {
        $statement = Database::connection()->prepare(
            'DELETE FROM live_sessions WHERE live_session_id = ? AND user_id = ?'
        );
        $statement->execute([$sessionId, $userId]);
        return $statement->rowCount() > 0;
    }
}

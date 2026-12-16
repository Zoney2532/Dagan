<?php
declare(strict_types=1);

namespace App\Models;

use App\Core\Database;

final class User
{
    public static function findById(int $id): ?array
    {
        $statement = Database::connection()->prepare(
            'SELECT user_id, username, email, first_name, last_name, unit_system, timezone
             FROM users WHERE user_id = ? AND is_active = 1'
        );
        $statement->execute([$id]);
        $user = $statement->fetch();
        return $user === false ? null : $user;
    }

    public static function findForLogin(string $login): ?array
    {
        $statement = Database::connection()->prepare(
            'SELECT user_id, username, email, password_hash
             FROM users WHERE (email = ? OR username = ?) AND is_active = 1 LIMIT 1'
        );
        $statement->execute([$login, $login]);
        $user = $statement->fetch();
        return $user === false ? null : $user;
    }

    public static function create(string $username, string $email, string $password): int
    {
        $statement = Database::connection()->prepare(
            'INSERT INTO users (username, email, password_hash) VALUES (?, ?, ?)'
        );
        $statement->execute([$username, $email, password_hash($password, PASSWORD_DEFAULT)]);
        return (int) Database::connection()->lastInsertId();
    }

    public static function updateProfile(int $userId, array $profile): void
    {
        $pdo = Database::connection();
        $pdo->beginTransaction();
        try {
            $statement = $pdo->prepare(
                'SELECT password_hash FROM users WHERE user_id = ? AND is_active = 1 FOR UPDATE'
            );
            $statement->execute([$userId]);
            $passwordHash = $statement->fetchColumn();
            if ($passwordHash === false) {
                throw new \OutOfBoundsException('User not found.');
            }

            $newPassword = (string) ($profile['new_password'] ?? '');
            if ($newPassword !== '') {
                $currentPassword = (string) ($profile['current_password'] ?? '');
                if (!password_verify($currentPassword, (string) $passwordHash)) {
                    throw new \InvalidArgumentException('Your current password is incorrect.');
                }
                $statement = $pdo->prepare(
                    'UPDATE users
                     SET username = ?, email = ?, first_name = ?, last_name = ?, password_hash = ?
                     WHERE user_id = ?'
                );
                $statement->execute([
                    $profile['username'],
                    $profile['email'],
                    $profile['first_name'],
                    $profile['last_name'],
                    password_hash($newPassword, PASSWORD_DEFAULT),
                    $userId,
                ]);
            } else {
                $statement = $pdo->prepare(
                    'UPDATE users SET username = ?, email = ?, first_name = ?, last_name = ?
                     WHERE user_id = ?'
                );
                $statement->execute([
                    $profile['username'],
                    $profile['email'],
                    $profile['first_name'],
                    $profile['last_name'],
                    $userId,
                ]);
            }
            $pdo->commit();
        } catch (\Throwable $error) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $error;
        }
    }

    public static function discover(int $viewerId): array
    {
        $statement = Database::connection()->prepare(
            'SELECT u.user_id, u.username, u.first_name, u.last_name,
                    EXISTS(SELECT 1 FROM follows f WHERE f.user_id = ? AND f.followed_user_id = u.user_id) AS is_following
             FROM users u
             WHERE u.is_active = 1 AND u.user_id <> ?
             ORDER BY u.username LIMIT 100'
        );
        $statement->execute([$viewerId, $viewerId]);
        return $statement->fetchAll();
    }

    public static function toggleFollow(int $viewerId, int $targetId): bool
    {
        if ($viewerId === $targetId) {
            throw new \InvalidArgumentException('You cannot follow yourself.');
        }

        $pdo = Database::connection();
        $pdo->beginTransaction();
        try {
            $target = $pdo->prepare('SELECT user_id FROM users WHERE user_id = ? AND is_active = 1 FOR UPDATE');
            $target->execute([$targetId]);
            if ($target->fetchColumn() === false) {
                throw new \OutOfBoundsException('Athlete not found.');
            }

            $delete = $pdo->prepare('DELETE FROM follows WHERE user_id = ? AND followed_user_id = ?');
            $delete->execute([$viewerId, $targetId]);
            if ($delete->rowCount() > 0) {
                $pdo->commit();
                return false;
            }

            $insert = $pdo->prepare('INSERT INTO follows (user_id, followed_user_id) VALUES (?, ?)');
            $insert->execute([$viewerId, $targetId]);
            $pdo->commit();
            return true;
        } catch (\Throwable $error) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $error;
        }
    }
}

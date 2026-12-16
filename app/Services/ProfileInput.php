<?php
declare(strict_types=1);

namespace App\Services;

use InvalidArgumentException;

final class ProfileInput
{
    public static function validate(array $input): array
    {
        $username = trim((string) ($input['username'] ?? ''));
        $email = strtolower(trim((string) ($input['email'] ?? '')));
        $firstName = trim((string) ($input['first_name'] ?? ''));
        $lastName = trim((string) ($input['last_name'] ?? ''));
        $currentPassword = (string) ($input['current_password'] ?? '');
        $newPassword = (string) ($input['new_password'] ?? '');
        $passwordConfirmation = (string) ($input['password_confirmation'] ?? '');

        if (!preg_match('/^[A-Za-z0-9_]{3,30}$/', $username)) {
            throw new InvalidArgumentException(
                'Username must be 3-30 characters using letters, numbers, or underscores.'
            );
        }
        if (strlen($email) > 255 || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
            throw new InvalidArgumentException('Enter a valid email address.');
        }
        if (mb_strlen($firstName, 'UTF-8') > 100 || mb_strlen($lastName, 'UTF-8') > 100) {
            throw new InvalidArgumentException('Names must be at most 100 characters.');
        }
        if ($newPassword !== '') {
            if ($currentPassword === '') {
                throw new InvalidArgumentException('Enter your current password to change it.');
            }
            if (strlen($newPassword) < 10) {
                throw new InvalidArgumentException('New password must be at least 10 characters long.');
            }
            if (strlen($newPassword) > 4096) {
                throw new InvalidArgumentException('New password is too long.');
            }
            if (!hash_equals($newPassword, $passwordConfirmation)) {
                throw new InvalidArgumentException('New password confirmation does not match.');
            }
        } elseif ($passwordConfirmation !== '') {
            throw new InvalidArgumentException('Enter a new password before confirming it.');
        }

        return [
            'username' => $username,
            'email' => $email,
            'first_name' => $firstName === '' ? null : $firstName,
            'last_name' => $lastName === '' ? null : $lastName,
            'current_password' => $currentPassword,
            'new_password' => $newPassword,
        ];
    }
}

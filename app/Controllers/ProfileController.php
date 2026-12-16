<?php
declare(strict_types=1);

namespace App\Controllers;

use App\Core\Response;
use App\Core\View;
use App\Models\User;
use App\Services\ProfileInput;
use InvalidArgumentException;
use PDOException;

final class ProfileController
{
    public function index(): void
    {
        View::render('profile/edit', [
            'title' => 'Edit profile',
            'user' => require_user(),
        ]);
    }

    public function update(): void
    {
        verify_csrf();
        $user = require_user();
        try {
            $profile = ProfileInput::validate($_POST);
            User::updateProfile(
                (int) $user['user_id'],
                $profile,
            );
        } catch (InvalidArgumentException $error) {
            http_response_code(422);
            View::render('profile/edit', [
                'title' => 'Edit profile',
                'user' => $user,
                'error' => $error->getMessage(),
                'form' => $_POST,
            ]);
            return;
        } catch (PDOException $error) {
            if ($error->getCode() !== '23000') {
                throw $error;
            }
            http_response_code(409);
            View::render('profile/edit', [
                'title' => 'Edit profile',
                'user' => $user,
                'error' => 'That username or email is already in use.',
                'form' => $_POST,
            ]);
            return;
        }

        Response::redirect('/profile?saved=1');
    }

    public function apiUpdate(): void
    {
        $user = require_user();
        try {
            $profile = ProfileInput::validate(request_json());
            User::updateProfile(
                (int) $user['user_id'],
                $profile,
            );
        } catch (InvalidArgumentException $error) {
            Response::json(['error' => $error->getMessage()], 422);
        } catch (PDOException $error) {
            if ($error->getCode() !== '23000') {
                throw $error;
            }
            Response::json(['error' => 'That username or email is already in use.'], 409);
        }

        Response::json(['user' => User::findById((int) $user['user_id'])]);
    }
}

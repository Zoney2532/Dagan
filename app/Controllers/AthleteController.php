<?php
declare(strict_types=1);

namespace App\Controllers;

use App\Core\Response;
use App\Core\View;
use App\Models\User;

final class AthleteController
{
    public function index(): void
    {
        $user = require_user();
        View::render('athletes/index', [
            'title' => 'Find athletes',
            'user' => $user,
            'athletes' => User::discover((int) $user['user_id']),
        ]);
    }

    public function toggleFollow(string $athleteId): void
    {
        verify_csrf();
        $user = require_user();
        User::toggleFollow((int) $user['user_id'], (int) $athleteId);
        Response::redirect('/athletes');
    }

    public function apiIndex(): void
    {
        $user = require_user();
        Response::json(['athletes' => User::discover((int) $user['user_id'])]);
    }

    public function apiToggleFollow(string $athleteId): void
    {
        $user = require_user();
        $following = User::toggleFollow((int) $user['user_id'], (int) $athleteId);
        Response::json(['following' => $following]);
    }
}

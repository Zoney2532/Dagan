<?php
declare(strict_types=1);

namespace App\Controllers;

use App\Core\Response;
use App\Core\View;
use App\Models\LiveSession;
use App\Services\LiveSessionInput;
use InvalidArgumentException;

final class LiveSessionController
{
    public function page(): void
    {
        View::render('live-map', [
            'title' => 'Live map',
            'user' => require_user(),
        ]);
    }

    public function apiIndex(): void
    {
        $user = require_user();
        Response::json(['sessions' => LiveSession::visibleTo((int) $user['user_id'])]);
    }

    public function apiStart(): void
    {
        $user = require_user();
        try {
            $input = LiveSessionInput::validateStart(request_json());
        } catch (InvalidArgumentException $error) {
            Response::json(['error' => $error->getMessage()], 422);
        }
        $sessionId = LiveSession::start(
            (int) $user['user_id'],
            $input['title'],
            $input['sport_type'],
            $input['privacy'],
            $input['started_at']
        );
        Response::json(['live_session_id' => $sessionId], 201);
    }

    public function apiPoints(string $sessionId): void
    {
        $user = require_user();
        try {
            $points = LiveSessionInput::validatePoints(request_json()['points'] ?? null);
            LiveSession::appendPoints((int) $sessionId, (int) $user['user_id'], $points);
        } catch (InvalidArgumentException $error) {
            Response::json(['error' => $error->getMessage()], 422);
        } catch (\OutOfBoundsException $error) {
            Response::json(['error' => 'Live session not found.'], 404);
        }
        Response::json(['updated' => true]);
    }

    public function apiStop(string $sessionId): void
    {
        $user = require_user();
        LiveSession::deleteOwned((int) $sessionId, (int) $user['user_id']);
        Response::json(['stopped' => true]);
    }
}

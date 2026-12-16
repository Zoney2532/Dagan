<?php
declare(strict_types=1);

namespace App\Controllers;

use App\Core\Response;
use App\Core\View;
use App\Models\Activity;
use App\Models\User;
use App\Services\ActivityInput;
use InvalidArgumentException;

final class ActivityController
{
    public function index(): void
    {
        $user = current_user();
        if ($user === null) {
            View::render('home', ['title' => 'Move your way', 'user' => null, 'activities' => []]);
            return;
        }

        $activities = Activity::feedFor((int) $user['user_id']);
        View::render('feed', [
            'title' => 'Activity feed',
            'user' => $user,
            'activities' => $activities,
            'comments' => Activity::commentsForActivities(array_map(
                static fn (array $activity): int => (int) $activity['activity_id'],
                $activities
            )),
        ]);
    }

    public function createPage(): void
    {
        View::render('activities/create', [
            'title' => 'Log an activity',
            'user' => require_user(),
        ]);
    }

    public function store(): void
    {
        verify_csrf();
        $user = require_user();
        $input = $_POST;
        try {
            $validated = ActivityInput::validate($input);
            Activity::create((int) $user['user_id'], $validated['activity'], $validated['points']);
        } catch (InvalidArgumentException $error) {
            http_response_code(422);
            View::render('activities/create', [
                'title' => 'Log an activity',
                'user' => $user,
                'error' => $error->getMessage(),
                'form' => $input,
            ]);
            return;
        }
        Response::redirect('/');
    }

    public function toggleKudos(string $activityId): void
    {
        verify_csrf();
        $user = require_user();
        $id = (int) $activityId;
        if (Activity::findAccessible($id, (int) $user['user_id']) === null) {
            http_response_code(404);
            echo 'Activity not found';
            return;
        }
        Activity::toggleKudos($id, (int) $user['user_id']);
        Response::redirect('/');
    }

    public function comment(string $activityId): void
    {
        verify_csrf();
        $user = require_user();
        $id = (int) $activityId;
        $body = trim((string) ($_POST['body'] ?? ''));
        if ($body === '' || mb_strlen($body, 'UTF-8') > 1000) {
            http_response_code(422);
            echo 'Comment must be between 1 and 1,000 characters.';
            return;
        }
        if (Activity::findAccessible($id, (int) $user['user_id']) === null) {
            http_response_code(404);
            echo 'Activity not found';
            return;
        }
        Activity::addComment($id, (int) $user['user_id'], $body);
        Response::redirect('/');
    }

    public function delete(string $activityId): void
    {
        verify_csrf();
        $user = require_user();
        if (!Activity::deleteOwned((int) $activityId, (int) $user['user_id'])) {
            http_response_code(404);
            echo 'Activity not found';
            return;
        }
        Response::redirect('/');
    }

    public function apiFeed(): void
    {
        $user = require_user();
        $activities = Activity::feedFor((int) $user['user_id']);
        $comments = Activity::commentsForActivities(array_map(
            static fn (array $activity): int => (int) $activity['activity_id'],
            $activities
        ));
        foreach ($activities as &$activity) {
            $activity['comments'] = $comments[(int) $activity['activity_id']] ?? [];
        }
        unset($activity);

        Response::json(['activities' => $activities]);
    }

    public function apiStore(): void
    {
        $user = require_user();
        $input = request_json();
        try {
            $validated = ActivityInput::validate($input);
        } catch (InvalidArgumentException $error) {
            Response::json(['error' => $error->getMessage()], 422);
        }
        $liveSessionId = null;
        if (isset($input['live_session_id'])) {
            $parsedSessionId = filter_var($input['live_session_id'], FILTER_VALIDATE_INT);
            if ($parsedSessionId === false || $parsedSessionId < 1) {
                Response::json(['error' => 'The live session is invalid.'], 422);
            }
            $liveSessionId = $parsedSessionId;
        }
        $id = Activity::create(
            (int) $user['user_id'],
            $validated['activity'],
            $validated['points'],
            $liveSessionId
        );
        Response::json(['activity_id' => $id], 201);
    }

    public function apiDelete(string $activityId): void
    {
        $user = require_user();
        if (!Activity::deleteOwned((int) $activityId, (int) $user['user_id'])) {
            Response::json(['error' => 'Activity not found.'], 404);
        }
        Response::json(['deleted' => true]);
    }

    public function apiShow(string $activityId): void
    {
        $user = require_user();
        $activity = Activity::findAccessible((int) $activityId, (int) $user['user_id']);
        if ($activity === null) {
            Response::json(['error' => 'Activity not found.'], 404);
        }
        $activity['points'] = Activity::pointsFor((int) $activityId);
        $activity['comments'] = Activity::commentsFor((int) $activityId);
        Response::json(['activity' => $activity]);
    }

    public function apiKudos(string $activityId): void
    {
        $user = require_user();
        if (Activity::findAccessible((int) $activityId, (int) $user['user_id']) === null) {
            Response::json(['error' => 'Activity not found.'], 404);
        }
        $liked = Activity::toggleKudos((int) $activityId, (int) $user['user_id']);
        Response::json(['kudos' => $liked]);
    }

    public function apiComment(string $activityId): void
    {
        $user = require_user();
        $activity = Activity::findAccessible((int) $activityId, (int) $user['user_id']);
        if ($activity === null) {
            Response::json(['error' => 'Activity not found.'], 404);
        }
        $input = request_json();
        $body = trim((string) ($input['body'] ?? ''));
        if ($body === '' || mb_strlen($body, 'UTF-8') > 1000) {
            Response::json(['error' => 'Comment must be between 1 and 1,000 characters.'], 422);
        }
        $commentId = Activity::addComment((int) $activityId, (int) $user['user_id'], $body);
        Response::json(['comment_id' => $commentId], 201);
    }
}

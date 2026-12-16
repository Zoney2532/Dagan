<?php
declare(strict_types=1);

use App\Controllers\ActivityController;
use App\Controllers\AthleteController;
use App\Controllers\AuthController;
use App\Controllers\ProfileController;
use App\Controllers\LiveSessionController;
use App\Core\Response;

$auth = new AuthController();
$activities = new ActivityController();
$athletes = new AthleteController();
$profile = new ProfileController();
$live = new LiveSessionController();

$router->get('/', [$activities, 'index']);
$router->get('/login', [$auth, 'loginPage']);
$router->post('/login', [$auth, 'login']);
$router->get('/register', [$auth, 'registerPage']);
$router->post('/register', [$auth, 'register']);
$router->post('/logout', [$auth, 'logout']);
$router->get('/profile', [$profile, 'index']);
$router->post('/profile', [$profile, 'update']);
$router->get('/activities/create', [$activities, 'createPage']);
$router->post('/activities', [$activities, 'store']);
$router->post('/activities/{activityId}/kudos', [$activities, 'toggleKudos']);
$router->post('/activities/{activityId}/comments', [$activities, 'comment']);
$router->post('/activities/{activityId}/delete', [$activities, 'delete']);
$router->get('/athletes', [$athletes, 'index']);
$router->post('/athletes/{athleteId}/follow', [$athletes, 'toggleFollow']);
$router->get('/live', [$live, 'page']);

$router->post('/api/v1/auth/login', [$auth, 'apiLogin']);
$router->post('/api/v1/auth/register', [$auth, 'apiRegister']);
$router->post('/api/v1/auth/logout', [$auth, 'apiLogout']);
$router->get('/api/v1/me', static function (): void {
    Response::json(['user' => require_user()]);
});
$router->put('/api/v1/me', [$profile, 'apiUpdate']);
$router->get('/api/v1/activities', [$activities, 'apiFeed']);
$router->post('/api/v1/activities', [$activities, 'apiStore']);
$router->delete('/api/v1/activities/{activityId}', [$activities, 'apiDelete']);
$router->get('/api/v1/activities/{activityId}', [$activities, 'apiShow']);
$router->post('/api/v1/activities/{activityId}/kudos', [$activities, 'apiKudos']);
$router->post('/api/v1/activities/{activityId}/comments', [$activities, 'apiComment']);
$router->get('/api/v1/athletes', [$athletes, 'apiIndex']);
$router->post('/api/v1/athletes/{athleteId}/follow', [$athletes, 'apiToggleFollow']);
$router->get('/api/v1/live', [$live, 'apiIndex']);
$router->post('/api/v1/live', [$live, 'apiStart']);
$router->post('/api/v1/live/{sessionId}/points', [$live, 'apiPoints']);
$router->post('/api/v1/live/{sessionId}/stop', [$live, 'apiStop']);

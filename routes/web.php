<?php
declare(strict_types=1);

use App\Controllers\ActivityController;
use App\Controllers\AthleteController;
use App\Controllers\AuthController;
use App\Core\Response;

$auth = new AuthController();
$activities = new ActivityController();
$athletes = new AthleteController();

$router->get('/', [$activities, 'index']);
$router->get('/login', [$auth, 'loginPage']);
$router->post('/login', [$auth, 'login']);
$router->get('/register', [$auth, 'registerPage']);
$router->post('/register', [$auth, 'register']);
$router->post('/logout', [$auth, 'logout']);
$router->get('/activities/create', [$activities, 'createPage']);
$router->post('/activities', [$activities, 'store']);
$router->post('/activities/{activityId}/kudos', [$activities, 'toggleKudos']);
$router->post('/activities/{activityId}/comments', [$activities, 'comment']);
$router->get('/athletes', [$athletes, 'index']);
$router->post('/athletes/{athleteId}/follow', [$athletes, 'toggleFollow']);

$router->post('/api/v1/auth/login', [$auth, 'apiLogin']);
$router->post('/api/v1/auth/register', [$auth, 'apiRegister']);
$router->post('/api/v1/auth/logout', [$auth, 'apiLogout']);
$router->get('/api/v1/me', static function (): void {
    Response::json(['user' => require_user()]);
});
$router->get('/api/v1/activities', [$activities, 'apiFeed']);
$router->post('/api/v1/activities', [$activities, 'apiStore']);
$router->get('/api/v1/activities/{activityId}', [$activities, 'apiShow']);
$router->post('/api/v1/activities/{activityId}/kudos', [$activities, 'apiKudos']);
$router->post('/api/v1/activities/{activityId}/comments', [$activities, 'apiComment']);
$router->get('/api/v1/athletes', [$athletes, 'apiIndex']);
$router->post('/api/v1/athletes/{athleteId}/follow', [$athletes, 'apiToggleFollow']);

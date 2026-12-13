<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use App\Core\Env;
use App\Core\Response;
use App\Core\Router;

ini_set('display_errors', '0');
error_reporting(E_ALL);

$basePath = '/' . trim((string) Env::get('APP_BASE_PATH', ''), '/');
if ($basePath === '/') {
    $basePath = '';
}
date_default_timezone_set(Env::get('APP_TIMEZONE', 'UTC') ?? 'UTC');
$cookiePath = $basePath === '' ? '/' : $basePath . '/';
session_name('dagan_session');
session_set_cookie_params([
    'lifetime' => 0,
    'path' => $cookiePath,
    'secure' => !empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off',
    'httponly' => true,
    'samesite' => 'Lax',
]);
session_start();

set_exception_handler(static function (Throwable $error): void {
    error_log((string) $error);
    if (strpos((string) ($_SERVER['REQUEST_URI'] ?? ''), '/api/') !== false) {
        $status = $error instanceof InvalidArgumentException ? 400 : 500;
        Response::json(['error' => $status === 400 ? $error->getMessage() : 'An unexpected server error occurred.'], $status);
    }

    http_response_code($error instanceof InvalidArgumentException ? 400 : 500);
    echo $error instanceof InvalidArgumentException
        ? htmlspecialchars($error->getMessage(), ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8')
        : 'An unexpected server error occurred.';
});

$path = (string) ($_GET['__route'] ?? (parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/'));
if ($basePath !== '' && ($path === $basePath || strncmp($path, $basePath . '/', strlen($basePath) + 1) === 0)) {
    $path = substr($path, strlen($basePath)) ?: '/';
}

$router = new Router();
require dirname(__DIR__) . '/routes/web.php';
$router->dispatch($_SERVER['REQUEST_METHOD'] ?? 'GET', $path);

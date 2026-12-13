<?php
declare(strict_types=1);

use App\Core\Env;

function e(mixed $value): string
{
    return htmlspecialchars((string) $value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function url(string $path = ''): string
{
    $base = '/' . trim((string) Env::get('APP_BASE_PATH', ''), '/');
    if ($base === '/') {
        $base = '';
    }
    return $base . '/' . ltrim($path, '/');
}

function csrf_token(): string
{
    if (!isset($_SESSION['_csrf_token'])) {
        $_SESSION['_csrf_token'] = bin2hex(random_bytes(32));
    }
    return $_SESSION['_csrf_token'];
}

function verify_csrf(): void
{
    $submitted = $_POST['_csrf_token'] ?? '';
    if (!is_string($submitted) || !hash_equals(csrf_token(), $submitted)) {
        http_response_code(419);
        echo 'Your form session expired. Reload the page and try again.';
        exit;
    }
}

function current_user(): ?array
{
    $userId = $_SESSION['user_id'] ?? null;
    if (!is_int($userId) && !(is_string($userId) && ctype_digit($userId))) {
        return null;
    }

    return App\Models\User::findById((int) $userId);
}

function require_user(): array
{
    $user = current_user();
    if ($user === null) {
        if (strpos((string) ($_SERVER['REQUEST_URI'] ?? ''), '/api/') !== false) {
            App\Core\Response::json(['error' => 'Authentication required.'], 401);
        }
        App\Core\Response::redirect('/login');
    }
    return $user;
}

function request_json(): array
{
    $raw = file_get_contents('php://input');
    if ($raw === false || $raw === '') {
        return [];
    }
    try {
        $decoded = json_decode($raw, true, 512, JSON_THROW_ON_ERROR);
    } catch (JsonException $error) {
        App\Core\Response::json(['error' => 'Request body must be valid JSON.'], 400);
    }
    if (!is_array($decoded)) {
        App\Core\Response::json(['error' => 'Request body must be a JSON object.'], 400);
    }
    return $decoded;
}

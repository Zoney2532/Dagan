<?php
declare(strict_types=1);

namespace App\Controllers;

use App\Core\Response;
use App\Core\View;
use App\Models\User;
use PDOException;

final class AuthController
{
    public function loginPage(): void
    {
        if (current_user() !== null) {
            Response::redirect('/');
        }
        View::render('auth/login', ['title' => 'Sign in', 'user' => null]);
    }

    public function registerPage(): void
    {
        if (current_user() !== null) {
            Response::redirect('/');
        }
        View::render('auth/register', ['title' => 'Create account', 'user' => null]);
    }

    public function login(): void
    {
        verify_csrf();
        $login = trim((string) ($_POST['login'] ?? ''));
        $user = $login === '' ? null : User::findForLogin($login);
        if ($user === null || !password_verify((string) ($_POST['password'] ?? ''), $user['password_hash'])) {
            View::render('auth/login', [
                'title' => 'Sign in',
                'user' => null,
                'error' => 'The username/email or password is incorrect.',
                'login' => $login,
            ]);
            return;
        }

        session_regenerate_id(true);
        $_SESSION['user_id'] = (int) $user['user_id'];
        Response::redirect('/');
    }

    public function register(): void
    {
        verify_csrf();
        $username = trim((string) ($_POST['username'] ?? ''));
        $email = trim((string) ($_POST['email'] ?? ''));
        $password = (string) ($_POST['password'] ?? '');
        $error = $this->registrationError($username, $email, $password);
        if ($error !== null) {
            View::render('auth/register', [
                'title' => 'Create account',
                'user' => null,
                'error' => $error,
                'username' => $username,
                'email' => $email,
            ]);
            return;
        }

        try {
            $id = User::create($username, strtolower($email), $password);
        } catch (PDOException $exception) {
            if ($exception->getCode() === '23000') {
                View::render('auth/register', [
                    'title' => 'Create account',
                    'user' => null,
                    'error' => 'That username or email is already registered.',
                    'username' => $username,
                    'email' => $email,
                ]);
                return;
            }
            throw $exception;
        }

        session_regenerate_id(true);
        $_SESSION['user_id'] = $id;
        Response::redirect('/');
    }

    public function apiLogin(): void
    {
        $input = request_json();
        $login = trim((string) ($input['login'] ?? ''));
        $user = $login === '' ? null : User::findForLogin($login);
        if ($user === null || !password_verify((string) ($input['password'] ?? ''), $user['password_hash'])) {
            Response::json(['error' => 'The username/email or password is incorrect.'], 401);
        }
        session_regenerate_id(true);
        $_SESSION['user_id'] = (int) $user['user_id'];
        Response::json(['user' => User::findById((int) $user['user_id'])]);
    }

    public function apiRegister(): void
    {
        $input = request_json();
        $username = trim((string) ($input['username'] ?? ''));
        $email = trim((string) ($input['email'] ?? ''));
        $password = (string) ($input['password'] ?? '');
        $error = $this->registrationError($username, $email, $password);
        if ($error !== null) {
            Response::json(['error' => $error], 422);
        }

        try {
            $id = User::create($username, strtolower($email), $password);
        } catch (PDOException $exception) {
            if ($exception->getCode() === '23000') {
                Response::json(['error' => 'That username or email is already registered.'], 409);
            }
            throw $exception;
        }

        session_regenerate_id(true);
        $_SESSION['user_id'] = $id;
        Response::json(['user' => User::findById($id)], 201);
    }

    public function logout(): void
    {
        verify_csrf();
        $this->clearSession();
        Response::redirect('/login');
    }

    public function apiLogout(): void
    {
        $this->clearSession();
        Response::json(['message' => 'Signed out.']);
    }

    private function registrationError(string $username, string $email, string $password): ?string
    {
        if (!preg_match('/^[A-Za-z0-9_]{3,30}$/', $username)) {
            return 'Username must be 3-30 characters using letters, numbers, or underscores.';
        }
        if (strlen($email) > 255 || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
            return 'Enter a valid email address.';
        }
        if (strlen($password) < 10) {
            return 'Password must be at least 10 characters long.';
        }
        if (strlen($password) > 4096) {
            return 'Password is too long.';
        }
        return null;
    }

    private function clearSession(): void
    {
        $_SESSION = [];
        if (ini_get('session.use_cookies')) {
            $parameters = session_get_cookie_params();
            setcookie(session_name(), '', [
                'expires' => time() - 42000,
                'path' => $parameters['path'],
                'domain' => $parameters['domain'],
                'secure' => $parameters['secure'],
                'httponly' => $parameters['httponly'],
                'samesite' => 'Lax',
            ]);
        }
        session_destroy();
    }
}

<?php
declare(strict_types=1);

namespace App\Core;

final class Router
{
    private array $routes = [];

    public function get(string $path, callable $handler): void
    {
        $this->add('GET', $path, $handler);
    }

    public function post(string $path, callable $handler): void
    {
        $this->add('POST', $path, $handler);
    }

    public function delete(string $path, callable $handler): void
    {
        $this->add('DELETE', $path, $handler);
    }

    public function put(string $path, callable $handler): void
    {
        $this->add('PUT', $path, $handler);
    }

    public function dispatch(string $method, string $path): void
    {
        foreach ($this->routes as $route) {
            if ($route['method'] !== $method) {
                continue;
            }

            $matches = [];
            if (preg_match($route['regex'], $path, $matches) !== 1) {
                continue;
            }

            $arguments = [];
            foreach ($route['parameters'] as $name) {
                $arguments[] = $matches[$name];
            }
            ($route['handler'])(...$arguments);
            return;
        }

        http_response_code(404);
        echo 'Page not found';
    }

    private function add(string $method, string $path, callable $handler): void
    {
        $segments = explode('/', trim($path, '/'));
        $parameters = [];
        $parts = [];
        foreach ($segments as $segment) {
            if (preg_match('/^\{([a-zA-Z_][a-zA-Z0-9_]*)\}$/', $segment, $match) === 1) {
                $parameters[] = $match[1];
                $parts[] = '(?P<' . $match[1] . '>[1-9][0-9]*)';
            } else {
                $parts[] = preg_quote($segment, '#');
            }
        }
        $regex = '#^/' . implode('/', $parts) . '/?$#';
        if ($path === '/') {
            $regex = '#^/?$#';
        }

        $this->routes[] = compact('method', 'regex', 'parameters', 'handler');
    }
}

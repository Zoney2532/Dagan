<?php
declare(strict_types=1);

namespace App\Core;

final class View
{
    public static function render(string $template, array $data = [], string $layout = 'layout'): void
    {
        $templatePath = dirname(__DIR__) . '/Views/' . $template . '.php';
        $layoutPath = dirname(__DIR__) . '/Views/' . $layout . '.php';
        if (!is_file($templatePath) || !is_file($layoutPath)) {
            throw new \RuntimeException('A requested view could not be found.');
        }

        extract($data, EXTR_SKIP);
        ob_start();
        require $templatePath;
        $content = ob_get_clean();
        require $layoutPath;
    }
}

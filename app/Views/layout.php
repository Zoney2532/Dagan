<!doctype html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="theme-color" content="#fc4c02">
    <title><?= e($title ?? 'Dagan') ?> · Dagan</title>
    <link rel="stylesheet" href="<?= e(url('assets/app.css')) ?>">
</head>
<body>
<header class="site-header">
    <a class="brand" href="<?= e(url('/')) ?>">
        <img class="brand-logo" src="<?= e(url('assets/images/dagan-logo.jpg')) ?>" alt="">
        Dagan
    </a>
    <?php if (!empty($user)): ?>
        <nav class="main-nav" aria-label="Main navigation">
            <a href="<?= e(url('/')) ?>">Feed</a>
            <a href="<?= e(url('/athletes')) ?>">Athletes</a>
            <a href="<?= e(url('/live')) ?>">Live map</a>
            <a href="<?= e(url('/profile')) ?>">Profile</a>
            <a class="nav-cta" href="<?= e(url('/activities/create')) ?>">Log activity</a>
            <form method="post" action="<?= e(url('/logout')) ?>">
                <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
                <button class="nav-link" type="submit">Sign out</button>
            </form>
        </nav>
    <?php else: ?>
        <nav class="main-nav" aria-label="Account navigation">
            <a href="<?= e(url('/login')) ?>">Sign in</a>
            <a class="nav-cta" href="<?= e(url('/register')) ?>">Join Dagan</a>
        </nav>
    <?php endif; ?>
</header>
<main class="page">
    <?= $content ?>
</main>
<footer class="site-footer">Dagan · Your movement, on your terms.</footer>
</body>
</html>

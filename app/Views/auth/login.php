<section class="auth-wrap">
    <div class="auth-card">
        <p class="eyebrow">WELCOME BACK</p>
        <h1>Sign in</h1>
        <p class="muted">Pick up where your last activity left off.</p>
        <?php if (!empty($error)): ?><div class="alert" role="alert"><?= e($error) ?></div><?php endif; ?>
        <form method="post" action="<?= e(url('/login')) ?>" class="form-stack">
            <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
            <label>Email or username
                <input name="login" required autocomplete="username" value="<?= e($login ?? '') ?>">
            </label>
            <label>Password
                <input name="password" type="password" required autocomplete="current-password">
            </label>
            <button class="button button-primary button-full" type="submit">Sign in</button>
        </form>
        <p class="auth-switch">New to Dagan? <a href="<?= e(url('/register')) ?>">Create an account</a></p>
    </div>
</section>

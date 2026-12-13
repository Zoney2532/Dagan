<section class="auth-wrap">
    <div class="auth-card">
        <p class="eyebrow">MAKE IT YOURS</p>
        <h1>Join Dagan</h1>
        <p class="muted">Create a local account to start tracking and sharing.</p>
        <?php if (!empty($error)): ?><div class="alert" role="alert"><?= e($error) ?></div><?php endif; ?>
        <form method="post" action="<?= e(url('/register')) ?>" class="form-stack">
            <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
            <label>Username
                <input name="username" required minlength="3" maxlength="30" pattern="[A-Za-z0-9_]{3,30}" autocomplete="username" value="<?= e($username ?? '') ?>">
            </label>
            <label>Email
                <input name="email" type="email" required maxlength="255" autocomplete="email" value="<?= e($email ?? '') ?>">
            </label>
            <label>Password <span class="field-hint">At least 10 characters</span>
                <input name="password" type="password" required minlength="10" maxlength="4096" autocomplete="new-password">
            </label>
            <button class="button button-primary button-full" type="submit">Create account</button>
        </form>
        <p class="auth-switch">Already have an account? <a href="<?= e(url('/login')) ?>">Sign in</a></p>
    </div>
</section>

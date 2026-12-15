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
                <span class="password-field">
                    <input id="login-password" name="password" type="password" required autocomplete="current-password">
                    <button class="password-toggle" type="button" aria-label="Show password" aria-pressed="false" aria-controls="login-password" title="Show password">
                        <svg class="password-icon password-icon-show" viewBox="0 0 24 24" aria-hidden="true">
                            <path d="M12 5c-5 0-9.27 3.11-11 7 1.73 3.89 6 7 11 7s9.27-3.11 11-7c-1.73-3.89-6-7-11-7Zm0 12a5 5 0 1 1 0-10 5 5 0 0 1 0 10Zm0-2a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z"/>
                        </svg>
                        <svg class="password-icon password-icon-hide" viewBox="0 0 24 24" aria-hidden="true">
                            <path d="m2.71 1.29 20 20-1.42 1.42-3.5-3.5A12.6 12.6 0 0 1 12 20C7 20 2.73 16.89 1 13c.78-1.75 2.05-3.31 3.64-4.5L1.29 2.71l1.42-1.42Zm5.15 9.39a5 5 0 0 0 6.46 6.46l-6.46-6.46ZM12 6c5 0 9.27 3.11 11 7a12.8 12.8 0 0 1-3.74 4.61l-2.85-2.85a5 5 0 0 0-6.17-6.17L8.42 6.77A12.6 12.6 0 0 1 12 6Zm-.71 2.03 4.68 4.68A5 5 0 0 0 11.29 8.03Z"/>
                        </svg>
                    </button>
                </span>
            </label>
            <button class="button button-primary button-full" type="submit">Sign in</button>
        </form>
        <p class="auth-switch">New to Dagan? <a href="<?= e(url('/register')) ?>">Create an account</a></p>
    </div>
</section>
<script>
    const passwordInput = document.getElementById('login-password');
    const passwordToggle = document.querySelector('.password-toggle');

    passwordToggle.addEventListener('click', () => {
        const isVisible = passwordInput.type === 'text';
        passwordInput.type = isVisible ? 'password' : 'text';
        passwordToggle.setAttribute('aria-label', isVisible ? 'Show password' : 'Hide password');
        passwordToggle.title = isVisible ? 'Show password' : 'Hide password';
        passwordToggle.setAttribute('aria-pressed', String(!isVisible));
    });
</script>

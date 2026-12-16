<section class="form-page">
    <a class="back-link" href="<?= e(url('/')) ?>">← Back to feed</a>
    <div class="form-panel">
        <p class="eyebrow">YOUR ACCOUNT</p>
        <h1>Edit profile</h1>
        <p class="muted">Update your profile information or change your password.</p>
        <?php if (!empty($error)): ?><div class="alert" role="alert"><?= e($error) ?></div><?php endif; ?>
        <?php if (($_GET['saved'] ?? '') === '1'): ?><div class="success-message" role="status">Your profile was updated.</div><?php endif; ?>
        <?php $form = $form ?? $user; ?>
        <form method="post" action="<?= e(url('/profile')) ?>" class="form-stack">
            <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
            <label>Username
                <input name="username" required minlength="3" maxlength="30" pattern="[A-Za-z0-9_]{3,30}" autocomplete="username" value="<?= e($form['username'] ?? '') ?>">
            </label>
            <label>Email
                <input name="email" type="email" required maxlength="255" autocomplete="email" value="<?= e($form['email'] ?? '') ?>">
            </label>
            <div class="form-grid">
                <label>First name
                    <input name="first_name" maxlength="100" autocomplete="given-name" value="<?= e($form['first_name'] ?? '') ?>">
                </label>
                <label>Last name
                    <input name="last_name" maxlength="100" autocomplete="family-name" value="<?= e($form['last_name'] ?? '') ?>">
                </label>
            </div>
            <h2 class="profile-section-title">Change password</h2>
            <p class="muted">Leave these fields blank to keep your current password.</p>
            <label>Current password
                <input name="current_password" type="password" autocomplete="current-password">
            </label>
            <label>New password <span class="field-hint">At least 10 characters</span>
                <input name="new_password" type="password" minlength="10" maxlength="4096" autocomplete="new-password">
            </label>
            <label>Confirm new password
                <input name="password_confirmation" type="password" minlength="10" maxlength="4096" autocomplete="new-password">
            </label>
            <button class="button button-primary button-full" type="submit">Save changes</button>
        </form>
    </div>
</section>

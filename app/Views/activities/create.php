<section class="form-page">
    <a class="back-link" href="<?= e(url('/')) ?>">← Back to feed</a>
    <div class="form-panel">
        <p class="eyebrow">ADD TO YOUR STORY</p>
        <h1>Log an activity</h1>
        <p class="muted">Save a run, ride, walk, hike, or workout to your Dagan profile.</p>
        <?php if (!empty($error)): ?><div class="alert" role="alert"><?= e($error) ?></div><?php endif; ?>
        <form method="post" action="<?= e(url('/activities')) ?>" class="form-stack">
            <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
            <label>Activity name
                <input name="title" required maxlength="150" placeholder="Morning loop" value="<?= e($form['title'] ?? '') ?>">
            </label>
            <div class="form-grid">
                <label>Sport
                    <select name="sport_type" required>
                        <?php foreach (['run' => 'Run', 'ride' => 'Ride', 'walk' => 'Walk', 'hike' => 'Hike', 'workout' => 'Workout'] as $value => $label): ?>
                            <option value="<?= e($value) ?>"<?= ($form['sport_type'] ?? 'run') === $value ? ' selected' : '' ?>><?= e($label) ?></option>
                        <?php endforeach; ?>
                    </select>
                </label>
                <label>Visibility
                    <select name="privacy" required>
                        <?php foreach (['public' => 'Public', 'followers' => 'Followers', 'private' => 'Only me'] as $value => $label): ?>
                            <option value="<?= e($value) ?>"<?= ($form['privacy'] ?? 'followers') === $value ? ' selected' : '' ?>><?= e($label) ?></option>
                        <?php endforeach; ?>
                    </select>
                </label>
            </div>
            <div class="form-grid">
                <label>Distance (m)
                    <input name="distance_m" type="number" min="0" max="1000000" step="1" value="<?= e($form['distance_m'] ?? '0') ?>">
                </label>
                <label>Moving time (seconds)
                    <input name="moving_time_seconds" type="number" min="0" step="1" value="<?= e($form['moving_time_seconds'] ?? '0') ?>">
                </label>
            </div>
            <label>Started at
                <input name="started_at" type="datetime-local" required value="<?= e($form['started_at'] ?? date('Y-m-d\TH:i')) ?>">
            </label>
            <label>Description <span class="field-hint">Optional</span>
                <textarea name="description" rows="3" maxlength="2000" placeholder="How did it feel?"><?= e($form['description'] ?? '') ?></textarea>
            </label>
            <button class="button button-primary button-full" type="submit">Save activity</button>
        </form>
    </div>
</section>

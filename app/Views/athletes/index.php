<section class="feed-heading">
    <div><p class="eyebrow">YOUR LOCAL COMMUNITY</p><h1>Find athletes</h1><p class="muted">Follow people to see their followers-only activities in your feed.</p></div>
</section>
<section class="athlete-grid">
    <?php if ($athletes === []): ?>
        <article class="empty-card"><h2>You’re the first one here.</h2><p>Invite friends to join Dagan and build your local fitness community.</p></article>
    <?php endif; ?>
    <?php foreach ($athletes as $athlete): ?>
        <article class="athlete-card">
            <span class="avatar avatar-large"><?= e(strtoupper(substr($athlete['username'], 0, 1))) ?></span>
            <div><strong><?= e(trim(($athlete['first_name'] ?? '') . ' ' . ($athlete['last_name'] ?? '')) ?: $athlete['username']) ?></strong><span>@<?= e($athlete['username']) ?></span></div>
            <form method="post" action="<?= e(url('/athletes/' . $athlete['user_id'] . '/follow')) ?>">
                <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
                <button class="button <?= (int) $athlete['is_following'] === 1 ? 'button-outline' : 'button-primary' ?>" type="submit"><?= (int) $athlete['is_following'] === 1 ? 'Following' : 'Follow' ?></button>
            </form>
        </article>
    <?php endforeach; ?>
</section>

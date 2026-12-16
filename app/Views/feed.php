<section class="feed-heading">
    <div>
        <p class="eyebrow">YOUR COMMUNITY</p>
        <h1>Good to see you, <?= e($user['first_name'] ?: $user['username']) ?>.</h1>
        <p class="muted">Here’s what your crew has been up to.</p>
    </div>
    <a class="button button-primary" href="<?= e(url('/activities/create')) ?>">＋ Log activity</a>
</section>
<div class="feed-layout">
    <section class="activity-list" aria-label="Activity feed">
        <?php if ($activities === []): ?>
            <article class="empty-card">
                <span class="empty-icon">↗</span>
                <h2>Your feed starts here</h2>
                <p>Log your first activity or follow an athlete to see their public and followers-only activities.</p>
                <a class="button button-primary" href="<?= e(url('/activities/create')) ?>">Log your first activity</a>
            </article>
        <?php endif; ?>
        <?php foreach ($activities as $activity): ?>
            <article class="activity-card">
                <div class="activity-author">
                    <span class="avatar"><?= e(strtoupper(substr($activity['username'], 0, 1))) ?></span>
                    <div><strong><?= e($activity['username']) ?></strong><span><?= e(date('M j, Y · g:i A', strtotime($activity['started_at'] . ' UTC'))) ?> UTC</span></div>
                    <span class="privacy-tag"><?= e($activity['privacy']) ?></span>
                </div>
                <div class="activity-body">
                    <p class="sport-label"><?= e(strtoupper($activity['sport_type'])) ?></p>
                    <h2><?= e($activity['title']) ?></h2>
                    <?php if (!empty($activity['description'])): ?><p class="activity-description"><?= e($activity['description']) ?></p><?php endif; ?>
                    <div class="stats-row">
                        <div><strong><?= number_format((float) $activity['distance_m'], 0) ?></strong><span>M</span></div>
                        <div><strong><?= gmdate('G:i:s', (int) $activity['moving_time_seconds']) ?></strong><span>TIME</span></div>
                    </div>
                </div>
                <div class="activity-actions">
                    <form method="post" action="<?= e(url('/activities/' . $activity['activity_id'] . '/kudos')) ?>">
                        <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
                        <button class="action-button<?= (int) $activity['viewer_kudos'] === 1 ? ' is-active' : '' ?>" type="submit"><?= (int) $activity['viewer_kudos'] === 1 ? '♥' : '♡' ?> Kudos <span><?= e($activity['kudos_count']) ?></span></button>
                    </form>
                    <span class="comment-count">◌ <?= e($activity['comments_count']) ?> comments</span>
                    <?php if ((int) $activity['user_id'] === (int) $user['user_id']): ?>
                        <form class="activity-delete-form" method="post" action="<?= e(url('/activities/' . $activity['activity_id'] . '/delete')) ?>" onsubmit="return confirm('Delete this activity? This cannot be undone.');">
                            <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
                            <button class="action-button action-button-danger" type="submit">Delete</button>
                        </form>
                    <?php endif; ?>
                </div>
                <?php foreach ($comments[(int) $activity['activity_id']] ?? [] as $comment): ?>
                    <p class="activity-comment"><strong><?= e($comment['username']) ?></strong> <?= e($comment['body']) ?></p>
                <?php endforeach; ?>
                <form class="comment-form" method="post" action="<?= e(url('/activities/' . $activity['activity_id'] . '/comments')) ?>">
                    <input type="hidden" name="_csrf_token" value="<?= e(csrf_token()) ?>">
                    <input name="body" maxlength="1000" required placeholder="Leave some encouragement…">
                    <button type="submit" aria-label="Post comment">Post</button>
                </form>
            </article>
        <?php endforeach; ?>
    </section>
    <aside class="side-card">
        <p class="eyebrow">KEEP MOVING</p>
        <h2>Make today count.</h2>
        <p>Every logged activity adds to your story. Your visibility is always in your control.</p>
        <a href="<?= e(url('/athletes')) ?>">Find athletes <span>→</span></a>
    </aside>
</div>

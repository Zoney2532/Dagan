<section class="live-heading">
    <div>
        <p class="eyebrow">LIVE NOW</p>
        <h1>Live activity map</h1>
        <p class="muted">See active routes shared with you. Private activities remain visible only to their owner.</p>
    </div>
</section>
<div class="live-map-card">
    <div id="live-map" data-endpoint="<?= e(url('/api/v1/live')) ?>" aria-label="Map of live activities"></div>
    <p id="live-status" class="live-status" role="status">Loading live activities…</p>
</div>
<section class="live-session-list" aria-live="polite">
    <h2>Recording now</h2>
    <div id="live-sessions"></div>
</section>
<link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css">
<script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
<script src="<?= e(url('assets/live-map.js')) ?>" defer></script>

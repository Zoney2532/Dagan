(() => {
    const mapElement = document.getElementById('live-map');
    const statusElement = document.getElementById('live-status');
    const sessionsElement = document.getElementById('live-sessions');
    if (!mapElement || !statusElement || !sessionsElement || !window.L) return;

    const map = L.map(mapElement).setView([0, 0], 2);
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
        maxZoom: 19,
        attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap contributors</a>',
    }).addTo(map);
    const routes = L.layerGroup().addTo(map);
    let hasCentered = false;

    function coordinate(point) {
        const latitude = Number(point.latitude);
        const longitude = Number(point.longitude);
        if (!Number.isFinite(latitude) || !Number.isFinite(longitude)
            || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
            return null;
        }
        return [latitude, longitude];
    }

    function renderSessions(sessions) {
        routes.clearLayers();
        sessionsElement.replaceChildren();
        const allCoordinates = [];

        for (const session of sessions) {
            const points = (Array.isArray(session.points) ? session.points : [])
                .map(coordinate)
                .filter((point) => point !== null);
            if (points.length > 1) {
                L.polyline(points, { color: '#fc4c02', weight: 5, opacity: 0.9 }).addTo(routes);
            }
            if (points.length > 0) {
                const popup = document.createElement('span');
                popup.textContent = `${session.username} · ${session.title}`;
                L.circleMarker(points[points.length - 1], {
                    radius: 7,
                    color: '#ffffff',
                    weight: 2,
                    fillColor: '#146b55',
                    fillOpacity: 1,
                }).bindPopup(popup).addTo(routes);
                allCoordinates.push(...points);
            }

            const item = document.createElement('article');
            item.className = 'live-session-item';
            const heading = document.createElement('strong');
            heading.textContent = `${session.username} · ${session.title}`;
            const detail = document.createElement('span');
            detail.textContent = `${String(session.sport_type).toUpperCase()} · ${session.privacy}`;
            item.append(heading, detail);
            sessionsElement.append(item);
        }

        if (sessions.length === 0) {
            statusElement.textContent = 'No live activities are visible right now.';
            const empty = document.createElement('p');
            empty.className = 'muted';
            empty.textContent = 'When an athlete starts recording, their route will appear here if their visibility settings allow it.';
            sessionsElement.append(empty);
        } else {
            statusElement.textContent = `${sessions.length} live ${sessions.length === 1 ? 'activity' : 'activities'} visible`;
            if (!hasCentered && allCoordinates.length > 0) {
                map.fitBounds(L.latLngBounds(allCoordinates), { padding: [28, 28], maxZoom: 15 });
                hasCentered = true;
            }
        }
    }

    async function refresh() {
        try {
            const response = await fetch(mapElement.dataset.endpoint, {
                credentials: 'same-origin',
                cache: 'no-store',
                headers: { Accept: 'application/json' },
            });
            if (!response.ok) throw new Error('Unable to load live activities.');
            const data = await response.json();
            if (!Array.isArray(data.sessions)) throw new Error('Invalid live activity response.');
            renderSessions(data.sessions);
        } catch (error) {
            statusElement.textContent = error.message || 'Unable to load live activities.';
        }
    }

    void refresh();
    window.setInterval(refresh, 5000);
})();

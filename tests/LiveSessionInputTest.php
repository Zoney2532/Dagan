<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use App\Services\LiveSessionInput;

$start = LiveSessionInput::validateStart([
    'title' => 'Evening run',
    'sport_type' => 'run',
    'privacy' => 'followers',
    'started_at' => '2026-03-02T10:00:00-05:00',
]);
if ($start['started_at'] !== '2026-03-02 15:00:00'
    || $start['privacy'] !== 'followers') {
    throw new RuntimeException('Live session details were not normalized correctly.');
}

$points = LiveSessionInput::validatePoints([
    [
        'latitude' => 14.5995,
        'longitude' => 120.9842,
        'recorded_at' => '2026-03-02T10:00:00Z',
    ],
]);
if (count($points) !== 1 || $points[0]['latitude'] !== 14.5995) {
    throw new RuntimeException('A valid live GPS point was rejected.');
}

$invalidInputs = [
    static fn (): array => LiveSessionInput::validateStart([
        'title' => 'Run',
        'sport_type' => 'run',
        'privacy' => 'friends',
        'started_at' => '2026-03-02T10:00:00Z',
    ]),
    static fn (): array => LiveSessionInput::validatePoints([
        [
            'latitude' => 91,
            'longitude' => 0,
            'recorded_at' => '2026-03-02T10:00:00Z',
        ],
    ]),
    static fn (): array => LiveSessionInput::validatePoints(
        array_fill(0, 101, [
            'latitude' => 0,
            'longitude' => 0,
            'recorded_at' => '2026-03-02T10:00:00Z',
        ])
    ),
];

foreach ($invalidInputs as $invalidInput) {
    try {
        $invalidInput();
        throw new RuntimeException('Invalid live session input was accepted.');
    } catch (InvalidArgumentException) {
    }
}

echo "Live session input tests passed.\n";

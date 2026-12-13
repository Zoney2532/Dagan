<?php
declare(strict_types=1);

require dirname(__DIR__) . '/bootstrap.php';

use App\Services\ActivityInput;

$valid = [
    'sport_type' => 'run',
    'title' => 'Lunch run',
    'distance_m' => 5000,
    'moving_time_seconds' => 1500,
    'privacy' => 'followers',
    'started_at' => '2026-03-10T11:00:00+08:00',
    'points' => [
        ['latitude' => 14.5995, 'longitude' => 120.9842],
    ],
];

$activity = ActivityInput::validate($valid);
if ($activity['activity']['distance_m'] !== 5000.0
    || $activity['activity']['started_at'] !== '2026-03-10 03:00:00'
    || count($activity['points']) !== 1
    || $activity['points'][0]['sequence_no'] !== 1) {
    throw new RuntimeException('Valid activity input was not normalized correctly.');
}

$invalidCases = [
    array_merge($valid, ['started_at' => '2026-02-31T11:00']),
    array_merge($valid, ['sport_type' => 'swim']),
    array_merge($valid, ['points' => [['latitude' => 91, 'longitude' => 0]]]),
    array_merge($valid, ['points' => [['latitude' => 0, 'longitude' => 0, 'altitude_m' => 1000000]]]),
    array_merge($valid, ['started_at' => '2026-03-10T11:00:00+14:30']),
];

foreach ($invalidCases as $invalid) {
    try {
        ActivityInput::validate($invalid);
    } catch (InvalidArgumentException) {
        continue;
    }
    throw new RuntimeException('Invalid activity input was accepted.');
}

$webInput = $valid;
$webInput['distance_km'] = 5;
unset($webInput['distance_m']);
$webActivity = ActivityInput::validate($webInput, true);
if ($webActivity['activity']['distance_m'] !== 5000.0) {
    throw new RuntimeException('Kilometres were not converted to metres.');
}

$distanceRejected = false;
try {
    $tooFar = $webInput;
    $tooFar['distance_km'] = 1001;
    ActivityInput::validate($tooFar, true);
} catch (InvalidArgumentException) {
    $distanceRejected = true;
}
if (!$distanceRejected) {
    throw new RuntimeException('An out-of-range website distance was accepted.');
}

echo "Activity input tests passed.\n";


<?php
declare(strict_types=1);

namespace App\Services;

use App\Core\Env;
use DateTimeImmutable;
use DateTimeZone;
use InvalidArgumentException;
use Throwable;

final class ActivityInput
{
    private const SPORTS = ['run', 'ride', 'walk', 'hike', 'workout'];
    private const PRIVACY = ['public', 'followers', 'private'];

    public static function validate(array $input, bool $distanceIsKilometres = false): array
    {
        $sport = $input['sport_type'] ?? '';
        $title = trim((string) ($input['title'] ?? ''));
        $description = trim((string) ($input['description'] ?? ''));
        $privacy = (string) ($input['privacy'] ?? 'private');
        if (!is_string($sport) || !in_array($sport, self::SPORTS, true)) {
            throw new InvalidArgumentException('Choose a supported activity type.');
        }
        if ($title === '' || mb_strlen($title, 'UTF-8') > 150) {
            throw new InvalidArgumentException('Activity title must be between 1 and 150 characters.');
        }
        if (mb_strlen($description, 'UTF-8') > 2000) {
            throw new InvalidArgumentException('Description must be at most 2,000 characters.');
        }
        if (!in_array($privacy, self::PRIVACY, true)) {
            throw new InvalidArgumentException('Choose a supported privacy setting.');
        }

        $distance = self::number($input[$distanceIsKilometres ? 'distance_km' : 'distance_m'] ?? 0, 'Distance');
        $maxDistance = $distanceIsKilometres ? 1000 : 1000000;
        if ($distance < 0 || $distance > $maxDistance) {
            throw new InvalidArgumentException('Distance is outside the supported range.');
        }
        if ($distanceIsKilometres) {
            $distance *= 1000;
        }
        $movingTime = self::integer($input['moving_time_seconds'] ?? 0, 'Moving time');
        if ($movingTime < 0 || $movingTime > 31536000) {
            throw new InvalidArgumentException('Moving time is outside the supported range.');
        }

        $elevation = self::optionalNumber($input['elevation_gain_m'] ?? null, 'Elevation gain');
        $heartRate = self::optionalInteger($input['avg_heart_rate'] ?? null, 'Average heart rate');
        if ($elevation !== null && ($elevation < 0 || $elevation > 999999)) {
            throw new InvalidArgumentException('Elevation gain must be a non-negative number.');
        }
        if ($heartRate !== null && ($heartRate < 1 || $heartRate > 65535)) {
            throw new InvalidArgumentException('Average heart rate must be between 1 and 65,535 bpm.');
        }

        $startedAt = self::dateTime((string) ($input['started_at'] ?? ''));
        $pointsInput = $input['points'] ?? [];
        if (!is_array($pointsInput) || count($pointsInput) > 5000) {
            throw new InvalidArgumentException('An activity can contain at most 5,000 route points.');
        }
        $points = [];
        foreach (array_values($pointsInput) as $index => $point) {
            if (!is_array($point)) {
                throw new InvalidArgumentException('Each route point must be an object.');
            }
            $latitude = self::number($point['latitude'] ?? null, 'Latitude');
            $longitude = self::number($point['longitude'] ?? null, 'Longitude');
            $altitude = self::optionalNumber($point['altitude_m'] ?? null, 'Altitude');
            if ($latitude < -90 || $latitude > 90 || $longitude < -180 || $longitude > 180) {
                throw new InvalidArgumentException('A route point has invalid coordinates.');
            }
            if ($altitude !== null && ($altitude < -999999 || $altitude > 999999)) {
                throw new InvalidArgumentException('A route point has invalid altitude.');
            }
            $recordedAt = isset($point['recorded_at']) && $point['recorded_at'] !== ''
                ? self::dateTime((string) $point['recorded_at'])
                : $startedAt;
            $points[] = [
                'latitude' => $latitude,
                'longitude' => $longitude,
                'altitude_m' => $altitude,
                'recorded_at' => $recordedAt,
                'sequence_no' => $index + 1,
            ];
        }

        return [
            'activity' => [
                'sport_type' => $sport,
                'title' => $title,
                'description' => $description === '' ? null : $description,
                'distance_m' => $distance,
                'moving_time_seconds' => $movingTime,
                'elevation_gain_m' => $elevation,
                'avg_heart_rate' => $heartRate,
                'privacy' => $privacy,
                'started_at' => $startedAt,
            ],
            'points' => $points,
        ];
    }

    private static function dateTime(string $value): string
    {
        if (!preg_match('/^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?(?:Z|[+-](\d{2}):(\d{2}))?$/', $value, $parts)) {
            throw new InvalidArgumentException('Enter a valid activity date and time.');
        }
        if (!checkdate((int) $parts[2], (int) $parts[3], (int) $parts[1])
            || (int) $parts[4] > 23
            || (int) $parts[5] > 59
            || (isset($parts[6]) && (int) $parts[6] > 59)
            || (isset($parts[7]) && (
                (int) $parts[7] > 14
                || (int) $parts[8] > 59
                || ((int) $parts[7] === 14 && (int) $parts[8] !== 0)
            ))) {
            throw new InvalidArgumentException('Enter a valid activity date and time.');
        }
        try {
            $date = new DateTimeImmutable($value, new DateTimeZone(Env::get('APP_TIMEZONE', 'UTC') ?? 'UTC'));
        } catch (Throwable $error) {
            throw new InvalidArgumentException('Enter a valid activity date and time.', 0, $error);
        }
        return $date->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
    }

    private static function number(mixed $value, string $label): float
    {
        if (!is_numeric($value) || !is_finite((float) $value)) {
            throw new InvalidArgumentException($label . ' must be a number.');
        }
        return (float) $value;
    }

    private static function optionalNumber(mixed $value, string $label): ?float
    {
        if ($value === null || $value === '') {
            return null;
        }
        return self::number($value, $label);
    }

    private static function integer(mixed $value, string $label): int
    {
        $integer = filter_var($value, FILTER_VALIDATE_INT);
        if ($integer === false) {
            throw new InvalidArgumentException($label . ' must be a whole number.');
        }
        return $integer;
    }

    private static function optionalInteger(mixed $value, string $label): ?int
    {
        if ($value === null || $value === '') {
            return null;
        }
        return self::integer($value, $label);
    }
}

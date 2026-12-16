<?php
declare(strict_types=1);

namespace App\Services;

use DateTimeImmutable;
use DateTimeZone;
use InvalidArgumentException;
use Throwable;

final class LiveSessionInput
{
    private const SPORTS = ['run', 'ride', 'walk', 'hike'];
    private const PRIVACY = ['public', 'followers', 'private'];

    public static function validateStart(array $input): array
    {
        $title = trim((string) ($input['title'] ?? ''));
        $sport = (string) ($input['sport_type'] ?? '');
        $privacy = (string) ($input['privacy'] ?? '');

        if ($title === '' || mb_strlen($title, 'UTF-8') > 150) {
            throw new InvalidArgumentException('Activity name must be between 1 and 150 characters.');
        }
        if (!in_array($sport, self::SPORTS, true)) {
            throw new InvalidArgumentException('Choose a supported activity type.');
        }
        if (!in_array($privacy, self::PRIVACY, true)) {
            throw new InvalidArgumentException('Choose a valid activity visibility.');
        }

        return [
            'title' => $title,
            'sport_type' => $sport,
            'privacy' => $privacy,
            'started_at' => self::dateTime($input['started_at'] ?? null),
        ];
    }

    public static function validatePoints(mixed $input): array
    {
        if (!is_array($input) || !array_is_list($input) || count($input) > 100) {
            throw new InvalidArgumentException('Live location updates must contain at most 100 points.');
        }

        $points = [];
        foreach ($input as $point) {
            if (!is_array($point)) {
                throw new InvalidArgumentException('A live location point is invalid.');
            }
            $latitude = $point['latitude'] ?? null;
            $longitude = $point['longitude'] ?? null;
            if (!is_numeric($latitude) || !is_numeric($longitude)
                || !is_finite((float) $latitude) || !is_finite((float) $longitude)
                || (float) $latitude < -90 || (float) $latitude > 90
                || (float) $longitude < -180 || (float) $longitude > 180) {
                throw new InvalidArgumentException('A live location point is outside valid coordinates.');
            }

            $validatedPoint = [
                'latitude' => (float) $latitude,
                'longitude' => (float) $longitude,
                'recorded_at' => self::dateTime($point['recorded_at'] ?? null),
            ];
            if (isset($point['sequence_no'])) {
                $sequence = filter_var($point['sequence_no'], FILTER_VALIDATE_INT);
                if ($sequence === false || $sequence < 1 || $sequence > 5000) {
                    throw new InvalidArgumentException('A live route point sequence is invalid.');
                }
                $validatedPoint['sequence_no'] = $sequence;
            }
            $points[] = $validatedPoint;
        }

        return $points;
    }

    private static function dateTime(mixed $value): string
    {
        if (!is_string($value) || trim($value) === '') {
            throw new InvalidArgumentException('A valid recording time is required.');
        }
        try {
            return (new DateTimeImmutable($value))
                ->setTimezone(new DateTimeZone('UTC'))
                ->format('Y-m-d H:i:s');
        } catch (Throwable $error) {
            throw new InvalidArgumentException('A valid recording time is required.', 0, $error);
        }
    }
}

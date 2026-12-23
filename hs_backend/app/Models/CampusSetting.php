<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class CampusSetting extends Model
{
    protected $fillable = [
        'campus_name',
        'campus_lat',
        'campus_lng',
        'allowed_radius_meters',
        'enforce_gps',
        'allow_face_id_checkin',
        'telegram_morning_time',
        'telegram_afternoon_time',
        'telegram_enabled',
    ];

    protected $casts = [
        'campus_lat' => 'float',
        'campus_lng' => 'float',
        'allowed_radius_meters' => 'integer',
        'enforce_gps' => 'boolean',
        'allow_face_id_checkin' => 'boolean',
        'telegram_enabled' => 'boolean',
    ];

    public static function current(): self
    {
        return self::firstOrCreate([], [
            'campus_name' => 'វិទ្យាល័យ ScanIn',
            'allowed_radius_meters' => 150,
            'enforce_gps' => false,
            'allow_face_id_checkin' => true,
            'telegram_morning_time' => '11:15',
            'telegram_afternoon_time' => '17:15',
            'telegram_enabled' => true,
        ]);
    }

    public static function haversineMeters(float $lat1, float $lng1, float $lat2, float $lng2): int
    {
        $earthRadius = 6371000.0;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) * sin($dLat / 2)
            + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) * sin($dLng / 2);
        $c = 2 * atan2(sqrt($a), sqrt(1 - $a));
        return (int) round($earthRadius * $c);
    }
}

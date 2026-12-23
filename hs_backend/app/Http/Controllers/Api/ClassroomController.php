<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ClassModel;
use App\Models\User;
use Illuminate\Http\Request;

class ClassroomController extends Controller
{
    public const PRESET_CLASSROOMS = [
        '10A', '10B', '10C',
        '11A', '11B', '11C',
        '12A', '12B', '12C',
    ];

    public function index(Request $request)
    {
        $userRooms = User::whereNotNull('classroom')
            ->where('classroom', '!=', '')
            ->where('role', '!=', 'sub_admin')
            ->distinct()
            ->pluck('classroom')
            ->map(fn ($r) => strtoupper(trim((string) $r)))
            ->toArray();

        $classRooms = ClassModel::whereNotNull('classroom')
            ->where('classroom', '!=', '')
            ->distinct()
            ->pluck('classroom')
            ->map(fn ($r) => strtoupper(trim((string) $r)))
            ->toArray();

        $merged = array_values(array_unique(array_merge(self::PRESET_CLASSROOMS, $userRooms, $classRooms)));
        sort($merged);

        return response()->json([
            'status' => true,
            'data' => $merged,
        ]);
    }
}

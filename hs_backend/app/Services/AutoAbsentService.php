<?php

namespace App\Services;

use App\Models\Attendance;
use App\Models\ClassModel;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Support\Facades\Cache;

class AutoAbsentService
{
    private const CACHE_LOCK_KEY = 'hs_auto_absent_sync_lock';

    public static function syncExpiredClasses(bool $force = false): int
    {
        if (!$force && !Cache::add(self::CACHE_LOCK_KEY, true, 60)) {
            return 0;
        }

        $now = Carbon::now();
        $today = $now->toDateString();

        $pendingClasses = ClassModel::whereNotNull('class_date')
            ->whereNull('auto_absent_synced_at')
            ->whereDate('class_date', '<=', $today)
            ->get();

        if ($pendingClasses->isEmpty()) {
            return 0;
        }

        $totalInserted = 0;

        foreach ($pendingClasses as $class) {
            $classDateStr = Carbon::parse($class->class_date)->toDateString();

            if ($classDateStr === $today && !$class->isSessionEnded($now)) {
                continue;
            }

            $studentQuery = User::where('role', 'student');
            if (!empty($class->classroom)) {
                $studentQuery->where('classroom', strtoupper(trim((string) $class->classroom)));
            }
            if (!empty($class->grade_level)) {
                $studentQuery->where('grade_level', (int) $class->grade_level);
            }

            $students = $studentQuery->get(['id', 'status', 'shift']);

            $existingUserIds = Attendance::where('class_id', $class->id)
                ->whereDate('date', $classDateStr)
                ->pluck('user_id')
                ->toArray();

            $rows = [];
            foreach ($students as $student) {
                $status = strtolower(trim((string) ($student->status ?? 'active')));
                if ($status !== '' && $status !== 'active') {
                    continue;
                }

                if (!empty($class->shift) && !ClassModel::matchesShift($student->shift, $class->shift)) {
                    continue;
                }

                if (in_array($student->id, $existingUserIds)) {
                    continue;
                }

                $rows[] = [
                    'class_id' => $class->id,
                    'user_id' => $student->id,
                    'status' => 'absent',
                    'check_in_method' => 'auto',
                    'date' => $classDateStr,
                    'note' => 'Auto-absent (មិនបានស្កេន)',
                    'created_at' => $now,
                    'updated_at' => $now,
                ];
            }

            if (!empty($rows)) {
                Attendance::insert($rows);
                $totalInserted += count($rows);

                $absentStudentIds = [];
                foreach ($rows as $row) {
                    $absentStudentIds[] = $row['user_id'];
                }
                AbsenceWarningService::checkAndWarnForStudents($absentStudentIds, $class);
            }

            if ($class->is_qr_active) {
                $class->is_qr_active = false;
            }
            $class->auto_absent_synced_at = $now;
            $class->save();
        }

        return $totalInserted;
    }
}

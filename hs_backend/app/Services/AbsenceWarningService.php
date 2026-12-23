<?php

namespace App\Services;

use App\Models\AbsenceWarning;
use App\Models\Announcement;
use App\Models\Attendance;
use App\Models\ClassModel;
use App\Models\User;

class AbsenceWarningService
{
    public const THRESHOLD = 10;

    public static function checkAndWarnForStudents(array $studentIds, ClassModel $class): int
    {
        if (empty($studentIds)) {
            return 0;
        }

        $rawKey = !empty($class->subject_code) ? $class->subject_code : $class->subject_name;
        $subjectKey = strtolower(trim((string) $rawKey));
        if ($subjectKey === '') {
            return 0;
        }

        $classQuery = ClassModel::query();
        if (!empty($class->subject_code)) {
            $classQuery->where('subject_code', $class->subject_code);
        } else {
            $classQuery->where('subject_name', $class->subject_name);
        }
        if (!empty($class->classroom)) {
            $classQuery->where('classroom', $class->classroom);
        }
        $subjectClassIds = $classQuery->pluck('id')->toArray();
        if (empty($subjectClassIds)) {
            $subjectClassIds = [$class->id];
        }

        $lecturer = $class->user_id ? User::find($class->user_id) : null;
        $warnedCount = 0;

        foreach ($studentIds as $studentId) {
            $alreadyWarned = AbsenceWarning::where('user_id', $studentId)
                ->where('subject_key', $subjectKey)
                ->exists();

            if ($alreadyWarned) {
                continue;
            }

            $absentCount = Attendance::where('user_id', $studentId)
                ->whereIn('class_id', $subjectClassIds)
                ->where('status', 'absent')
                ->count();

            if ($absentCount < self::THRESHOLD) {
                continue;
            }

            $student = User::find($studentId);
            if (!$student) {
                continue;
            }

            AbsenceWarning::create([
                'user_id' => $student->id,
                'subject_key' => $subjectKey,
                'subject_name' => $class->subject_name,
                'absent_count' => $absentCount,
                'warned_at' => now(),
            ]);

            $title = '⚠️ ព្រមានអវត្តមាន (' . $class->subject_name . ')';
            $body = 'សិស្ស ' . $student->name . ' បានអវត្តមានចំនួន ' . $absentCount . ' ដងក្នុងមុខវិជ្ជា ' . $class->subject_name . '។ សូមទាក់ទងគ្រូបន្ទុកថ្នាក់ ឬនាយកដ្ឋានសិក្សា!';

            $sentPush = 0;
            if (!empty($student->fcm_token)) {
                $sentPush = FcmService::sendToTokens(
                    [$student->fcm_token],
                    $title,
                    $body,
                    ['type' => 'absence_warning', 'class_id' => (string) $class->id]
                );
            }

            $senderId = $lecturer ? $lecturer->id : $student->id;
            Announcement::create([
                'user_id' => $senderId,
                'title' => $title,
                'body' => $body,
                'target_role' => 'student',
                'target_user_id' => $student->id,
                'sent_count' => $sentPush,
            ]);

            if ($lecturer && !empty($lecturer->fcm_token)) {
                FcmService::sendToTokens(
                    [$lecturer->fcm_token],
                    '⚠️ សិស្សអវត្តមានដល់ ' . $absentCount . ' ដង',
                    $student->name . ' អវត្តមាន ' . $absentCount . ' ដងក្នុងមុខវិជ្ជា ' . $class->subject_name,
                    ['type' => 'absence_warning_lecturer', 'class_id' => (string) $class->id]
                );
            }

            $warnedCount++;
        }

        return $warnedCount;
    }
}

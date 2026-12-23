<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attendance;
use App\Models\ClassModel;
use App\Models\User;
use App\Services\AutoAbsentService;
use Carbon\Carbon;
use Illuminate\Http\Request;

class ReportController extends Controller
{
    public function studentStats(Request $request)
    {
        if (!$request->user() || !$request->user()->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាចមើលរបាយការណ៍ស្ថិតិនេះបាន។',
            ], 403);
        }

        $studentsQuery = User::where('role', 'student')
            ->select('id', 'name', 'student_code', 'gender', 'classroom', 'grade_level', 'study_track', 'shift', 'status');

        if ($request->filled('classroom')) {
            $studentsQuery->where('classroom', strtoupper(trim((string) $request->classroom)));
        }
        if ($request->filled('grade_level')) {
            $studentsQuery->where('grade_level', (int) ClassModel::toArabicDigits((string) $request->grade_level));
        }
        if ($request->filled('study_track')) {
            $studentsQuery->where('study_track', strtolower(trim((string) $request->study_track)));
        }
        if ($request->filled('status')) {
            $studentsQuery->where('status', strtolower(trim((string) $request->status)));
        }

        $students = $studentsQuery->get();
        $total = $students->count();
        $male = 0;
        $female = 0;
        $active = 0;
        $graduated = 0;
        $inactive = 0;
        $breakdown = [];

        foreach ($students as $stu) {
            $g = strtolower(trim((string) ($stu->gender ?? '')));
            $isFemale = str_contains($g, 'ស្រី') || $g === 'female' || $g === 'f';
            if ($isFemale) $female++; else $male++;

            $st = strtolower(trim((string) ($stu->status ?? 'active')));
            if ($st === 'graduated') $graduated++;
            elseif ($st === 'inactive') $inactive++;
            else $active++;

            $grade = $stu->grade_level ?? 0;
            $room = $stu->classroom ?: 'គ្មានបន្ទប់';
            $key = $grade . '_' . $room;

            if (!isset($breakdown[$key])) {
                $breakdown[$key] = [
                    'grade_level' => $grade,
                    'classroom' => $room,
                    'total' => 0,
                    'male' => 0,
                    'female' => 0,
                    'active' => 0,
                    'graduated' => 0,
                    'inactive' => 0,
                ];
            }

            $breakdown[$key]['total']++;
            if ($isFemale) $breakdown[$key]['female']++; else $breakdown[$key]['male']++;
            if ($st === 'graduated') $breakdown[$key]['graduated']++;
            elseif ($st === 'inactive') $breakdown[$key]['inactive']++;
            else $breakdown[$key]['active']++;
        }

        $byGrade = [];
        $byClassroom = [];
        foreach ($breakdown as $row) {
            $g = $row['grade_level'];
            if (!isset($byGrade[$g])) {
                $byGrade[$g] = ['grade_level' => $g, 'total' => 0];
            }
            $byGrade[$g]['total'] += $row['total'];

            $r = $row['classroom'];
            if (!isset($byClassroom[$r])) {
                $byClassroom[$r] = ['classroom' => $r, 'total' => 0];
            }
            $byClassroom[$r]['total'] += $row['total'];
        }
        ksort($byGrade);
        ksort($byClassroom);

        return response()->json([
            'status' => true,
            'data' => [
                'summary' => [
                    'total' => $total,
                    'male' => $male,
                    'female' => $female,
                    'active' => $active,
                    'graduated' => $graduated,
                    'inactive' => $inactive,
                ],
                'breakdown' => array_values($breakdown),
                'by_grade' => array_values($byGrade),
                'by_classroom' => array_values($byClassroom),
            ],
        ], 200);
    }

    public function monthlyReport(Request $request)
    {
        if (!$request->user() || $request->user()->role === 'student') {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិមើលរបាយការណ៍ប្រចាំខែទេ'], 403);
        }

        $request->validate([
            'classroom' => 'required|string|max:32',
            'grade_level' => 'nullable|integer|min:7|max:12',
            'month' => 'nullable|date_format:Y-m',
        ]);

        $classroom = strtoupper(trim((string) $request->classroom));
        $monthStr = $request->filled('month') ? $request->month : Carbon::now()->format('Y-m');
        $monthStart = Carbon::createFromFormat('Y-m', $monthStr)->startOfMonth();
        $monthEnd = $monthStart->copy()->endOfMonth();
        $daysInMonth = $monthStart->daysInMonth;

        $studentsQuery = User::where('role', 'student')
            ->where('classroom', $classroom)
            ->orderBy('student_code');

        if ($request->filled('grade_level')) {
            $studentsQuery->where('grade_level', (int) $request->grade_level);
        }

        $students = $studentsQuery->get(['id', 'student_code', 'name', 'latin_name', 'gender']);
        $studentIds = $students->pluck('id')->toArray();

        $atts = Attendance::whereIn('user_id', $studentIds)
            ->whereBetween('date', [$monthStart->toDateString(), $monthEnd->toDateString()])
            ->get();

        $byStudentDate = [];
        foreach ($atts as $att) {
            $dayNum = (string) Carbon::parse($att->date)->day;
            $byStudentDate[$att->user_id][$dayNum][] = $att->status;
        }

        $resultStudents = [];
        foreach ($students as $stu) {
            $days = [];
            $present = 0;
            $late = 0;
            $absent = 0;
            $excused = 0;

            for ($d = 1; $d <= $daysInMonth; $d++) {
                $statuses = $byStudentDate[$stu->id][(string) $d] ?? [];
                if (empty($statuses)) {
                    continue;
                }
                if (in_array('absent', $statuses, true)) {
                    $days[(string) $d] = 'A';
                    $absent++;
                } elseif (in_array('excused', $statuses, true)) {
                    $days[(string) $d] = 'E';
                    $excused++;
                } elseif (in_array('late', $statuses, true)) {
                    $days[(string) $d] = 'L';
                    $late++;
                } else {
                    $days[(string) $d] = 'P';
                    $present++;
                }
            }

            $resultStudents[] = [
                'id' => $stu->id,
                'student_code' => $stu->student_code,
                'name' => $stu->name,
                'latin_name' => $stu->latin_name,
                'gender' => $stu->gender,
                'days' => $days,
                'summary' => [
                    'present' => $present,
                    'late' => $late,
                    'absent' => $absent,
                    'excused' => $excused,
                ],
            ];
        }

        return response()->json([
            'status' => true,
            'data' => [
                'month' => $monthStr,
                'classroom' => $classroom,
                'days_in_month' => $daysInMonth,
                'students' => $resultStudents,
            ],
        ], 200);
    }

    public function exportClassCsv(Request $request, $classId)
    {
        AutoAbsentService::syncExpiredClasses();

        $class = ClassModel::find($classId);
        if (!$class) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញថ្នាក់រៀននេះទេ'], 404);
        }

        $attendances = Attendance::with('student:id,name,student_code')
            ->where('class_id', $classId)
            ->orderBy('date', 'desc')
            ->get();

        $csv = "\xEF\xBB\xBF" . "Student Code,Name,Date,Status,Method,Note\n";
        foreach ($attendances as $att) {
            $csv .= sprintf(
                '"%s","%s","%s","%s","%s","%s"' . "\n",
                $att->student?->student_code ?? '',
                $att->student?->name ?? '',
                $att->date?->format('Y-m-d') ?? '',
                $att->status,
                $att->check_in_method,
                str_replace('"', '""', (string) ($att->note ?? ''))
            );
        }

        return response($csv, 200, [
            'Content-Type' => 'text/csv; charset=UTF-8',
            'Content-Disposition' => 'attachment; filename="attendance_' . $class->subject_code . '.csv"',
        ]);
    }
}

<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attendance;
use App\Models\AttendanceAuditLog;
use App\Models\CampusSetting;
use App\Models\ClassModel;
use App\Models\User;
use App\Services\AbsenceWarningService;
use Carbon\Carbon;
use Illuminate\Http\Request;

class AttendanceController extends Controller
{
    public function scan(Request $request)
    {
        $request->validate([
            'qr_token' => 'required|string',
            'latitude' => 'nullable|numeric|between:-90,90',
            'longitude' => 'nullable|numeric|between:-180,180',
            'is_mocked' => 'nullable|boolean',
            'device_id' => 'nullable|string|max:255',
        ]);

        $token = trim((string) $request->qr_token);
        $class = ClassModel::where('qr_token', $token)->first();

        if (!$class) {
            $class = ClassModel::where('previous_qr_token', $token)
                ->where('qr_rotated_at', '>=', Carbon::now()->subSeconds(10))
                ->first();
        }

        if (!$class) {
            return response()->json(['status' => false, 'message' => 'QR Code មិនត្រឹមត្រូវ ឬផុតកំណត់ហើយ!'], 404);
        }

        if (!$class->is_qr_active) {
            return response()->json(['status' => false, 'message' => 'គ្រូបានបិទការស្កេន QR Code សម្រាប់ថ្នាក់នេះហើយ!'], 403);
        }

        return $this->processCheckIn($request, $class, 'qr');
    }

    public function faceCheckIn(Request $request)
    {
        $request->validate([
            'class_id' => 'required|integer|exists:classes,id',
            'biometric_verified' => 'required|boolean',
            'device_id' => 'required|string|max:255',
            'latitude' => 'nullable|numeric|between:-90,90',
            'longitude' => 'nullable|numeric|between:-180,180',
            'is_mocked' => 'nullable|boolean',
        ]);

        if (!$request->boolean('biometric_verified')) {
            return response()->json(['status' => false, 'message' => 'ការផ្ទៀងផ្ទាត់ Face ID / ម្រាមដៃ មិនជោគជ័យ!'], 403);
        }

        $settings = CampusSetting::current();
        if (!$settings->allow_face_id_checkin) {
            return response()->json(['status' => false, 'message' => 'មុខងារ Face ID ត្រូវបានបិទដោយសាលារៀន!'], 403);
        }

        $class = ClassModel::find($request->class_id);
        return $this->processCheckIn($request, $class, 'face_id');
    }

    private function processCheckIn(Request $request, ClassModel $class, string $method)
    {
        $user = $request->user();
        if ($user && $user->role === 'student') {
            $studentStatus = strtolower(trim((string) ($user->status ?? 'active')));
            if ($studentStatus !== '' && $studentStatus !== 'active') {
                return response()->json(['status' => false, 'message' => 'គណនីសិស្សនេះត្រូវបានផ្អាក ឬបញ្ចប់ការសិក្សា!'], 403);
            }
        }

        if (!empty($class->classroom) && strtoupper(trim((string) ($user->classroom ?? ''))) !== strtoupper(trim((string) $class->classroom))) {
            return response()->json(['status' => false, 'message' => 'ម៉ោងរៀននេះសម្រាប់តែសិស្សបន្ទប់ "' . $class->classroom . '" ប៉ុណ្ណោះ!'], 403);
        }

        if (!empty($class->grade_level) && (int) ($user->grade_level ?? 0) !== (int) $class->grade_level) {
            return response()->json(['status' => false, 'message' => 'ម៉ោងរៀននេះសម្រាប់តែសិស្សថ្នាក់ទី ' . $class->grade_level . ' ប៉ុណ្ណោះ!'], 403);
        }

        if (!empty($class->shift) && !ClassModel::matchesShift($user->shift, $class->shift)) {
            return response()->json(['status' => false, 'message' => 'ម៉ោងរៀននេះសម្រាប់តែវេន "' . ClassModel::shiftLabel($class->shift) . '" ប៉ុណ្ណោះ!'], 403);
        }

        $incomingDeviceId = trim((string) ($request->input('device_id') ?? ''));
        if ($incomingDeviceId !== '') {
            if (empty($user->device_id)) {
                $user->device_id = $incomingDeviceId;
                $user->save();
            } elseif ($user->device_id !== $incomingDeviceId) {
                return response()->json([
                    'status' => false,
                    'message' => 'គណនីនេះត្រូវបានភ្ជាប់ជាមួយទូរស័ព្ទផ្សេងរួចហើយ! សូមទាក់ទងនាយកដ្ឋានសិក្សាដើម្បី Reset Device។',
                ], 403);
            }
        }

        $today = Carbon::today()->toDateString();
        $now = Carbon::now();
        if (!empty($class->class_date)) {
            $classDateStr = Carbon::parse($class->class_date)->toDateString();
            if ($classDateStr !== $today) {
                return response()->json(['status' => false, 'message' => 'ម៉ោងរៀននេះសម្រាប់ថ្ងៃទី ' . $classDateStr . ' (មិនមែនថ្ងៃនេះទេ)!'], 403);
            }
        }

        $earlyMsg = $class->tooEarlyMessage($now);
        if ($earlyMsg !== null) {
            return response()->json(['status' => false, 'message' => $earlyMsg], 403);
        }

        if ($class->isSessionEnded($now)) {
            if ($class->is_qr_active) {
                $class->is_qr_active = false;
                $class->save();
            }
            return response()->json(['status' => false, 'message' => 'ម៉ោងរៀនសម្រាប់ថ្នាក់នេះបានបញ្ចប់ហើយ មិនអាចស្កេនបានទៀតទេ!'], 403);
        }

        if ($request->boolean('is_mocked')) {
            return response()->json(['status' => false, 'message' => 'រកឃើញ Fake GPS! សូមបិទ Mock Location ដើម្បីកត់វត្តមាន។'], 403);
        }

        $settings = CampusSetting::current();
        $scanLat = $request->input('latitude');
        $scanLng = $request->input('longitude');
        $distanceMeters = null;

        if ($scanLat !== null && $scanLng !== null && $settings->campus_lat !== null && $settings->campus_lng !== null) {
            $distanceMeters = CampusSetting::haversineMeters((float) $scanLat, (float) $scanLng, $settings->campus_lat, $settings->campus_lng);
        }

        if ($settings->enforce_gps) {
            if ($scanLat === null || $scanLng === null) {
                return response()->json(['status' => false, 'message' => 'សូមបើក GPS ដើម្បីផ្ទៀងផ្ទាត់ទីតាំងក្នុងបរិវេណសាលា!'], 403);
            }
            if ($settings->campus_lat !== null && $settings->campus_lng !== null && $distanceMeters > $settings->allowed_radius_meters) {
                return response()->json(['status' => false, 'message' => "អ្នកនៅក្រៅបរិវេណសាលា ({$distanceMeters} ម៉ែត្រ)!"], 403);
            }
        }

        $existing = Attendance::where('class_id', $class->id)
            ->where('user_id', $user->id)
            ->whereDate('date', $today)
            ->first();

        if ($existing) {
            return response()->json(['status' => false, 'message' => 'អ្នកបានកត់វត្តមានសម្រាប់ម៉ោងរៀននេះរួចហើយ!', 'data' => $existing], 409);
        }

        $status = 'present';
        $bounds = $class->parseTimeBounds($today);
        if ($bounds !== null && $now->gt($bounds['start']->copy()->addMinutes(15))) {
            $status = 'late';
        }

        $attendance = Attendance::create([
            'class_id' => $class->id,
            'user_id' => $user->id,
            'status' => $status,
            'check_in_method' => $method,
            'date' => $today,
            'scanned_at' => $now,
            'scan_lat' => $scanLat,
            'scan_lng' => $scanLng,
            'distance_meters' => $distanceMeters,
        ]);

        return response()->json([
            'status' => true,
            'message' => $status === 'late' ? 'កត់ត្រាវត្តមានជោគជ័យ (មកយឺត)' : 'កត់ត្រាវត្តមានជោគជ័យ (មកទាន់ម៉ោង)',
            'data' => $attendance,
        ], 200);
    }

    public function manual(Request $request)
    {
        $request->validate([
            'class_id' => 'required|integer|exists:classes,id',
            'student_id' => 'required|integer|exists:users,id',
            'status' => 'required|in:present,late,absent,excused',
            'date' => 'nullable|date',
            'note' => 'nullable|string|max:255',
        ]);

        $class = ClassModel::find($request->class_id);
        $user = $request->user();
        if ($user && $user->role === 'lecturer' && (int) $class->user_id !== (int) $user->id) {
            return response()->json(['status' => false, 'message' => 'អ្នកមិនមានសិទ្ធិកែវត្តមានថ្នាក់របស់គ្រូផ្សេងទេ'], 403);
        }

        $date = $request->filled('date') ? $request->date : Carbon::today()->toDateString();
        $existing = Attendance::where('class_id', $class->id)
            ->where('user_id', $request->student_id)
            ->whereDate('date', $date)
            ->first();

        $oldStatus = $existing?->status;

        $attendance = Attendance::updateOrCreate(
            ['class_id' => $class->id, 'user_id' => $request->student_id, 'date' => $date],
            [
                'status' => $request->status,
                'check_in_method' => 'manual',
                'scanned_at' => Carbon::now(),
                'note' => $request->note,
            ]
        );

        AttendanceAuditLog::create([
            'attendance_id' => $attendance->id,
            'class_id' => $class->id,
            'student_id' => $request->student_id,
            'changed_by' => $user->id,
            'old_status' => $oldStatus,
            'new_status' => $request->status,
            'note' => $request->note,
        ]);

        if ($request->status === 'absent') {
            AbsenceWarningService::checkAndWarnForStudents([(int) $request->student_id], $class);
        }

        return response()->json(['status' => true, 'message' => 'បានរក្សាទុកវត្តមានដោយជោគជ័យ', 'data' => $attendance]);
    }

    public function manualBulk(Request $request)
    {
        $user = $request->user();
        if (!$user || $user->role === 'student') {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិកត់វត្តមានសិស្សទេ'], 403);
        }

        $request->validate([
            'class_id' => 'required|integer|exists:classes,id',
            'student_ids' => 'required|array|min:1',
            'student_ids.*' => 'integer|exists:users,id',
            'status' => 'required|in:present,late,absent,excused',
            'date' => 'nullable|date',
            'note' => 'nullable|string|max:255',
        ]);

        $class = ClassModel::find($request->class_id);
        if ($user->role === 'lecturer' && (int) $class->user_id !== (int) $user->id) {
            return response()->json(['status' => false, 'message' => 'អ្នកមិនមានសិទ្ធិកែវត្តមានថ្នាក់របស់គ្រូផ្សេងទេ'], 403);
        }

        $date = $request->filled('date') ? $request->date : Carbon::today()->toDateString();
        $note = $request->filled('note') ? trim((string) $request->note) : 'គ្មានទូរស័ព្ទ (គ្រូកត់ជំនួស)';
        $now = Carbon::now();
        $updatedCount = 0;

        foreach ($request->student_ids as $studentId) {
            $existing = Attendance::where('class_id', $class->id)
                ->where('user_id', $studentId)
                ->whereDate('date', $date)
                ->first();

            $oldStatus = $existing?->status;

            $att = Attendance::updateOrCreate(
                ['class_id' => $class->id, 'user_id' => $studentId, 'date' => $date],
                [
                    'status' => $request->status,
                    'check_in_method' => 'manual_bulk',
                    'scanned_at' => $now,
                    'note' => $note,
                ]
            );

            AttendanceAuditLog::create([
                'attendance_id' => $att->id,
                'class_id' => $class->id,
                'student_id' => $studentId,
                'changed_by' => $user->id,
                'old_status' => $oldStatus,
                'new_status' => $request->status,
                'note' => $note,
            ]);

            $updatedCount++;
        }

        if ($request->status === 'absent') {
            AbsenceWarningService::checkAndWarnForStudents($request->student_ids, $class);
        }

        return response()->json([
            'status' => true,
            'message' => "បានកត់ត្រាវត្តមានសិស្ស $updatedCount នាក់ជោគជ័យ",
            'updated_count' => $updatedCount,
        ], 200);
    }

    public function update(Request $request, $id)
    {
        $request->validate([
            'status' => 'required|in:present,late,absent,excused',
            'note' => 'nullable|string|max:255',
        ]);

        $attendance = Attendance::with('classModel')->find($id);
        if (!$attendance) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញទិន្នន័យវត្តមាននេះទេ'], 404);
        }

        $user = $request->user();
        if ($user && $user->role === 'lecturer' && (int) $attendance->classModel->user_id !== (int) $user->id) {
            return response()->json(['status' => false, 'message' => 'អ្នកមិនមានសិទ្ធិកែវត្តមានថ្នាក់របស់គ្រូផ្សេងទេ'], 403);
        }

        $oldStatus = $attendance->status;
        $attendance->status = $request->status;
        if ($request->has('note')) {
            $attendance->note = $request->note;
        }
        $attendance->save();

        AttendanceAuditLog::create([
            'attendance_id' => $attendance->id,
            'class_id' => $attendance->class_id,
            'student_id' => $attendance->user_id,
            'changed_by' => $user->id,
            'old_status' => $oldStatus,
            'new_status' => $request->status,
            'note' => $request->note,
        ]);

        if ($request->status === 'absent') {
            AbsenceWarningService::checkAndWarnForStudents([(int) $attendance->user_id], $attendance->classModel);
        }

        return response()->json(['status' => true, 'message' => 'បានកែប្រែស្ថានភាពវត្តមានជោគជ័យ', 'data' => $attendance]);
    }

    public function destroy(Request $request, $id)
    {
        $attendance = Attendance::with('classModel')->find($id);
        if (!$attendance) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញទិន្នន័យវត្តមាននេះទេ'], 404);
        }

        $user = $request->user();
        if ($user && $user->role === 'lecturer' && (int) $attendance->classModel->user_id !== (int) $user->id) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិលុបវត្តមានថ្នាក់របស់គ្រូផ្សេងទេ'], 403);
        }

        $attendance->delete();
        return response()->json(['status' => true, 'message' => 'បាន Reset វត្តមានដោយជោគជ័យ']);
    }

    public function studentHistory(Request $request)
    {
        $attendances = Attendance::with('classModel:id,subject_name,subject_code,classroom,grade_level,room,time')
            ->where('user_id', $request->user()->id)
            ->orderBy('date', 'desc')
            ->orderBy('id', 'desc')
            ->get()
            ->map(function ($att) {
                return [
                    'id' => $att->id,
                    'class_id' => $att->class_id,
                    'subject_name' => $att->classModel?->subject_name,
                    'subject_code' => $att->classModel?->subject_code,
                    'classroom' => $att->classModel?->classroom,
                    'grade_level' => $att->classModel?->grade_level,
                    'status' => $att->status,
                    'check_in_method' => $att->check_in_method,
                    'date' => $att->date?->format('Y-m-d'),
                    'scanned_at' => $att->scanned_at?->toIso8601String(),
                    'note' => $att->note,
                ];
            });

        return response()->json(['status' => true, 'data' => $attendances]);
    }

    public function classAttendances(Request $request, $classId)
    {
        $class = ClassModel::find($classId);
        if (!$class) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញថ្នាក់រៀននេះទេ'], 404);
        }

        $query = Attendance::with('student:id,name,latin_name,student_code,classroom,grade_level,avatar_url')
            ->where('class_id', $classId)
            ->orderBy('date', 'desc')
            ->orderBy('id', 'desc');

        if ($request->filled('date')) {
            $query->whereDate('date', $request->date);
        }

        $items = $query->get()->map(function ($att) {
            return [
                'id' => $att->id,
                'class_id' => $att->class_id,
                'user_id' => $att->user_id,
                'student_name' => $att->student?->name,
                'student_latin_name' => $att->student?->latin_name,
                'student_code' => $att->student?->student_code,
                'classroom' => $att->student?->classroom,
                'grade_level' => $att->student?->grade_level,
                'status' => $att->status,
                'check_in_method' => $att->check_in_method,
                'date' => $att->date?->format('Y-m-d'),
                'scanned_at' => $att->scanned_at?->toIso8601String(),
                'note' => $att->note,
            ];
        });

        return response()->json(['status' => true, 'data' => $items]);
    }
}

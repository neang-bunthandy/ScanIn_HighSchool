<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ClassModel;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class StudentController extends Controller
{
    public function index(Request $request)
    {
        $studentsQuery = User::where('role', 'student')
            ->select(
                'id', 'name', 'latin_name', 'email', 'student_code', 'gender',
                'date_of_birth', 'classroom', 'grade_level', 'study_track', 'shift',
                'status', 'phone', 'parent_phone', 'parent_telegram_chat_id',
                'device_id', 'avatar_url'
            );

        $searchRaw = $request->input('search', $request->input('q'));
        if ($searchRaw !== null && trim((string) $searchRaw) !== '') {
            $searchClean = trim((string) ClassModel::toArabicDigits((string) $searchRaw));
            $likeTerm = '%' . $searchClean . '%';
            $studentsQuery->where(function ($q) use ($likeTerm) {
                $q->where('name', 'like', $likeTerm)
                    ->orWhere('latin_name', 'like', $likeTerm)
                    ->orWhere('student_code', 'like', $likeTerm)
                    ->orWhere('email', 'like', $likeTerm)
                    ->orWhere('phone', 'like', $likeTerm)
                    ->orWhere('parent_phone', 'like', $likeTerm)
                    ->orWhere('classroom', 'like', $likeTerm);
            });
        }

        if ($request->filled('classroom')) {
            $studentsQuery->where('classroom', strtoupper(trim((string) $request->classroom)));
        }
        if ($request->filled('grade_level')) {
            $studentsQuery->where('grade_level', (int) ClassModel::toArabicDigits((string) $request->grade_level));
        }
        if ($request->filled('study_track')) {
            $studentsQuery->where('study_track', strtolower(trim((string) $request->study_track)));
        }
        if ($request->filled('shift')) {
            $shiftVal = ClassModel::normalizeShift((string) $request->shift);
            if ($shiftVal !== null) {
                $studentsQuery->where('shift', $shiftVal);
            }
        }
        if ($request->filled('status')) {
            $st = strtolower(trim((string) $request->status));
            if ($st === 'active') {
                $studentsQuery->where(function ($q) {
                    $q->whereNull('status')->orWhere('status', 'active');
                });
            } else {
                $studentsQuery->where('status', $st);
            }
        }

        if ($request->has('per_page') || $request->has('page') || $request->boolean('paginate')) {
            $perPage = (int) $request->input('per_page', 30);
            if ($perPage < 1) $perPage = 30;
            if ($perPage > 100) $perPage = 100;

            $femaleCount = (clone $studentsQuery)->where(function ($q) {
                $q->where('gender', 'like', '%ស្រី%')
                    ->orWhereRaw("LOWER(TRIM(COALESCE(gender, ''))) = 'female'")
                    ->orWhereRaw("LOWER(TRIM(COALESCE(gender, ''))) = 'f'");
            })->count();

            $paginator = $studentsQuery->orderBy('id', 'desc')->paginate($perPage);
            $totalCount = $paginator->total();
            $maleCount = max(0, $totalCount - $femaleCount);

            $items = [];
            foreach ($paginator->items() as $stu) {
                $arr = $stu->toArray();
                $arr['parent_telegram_linked'] = !empty($stu->parent_telegram_chat_id);
                unset($arr['parent_telegram_chat_id']);
                $items[] = $arr;
            }

            return response()->json([
                'status' => true,
                'data' => $items,
                'meta' => [
                    'current_page' => $paginator->currentPage(),
                    'last_page' => $paginator->lastPage(),
                    'per_page' => $paginator->perPage(),
                    'total' => $totalCount,
                    'from' => $paginator->firstItem() ?? 0,
                    'to' => $paginator->lastItem() ?? 0,
                    'male_count' => $maleCount,
                    'female_count' => $femaleCount,
                ],
            ]);
        }

        $students = $studentsQuery->orderBy('id', 'desc')->get()->map(function ($stu) {
            $arr = $stu->toArray();
            $arr['parent_telegram_linked'] = !empty($stu->parent_telegram_chat_id);
            unset($arr['parent_telegram_chat_id']);
            return $arr;
        });

        return response()->json(['status' => true, 'data' => $students]);
    }

    public function store(Request $request)
    {
        if ($request->user() && !$request->user()->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាចបង្កើតគណនីសិស្សបាន។',
            ], 403);
        }

        $this->normalizeStudentRequest($request);

        $request->validate([
            'name' => 'required|string|max:255',
            'latin_name' => 'nullable|string|max:255',
            'email' => 'required|email|unique:users,email',
            'password' => 'required|string|min:6',
            'student_code' => 'required|string|max:50|unique:users,student_code',
            'gender' => 'nullable|string|max:20',
            'date_of_birth' => 'nullable|date',
            'classroom' => 'nullable|string|max:32',
            'grade_level' => 'nullable|integer|min:7|max:12',
            'study_track' => 'nullable|in:science,social',
            'shift' => 'nullable|string|max:32',
            'status' => 'nullable|in:active,graduated,inactive',
            'phone' => 'nullable|string|max:50',
            'parent_phone' => 'nullable|string|max:50',
        ]);

        $parentPhone = $request->filled('parent_phone') ? User::normalizePhone($request->parent_phone) : null;
        $existingChatId = null;
        if ($parentPhone !== null) {
            $existingChatId = User::where('parent_phone', $parentPhone)
                ->whereNotNull('parent_telegram_chat_id')
                ->value('parent_telegram_chat_id');
        }

        $student = User::create([
            'name' => trim($request->name),
            'latin_name' => $request->filled('latin_name') ? trim($request->latin_name) : null,
            'email' => strtolower(trim($request->email)),
            'password' => Hash::make($request->password),
            'must_change_password' => true,
            'role' => 'student',
            'student_code' => strtoupper(trim($request->student_code)),
            'gender' => $request->gender,
            'date_of_birth' => $request->date_of_birth,
            'classroom' => $request->filled('classroom') ? strtoupper(trim($request->classroom)) : null,
            'grade_level' => $request->filled('grade_level') ? (int) $request->grade_level : 10,
            'study_track' => $request->study_track,
            'shift' => $request->filled('shift') ? ClassModel::normalizeShift($request->shift) : 'morning',
            'status' => $request->filled('status') ? strtolower(trim($request->status)) : 'active',
            'phone' => $request->phone,
            'parent_phone' => $parentPhone,
            'parent_telegram_chat_id' => $existingChatId,
            'parent_link_token' => 'lnk_' . Str::random(24),
        ]);

        return response()->json([
            'status' => true,
            'message' => 'បានបង្កើតគណនីសិស្សដោយជោគជ័យ',
            'data' => $student,
        ], 201);
    }

    public function import(Request $request)
    {
        if ($request->user() && !$request->user()->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាច Import បញ្ជីសិស្សបាន។',
            ], 403);
        }

        $rows = $request->input('students', []);
        if (!is_array($rows) || empty($rows)) {
            return response()->json([
                'status' => false,
                'message' => 'មិនមានទិន្នន័យសិស្សសម្រាប់ Import ឡើយ!',
            ], 422);
        }

        $imported = 0;
        $skipped = 0;
        $errors = [];

        foreach ($rows as $index => $row) {
            $rawCode = (string) ($row['student_code'] ?? $row['code'] ?? '');
            $studentCode = strtoupper(trim((string) ClassModel::toArabicDigits($rawCode)));
            $name = trim((string) ($row['name'] ?? $row['full_name'] ?? ''));
            $latinName = trim((string) ($row['latin_name'] ?? ''));
            $email = strtolower(trim((string) ClassModel::toArabicDigits((string) ($row['email'] ?? ''))));
            $gender = trim((string) ($row['gender'] ?? ''));
            $dob = trim((string) ClassModel::toArabicDigits((string) ($row['date_of_birth'] ?? $row['dob'] ?? '')));
            $classroom = strtoupper(trim((string) ClassModel::toArabicDigits((string) ($row['classroom'] ?? $row['room'] ?? '10A'))));

            $gradeRaw = $row['grade_level'] ?? $row['grade'] ?? 10;
            $gradeStr = trim((string) ClassModel::toArabicDigits((string) $gradeRaw));
            $gradeLevel = 10;
            if (preg_match('/(\d+)/', $gradeStr, $matches)) {
                $parsed = (int) $matches[1];
                if ($parsed >= 7 && $parsed <= 12) {
                    $gradeLevel = $parsed;
                }
            }

            $shift = ClassModel::normalizeShift((string) ($row['shift'] ?? 'morning')) ?? 'morning';
            $trackRaw = strtolower(trim((string) ($row['study_track'] ?? '')));
            $studyTrack = in_array($trackRaw, ['science', 'social'], true) ? $trackRaw : null;
            $phone = trim((string) ClassModel::toArabicDigits((string) ($row['phone'] ?? '')));
            $parentPhone = User::normalizePhone((string) ($row['parent_phone'] ?? ''));
            $password = !empty($row['password']) ? $row['password'] : 'password123';

            if ($studentCode === '' || $name === '') {
                $skipped++;
                continue;
            }

            if ($email === '') {
                $email = $latinName !== ''
                    ? str_replace(' ', '.', strtolower($latinName)) . '@scanin.hs'
                    : strtolower(str_replace('-', '', $studentCode)) . '@scanin.hs';
            }

            $exists = User::where('email', $email)->orWhere('student_code', $studentCode)->exists();
            if ($exists) {
                $skipped++;
                continue;
            }

            $parsedDob = null;
            if ($dob !== '' && strtotime($dob) !== false) {
                $parsedDob = date('Y-m-d', strtotime($dob));
            }

            $existingChatId = null;
            if ($parentPhone !== null) {
                $existingChatId = User::where('parent_phone', $parentPhone)
                    ->whereNotNull('parent_telegram_chat_id')
                    ->value('parent_telegram_chat_id');
            }

            try {
                User::create([
                    'name' => $name,
                    'latin_name' => $latinName ?: null,
                    'email' => $email,
                    'student_code' => $studentCode,
                    'password' => Hash::make($password),
                    'must_change_password' => true,
                    'role' => 'student',
                    'gender' => $gender ?: null,
                    'date_of_birth' => $parsedDob,
                    'classroom' => $classroom ?: '10A',
                    'grade_level' => $gradeLevel,
                    'study_track' => $studyTrack,
                    'shift' => $shift,
                    'status' => 'active',
                    'phone' => $phone ?: null,
                    'parent_phone' => $parentPhone,
                    'parent_telegram_chat_id' => $existingChatId,
                    'parent_link_token' => 'lnk_' . Str::random(24),
                ]);
                $imported++;
            } catch (\Exception $e) {
                $skipped++;
                $errors[] = "Row $index ($studentCode): " . $e->getMessage();
            }
        }

        return response()->json([
            'status' => true,
            'message' => "បាន Import សិស្សដោយជោគជ័យចំនួន $imported នាក់ (រំលង $skipped នាក់)",
            'imported_count' => $imported,
            'skipped_count' => $skipped,
            'errors' => $errors,
        ], 200);
    }

    public function update(Request $request, $id)
    {
        if ($request->user() && !$request->user()->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាចកែប្រែគណនីសិស្សបាន។',
            ], 403);
        }

        $student = User::where('role', 'student')->find($id);
        if (!$student) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញគណនីសិស្សនេះទេ'], 404);
        }

        $this->normalizeStudentRequest($request);

        $request->validate([
            'name' => 'sometimes|required|string|max:255',
            'latin_name' => 'nullable|string|max:255',
            'email' => 'sometimes|required|email|unique:users,email,' . $id,
            'student_code' => 'sometimes|required|string|max:50|unique:users,student_code,' . $id,
            'password' => 'nullable|string|min:6',
            'gender' => 'nullable|string|max:20',
            'date_of_birth' => 'nullable|date',
            'classroom' => 'nullable|string|max:32',
            'grade_level' => 'nullable|integer|min:7|max:12',
            'study_track' => 'nullable|in:science,social',
            'shift' => 'nullable|string|max:32',
            'status' => 'nullable|in:active,graduated,inactive',
            'phone' => 'nullable|string|max:50',
            'parent_phone' => 'nullable|string|max:50',
        ]);

        if ($request->filled('name')) $student->name = trim($request->name);
        if ($request->has('latin_name')) $student->latin_name = $request->filled('latin_name') ? trim($request->latin_name) : null;
        if ($request->filled('email')) $student->email = strtolower(trim($request->email));
        if ($request->filled('student_code')) $student->student_code = strtoupper(trim($request->student_code));
        if ($request->filled('password')) $student->password = Hash::make($request->password);
        if ($request->has('gender')) $student->gender = $request->gender;
        if ($request->has('date_of_birth')) $student->date_of_birth = $request->date_of_birth;
        if ($request->has('classroom')) $student->classroom = $request->filled('classroom') ? strtoupper(trim($request->classroom)) : null;
        if ($request->has('grade_level')) $student->grade_level = $request->filled('grade_level') ? (int) $request->grade_level : null;
        if ($request->has('study_track')) $student->study_track = $request->study_track;
        if ($request->has('shift')) $student->shift = $request->filled('shift') ? ClassModel::normalizeShift($request->shift) : null;
        if ($request->filled('status')) $student->status = strtolower(trim($request->status));
        if ($request->has('phone')) $student->phone = $request->phone;
        if ($request->has('parent_phone')) {
            $newParentPhone = $request->filled('parent_phone') ? User::normalizePhone($request->parent_phone) : null;
            if ($newParentPhone !== $student->parent_phone) {
                $student->parent_phone = $newParentPhone;
                $student->parent_telegram_chat_id = $newParentPhone !== null
                    ? User::where('parent_phone', $newParentPhone)->whereNotNull('parent_telegram_chat_id')->value('parent_telegram_chat_id')
                    : null;
            }
        }

        $student->save();

        return response()->json([
            'status' => true,
            'message' => 'បានកែប្រែគណនីសិស្សដោយជោគជ័យ',
            'data' => $student,
        ]);
    }

    public function destroy(Request $request, $id)
    {
        if ($request->user() && !$request->user()->isAcademicAdmin()) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិលុបគណនីសិស្សទេ។'], 403);
        }

        $student = User::where('role', 'student')->find($id);
        if (!$student) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញគណនីសិស្សនេះទេ'], 404);
        }

        $student->delete();
        return response()->json(['status' => true, 'message' => 'បានលុបគណនីសិស្សជោគជ័យ']);
    }

    public function promote(Request $request)
    {
        if (!$request->user() || !$request->user()->isAcademicAdmin()) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិដំឡើងថ្នាក់សិស្សទេ។'], 403);
        }

        $this->normalizeStudentRequest($request);

        $request->validate([
            'classroom' => 'nullable|string|max:32',
            'from_grade_level' => 'nullable|integer|min:7|max:12',
        ]);

        $query = User::where('role', 'student')
            ->where(function ($q) {
                $q->whereNull('status')->orWhere('status', 'active');
            })
            ->whereNotNull('grade_level');

        if ($request->filled('classroom')) {
            $query->where('classroom', strtoupper(trim((string) $request->classroom)));
        }
        if ($request->filled('from_grade_level')) {
            $query->where('grade_level', (int) $request->from_grade_level);
        }

        $graduatedCount = (clone $query)->where('grade_level', 12)->update(['status' => 'graduated']);
        $promotedCount = (clone $query)->where('grade_level', '<', 12)->increment('grade_level');

        return response()->json([
            'status' => true,
            'message' => "បានដំឡើងថ្នាក់សិស្សចំនួន $promotedCount នាក់ និងបញ្ចប់ថ្នាក់ទី ១២ ចំនួន $graduatedCount នាក់",
            'promoted_count' => $promotedCount,
            'graduated_count' => $graduatedCount,
        ]);
    }

    public function bulkStatus(Request $request)
    {
        if (!$request->user() || !$request->user()->isAcademicAdmin()) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិកែស្ថានភាពសិស្សទេ។'], 403);
        }

        $this->normalizeStudentRequest($request);

        $request->validate([
            'status' => 'required|in:active,graduated,inactive',
            'classroom' => 'nullable|string|max:32',
            'grade_level' => 'nullable|integer|min:7|max:12',
        ]);

        $query = User::where('role', 'student');
        if ($request->filled('classroom')) {
            $query->where('classroom', strtoupper(trim((string) $request->classroom)));
        }
        if ($request->filled('grade_level')) {
            $query->where('grade_level', (int) $request->grade_level);
        }

        $updatedCount = $query->update(['status' => $request->status]);

        return response()->json([
            'status' => true,
            'message' => "បានប្តូរស្ថានភាពសិស្សចំនួន $updatedCount នាក់ដោយជោគជ័យ",
            'updated_count' => $updatedCount,
        ]);
    }

    public function resetDevice(Request $request, $id)
    {
        if (!$request->user() || !$request->user()->isAcademicAdmin()) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិ Reset ឧបករណ៍សិស្សទេ។'], 403);
        }

        $student = User::where('role', 'student')->find($id);
        if (!$student) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញសិស្សនេះទេ'], 404);
        }

        $student->device_id = null;
        $student->save();

        return response()->json([
            'status' => true,
            'message' => 'បាន Reset លេខសម្គាល់ឧបករណ៍របស់ ' . $student->name . ' ដោយជោគជ័យ!',
        ]);
    }

    private function normalizeStudentRequest(Request $request): void
    {
        $updates = [];

        if ($request->has('student_code') && $request->student_code !== null) {
            $updates['student_code'] = strtoupper(trim((string) ClassModel::toArabicDigits((string) $request->student_code)));
        }
        if ($request->has('classroom') && $request->classroom !== null) {
            $updates['classroom'] = strtoupper(trim((string) ClassModel::toArabicDigits((string) $request->classroom)));
        }
        if ($request->has('email') && $request->email !== null) {
            $updates['email'] = strtolower(trim((string) ClassModel::toArabicDigits((string) $request->email)));
        }
        if ($request->has('date_of_birth') && $request->date_of_birth !== null) {
            $cleanDob = trim((string) ClassModel::toArabicDigits((string) $request->date_of_birth));
            $updates['date_of_birth'] = $cleanDob !== '' ? $cleanDob : null;
        }
        if ($request->has('phone') && $request->phone !== null) {
            $cleanPhone = trim((string) ClassModel::toArabicDigits((string) $request->phone));
            $updates['phone'] = $cleanPhone !== '' ? $cleanPhone : null;
        }
        if ($request->has('parent_phone') && $request->parent_phone !== null) {
            $updates['parent_phone'] = User::normalizePhone((string) $request->parent_phone);
        }
        if ($request->has('grade_level') && $request->grade_level !== null && $request->grade_level !== '') {
            $gradeStr = trim((string) ClassModel::toArabicDigits((string) $request->grade_level));
            if (preg_match('/(\d+)/', $gradeStr, $matches)) {
                $updates['grade_level'] = (int) $matches[1];
            }
        }
        if ($request->has('from_grade_level') && $request->from_grade_level !== null && $request->from_grade_level !== '') {
            $fromStr = trim((string) ClassModel::toArabicDigits((string) $request->from_grade_level));
            if (preg_match('/(\d+)/', $fromStr, $matches)) {
                $updates['from_grade_level'] = (int) $matches[1];
            }
        }
        if ($request->has('shift') && $request->shift !== null) {
            $updates['shift'] = ClassModel::normalizeShift((string) $request->shift);
        }

        if (!empty($updates)) {
            $request->merge($updates);
        }
    }
}

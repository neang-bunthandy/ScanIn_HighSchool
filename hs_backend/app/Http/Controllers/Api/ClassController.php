<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attendance;
use App\Models\ClassModel;
use App\Models\User;
use App\Services\AutoAbsentService;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class ClassController extends Controller
{
    public function index(Request $request)
    {
        AutoAbsentService::syncExpiredClasses();

        $user = $request->user();
        $query = ClassModel::with('lecturer:id,name,latin_name,email,phone');

        if ($user && $user->role === 'lecturer') {
            $query->where('user_id', $user->id);
        } elseif ($user && $user->role === 'student') {
            $studentStatus = strtolower(trim((string) ($user->status ?? 'active')));
            $room = strtoupper(trim((string) ($user->classroom ?? '')));

            if ($room !== '' && $studentStatus === 'active') {
                $query->where('classroom', $room);

                $studentGrade = (int) ($user->grade_level ?? 0);
                if ($studentGrade > 0) {
                    $query->where(function ($q) use ($studentGrade) {
                        $q->whereNull('grade_level')->orWhere('grade_level', $studentGrade);
                    });
                } else {
                    $query->whereNull('grade_level');
                }

                $studentShift = ClassModel::normalizeShift($user->shift);
                if ($studentShift !== null && $studentShift !== 'full_day') {
                    $query->where(function ($q) use ($studentShift) {
                        $q->whereNull('shift')
                            ->orWhere('shift', '')
                            ->orWhere('shift', 'full_day')
                            ->orWhere('shift', $studentShift);
                    });
                }
            } else {
                $query->whereRaw('1 = 0');
            }
        }

        if ($request->filled('date')) {
            $query->whereDate('class_date', $request->date);
        }
        if ($request->filled('classroom')) {
            $query->where('classroom', strtoupper(trim((string) $request->classroom)));
        }
        if ($request->filled('grade_level')) {
            $query->where('grade_level', (int) ClassModel::toArabicDigits((string) $request->grade_level));
        }
        if ($request->filled('shift')) {
            $targetShift = ClassModel::normalizeShift((string) $request->shift);
            if ($targetShift !== null) {
                $query->where('shift', $targetShift);
            }
        }

        $searchRaw = $request->input('search', $request->input('q'));
        if ($searchRaw !== null && trim((string) $searchRaw) !== '') {
            $searchClean = trim((string) ClassModel::toArabicDigits((string) $searchRaw));
            $likeTerm = '%' . $searchClean . '%';
            $query->where(function ($q) use ($likeTerm) {
                $q->where('subject_name', 'like', $likeTerm)
                    ->orWhere('subject_code', 'like', $likeTerm)
                    ->orWhere('classroom', 'like', $likeTerm)
                    ->orWhere('room', 'like', $likeTerm)
                    ->orWhereHas('lecturer', function ($lq) use ($likeTerm) {
                        $lq->where('name', 'like', $likeTerm)->orWhere('latin_name', 'like', $likeTerm);
                    });
            });
        }

        $allStudents = User::where('role', 'student')
            ->whereNotNull('classroom')
            ->where(function ($q) {
                $q->whereNull('status')->orWhere('status', 'active');
            })
            ->select('classroom', 'grade_level', 'shift')
            ->get();

        $sessionCounts = Attendance::selectRaw('class_id, COUNT(DISTINCT date) as total_days')
            ->groupBy('class_id')
            ->pluck('total_days', 'class_id');

        $orderedQuery = $query->orderByRaw('class_date IS NULL, class_date DESC, id DESC');
        $paginator = null;
        if ($request->has('per_page') || $request->has('page') || $request->boolean('paginate')) {
            $perPage = (int) $request->input('per_page', 30);
            if ($perPage < 1) $perPage = 30;
            if ($perPage > 100) $perPage = 100;
            $paginator = $orderedQuery->paginate($perPage);
            $rawClasses = collect($paginator->items());
        } else {
            $rawClasses = $orderedQuery->get();
        }

        $classes = $rawClasses->map(function ($c) use ($allStudents, $sessionCounts) {
            $realStudentCount = 0;
            if (!empty($c->classroom)) {
                $classRoom = strtoupper(trim((string) $c->classroom));
                $classGrade = $c->grade_level !== null ? (int) $c->grade_level : null;
                $classShift = ClassModel::normalizeShift($c->shift);

                $realStudentCount = $allStudents->filter(function ($s) use ($classRoom, $classGrade, $classShift) {
                    if (strtoupper(trim((string) $s->classroom)) !== $classRoom) return false;
                    if ($classGrade !== null && (int) ($s->grade_level ?? 0) !== $classGrade) return false;
                    if ($classShift !== null && !ClassModel::matchesShift($s->shift, $classShift)) return false;
                    return true;
                })->count();
            }

            $realCompletedSessions = max(
                (int) ($c->completed_sessions ?? 0),
                (int) ($sessionCounts[$c->id] ?? 0)
            );

            if ($c->is_qr_active && $c->isSessionEnded()) {
                $c->is_qr_active = false;
                $c->save();
            }

            return [
                'id' => $c->id,
                'lecturer_id' => $c->user_id,
                'lecturer_name' => $c->lecturer?->name,
                'lecturer_latin_name' => $c->lecturer?->latin_name,
                'teacher_email' => $c->lecturer?->email,
                'teacher_phone' => $c->lecturer?->phone,
                'subject_name' => $c->subject_name,
                'subject_code' => $c->subject_code,
                'classroom' => $c->classroom,
                'grade_level' => $c->grade_level !== null ? (int) $c->grade_level : null,
                'shift' => $c->shift,
                'shift_label' => ClassModel::shiftLabel($c->shift),
                'room' => $c->room,
                'day_of_week' => $c->day_of_week,
                'time' => $c->time,
                'class_date' => $c->class_date ? $c->class_date->format('Y-m-d') : null,
                'semester' => $c->semester,
                'academic_year' => $c->academic_year,
                'student_count' => $realStudentCount,
                'completed_sessions' => $realCompletedSessions,
                'total_sessions' => (int) ($c->total_sessions ?: 30),
                'description' => $c->description,
                'is_qr_active' => (bool) $c->is_qr_active,
                'qr_token' => $c->qr_token,
                'created_at' => $c->created_at,
            ];
        })->values();

        $response = [
            'status' => true,
            'message' => 'ទាញយកបញ្ជីថ្នាក់រៀនបានជោគជ័យ',
            'data' => $classes,
        ];
        if ($paginator !== null) {
            $response['meta'] = [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
                'from' => $paginator->firstItem() ?? 0,
                'to' => $paginator->lastItem() ?? 0,
            ];
        }

        return response()->json($response, 200);
    }

    public function store(Request $request)
    {
        if ($request->user() && $request->user()->role === 'student') {
            return response()->json(['status' => false, 'message' => 'សិស្សមិនមានសិទ្ធិបង្កើតថ្នាក់រៀនទេ'], 403);
        }

        $this->normalizeClassRequest($request);

        $request->validate([
            'subject_name' => 'required|string|max:255',
            'subject_code' => 'required|string|max:50',
            'classroom' => 'nullable|string|max:32',
            'grade_level' => 'nullable|integer|min:7|max:12',
            'shift' => 'nullable|string|max:32',
            'lecturer_id' => 'nullable|exists:users,id',
            'room' => 'nullable|string|max:100',
            'day_of_week' => 'nullable|string|max:50',
            'time' => 'nullable|string|max:100',
            'class_date' => 'nullable|date',
            'semester' => 'nullable|string|max:50',
            'academic_year' => 'nullable|string|max:50',
            'completed_sessions' => 'nullable|integer|min:0|max:120',
            'total_sessions' => 'nullable|integer|min:1|max:120',
            'description' => 'nullable|string',
            'qr_token' => 'nullable|string',
        ]);

        $userId = $request->input('lecturer_id') ?? $request->user()?->id ?? 1;
        $code = strtoupper(trim($request->subject_code));
        $qrToken = $request->qr_token ?? ('HS-' . $code . '-' . date('Y'));

        $class = ClassModel::create([
            'user_id' => $userId,
            'subject_name' => $request->subject_name,
            'subject_code' => $code,
            'classroom' => $request->filled('classroom') ? strtoupper(trim($request->classroom)) : null,
            'grade_level' => $request->filled('grade_level') ? (int) $request->grade_level : 10,
            'shift' => $request->filled('shift') ? ClassModel::normalizeShift($request->shift) : 'morning',
            'room' => $request->room,
            'day_of_week' => $request->day_of_week,
            'time' => $request->time,
            'class_date' => $request->filled('class_date') ? $request->class_date : null,
            'semester' => $request->semester ?? '1',
            'academic_year' => $request->academic_year ?? '2026-2027',
            'student_count' => 0,
            'completed_sessions' => $request->input('completed_sessions') ?? 0,
            'total_sessions' => $request->input('total_sessions') ?: 30,
            'description' => $request->description,
            'is_qr_active' => false,
            'qr_token' => $qrToken,
        ]);

        return response()->json([
            'status' => true,
            'message' => 'បានបង្កើតម៉ោង/ថ្នាក់រៀនដោយជោគជ័យ',
            'data' => $class,
        ], 201);
    }

    public function show(Request $request, $id)
    {
        $class = ClassModel::with('lecturer:id,name,latin_name,email,phone')->find($id);
        if (!$class) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញថ្នាក់រៀននេះទេ'], 404);
        }
        return response()->json(['status' => true, 'data' => $class], 200);
    }

    public function toggleQr(Request $request, $id)
    {
        $class = ClassModel::find($id);
        if (!$class) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញថ្នាក់រៀននេះទេ'], 404);
        }

        $user = $request->user();
        if ($user && $user->role === 'lecturer' && (int) $class->user_id !== (int) $user->id) {
            return response()->json(['status' => false, 'message' => 'អ្នកមិនមានសិទ្ធិបើក/បិទ QR ថ្នាក់របស់គ្រូផ្សេងទេ'], 403);
        }
        if ($user && $user->role === 'student') {
            return response()->json(['status' => false, 'message' => 'សិស្សមិនមានសិទ្ធិបើក/បិទ QR ទេ'], 403);
        }

        $newState = $request->has('is_qr_active') ? $request->boolean('is_qr_active') : !$class->is_qr_active;

        if ($newState) {
            if ($class->isSessionEnded()) {
                return response()->json([
                    'status' => false,
                    'message' => 'ម៉ោងរៀនសម្រាប់ថ្នាក់នេះបានបញ្ចប់ហើយ មិនអាចបើក QR បានទៀតទេ!',
                ], 422);
            }
            $earlyMsg = $class->tooEarlyMessage();
            if ($earlyMsg !== null) {
                return response()->json(['status' => false, 'message' => $earlyMsg], 422);
            }
            $class->previous_qr_token = $class->qr_token;
            $class->qr_token = 'HS-' . strtoupper(trim($class->subject_code)) . '-' . Str::random(10);
            $class->qr_rotated_at = Carbon::now();
        }

        $class->is_qr_active = $newState;
        $class->save();

        return response()->json([
            'status' => true,
            'message' => $class->is_qr_active ? 'បានបើកស្កេន QR Code' : 'បានបិទស្កេន QR Code',
            'data' => [
                'id' => $class->id,
                'is_qr_active' => (bool) $class->is_qr_active,
                'qr_token' => $class->qr_token,
            ],
        ], 200);
    }

    public function update(Request $request, $id)
    {
        if ($request->user() && $request->user()->role === 'student') {
            return response()->json(['status' => false, 'message' => 'សិស្សមិនមានសិទ្ធិកែប្រែថ្នាក់រៀនទេ'], 403);
        }

        $class = ClassModel::find($id);
        if (!$class) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញថ្នាក់រៀននេះទេ'], 404);
        }

        $this->normalizeClassRequest($request);

        $request->validate([
            'subject_name' => 'sometimes|required|string|max:255',
            'subject_code' => 'sometimes|required|string|max:50',
            'classroom' => 'nullable|string|max:32',
            'grade_level' => 'nullable|integer|min:7|max:12',
            'shift' => 'nullable|string|max:32',
            'lecturer_id' => 'nullable|exists:users,id',
            'room' => 'nullable|string|max:100',
            'day_of_week' => 'nullable|string|max:50',
            'time' => 'nullable|string|max:100',
            'class_date' => 'nullable|date',
            'semester' => 'nullable|string|max:50',
            'academic_year' => 'nullable|string|max:50',
            'completed_sessions' => 'nullable|integer|min:0|max:120',
            'total_sessions' => 'nullable|integer|min:1|max:120',
            'description' => 'nullable|string',
        ]);

        if ($request->filled('subject_name')) $class->subject_name = $request->subject_name;
        if ($request->filled('subject_code')) $class->subject_code = strtoupper(trim($request->subject_code));
        if ($request->has('classroom')) $class->classroom = $request->filled('classroom') ? strtoupper(trim($request->classroom)) : null;
        if ($request->has('grade_level')) $class->grade_level = $request->filled('grade_level') ? (int) $request->grade_level : null;
        if ($request->has('shift')) $class->shift = $request->filled('shift') ? ClassModel::normalizeShift($request->shift) : null;
        if ($request->has('lecturer_id') && $request->lecturer_id) $class->user_id = $request->lecturer_id;
        if ($request->has('room')) $class->room = $request->room;
        if ($request->has('day_of_week')) $class->day_of_week = $request->day_of_week;
        if ($request->has('time')) $class->time = $request->time;
        if ($request->has('class_date')) $class->class_date = $request->filled('class_date') ? $request->class_date : null;
        if ($request->has('semester')) $class->semester = $request->semester;
        if ($request->has('academic_year')) $class->academic_year = $request->academic_year;
        if ($request->has('completed_sessions') && $request->completed_sessions !== null) $class->completed_sessions = $request->completed_sessions;
        if ($request->has('total_sessions') && $request->total_sessions !== null) $class->total_sessions = $request->total_sessions;
        if ($request->has('description')) $class->description = $request->description;

        $class->save();

        return response()->json([
            'status' => true,
            'message' => 'បានកែសម្រួលថ្នាក់រៀនដោយជោគជ័យ',
            'data' => $class,
        ], 200);
    }

    public function destroy(Request $request, $id)
    {
        if ($request->user() && $request->user()->role === 'student') {
            return response()->json(['status' => false, 'message' => 'សិស្សមិនមានសិទ្ធិលុបថ្នាក់រៀនទេ'], 403);
        }

        $class = ClassModel::find($id);
        if (!$class) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញថ្នាក់រៀននេះទេ'], 404);
        }

        $class->delete();
        return response()->json(['status' => true, 'message' => 'បានលុបថ្នាក់រៀនដោយជោគជ័យ'], 200);
    }

    public function students(Request $request, $id)
    {
        $class = ClassModel::find($id);
        if (!$class) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញថ្នាក់រៀននេះទេ'], 404);
        }

        if (empty($class->classroom)) {
            return response()->json(['status' => true, 'data' => []]);
        }

        $targetDate = $request->filled('date') ? $request->date : Carbon::today()->toDateString();
        $todayAtts = Attendance::where('class_id', $class->id)
            ->whereDate('date', $targetDate)
            ->get()
            ->keyBy('user_id');

        $studentsQuery = User::where('role', 'student')
            ->where('classroom', strtoupper(trim((string) $class->classroom)))
            ->where(function ($q) {
                $q->whereNull('status')->orWhere('status', 'active');
            });

        if ($class->grade_level !== null) {
            $studentsQuery->where('grade_level', (int) $class->grade_level);
        }
        $classShift = ClassModel::normalizeShift($class->shift);
        if ($classShift !== null && $classShift !== 'full_day') {
            $studentsQuery->where(function ($q) use ($classShift) {
                $q->where('shift', $classShift)->orWhere('shift', 'full_day');
            });
        }

        $students = $studentsQuery->orderBy('student_code')->get()->map(function ($s) use ($todayAtts) {
            $att = $todayAtts->get($s->id);
            return [
                'id' => $s->id,
                'name' => $s->name,
                'latin_name' => $s->latin_name,
                'email' => $s->email,
                'student_code' => $s->student_code,
                'classroom' => $s->classroom,
                'grade_level' => $s->grade_level !== null ? (int) $s->grade_level : null,
                'study_track' => $s->study_track,
                'shift' => $s->shift,
                'status' => $s->status ?? 'active',
                'phone' => $s->phone,
                'parent_phone' => $s->parent_phone,
                'gender' => $s->gender,
                'avatar_url' => $s->avatar_url,
                'today_attendance_id' => $att?->id,
                'today_status' => $att?->status,
                'today_scanned_at' => $att?->scanned_at?->toIso8601String(),
            ];
        });

        return response()->json(['status' => true, 'data' => $students]);
    }

    private function normalizeClassRequest(Request $request): void
    {
        $updates = [];

        foreach (['subject_code', 'classroom', 'room', 'time', 'class_date', 'semester', 'academic_year'] as $field) {
            if ($request->has($field) && $request->input($field) !== null) {
                $clean = trim((string) ClassModel::toArabicDigits((string) $request->input($field)));
                $updates[$field] = $clean !== '' ? $clean : null;
            }
        }

        foreach (['grade_level', 'completed_sessions', 'total_sessions'] as $field) {
            if ($request->has($field) && $request->input($field) !== null && $request->input($field) !== '') {
                $numStr = trim((string) ClassModel::toArabicDigits((string) $request->input($field)));
                if (preg_match('/(\d+)/', $numStr, $matches)) {
                    $updates[$field] = (int) $matches[1];
                }
            }
        }

        if ($request->has('shift') && $request->input('shift') !== null) {
            $updates['shift'] = ClassModel::normalizeShift((string) $request->input('shift'));
        }

        if (!empty($updates)) {
            $request->merge($updates);
        }
    }
}

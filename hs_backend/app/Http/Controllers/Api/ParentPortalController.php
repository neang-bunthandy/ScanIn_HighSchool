<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attendance;
use App\Models\ClassModel;
use App\Models\LeaveRequest;
use App\Models\ParentOtpCode;
use App\Models\User;
use App\Services\TelegramBotService;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class ParentPortalController extends Controller
{
    public function requestOtp(Request $request)
    {
        $request->validate([
            'phone' => 'required|string|max:50',
        ]);

        $phone = User::normalizePhone((string) $request->phone);
        if ($phone === null) {
            return response()->json(['status' => false, 'message' => 'សូមបញ្ចូលលេខទូរស័ព្ទឱ្យបានត្រឹមត្រូវ!'], 422);
        }

        $children = User::where('role', 'student')
            ->where('parent_phone', $phone)
            ->get();

        if ($children->isEmpty()) {
            return response()->json([
                'status' => false,
                'message' => 'រកមិនឃើញលេខទូរស័ព្ទអាណាព្យាបាលនេះក្នុងប្រព័ន្ធសាលាទេ! សូមទាក់ទងលេខាធិការសាលា។',
            ], 404);
        }

        $firstChild = $children->first();
        if (empty($firstChild->parent_link_token)) {
            $firstChild->parent_link_token = 'lnk_' . Str::random(24);
            $firstChild->save();
        }

        $chatId = $children->whereNotNull('parent_telegram_chat_id')->pluck('parent_telegram_chat_id')->first();
        if (empty($chatId)) {
            return response()->json([
                'status' => true,
                'linked' => false,
                'telegram_link' => TelegramBotService::buildStartLink($firstChild->parent_link_token),
                'message' => 'សូមចុចប៊ូតុងភ្ជាប់ Telegram Bot និងចុច START ជាមុនសិន ដើម្បីទទួលលេខកូដ OTP!',
            ], 200);
        }

        $otpCode = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        ParentOtpCode::create([
            'parent_phone' => $phone,
            'otp_code' => $otpCode,
            'expires_at' => Carbon::now()->addMinutes(5),
        ]);

        TelegramBotService::sendOtp((string) $chatId, $otpCode);

        return response()->json([
            'status' => true,
            'linked' => true,
            'message' => 'បានផ្ញើលេខកូដ OTP ៦ ខ្ទង់ទៅកាន់ Telegram របស់លោក/លោកស្រីរួចហើយ!',
        ], 200);
    }

    public function verifyOtp(Request $request)
    {
        $request->validate([
            'phone' => 'required|string|max:50',
            'otp_code' => 'required|string|max:10',
        ]);

        $phone = User::normalizePhone((string) $request->phone);
        $otp = trim((string) ClassModel::toArabicDigits((string) $request->otp_code));

        if ($phone === null || $otp === '') {
            return response()->json(['status' => false, 'message' => 'ព័ត៌មានមិនត្រឹមត្រូវ!'], 422);
        }

        $record = ParentOtpCode::where('parent_phone', $phone)
            ->where('otp_code', $otp)
            ->whereNull('used_at')
            ->where('expires_at', '>=', Carbon::now())
            ->orderByDesc('id')
            ->first();

        if (!$record) {
            return response()->json(['status' => false, 'message' => 'លេខកូដ OTP មិនត្រឹមត្រូវ ឬផុតកំណត់ហើយ!'], 401);
        }

        $record->used_at = Carbon::now();
        $record->save();

        $children = User::where('role', 'student')
            ->where('parent_phone', $phone)
            ->orderBy('grade_level')
            ->get();

        if ($children->isEmpty()) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញទិន្នន័យសិស្សទេ'], 404);
        }

        $firstChild = $children->first();
        $token = $firstChild->createToken('parent_portal:' . $phone, ['parent'])->plainTextToken;

        return response()->json([
            'status' => true,
            'message' => 'ចូលប្រើប្រាស់ប្រព័ន្ធអាណាព្យាបាលជោគជ័យ',
            'access_token' => $token,
            'token_type' => 'Bearer',
            'parent_phone' => $phone,
            'children' => $children->map(fn ($c) => [
                'id' => $c->id,
                'name' => $c->name,
                'student_code' => $c->student_code,
                'classroom' => $c->classroom,
                'grade_level' => $c->grade_level,
                'shift' => $c->shift,
                'shift_label' => ClassModel::shiftLabel($c->shift),
                'avatar_url' => $c->avatar_url,
            ])->values(),
        ], 200);
    }

    public function children(Request $request)
    {
        $user = $request->user();
        if (!$user || !$user->tokenCan('parent') || empty($user->parent_phone)) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិចូលប្រើផ្ទាំងអាណាព្យាបាលទេ'], 403);
        }

        $today = $request->filled('date') ? $request->date : Carbon::today()->toDateString();
        $children = User::where('role', 'student')
            ->where('parent_phone', $user->parent_phone)
            ->orderBy('grade_level')
            ->get();

        $result = [];
        foreach ($children as $child) {
            $classesQuery = ClassModel::where('classroom', $child->classroom);
            if ($child->grade_level !== null) {
                $classesQuery->where('grade_level', (int) $child->grade_level);
            }
            $classesQuery->where(function ($q) use ($today) {
                $q->whereDate('class_date', $today)->orWhereNull('class_date');
            });

            $classes = $classesQuery->orderBy('time')->get();
            $atts = Attendance::where('user_id', $child->id)
                ->whereDate('date', $today)
                ->get()
                ->keyBy('class_id');

            $schedule = [];
            foreach ($classes as $cls) {
                if (!empty($cls->shift) && !ClassModel::matchesShift($child->shift, $cls->shift)) {
                    continue;
                }
                $att = $atts->get($cls->id);
                $schedule[] = [
                    'class_id' => $cls->id,
                    'subject_name' => $cls->subject_name,
                    'time' => $cls->time,
                    'room' => $cls->room,
                    'status' => $att?->status ?? 'pending',
                    'scanned_at' => $att?->scanned_at?->format('H:i'),
                ];
            }

            $monthStart = Carbon::parse($today)->startOfMonth()->toDateString();
            $monthEnd = Carbon::parse($today)->endOfMonth()->toDateString();
            $monthAtts = Attendance::where('user_id', $child->id)
                ->whereBetween('date', [$monthStart, $monthEnd])
                ->get();

            $monthlySummary = [
                'present' => 0,
                'late' => 0,
                'absent' => 0,
                'excused' => 0,
            ];
            foreach ($monthAtts as $ma) {
                if (isset($monthlySummary[$ma->status])) {
                    $monthlySummary[$ma->status]++;
                }
            }

            $recentAtts = Attendance::with('classModel:id,subject_name,time')
                ->where('user_id', $child->id)
                ->orderByDesc('date')
                ->orderByDesc('id')
                ->limit(10)
                ->get()
                ->map(fn ($a) => [
                    'date' => $a->date ? Carbon::parse($a->date)->toDateString() : '',
                    'status' => $a->status,
                    'subject_name' => $a->classModel?->subject_name ?? '',
                    'time' => $a->classModel?->time ?? '',
                    'scanned_at' => $a->scanned_at?->format('H:i'),
                ])
                ->values();

            $result[] = [
                'id' => $child->id,
                'name' => $child->name,
                'student_code' => $child->student_code,
                'classroom' => $child->classroom,
                'grade_level' => $child->grade_level,
                'shift' => $child->shift,
                'shift_label' => ClassModel::shiftLabel($child->shift),
                'avatar_url' => $child->avatar_url,
                'today_schedule' => $schedule,
                'monthly_summary' => $monthlySummary,
                'recent_attendances' => $recentAtts,
            ];
        }

        return response()->json(['status' => true, 'date' => $today, 'data' => $result], 200);
    }

    public function submitLeave(Request $request)
    {
        $user = $request->user();
        if (!$user || !$user->tokenCan('parent') || empty($user->parent_phone)) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិដាក់ពាក្យសុំច្បាប់ជំនួសកូនទេ'], 403);
        }

        $validated = $request->validate([
            'student_id' => 'required|integer|exists:users,id',
            'class_id' => 'required|integer|exists:classes,id',
            'leave_date' => 'required|date',
            'reason' => 'required|string|max:1000',
        ]);

        $student = User::where('id', $validated['student_id'])
            ->where('role', 'student')
            ->where('parent_phone', $user->parent_phone)
            ->first();

        if (!$student) {
            return response()->json(['status' => false, 'message' => 'សិស្សនេះមិនស្ថិតក្រោមគណនីអាណាព្យាបាលរបស់អ្នកទេ'], 403);
        }

        $leaveDate = Carbon::parse($validated['leave_date'])->toDateString();
        $leave = LeaveRequest::create([
            'user_id' => $student->id,
            'class_id' => $validated['class_id'],
            'leave_date' => $leaveDate,
            'reason' => trim($validated['reason']),
            'submitted_by_parent' => true,
            'status' => 'pending',
        ]);

        return response()->json([
            'status' => true,
            'message' => 'បានដាក់ពាក្យសុំច្បាប់ជំនួសកូនដោយជោគជ័យ!',
            'data' => $leave,
        ], 201);
    }
}

<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attendance;
use App\Models\AttendanceAuditLog;
use App\Models\ClassModel;
use App\Models\LeaveRequest;
use App\Services\FcmService;
use App\Services\TelegramBotService;
use Carbon\Carbon;
use Illuminate\Http\Request;

class LeaveRequestController extends Controller
{
    public function index(Request $request)
    {
        $user = $request->user();
        $query = LeaveRequest::with([
            'student:id,name,latin_name,student_code,classroom,grade_level',
            'classModel:id,user_id,subject_name,subject_code,room,time',
            'reviewer:id,name,role',
        ])->orderByDesc('created_at')->orderByDesc('id');

        if ($user->role === 'student') {
            $query->where('user_id', $user->id);
        } elseif ($user->role === 'lecturer') {
            $lecturerClassIds = ClassModel::where('user_id', $user->id)->pluck('id')->toArray();
            $query->whereIn('class_id', $lecturerClassIds);
        }

        if ($request->filled('status')) {
            $status = trim((string) $request->input('status'));
            if (in_array($status, ['pending', 'approved', 'rejected'], true)) {
                $query->where('status', $status);
            }
        }

        $items = $query->limit(150)->get()->map(fn ($item) => $this->formatLeaveRequest($item));

        return response()->json([
            'status' => true,
            'data' => $items,
        ], 200);
    }

    public function store(Request $request)
    {
        $user = $request->user();
        if (!$user || $user->role !== 'student') {
            return response()->json(['status' => false, 'message' => 'មានតែសិស្សប៉ុណ្ណោះដែលអាចដាក់ពាក្យសុំច្បាប់បាន!'], 403);
        }

        $validated = $request->validate([
            'class_id' => 'required|integer|exists:classes,id',
            'leave_date' => 'required|date',
            'reason' => 'required|string|max:1000',
            'attachment' => 'nullable|image|mimes:jpeg,png,jpg,webp|max:5120',
        ]);

        $class = ClassModel::with('lecturer:id,name,fcm_token')->find($validated['class_id']);
        $leaveDate = Carbon::parse($validated['leave_date'])->toDateString();

        $duplicate = LeaveRequest::where('user_id', $user->id)
            ->where('class_id', $class->id)
            ->whereDate('leave_date', $leaveDate)
            ->whereIn('status', ['pending', 'approved'])
            ->exists();

        if ($duplicate) {
            return response()->json(['status' => false, 'message' => 'អ្នកបានដាក់ពាក្យសុំច្បាប់សម្រាប់ម៉ោង និងថ្ងៃនេះរួចហើយ!'], 422);
        }

        $attachmentUrl = null;
        $attachmentData = null;
        $attachmentMime = null;
        if ($request->hasFile('attachment')) {
            $uploadedFile = $request->file('attachment');
            $path = $uploadedFile->store('leave_attachments', 'public');
            $attachmentUrl = '/storage/' . $path;
            $rawBytes = @file_get_contents($uploadedFile->getRealPath());
            if ($rawBytes !== false) {
                $attachmentData = base64_encode($rawBytes);
                $attachmentMime = $uploadedFile->getMimeType() ?: 'image/jpeg';
            }
        }

        $leaveRequest = LeaveRequest::create([
            'user_id' => $user->id,
            'class_id' => $class->id,
            'leave_date' => $leaveDate,
            'reason' => trim($validated['reason']),
            'attachment_url' => $attachmentUrl,
            'attachment_data' => $attachmentData,
            'attachment_mime' => $attachmentMime,
            'submitted_by_parent' => false,
            'status' => 'pending',
        ]);

        $leaveRequest->load([
            'student:id,name,latin_name,student_code,classroom,grade_level',
            'classModel:id,user_id,subject_name,subject_code,room,time',
            'reviewer:id,name,role',
        ]);

        if ($class->lecturer && !empty($class->lecturer->fcm_token)) {
            FcmService::sendToTokens(
                [$class->lecturer->fcm_token],
                'មានសំណើសុំច្បាប់ថ្មី',
                $user->name . ' សុំច្បាប់ថ្នាក់ ' . $class->subject_name . ' (' . $leaveDate . ')',
                ['type' => 'leave_request', 'leave_request_id' => (string) $leaveRequest->id]
            );
        }

        return response()->json([
            'status' => true,
            'message' => 'បានដាក់ពាក្យសុំច្បាប់ដោយជោគជ័យ!',
            'data' => $this->formatLeaveRequest($leaveRequest),
        ], 201);
    }

    public function review(Request $request, $id)
    {
        $reviewer = $request->user();
        if (!$reviewer || $reviewer->role === 'student') {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិអនុម័តសំណើសុំច្បាប់ទេ!'], 403);
        }

        $leaveRequest = LeaveRequest::with(['classModel', 'student:id,name,fcm_token'])->find($id);
        if (!$leaveRequest) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញសំណើសុំច្បាប់នេះទេ'], 404);
        }

        if ($reviewer->role === 'lecturer' && (int) $leaveRequest->classModel->user_id !== (int) $reviewer->id) {
            return response()->json(['status' => false, 'message' => 'អ្នកមិនមានសិទ្ធិអនុម័តសំណើថ្នាក់គ្រូផ្សេងទេ!'], 403);
        }

        $validated = $request->validate([
            'status' => 'required|in:approved,rejected',
            'review_note' => 'nullable|string|max:500',
        ]);

        $leaveRequest->status = $validated['status'];
        $leaveRequest->reviewed_by = $reviewer->id;
        $leaveRequest->review_note = $validated['review_note'] ?? null;
        $leaveRequest->reviewed_at = Carbon::now();
        $leaveRequest->save();

        if ($validated['status'] === 'approved') {
            $leaveDate = Carbon::parse($leaveRequest->leave_date)->toDateString();
            $existing = Attendance::where('class_id', $leaveRequest->class_id)
                ->where('user_id', $leaveRequest->user_id)
                ->whereDate('date', $leaveDate)
                ->first();

            $oldStatus = $existing?->status;
            $att = Attendance::updateOrCreate(
                ['class_id' => $leaveRequest->class_id, 'user_id' => $leaveRequest->user_id, 'date' => $leaveDate],
                [
                    'status' => 'excused',
                    'check_in_method' => 'manual',
                    'scanned_at' => Carbon::now(),
                    'note' => 'មានច្បាប់៖ ' . $leaveRequest->reason,
                ]
            );

            AttendanceAuditLog::create([
                'attendance_id' => $att->id,
                'class_id' => $leaveRequest->class_id,
                'student_id' => $leaveRequest->user_id,
                'changed_by' => $reviewer->id,
                'old_status' => $oldStatus,
                'new_status' => 'excused',
                'note' => 'អនុម័តសំណើសុំច្បាប់៖ ' . $leaveRequest->reason,
            ]);
        }

        $leaveRequest->load(['student:id,name,latin_name,student_code,classroom,grade_level,parent_telegram_chat_id', 'classModel:id,user_id,subject_name,subject_code,room,time', 'reviewer:id,name,role']);

        if ($leaveRequest->student && !empty($leaveRequest->student->parent_telegram_chat_id)) {
            $statusKh = $validated['status'] === 'approved' ? '✅ បានអនុម័ត' : '❌ មិនអនុម័ត';
            $tgMsg = "📝 <b>ដំណឹងសំណើសុំច្បាប់ ({$statusKh})</b>\n"
                . "សិស្ស៖ <b>{$leaveRequest->student->name}</b>\n"
                . "មុខវិជ្ជា៖ {$leaveRequest->classModel->subject_name} ({$leaveRequest->leave_date?->format('d-m-Y')})\n"
                . "មូលហេតុ៖ {$leaveRequest->reason}";
            TelegramBotService::notifyParent($leaveRequest->student, $tgMsg);
        }

        return response()->json([
            'status' => true,
            'message' => $validated['status'] === 'approved' ? 'បានអនុម័តសំណើសុំច្បាប់ដោយជោគជ័យ!' : 'បានបដិសេធសំណើសុំច្បាប់',
            'data' => $this->formatLeaveRequest($leaveRequest),
        ], 200);
    }

    private function formatLeaveRequest(LeaveRequest $item): array
    {
        return [
            'id' => $item->id,
            'user_id' => $item->user_id,
            'student_name' => $item->student?->name,
            'student_latin_name' => $item->student?->latin_name,
            'student_code' => $item->student?->student_code,
            'classroom' => $item->student?->classroom,
            'grade_level' => $item->student?->grade_level,
            'class_id' => $item->class_id,
            'class_name' => $item->classModel?->subject_name,
            'subject_code' => $item->classModel?->subject_code,
            'leave_date' => $item->leave_date?->format('Y-m-d'),
            'reason' => $item->reason,
            'attachment_url' => $item->attachment_url,
            'submitted_by_parent' => (bool) $item->submitted_by_parent,
            'status' => $item->status,
            'reviewer_name' => $item->reviewer?->name,
            'review_note' => $item->review_note,
            'reviewed_at' => $item->reviewed_at?->toIso8601String(),
            'created_at' => $item->created_at?->toIso8601String(),
        ];
    }
}

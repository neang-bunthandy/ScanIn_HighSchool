<?php
// Returns attendance audit logs for Master Admin and Sub-Admin.

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AttendanceAuditLog;
use Illuminate\Http\Request;

class AttendanceAuditLogController extends Controller
{
    public function index(Request $request)
    {
        $user = $request->user();
        if (!$user || !$user->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែ Master Admin ឬ Sub-Admin ប៉ុណ្ណោះដែលអាចមើលប្រវត្តិកែវត្តមានបាន!',
            ], 403);
        }

        $query = AttendanceAuditLog::with([
            'student:id,name,student_code',
            'classModel:id,subject_name,subject_code',
            'changer:id,name,role',
        ])
            ->orderByDesc('created_at')
            ->orderByDesc('id');

        $paginator = null;
        if ($request->has('per_page') || $request->has('page') || $request->boolean('paginate')) {
            $perPage = (int) $request->input('per_page', 30);
            if ($perPage < 1) {
                $perPage = 30;
            }
            if ($perPage > 100) {
                $perPage = 100;
            }
            $paginator = $query->paginate($perPage);
            $logs = $paginator->items();
        } else {
            $logs = $query->limit(200)->get();
        }

        $data = [];
        foreach ($logs as $log) {
            $data[] = [
                'id' => $log->id,
                'attendance_id' => $log->attendance_id,
                'class_id' => $log->class_id,
                'class_name' => $log->classModel?->subject_name ?? '',
                'subject_code' => $log->classModel?->subject_code ?? '',
                'student_id' => $log->student_id,
                'student_name' => $log->student?->name ?? '',
                'student_code' => $log->student?->student_code ?? '',
                'changed_by_name' => $log->changer?->name ?? '',
                'changed_by_role' => $log->changer?->role ?? '',
                'old_status' => $log->old_status,
                'new_status' => $log->new_status,
                'note' => $log->note,
                'created_at' => $log->created_at?->toIso8601String(),
            ];
        }

        $response = [
            'status' => true,
            'data' => $data,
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
}

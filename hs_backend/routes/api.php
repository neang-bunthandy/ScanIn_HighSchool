<?php

use App\Http\Controllers\Api\AnnouncementController;
use App\Http\Controllers\Api\AttendanceAuditLogController;
use App\Http\Controllers\Api\AttendanceController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CampusSettingController;
use App\Http\Controllers\Api\ClassController;
use App\Http\Controllers\Api\ClassroomController;
use App\Http\Controllers\Api\LeaveRequestController;
use App\Http\Controllers\Api\LecturerController;
use App\Http\Controllers\Api\ParentPortalController;
use App\Http\Controllers\Api\ReportController;
use App\Http\Controllers\Api\StudentController;
use App\Http\Controllers\Api\SubAdminController;
use App\Http\Controllers\Api\TelegramWebhookController;
use App\Models\LeaveRequest;
use App\Models\User;
use Illuminate\Support\Facades\Route;

$registerApiRoutes = function (): void {
    Route::post('/login', [AuthController::class, 'login']);
    Route::post('/telegram/webhook', [TelegramWebhookController::class, 'handle']);
    Route::post('/parent/request-otp', [ParentPortalController::class, 'requestOtp']);
    Route::post('/parent/verify-otp', [ParentPortalController::class, 'verifyOtp']);

    Route::get('/avatars/{filename}', function ($filename) {
        $safeName = basename((string) $filename);
        $path = storage_path('app/public/avatars/' . $safeName);
        if (file_exists($path)) {
            return response()->file($path, ['Access-Control-Allow-Origin' => '*', 'Cache-Control' => 'public, max-age=86400']);
        }
        $user = User::where('avatar_url', '/storage/avatars/' . $safeName)->first(['avatar_data', 'avatar_mime']);
        if ($user && !empty($user->avatar_data)) {
            $binary = base64_decode($user->avatar_data, true);
            if ($binary !== false) {
                return response($binary, 200, ['Content-Type' => $user->avatar_mime ?: 'image/jpeg', 'Access-Control-Allow-Origin' => '*']);
            }
        }
        abort(404);
    });

    Route::get('/leave-attachments/{filename}', function ($filename) {
        $safeName = basename((string) $filename);
        $path = storage_path('app/public/leave_attachments/' . $safeName);
        if (file_exists($path)) {
            return response()->file($path, ['Access-Control-Allow-Origin' => '*', 'Cache-Control' => 'public, max-age=86400']);
        }
        $leave = LeaveRequest::where('attachment_url', '/storage/leave_attachments/' . $safeName)->first(['attachment_data', 'attachment_mime']);
        if ($leave && !empty($leave->attachment_data)) {
            $binary = base64_decode($leave->attachment_data, true);
            if ($binary !== false) {
                return response($binary, 200, ['Content-Type' => $leave->attachment_mime ?: 'image/jpeg', 'Access-Control-Allow-Origin' => '*']);
            }
        }
        abort(404);
    });

    Route::middleware('auth:sanctum')->group(function () {
        Route::get('/me', [AuthController::class, 'me']);
        Route::post('/logout', [AuthController::class, 'logout']);
        Route::post('/user/change-password', [AuthController::class, 'changePassword']);
        Route::post('/profile/avatar', [AuthController::class, 'uploadAvatar']);

        Route::get('/classrooms', [ClassroomController::class, 'index']);

        Route::get('/classes', [ClassController::class, 'index']);
        Route::post('/classes', [ClassController::class, 'store']);
        Route::get('/classes/{id}', [ClassController::class, 'show']);
        Route::put('/classes/{id}', [ClassController::class, 'update']);
        Route::delete('/classes/{id}', [ClassController::class, 'destroy']);
        Route::get('/classes/{id}/students', [ClassController::class, 'students']);
        Route::post('/classes/{id}/toggle-qr', [ClassController::class, 'toggleQr']);
        Route::get('/student/classes', [ClassController::class, 'index']);

        Route::post('/attendances/scan', [AttendanceController::class, 'scan']);
        Route::post('/attendances/face-checkin', [AttendanceController::class, 'faceCheckIn']);
        Route::post('/attendances/manual', [AttendanceController::class, 'manual']);
        Route::post('/attendances/manual-bulk', [AttendanceController::class, 'manualBulk']);
        Route::put('/attendances/{id}', [AttendanceController::class, 'update']);
        Route::delete('/attendances/{id}', [AttendanceController::class, 'destroy']);
        Route::get('/student/attendances', [AttendanceController::class, 'studentHistory']);
        Route::get('/classes/{id}/attendances', [AttendanceController::class, 'classAttendances']);
        Route::get('/classes/{id}/export-csv', [ReportController::class, 'exportClassCsv']);

        Route::get('/campus-settings', [CampusSettingController::class, 'show']);
        Route::put('/campus-settings', [CampusSettingController::class, 'update']);

        Route::post('/fcm-token', [AnnouncementController::class, 'registerToken']);
        Route::get('/announcements', [AnnouncementController::class, 'index']);
        Route::post('/announcements', [AnnouncementController::class, 'store']);
        Route::post('/announcements/{id}/read', [AnnouncementController::class, 'markRead']);
        Route::post('/announcements/read-all', [AnnouncementController::class, 'markAllRead']);
        Route::delete('/announcements/{id}', [AnnouncementController::class, 'destroy']);

        Route::get('/leave-requests', [LeaveRequestController::class, 'index']);
        Route::post('/leave-requests', [LeaveRequestController::class, 'store']);
        Route::post('/leave-requests/{id}/review', [LeaveRequestController::class, 'review']);

        Route::get('/attendance-audit-logs', [AttendanceAuditLogController::class, 'index']);

        Route::get('/sub-admins', [SubAdminController::class, 'index']);
        Route::post('/sub-admins', [SubAdminController::class, 'store']);
        Route::put('/sub-admins/{id}', [SubAdminController::class, 'update']);
        Route::delete('/sub-admins/{id}', [SubAdminController::class, 'destroy']);

        Route::get('/lecturers', [LecturerController::class, 'index']);
        Route::post('/lecturers', [LecturerController::class, 'store']);
        Route::put('/lecturers/{id}', [LecturerController::class, 'update']);
        Route::delete('/lecturers/{id}', [LecturerController::class, 'destroy']);

        Route::get('/students', [StudentController::class, 'index']);
        Route::post('/students', [StudentController::class, 'store']);
        Route::post('/students/import', [StudentController::class, 'import']);
        Route::post('/students/promote', [StudentController::class, 'promote']);
        Route::post('/students/bulk-status', [StudentController::class, 'bulkStatus']);
        Route::post('/students/{id}/reset-device', [StudentController::class, 'resetDevice']);
        Route::put('/students/{id}', [StudentController::class, 'update']);
        Route::delete('/students/{id}', [StudentController::class, 'destroy']);

        Route::get('/reports/student-stats', [ReportController::class, 'studentStats']);
        Route::get('/reports/monthly', [ReportController::class, 'monthlyReport']);

        Route::get('/parent/children', [ParentPortalController::class, 'children']);
        Route::post('/parent/leave-requests', [ParentPortalController::class, 'submitLeave']);
    });
};

$registerApiRoutes();
Route::prefix('v1')->group($registerApiRoutes);

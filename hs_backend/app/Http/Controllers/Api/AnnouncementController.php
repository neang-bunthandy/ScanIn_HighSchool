<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Announcement;
use App\Models\AnnouncementRead;
use App\Models\ClassModel;
use App\Models\User;
use App\Services\FcmService;
use App\Services\TelegramBotService;
use Illuminate\Http\Request;

class AnnouncementController extends Controller
{
    public function registerToken(Request $request)
    {
        $request->validate(['fcm_token' => 'required|string|max:512']);
        $user = $request->user();
        $user->fcm_token = trim((string) $request->fcm_token);
        $user->save();
        return response()->json(['status' => true, 'message' => 'បានចុះឈ្មោះ FCM Token ជោគជ័យ']);
    }

    public function index(Request $request)
    {
        $user = $request->user();
        $query = Announcement::with('sender:id,name,role')->orderByDesc('created_at')->orderByDesc('id');

        if ($user->role === 'student' || $user->role === 'lecturer') {
            $query->where(function ($outer) use ($user) {
                $outer->where('target_user_id', $user->id)
                    ->orWhere(function ($q) use ($user) {
                        $q->whereNull('target_user_id')
                            ->where(function ($rq) use ($user) {
                                $rq->where('target_role', 'all')->orWhere('target_role', $user->role);
                            });

                        if ($user->role === 'student') {
                            $q->where(function ($dq) use ($user) {
                                $dq->whereNull('target_classroom')->orWhere('target_classroom', '')->orWhere('target_classroom', $user->classroom);
                            })->where(function ($gq) use ($user) {
                                $gq->whereNull('target_grade_level');
                                if ($user->grade_level !== null) {
                                    $gq->orWhere('target_grade_level', (int) $user->grade_level);
                                }
                            });
                        }
                    });
            });
        }

        $items = $query->limit(100)->get();
        $readMap = AnnouncementRead::where('user_id', $user->id)
            ->whereIn('announcement_id', $items->pluck('id'))
            ->pluck('read_at', 'announcement_id');

        $unreadCount = 0;
        $data = [];
        foreach ($items as $a) {
            $isRead = $readMap->has($a->id);
            if (!$isRead) $unreadCount++;
            $data[] = [
                'id' => $a->id,
                'title' => $a->title,
                'body' => $a->body,
                'target_role' => $a->target_role,
                'target_classroom' => $a->target_classroom,
                'target_grade_level' => $a->target_grade_level,
                'target_class_id' => $a->target_class_id,
                'send_to_parent_telegram' => (bool) $a->send_to_parent_telegram,
                'sender_name' => $a->sender?->name ?? 'នាយកសាលា',
                'sent_count' => $a->sent_count,
                'is_read' => $isRead,
                'created_at' => $a->created_at?->toIso8601String(),
            ];
        }

        return response()->json(['status' => true, 'unread_count' => $unreadCount, 'data' => $data]);
    }

    public function store(Request $request)
    {
        $user = $request->user();
        if (!$user || !$user->isAcademicAdmin()) {
            return response()->json(['status' => false, 'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាចផ្ញើសេចក្ដីជូនដំណឹងបាន។'], 403);
        }

        $request->validate([
            'title' => 'required|string|max:255',
            'body' => 'required|string|max:5000',
            'target_role' => 'nullable|in:all,student,lecturer',
            'target_classroom' => 'nullable|string|max:32',
            'target_grade_level' => 'nullable|integer|min:7|max:12',
            'target_class_id' => 'nullable|integer|exists:classes,id',
            'send_to_parent_telegram' => 'nullable|boolean',
        ]);

        $targetRole = $request->input('target_role', 'all');
        $targetClassroom = $request->filled('target_classroom') ? strtoupper(trim($request->target_classroom)) : null;
        $targetGrade = $request->filled('target_grade_level') ? (int) $request->target_grade_level : null;
        $targetClassId = $request->filled('target_class_id') ? (int) $request->target_class_id : null;

        if ($targetClassId !== null) {
            $cls = ClassModel::find($targetClassId);
            if ($cls) {
                $targetClassroom = $cls->classroom;
                $targetGrade = $cls->grade_level;
            }
        }

        $userQuery = User::whereNotNull('fcm_token')->where('fcm_token', '!=', '');
        if ($targetRole !== 'all') {
            $userQuery->where('role', $targetRole);
        } else {
            $userQuery->whereIn('role', ['student', 'lecturer']);
        }
        if ($targetClassroom !== null) {
            $userQuery->where('classroom', $targetClassroom);
        }
        if ($targetGrade !== null) {
            $userQuery->where('grade_level', $targetGrade);
        }

        $tokens = $userQuery->pluck('fcm_token')->unique()->values()->toArray();
        $sentCount = !empty($tokens)
            ? FcmService::sendToTokens($tokens, trim($request->title), trim($request->body), ['type' => 'announcement'])
            : 0;

        $announcement = Announcement::create([
            'user_id' => $user->id,
            'title' => trim($request->title),
            'body' => trim($request->body),
            'target_role' => $targetRole,
            'target_classroom' => $targetClassroom,
            'target_grade_level' => $targetGrade,
            'target_class_id' => $targetClassId,
            'send_to_parent_telegram' => $request->boolean('send_to_parent_telegram'),
            'sent_count' => $sentCount,
        ]);

        if ($request->boolean('send_to_parent_telegram')) {
            $parentQuery = User::where('role', 'student')
                ->whereNotNull('parent_telegram_chat_id')
                ->where('parent_telegram_chat_id', '!=', '');
            if ($targetClassroom !== null) {
                $parentQuery->where('classroom', $targetClassroom);
            }
            if ($targetGrade !== null) {
                $parentQuery->where('grade_level', $targetGrade);
            }
            $chatIds = $parentQuery->pluck('parent_telegram_chat_id')->unique()->values()->toArray();
            $tgText = "📢 <b>" . e(trim($request->title)) . "</b>\n\n" . e(trim($request->body));
            foreach ($chatIds as $cid) {
                TelegramBotService::sendMessage((string) $cid, $tgText);
            }
        }

        return response()->json([
            'status' => true,
            'message' => 'បានផ្ញើសេចក្ដីជូនដំណឹងដោយជោគជ័យ',
            'data' => $announcement,
        ], 201);
    }

    public function markRead(Request $request, $id)
    {
        $announcement = Announcement::find($id);
        if (!$announcement) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញសេចក្ដីជូនដំណឹងទេ'], 404);
        }

        AnnouncementRead::firstOrCreate(
            ['announcement_id' => $announcement->id, 'user_id' => $request->user()->id],
            ['read_at' => now()]
        );

        return response()->json(['status' => true, 'message' => 'បានអាន']);
    }

    public function markAllRead(Request $request)
    {
        $user = $request->user();
        $ids = Announcement::pluck('id');
        foreach ($ids as $id) {
            AnnouncementRead::firstOrCreate(
                ['announcement_id' => $id, 'user_id' => $user->id],
                ['read_at' => now()]
            );
        }
        return response()->json(['status' => true, 'message' => 'បានអានទាំងអស់']);
    }

    public function destroy(Request $request, $id)
    {
        $user = $request->user();
        if (!$user || !$user->isAcademicAdmin()) {
            return response()->json(['status' => false, 'message' => 'គ្មានសិទ្ធិលុបសេចក្ដីជូនដំណឹងទេ'], 403);
        }

        $announcement = Announcement::find($id);
        if (!$announcement) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញសេចក្ដីជូនដំណឹងទេ'], 404);
        }

        $announcement->delete();
        return response()->json(['status' => true, 'message' => 'បានលុបសេចក្ដីជូនដំណឹងជោគជ័យ']);
    }
}

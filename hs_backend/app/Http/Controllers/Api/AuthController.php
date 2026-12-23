<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class AuthController extends Controller
{
    private function formatUser(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'latin_name' => $user->latin_name,
            'email' => $user->email,
            'role' => $user->role,
            'student_code' => $user->student_code,
            'staff_id' => $user->staff_id,
            'classroom' => $user->classroom,
            'grade_level' => $user->grade_level !== null ? (int) $user->grade_level : null,
            'study_track' => $user->study_track,
            'shift' => $user->shift,
            'status' => $user->status ?? 'active',
            'phone' => $user->phone,
            'parent_phone' => $user->parent_phone,
            'parent_telegram_linked' => !empty($user->parent_telegram_chat_id),
            'avatar_url' => $user->avatar_url,
            'must_change_password' => (bool) ($user->must_change_password ?? false),
            'created_at' => $user->created_at?->toIso8601String(),
        ];
    }

    public function login(Request $request)
    {
        $request->validate([
            'email' => 'required|email',
            'password' => 'required|string',
            'role' => 'nullable|string',
        ]);

        $user = User::where('email', $request->email)->first();

        if (!$user || !Hash::check($request->password, $user->password)) {
            return response()->json([
                'status' => false,
                'message' => 'អ៊ីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវឡើយ។',
            ], 401);
        }

        if ($request->filled('role')) {
            $expectedRole = strtolower(trim($request->role));
            if ($expectedRole === 'teacher') {
                $expectedRole = 'lecturer';
            }

            if (in_array($expectedRole, ['principal', 'admin', 'master_admin'])) {
                if ($user->role !== 'admin') {
                    $msg = $user->role === 'sub_admin'
                        ? 'គណនីនេះជាគណនីនាយករង/លេខាធិការ មិនអាចចូលជានាយកសាលាបានឡើយ។'
                        : ($user->role === 'lecturer'
                            ? 'គណនីនេះជាគណនីគ្រូបង្រៀន មិនអាចចូលជានាយកសាលាបានឡើយ។'
                            : 'គណនីសិស្សមិនអាចចូលប្រើប្រាស់ផ្ទាំងគ្រប់គ្រងបានឡើយ។');

                    return response()->json(['status' => false, 'message' => $msg], 403);
                }
            }

            if (in_array($expectedRole, ['staff', 'lecturer'])) {
                if (!in_array($user->role, ['sub_admin', 'lecturer'])) {
                    $msg = $user->role === 'admin'
                        ? 'គណនីនេះជាគណនីនាយកសាលា។ សូមជ្រើសរើសផ្ទាំង "នាយកសាលា"។'
                        : 'គណនីសិស្សមិនអាចចូលប្រើប្រាស់ផ្ទាំងគ្រប់គ្រងបានឡើយ។';

                    return response()->json(['status' => false, 'message' => $msg], 403);
                }
            }

            if ($expectedRole === 'student' && $user->role !== 'student') {
                return response()->json([
                    'status' => false,
                    'message' => 'គណនីនេះមិនមែនជាគណនីសិស្សឡើយ។',
                ], 403);
            }
        }

        $token = $user->createToken('hs_scanin_token')->plainTextToken;

        return response()->json([
            'status' => true,
            'message' => 'ចូលប្រើប្រាស់បានជោគជ័យ',
            'access_token' => $token,
            'token_type' => 'Bearer',
            'user' => $this->formatUser($user),
        ], 200);
    }

    public function me(Request $request)
    {
        return response()->json([
            'status' => true,
            'user' => $this->formatUser($request->user()),
        ], 200);
    }

    public function changePassword(Request $request)
    {
        $request->validate([
            'current_password' => 'required|string',
            'new_password' => 'required|string|min:6',
        ]);

        $user = $request->user();

        if (!Hash::check($request->current_password, $user->password)) {
            return response()->json([
                'status' => false,
                'message' => 'ពាក្យសម្ងាត់ចាស់មិនត្រឹមត្រូវឡើយ។',
            ], 422);
        }

        $user->password = Hash::make($request->new_password);
        $user->must_change_password = false;
        $user->save();

        return response()->json([
            'status' => true,
            'message' => 'បានប្តូរពាក្យសម្ងាត់ដោយជោគជ័យ!',
        ], 200);
    }

    public function uploadAvatar(Request $request)
    {
        $request->validate([
            'avatar' => 'required|image|mimes:jpeg,png,jpg,webp|max:5120',
        ]);

        $user = $request->user();
        $file = $request->file('avatar');

        if ($user->avatar_url && str_starts_with($user->avatar_url, '/storage/avatars/')) {
            $oldRelativePath = str_replace('/storage/', '', $user->avatar_url);
            Storage::disk('public')->delete($oldRelativePath);
        }

        $extension = $file->getClientOriginalExtension() ?: 'jpg';
        $filename = 'avatar_' . $user->id . '_' . time() . '_' . Str::random(6) . '.' . $extension;
        $path = $file->storeAs('avatars', $filename, 'public');

        $rawBytes = @file_get_contents($file->getRealPath());
        $mimeType = $file->getMimeType() ?: 'image/jpeg';

        $avatarUrl = '/storage/' . $path;
        $user->avatar_url = $avatarUrl;
        if ($rawBytes !== false) {
            $user->avatar_data = base64_encode($rawBytes);
            $user->avatar_mime = $mimeType;
        }
        $user->save();

        return response()->json([
            'status' => true,
            'message' => 'បានផ្លាស់ប្តូររូបថត Profile ដោយជោគជ័យ',
            'avatar_url' => $avatarUrl,
            'user' => $this->formatUser($user),
        ], 200);
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json([
            'status' => true,
            'message' => 'ចាកចេញពីគណនីបានជោគជ័យ',
        ], 200);
    }
}

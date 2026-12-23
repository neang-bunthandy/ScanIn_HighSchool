<?php

namespace Tests\Feature;

use App\Models\Attendance;
use App\Models\ClassModel;
use App\Models\ParentOtpCode;
use App\Models\TelegramDigestLog;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class TelegramAndParentPortalTest extends TestCase
{
    use DatabaseTransactions;

    public function test_parent_links_telegram_via_webhook_logs_in_with_otp_and_submits_leave(): void
    {
        config([
            'services.telegram.bot_token' => '123456:fake-bot-token',
            'services.telegram.bot_username' => 'parenteduBot',
            'services.telegram.webhook_secret' => 'sec_123',
        ]);

        Http::fake([
            'https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 1]], 200),
        ]);

        $parentPhone = '012998877';
        $token = 'lnk_' . Str::random(16);

        $child1 = User::create([
            'name' => 'សិស្ស កូនទី១',
            'email' => 'c1_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'student',
            'student_code' => 'C1-' . rand(100, 999),
            'classroom' => '10A',
            'grade_level' => 10,
            'shift' => 'morning',
            'parent_phone' => $parentPhone,
            'parent_link_token' => $token,
            'status' => 'active',
        ]);

        $child2 = User::create([
            'name' => 'សិស្ស កូនទី២',
            'email' => 'c2_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'student',
            'student_code' => 'C2-' . rand(100, 999),
            'classroom' => '12A',
            'grade_level' => 12,
            'shift' => 'morning',
            'parent_phone' => $parentPhone,
            'status' => 'active',
        ]);

        // 1. Before linking, request-otp returns telegram_link
        $req1 = $this->postJson('/api/parent/request-otp', ['phone' => '+855 12 998 877']);
        $req1->assertStatus(200)->assertJson(['linked' => false]);
        $this->assertStringContainsString('https://t.me/parenteduBot?start=' . $token, $req1->json('telegram_link'));

        // 2. Telegram sends /start <token> webhook -> links BOTH siblings & sends OTP
        $webhookResp = $this->withHeaders(['X-Telegram-Bot-Api-Secret-Token' => 'sec_123'])
            ->postJson('/api/telegram/webhook', [
                'message' => [
                    'chat' => ['id' => 987654321],
                    'text' => '/start ' . $token,
                ],
            ]);
        $webhookResp->assertStatus(200)->assertJson(['ok' => true, 'linked' => true]);

        $this->assertDatabaseHas('users', ['id' => $child1->id, 'parent_telegram_chat_id' => '987654321']);
        $this->assertDatabaseHas('users', ['id' => $child2->id, 'parent_telegram_chat_id' => '987654321']);

        $otpRow = ParentOtpCode::where('parent_phone', $parentPhone)->orderByDesc('id')->first();
        $this->assertNotNull($otpRow);

        // 3. Verify OTP -> gets Bearer token & both children
        $verifyResp = $this->postJson('/api/parent/verify-otp', [
            'phone' => $parentPhone,
            'otp_code' => $otpRow->otp_code,
        ]);
        $verifyResp->assertStatus(200);
        $this->assertCount(2, $verifyResp->json('children'));
        $bearer = $verifyResp->json('access_token');

        // 4. Parent views children schedule and submits leave for child1
        $teacher = User::create([
            'name' => 'គ្រូ បន្ទុកថ្នាក់',
            'email' => 'tp_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'lecturer',
            'status' => 'active',
        ]);
        $cls = ClassModel::create([
            'user_id' => $teacher->id,
            'subject_name' => 'គណិតវិទ្យា',
            'subject_code' => 'M10-' . rand(100, 999),
            'classroom' => '10A',
            'grade_level' => 10,
            'shift' => 'morning',
            'time' => '07:00 - 08:00',
            'class_date' => Carbon::today()->toDateString(),
        ]);

        $childrenResp = $this->withToken($bearer)->getJson('/api/parent/children');
        $childrenResp->assertStatus(200);
        $this->assertCount(2, $childrenResp->json('data'));

        $leaveResp = $this->withToken($bearer)->postJson('/api/parent/leave-requests', [
            'student_id' => $child1->id,
            'class_id' => $cls->id,
            'leave_date' => Carbon::tomorrow()->toDateString(),
            'reason' => 'កូនមិនស្រួលខ្លួន',
        ]);
        $leaveResp->assertStatus(201);
        $this->assertDatabaseHas('leave_requests', [
            'user_id' => $child1->id,
            'submitted_by_parent' => 1,
        ]);
    }

    public function test_telegram_digest_sends_once_per_period_with_hourly_status(): void
    {
        config([
            'services.telegram.bot_token' => '123456:fake-bot-token',
        ]);

        Http::fake([
            'https://api.telegram.org/*' => Http::response(['ok' => true, 'result' => ['message_id' => 2]], 200),
        ]);

        $teacher = User::create([
            'name' => 'គ្រូ Digest',
            'email' => 'td_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'lecturer',
            'status' => 'active',
        ]);

        $student = User::create([
            'name' => 'សុខ ដារ៉ា',
            'email' => 'dara_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'student',
            'student_code' => 'DIG-' . rand(100, 999),
            'classroom' => '10B',
            'grade_level' => 10,
            'shift' => 'morning',
            'parent_phone' => '012777666',
            'parent_telegram_chat_id' => '555666777',
            'status' => 'active',
        ]);

        $today = Carbon::today()->toDateString();
        $c1 = ClassModel::create([
            'user_id' => $teacher->id,
            'subject_name' => 'គណិតវិទ្យា',
            'subject_code' => 'DG1-' . rand(100, 999),
            'classroom' => '10B',
            'grade_level' => 10,
            'shift' => 'morning',
            'time' => '07:00 - 08:00',
            'class_date' => $today,
        ]);
        $c2 = ClassModel::create([
            'user_id' => $teacher->id,
            'subject_name' => 'អង់គ្លេស',
            'subject_code' => 'DG2-' . rand(100, 999),
            'classroom' => '10B',
            'grade_level' => 10,
            'shift' => 'morning',
            'time' => '08:00 - 09:00',
            'class_date' => $today,
        ]);

        Attendance::create([
            'class_id' => $c1->id,
            'user_id' => $student->id,
            'status' => 'present',
            'check_in_method' => 'qr',
            'date' => $today,
            'scanned_at' => Carbon::today()->setTime(7, 4),
        ]);

        $this->artisan('telegram:send-parent-digest --period=morning')->assertExitCode(0);
        $this->assertEquals(1, TelegramDigestLog::where('student_id', $student->id)->where('period', 'morning')->count());

        Http::assertSent(function ($request) {
            $text = $request['text'] ?? '';
            return str_contains($text, '07:00 - 08:00 | គណិតវិទ្យា — មករៀន')
                && str_contains($text, '08:00 - 09:00 | អង់គ្លេស — អវត្តមាន');
        });

        // Running again same morning must NOT send duplicate
        $this->artisan('telegram:send-parent-digest --period=morning')->assertExitCode(0);
        Http::assertSentCount(1);
    }
}

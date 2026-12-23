<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ParentOtpCode;
use App\Models\User;
use App\Services\TelegramBotService;
use Carbon\Carbon;
use Illuminate\Http\Request;

class TelegramWebhookController extends Controller
{
    public function handle(Request $request)
    {
        $expectedSecret = trim((string) config('services.telegram.webhook_secret', ''));
        if ($expectedSecret !== '') {
            $incomingSecret = (string) $request->header('X-Telegram-Bot-Api-Secret-Token', '');
            if (!hash_equals($expectedSecret, $incomingSecret)) {
                return response()->json(['status' => false, 'message' => 'Unauthorized webhook'], 403);
            }
        }

        $message = $request->input('message');
        if (!is_array($message)) {
            return response()->json(['ok' => true]);
        }

        $chatId = (string) ($message['chat']['id'] ?? '');
        $text = trim((string) ($message['text'] ?? ''));

        if ($chatId === '') {
            return response()->json(['ok' => true]);
        }

        if (str_starts_with($text, '/start ')) {
            $param = trim(substr($text, 7));
            if ($param !== '') {
                $student = User::where('role', 'student')
                    ->where('parent_link_token', $param)
                    ->first();

                if ($student) {
                    if (!empty($student->parent_phone)) {
                        User::where('role', 'student')
                            ->where('parent_phone', $student->parent_phone)
                            ->update(['parent_telegram_chat_id' => $chatId]);
                    } else {
                        $student->parent_telegram_chat_id = $chatId;
                        $student->save();
                    }

                    $welcome = "✅ <b>បានភ្ជាប់គណនីអាណាព្យាបាលជោគជ័យ!</b>\n"
                        . "សិស្ស៖ <b>{$student->name}</b> ({$student->classroom})\n"
                        . "លោក/លោកស្រីនឹងទទួលបានរបាយការណ៍វត្តមានពេលព្រឹក និងពេលរសៀលតាម Bot នេះ។";
                    TelegramBotService::sendMessage($chatId, $welcome);

                    if (!empty($student->parent_phone)) {
                        $otpCode = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
                        ParentOtpCode::create([
                            'parent_phone' => $student->parent_phone,
                            'otp_code' => $otpCode,
                            'expires_at' => Carbon::now()->addMinutes(5),
                        ]);
                        TelegramBotService::sendOtp($chatId, $otpCode);
                    }

                    return response()->json(['ok' => true, 'linked' => true]);
                }
            }
        }

        if ($text === '/start') {
            $msg = "👋 <b>សូមស្វាគមន៍មកកាន់ប្រព័ន្ធ ScanIn High School!</b>\n"
                . "ដើម្បីភ្ជាប់គណនីអាណាព្យាបាល សូមចូល Parent Web វាយលេខទូរស័ព្ទរបស់លោក/លោកស្រី ហើយចុចប៊ូតុងភ្ជាប់ Bot នេះ។";
            TelegramBotService::sendMessage($chatId, $msg);
        }

        return response()->json(['ok' => true]);
    }
}

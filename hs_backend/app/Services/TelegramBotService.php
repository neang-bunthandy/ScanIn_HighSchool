<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class TelegramBotService
{
    public static function botToken(): string
    {
        return trim((string) config('services.telegram.bot_token', ''));
    }

    public static function botUsername(): string
    {
        $raw = trim((string) config('services.telegram.bot_username', 'parenteduBot'));
        if ($raw === '') {
            $raw = 'parenteduBot';
        }
        return ltrim($raw, '@');
    }

    public static function buildStartLink(string $linkToken): string
    {
        return 'https://t.me/' . self::botUsername() . '?start=' . urlencode($linkToken);
    }

    public static function sendMessage(string $chatId, string $htmlText, array $replyMarkup = []): bool
    {
        $token = self::botToken();
        $cleanChatId = trim($chatId);
        if ($token === '' || $cleanChatId === '') {
            return false;
        }

        $payload = [
            'chat_id' => $cleanChatId,
            'text' => $htmlText,
            'parse_mode' => 'HTML',
        ];
        if (!empty($replyMarkup)) {
            $payload['reply_markup'] = $replyMarkup;
        }

        try {
            $response = Http::timeout(5)
                ->post("https://api.telegram.org/bot{$token}/sendMessage", $payload);
            return $response->successful() && ($response->json('ok') === true);
        } catch (\Throwable $e) {
            Log::warning('Telegram sendMessage failed: ' . $e->getMessage());
            return false;
        }
    }

    public static function sendOtp(string $chatId, string $otpCode): bool
    {
        $msg = "🔐 <b>លេខកូដចូលប្រព័ន្ធអាណាព្យាបាល (OTP)</b>\n\n"
            . "លេខកូដរបស់លោក/លោកស្រីគឺ៖ <code>{$otpCode}</code>\n"
            . "⏳ មានសុពលភាពរយៈពេល <b>៥ នាទី</b>។ សូមកុំចែករំលែកលេខកូដនេះទៅអ្នកដទៃ។";

        return self::sendMessage($chatId, $msg);
    }

    public static function notifyParent(User $student, string $htmlMessage): bool
    {
        if (empty($student->parent_telegram_chat_id)) {
            return false;
        }
        return self::sendMessage((string) $student->parent_telegram_chat_id, $htmlMessage);
    }
}

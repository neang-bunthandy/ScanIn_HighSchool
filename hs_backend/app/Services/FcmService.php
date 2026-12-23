<?php
// Sends Firebase Cloud Messaging (FCM HTTP v1) push notifications using Service Account credentials.

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class FcmService
{
    public static function sendToTokens(array $tokens, string $title, string $body, array $data = []): int
    {
        $uniqueTokens = [];
        foreach ($tokens as $rawToken) {
            $cleanToken = trim((string)$rawToken);
            if ($cleanToken !== '' && !in_array($cleanToken, $uniqueTokens)) {
                $uniqueTokens[] = $cleanToken;
            }
        }
        if (empty($uniqueTokens)) {
            return 0;
        }

        $credentials = self::loadCredentials();
        if ($credentials === null) {
            return 0;
        }

        $accessToken = self::getAccessToken($credentials);
        if ($accessToken === null) {
            return 0;
        }

        $projectId = $credentials['project_id'];
        $endpoint = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";

        $stringData = [];
        foreach ($data as $k => $v) {
            $stringData[(string)$k] = (string)$v;
        }

        $sentCount = 0;
        foreach ($uniqueTokens as $token) {
            try {
                $response = Http::withToken($accessToken)
                    ->timeout(8)
                    ->post($endpoint, [
                        'message' => [
                            'token' => $token,
                            'notification' => [
                                'title' => $title,
                                'body' => $body,
                            ],
                            'data' => $stringData,
                            'android' => [
                                'priority' => 'HIGH',
                                'notification' => [
                                    'channel_id' => 'scanin_announcements',
                                    'sound' => 'default',
                                ],
                            ],
                            'apns' => [
                                'payload' => [
                                    'aps' => [
                                        'sound' => 'default',
                                    ],
                                ],
                            ],
                        ],
                    ]);

                if ($response->successful()) {
                    $sentCount++;
                } elseif ($response->status() === 404 || str_contains($response->body(), 'UNREGISTERED')) {
                    User::where('fcm_token', $token)->update(['fcm_token' => null]);
                }
            } catch (\Throwable $e) {
                Log::warning('FCM send failed: ' . $e->getMessage());
            }
        }

        return $sentCount;
    }

    private static function loadCredentials(): ?array
    {
        $rawEnv = env('FIREBASE_CREDENTIALS_JSON');
        if (is_string($rawEnv) && trim($rawEnv) !== '') {
            $trimmed = trim($rawEnv);
            $decoded = json_decode($trimmed, true);
            if (!is_array($decoded)) {
                $b64 = base64_decode($trimmed, true);
                if (is_string($b64)) {
                    $decoded = json_decode($b64, true);
                }
            }
            if (is_array($decoded) && !empty($decoded['project_id']) && !empty($decoded['client_email']) && !empty($decoded['private_key'])) {
                return $decoded;
            }
        }

        $path = storage_path('app/firebase_credentials.json');
        if (!is_file($path)) {
            return null;
        }

        $json = json_decode((string)file_get_contents($path), true);
        if (!is_array($json) || empty($json['project_id']) || empty($json['client_email']) || empty($json['private_key'])) {
            return null;
        }

        return $json;
    }

    private static function getAccessToken(array $credentials): ?string
    {
        $cacheKey = 'fcm_oauth_token_' . md5($credentials['client_email']);
        $cached = Cache::get($cacheKey);
        if (is_string($cached) && $cached !== '') {
            return $cached;
        }

        $now = time();
        $header = self::base64UrlEncode(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $claims = self::base64UrlEncode(json_encode([
            'iss' => $credentials['client_email'],
            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
            'aud' => 'https://oauth2.googleapis.com/token',
            'iat' => $now,
            'exp' => $now + 3600,
        ]));

        $unsignedJwt = $header . '.' . $claims;
        $signature = '';
        $signed = @openssl_sign($unsignedJwt, $signature, $credentials['private_key'], OPENSSL_ALGO_SHA256);
        if (!$signed) {
            return null;
        }

        $jwt = $unsignedJwt . '.' . self::base64UrlEncode($signature);

        try {
            $response = Http::asForm()->timeout(8)->post('https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $jwt,
            ]);

            if ($response->successful()) {
                $token = $response->json('access_token');
                if (is_string($token) && $token !== '') {
                    Cache::put($cacheKey, $token, now()->addMinutes(50));
                    return $token;
                }
            }
        } catch (\Throwable $e) {
            Log::warning('FCM OAuth token failed: ' . $e->getMessage());
        }

        return null;
    }

    private static function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }
}

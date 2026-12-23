<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory, Notifiable;

    protected $fillable = [
        'name',
        'latin_name',
        'email',
        'password',
        'must_change_password',
        'role',
        'student_code',
        'gender',
        'date_of_birth',
        'staff_id',
        'classroom',
        'grade_level',
        'study_track',
        'shift',
        'status',
        'phone',
        'parent_phone',
        'parent_telegram_chat_id',
        'parent_link_token',
        'avatar_url',
        'avatar_data',
        'avatar_mime',
        'device_id',
        'fcm_token',
    ];

    protected $hidden = [
        'password',
        'remember_token',
        'avatar_data',
        'avatar_mime',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'must_change_password' => 'boolean',
        ];
    }

    protected static function booted(): void
    {
        static::saving(function (User $user) {
            if ($user->student_code !== null) {
                $cleanCode = trim((string) ClassModel::toArabicDigits((string) $user->student_code));
                $user->student_code = $cleanCode !== '' ? strtoupper($cleanCode) : null;
            }
            if ($user->staff_id !== null) {
                $cleanStaff = trim((string) ClassModel::toArabicDigits((string) $user->staff_id));
                $user->staff_id = $cleanStaff !== '' ? $cleanStaff : null;
            }
            if ($user->classroom !== null) {
                $cleanRoom = trim((string) ClassModel::toArabicDigits((string) $user->classroom));
                $user->classroom = $cleanRoom !== '' ? strtoupper($cleanRoom) : null;
            }
            if ($user->phone !== null) {
                $cleanPhone = trim((string) ClassModel::toArabicDigits((string) $user->phone));
                $user->phone = $cleanPhone !== '' ? $cleanPhone : null;
            }
            if ($user->parent_phone !== null) {
                $user->parent_phone = self::normalizePhone((string) $user->parent_phone);
            }
            if ($user->date_of_birth !== null) {
                $cleanDob = trim((string) ClassModel::toArabicDigits((string) $user->date_of_birth));
                $user->date_of_birth = $cleanDob !== '' ? $cleanDob : null;
            }
            if ($user->grade_level !== null && !is_int($user->grade_level)) {
                $gradeStr = (string) ClassModel::toArabicDigits((string) $user->grade_level);
                if (preg_match('/(\d+)/', $gradeStr, $matches)) {
                    $user->grade_level = (int) $matches[1];
                }
            }
            if ($user->shift !== null) {
                $user->shift = ClassModel::normalizeShift((string) $user->shift);
            }
        });
    }

    public static function normalizePhone(?string $raw): ?string
    {
        if ($raw === null) {
            return null;
        }
        $clean = trim((string) ClassModel::toArabicDigits($raw));
        $digits = preg_replace('/[^0-9]/', '', $clean) ?? '';
        if ($digits === '') {
            return null;
        }
        if (str_starts_with($digits, '855')) {
            $digits = '0' . substr($digits, 3);
        }
        return $digits;
    }

    public function classes()
    {
        return $this->hasMany(ClassModel::class, 'user_id');
    }

    public function attendances()
    {
        return $this->hasMany(Attendance::class, 'user_id');
    }

    public function isMasterAdmin(): bool
    {
        return $this->role === 'admin';
    }

    public function isAcademicAdmin(): bool
    {
        return in_array($this->role, ['admin', 'sub_admin'], true);
    }
}

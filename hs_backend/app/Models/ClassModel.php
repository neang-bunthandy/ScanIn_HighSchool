<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class ClassModel extends Model
{
    use HasFactory;

    protected $table = 'classes';

    protected $fillable = [
        'user_id',
        'subject_name',
        'subject_code',
        'classroom',
        'grade_level',
        'shift',
        'room',
        'day_of_week',
        'time',
        'class_date',
        'semester',
        'academic_year',
        'student_count',
        'completed_sessions',
        'total_sessions',
        'description',
        'is_qr_active',
        'qr_token',
        'previous_qr_token',
        'qr_rotated_at',
        'auto_absent_synced_at',
    ];

    protected $casts = [
        'is_qr_active' => 'boolean',
        'class_date' => 'date:Y-m-d',
        'qr_rotated_at' => 'datetime',
        'auto_absent_synced_at' => 'datetime',
        'grade_level' => 'integer',
        'student_count' => 'integer',
        'completed_sessions' => 'integer',
        'total_sessions' => 'integer',
    ];

    public function lecturer()
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function attendances()
    {
        return $this->hasMany(Attendance::class, 'class_id');
    }

    protected static function booted(): void
    {
        static::saving(function (ClassModel $classModel) {
            if ($classModel->subject_code !== null) {
                $classModel->subject_code = strtoupper(trim((string) self::toArabicDigits((string) $classModel->subject_code)));
            }
            if ($classModel->classroom !== null) {
                $cleanRoom = trim((string) self::toArabicDigits((string) $classModel->classroom));
                $classModel->classroom = $cleanRoom !== '' ? strtoupper($cleanRoom) : null;
            }
            if ($classModel->room !== null) {
                $classModel->room = self::toArabicDigits(trim((string) $classModel->room));
            }
            if ($classModel->time !== null) {
                $classModel->time = self::toArabicDigits(trim((string) $classModel->time));
            }
            if ($classModel->semester !== null) {
                $classModel->semester = self::toArabicDigits(trim((string) $classModel->semester));
            }
            if ($classModel->academic_year !== null) {
                $classModel->academic_year = self::toArabicDigits(trim((string) $classModel->academic_year));
            }
            if ($classModel->grade_level !== null && !is_int($classModel->grade_level)) {
                $gradeStr = (string) self::toArabicDigits((string) $classModel->grade_level);
                if (preg_match('/(\d+)/', $gradeStr, $matches)) {
                    $classModel->grade_level = (int) $matches[1];
                }
            }
            if ($classModel->shift !== null) {
                $classModel->shift = self::normalizeShift((string) $classModel->shift);
            }
        });
    }

    public static function toArabicDigits(?string $value): ?string
    {
        if ($value === null) {
            return null;
        }
        $khmer = ['០', '១', '២', '៣', '៤', '៥', '៦', '៧', '៨', '៩'];
        $arabic = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
        return str_replace($khmer, $arabic, $value);
    }

    public static function normalizeShift(?string $shift): ?string
    {
        if ($shift === null) {
            return null;
        }
        $clean = strtolower(trim($shift));
        if ($clean === '') {
            return null;
        }
        if ($clean === 'morning' || str_contains($clean, 'morning') || str_contains($clean, 'ព្រឹក')) {
            return 'morning';
        }
        if ($clean === 'afternoon' || str_contains($clean, 'afternoon') || str_contains($clean, 'រសៀល')) {
            return 'afternoon';
        }
        if ($clean === 'full_day' || str_contains($clean, 'full') || str_contains($clean, 'ពេញថ្ងៃ')) {
            return 'full_day';
        }
        return null;
    }

    public static function shiftLabel(?string $shift): string
    {
        $norm = self::normalizeShift($shift);
        if ($norm === 'morning') {
            return 'វេនព្រឹក';
        }
        if ($norm === 'afternoon') {
            return 'វេនរសៀល';
        }
        if ($norm === 'full_day') {
            return 'ពេញថ្ងៃ';
        }
        return '';
    }

    public static function matchesShift(?string $studentShift, ?string $classShift): bool
    {
        $normClass = self::normalizeShift($classShift);
        if ($normClass === null) {
            return true;
        }
        $normStudent = self::normalizeShift($studentShift);
        if ($normStudent === null) {
            return false;
        }
        if ($normStudent === 'full_day' || $normClass === 'full_day') {
            return true;
        }
        return $normStudent === $normClass;
    }

    public function parseTimeBounds(?string $dateStr = null): ?array
    {
        $raw = trim((string)($this->time ?? ''));
        if ($raw === '') {
            return null;
        }
        if (!preg_match_all('/(\d{1,2}):(\d{2})\s*(AM|PM|am|pm)?/', $raw, $matches, PREG_SET_ORDER)) {
            return null;
        }
        $baseDate = $dateStr ?: Carbon::today()->toDateString();

        $toCarbon = function (array $m) use ($baseDate): Carbon {
            $hour = (int)$m[1];
            $minute = (int)$m[2];
            $ampm = isset($m[3]) ? strtoupper(trim($m[3])) : '';
            if ($ampm === 'PM' && $hour < 12) {
                $hour += 12;
            } elseif ($ampm === 'AM' && $hour === 12) {
                $hour = 0;
            }
            return Carbon::createFromFormat('Y-m-d H:i', sprintf('%s %02d:%02d', $baseDate, $hour, $minute));
        };

        try {
            $start = $toCarbon($matches[0]);
            $end = isset($matches[1]) ? $toCarbon($matches[1]) : $start->copy()->addMinutes(60);
            if ($end->lte($start)) {
                $end->addDay();
            }
            return ['start' => $start, 'end' => $end];
        } catch (\Exception $e) {
            return null;
        }
    }

    public function isSessionEnded(?Carbon $now = null): bool
    {
        $now = $now ?? Carbon::now();
        $today = $now->copy()->startOfDay();

        if (!empty($this->class_date)) {
            $sessionDay = Carbon::parse($this->class_date)->startOfDay();
            if ($sessionDay->lt($today)) {
                return true;
            }
            if ($sessionDay->gt($today)) {
                return false;
            }
        }

        $bounds = $this->parseTimeBounds($now->toDateString());
        if ($bounds !== null && $now->gt($bounds['end'])) {
            return true;
        }

        return false;
    }

    public function tooEarlyMessage(?Carbon $now = null, int $earlyMinutes = 15): ?string
    {
        $now = $now ?? Carbon::now();
        $today = $now->copy()->startOfDay();

        if (!empty($this->class_date)) {
            $sessionDay = Carbon::parse($this->class_date)->startOfDay();
            if ($sessionDay->gt($today)) {
                return 'មិនទាន់ដល់ថ្ងៃរៀនទេ (ថ្ងៃទី ' . $sessionDay->toDateString() . ')!';
            }
        }

        $bounds = $this->parseTimeBounds($now->toDateString());
        if ($bounds !== null && $now->lt($bounds['start']->copy()->subMinutes($earlyMinutes))) {
            return 'មិនទាន់ដល់ម៉ោងរៀនទេ (' . $this->time . ')! អាចបើក ឬស្កេន QR បានមុនម៉ោងចូលរៀន ' . $earlyMinutes . ' នាទី។';
        }

        return null;
    }
}

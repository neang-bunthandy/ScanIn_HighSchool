<?php

namespace App\Console\Commands;

use App\Models\Attendance;
use App\Models\CampusSetting;
use App\Models\ClassModel;
use App\Models\TelegramDigestLog;
use App\Models\User;
use App\Services\TelegramBotService;
use Carbon\Carbon;
use Illuminate\Console\Command;

class SendParentTelegramDigest extends Command
{
    protected $signature = 'telegram:send-parent-digest {--period=auto : morning, afternoon, or auto}';
    protected $description = 'Send morning or afternoon attendance summary to parents via Telegram Bot';

    public function handle(): int
    {
        $settings = CampusSetting::current();
        if (!$settings->telegram_enabled) {
            $this->info('Telegram notifications are disabled in campus_settings.');
            return self::SUCCESS;
        }

        $now = Carbon::now();
        $today = $now->toDateString();
        $periodOpt = strtolower(trim((string) $this->option('period')));
        if ($periodOpt === 'morning' || $periodOpt === 'afternoon') {
            $period = $periodOpt;
        } else {
            $period = $now->hour < 13 ? 'morning' : 'afternoon';
        }

        $students = User::where('role', 'student')
            ->whereNotNull('parent_telegram_chat_id')
            ->where('parent_telegram_chat_id', '!=', '')
            ->where(function ($q) {
                $q->whereNull('status')->orWhere('status', 'active');
            })
            ->get();

        $sentCount = 0;

        foreach ($students as $student) {
            $alreadySent = TelegramDigestLog::where('student_id', $student->id)
                ->whereDate('date', $today)
                ->where('period', $period)
                ->exists();

            if ($alreadySent) {
                continue;
            }

            $classes = ClassModel::where('classroom', $student->classroom)
                ->when($student->grade_level !== null, fn ($q) => $q->where('grade_level', (int) $student->grade_level))
                ->where(function ($q) use ($today) {
                    $q->whereDate('class_date', $today)->orWhereNull('class_date');
                })
                ->orderBy('time')
                ->get();

            $periodClasses = [];
            foreach ($classes as $cls) {
                if (!empty($cls->shift) && !ClassModel::matchesShift($student->shift, $cls->shift)) {
                    continue;
                }
                $bounds = $cls->parseTimeBounds($today);
                $isAfternoonClass = $bounds !== null ? ($bounds['start']->hour >= 12) : ($cls->shift === 'afternoon');
                if ($period === 'morning' && $isAfternoonClass) {
                    continue;
                }
                if ($period === 'afternoon' && !$isAfternoonClass) {
                    continue;
                }
                $periodClasses[] = $cls;
            }

            if (empty($periodClasses)) {
                continue;
            }

            $atts = Attendance::where('user_id', $student->id)
                ->whereDate('date', $today)
                ->get()
                ->keyBy('class_id');

            $periodKhmer = $period === 'morning' ? 'វេនព្រឹក' : 'វេនរសៀល';
            $lines = [];
            $present = 0;
            $late = 0;
            $absent = 0;
            $excused = 0;

            foreach ($periodClasses as $cls) {
                $att = $atts->get($cls->id);
                $status = $att?->status ?? 'absent';
                $timeStr = trim((string) ($cls->time ?? ''));
                $scanClock = $att?->scanned_at ? ' (' . Carbon::parse($att->scanned_at)->format('H:i') . ')' : '';

                if ($status === 'present') {
                    $lines[] = "✅ {$timeStr} | {$cls->subject_name} — មករៀន{$scanClock}";
                    $present++;
                } elseif ($status === 'late') {
                    $lines[] = "⏰ {$timeStr} | {$cls->subject_name} — មកយឺត{$scanClock}";
                    $late++;
                } elseif ($status === 'excused') {
                    $lines[] = "📝 {$timeStr} | {$cls->subject_name} — មានច្បាប់";
                    $excused++;
                } else {
                    $lines[] = "❌ {$timeStr} | {$cls->subject_name} — អវត្តមាន";
                    $absent++;
                }
            }

            $msg = "🏫 <b>របាយការណ៍វត្តមាន{$periodKhmer} (" . Carbon::parse($today)->format('d-m-Y') . ")</b>\n"
                . "សិស្ស៖ <b>{$student->name}</b> (ថ្នាក់ទី {$student->grade_level} · បន្ទប់ {$student->classroom})\n\n"
                . implode("\n", $lines) . "\n\n"
                . "សរុប{$periodKhmer}៖ មក {$present} | យឺត {$late} | ច្បាប់ {$excused} | អវត្តមាន {$absent}";

            if (TelegramBotService::sendMessage((string) $student->parent_telegram_chat_id, $msg)) {
                TelegramDigestLog::create([
                    'student_id' => $student->id,
                    'date' => $today,
                    'period' => $period,
                    'sent_at' => $now,
                ]);
                $sentCount++;
            }
        }

        $this->info("Sent {$sentCount} {$period} Telegram digests.");
        return self::SUCCESS;
    }
}

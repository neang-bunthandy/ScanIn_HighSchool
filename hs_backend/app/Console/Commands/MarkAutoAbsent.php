<?php
// Artisan command to mark absent students for expired class sessions.

namespace App\Console\Commands;

use App\Services\AutoAbsentService;
use Illuminate\Console\Command;

class MarkAutoAbsent extends Command
{
    protected $signature = 'attendance:mark-absent';
    protected $description = 'Mark active students who missed expired classes as absent';

    public function handle(): int
    {
        $count = AutoAbsentService::syncExpiredClasses(true);
        $this->info("Auto-absent sync completed. Marked {$count} student record(s) as absent.");
        return self::SUCCESS;
    }
}

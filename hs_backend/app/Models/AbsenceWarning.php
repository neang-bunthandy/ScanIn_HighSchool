<?php
// Eloquent model tracking students who received a >= 5 absences warning per subject.

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AbsenceWarning extends Model
{
    protected $fillable = [
        'user_id',
        'subject_key',
        'subject_name',
        'absent_count',
        'warned_at',
    ];

    protected $casts = [
        'absent_count' => 'integer',
        'warned_at' => 'datetime',
    ];
}

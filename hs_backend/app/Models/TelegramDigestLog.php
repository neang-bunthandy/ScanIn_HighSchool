<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class TelegramDigestLog extends Model
{
    public $timestamps = false;

    protected $fillable = [
        'student_id',
        'date',
        'period',
        'sent_at',
    ];

    protected $casts = [
        'date' => 'date:Y-m-d',
        'sent_at' => 'datetime',
    ];
}

<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class ParentOtpCode extends Model
{
    protected $fillable = [
        'parent_phone',
        'otp_code',
        'expires_at',
        'used_at',
    ];

    protected $casts = [
        'expires_at' => 'datetime',
        'used_at' => 'datetime',
    ];
}

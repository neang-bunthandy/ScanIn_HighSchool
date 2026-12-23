<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Announcement extends Model
{
    protected $fillable = [
        'user_id',
        'title',
        'body',
        'target_role',
        'target_classroom',
        'target_grade_level',
        'target_class_id',
        'target_user_id',
        'send_to_parent_telegram',
        'sent_count',
    ];

    protected $casts = [
        'target_grade_level' => 'integer',
        'send_to_parent_telegram' => 'boolean',
        'sent_count' => 'integer',
    ];

    public function sender()
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function reads()
    {
        return $this->hasMany(AnnouncementRead::class, 'announcement_id');
    }
}

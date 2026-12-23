<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('latin_name')->nullable()->after('name');
            $table->boolean('must_change_password')->default(false)->after('password');
            $table->string('role', 32)->default('student')->after('must_change_password');
            $table->string('student_code', 50)->nullable()->unique()->after('role');
            $table->string('gender', 20)->nullable()->after('student_code');
            $table->date('date_of_birth')->nullable()->after('gender');
            $table->string('staff_id', 50)->nullable()->unique()->after('date_of_birth');
            $table->string('classroom', 32)->nullable()->after('staff_id');
            $table->unsignedTinyInteger('grade_level')->nullable()->after('classroom');
            $table->string('study_track', 32)->nullable()->after('grade_level');
            $table->string('shift', 32)->nullable()->after('study_track');
            $table->string('status', 32)->default('active')->after('shift');
            $table->string('phone', 50)->nullable()->after('status');
            $table->string('parent_phone', 50)->nullable()->after('phone');
            $table->string('parent_telegram_chat_id', 64)->nullable()->after('parent_phone');
            $table->string('parent_link_token', 64)->nullable()->unique()->after('parent_telegram_chat_id');
            $table->string('avatar_url')->nullable()->after('parent_link_token');
            $table->longText('avatar_data')->nullable()->after('avatar_url');
            $table->string('avatar_mime', 64)->nullable()->after('avatar_data');
            $table->string('device_id')->nullable()->after('avatar_mime');
            $table->string('fcm_token')->nullable()->after('device_id');

            $table->index(['role', 'classroom', 'grade_level', 'shift'], 'idx_hs_users_match');
            $table->index('parent_phone', 'idx_hs_users_parent_phone');
            $table->index('parent_telegram_chat_id', 'idx_hs_users_parent_tg');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropIndex('idx_hs_users_match');
            $table->dropIndex('idx_hs_users_parent_phone');
            $table->dropIndex('idx_hs_users_parent_tg');
            $table->dropColumn([
                'latin_name', 'must_change_password', 'role', 'student_code', 'gender',
                'date_of_birth', 'staff_id', 'classroom', 'grade_level', 'study_track',
                'shift', 'status', 'phone', 'parent_phone', 'parent_telegram_chat_id',
                'parent_link_token', 'avatar_url', 'avatar_data', 'avatar_mime',
                'device_id', 'fcm_token',
            ]);
        });
    }
};

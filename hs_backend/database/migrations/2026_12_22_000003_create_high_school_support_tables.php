<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('campus_settings', function (Blueprint $table) {
            $table->id();
            $table->string('campus_name')->default('វិទ្យាល័យ ScanIn');
            $table->decimal('campus_lat', 10, 7)->nullable();
            $table->decimal('campus_lng', 10, 7)->nullable();
            $table->integer('allowed_radius_meters')->default(150);
            $table->boolean('enforce_gps')->default(false);
            $table->boolean('allow_face_id_checkin')->default(true);
            $table->string('telegram_morning_time', 10)->default('11:15');
            $table->string('telegram_afternoon_time', 10)->default('17:15');
            $table->boolean('telegram_enabled')->default(true);
            $table->timestamps();
        });

        DB::table('campus_settings')->insert([
            'campus_name' => 'វិទ្យាល័យ ScanIn',
            'allowed_radius_meters' => 150,
            'enforce_gps' => false,
            'allow_face_id_checkin' => true,
            'telegram_morning_time' => '11:15',
            'telegram_afternoon_time' => '17:15',
            'telegram_enabled' => true,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        Schema::create('announcements', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('title');
            $table->text('body');
            $table->string('target_role', 32)->default('all');
            $table->string('target_classroom', 32)->nullable();
            $table->unsignedTinyInteger('target_grade_level')->nullable();
            $table->foreignId('target_class_id')->nullable()->constrained('classes')->nullOnDelete();
            $table->foreignId('target_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->boolean('send_to_parent_telegram')->default(false);
            $table->integer('sent_count')->default(0);
            $table->timestamps();
        });

        Schema::create('announcement_reads', function (Blueprint $table) {
            $table->id();
            $table->foreignId('announcement_id')->constrained('announcements')->cascadeOnDelete();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->timestamp('read_at')->nullable();
            $table->timestamps();

            $table->unique(['announcement_id', 'user_id']);
        });

        Schema::create('leave_requests', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('class_id')->constrained('classes')->cascadeOnDelete();
            $table->date('leave_date');
            $table->text('reason');
            $table->string('attachment_url')->nullable();
            $table->longText('attachment_data')->nullable();
            $table->string('attachment_mime', 64)->nullable();
            $table->boolean('submitted_by_parent')->default(false);
            $table->enum('status', ['pending', 'approved', 'rejected'])->default('pending');
            $table->foreignId('reviewed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('review_note')->nullable();
            $table->timestamp('reviewed_at')->nullable();
            $table->timestamps();

            $table->index(['status', 'leave_date']);
        });

        Schema::create('attendance_audit_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('attendance_id')->nullable()->constrained('attendances')->nullOnDelete();
            $table->foreignId('class_id')->constrained('classes')->cascadeOnDelete();
            $table->foreignId('student_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('changed_by')->constrained('users')->cascadeOnDelete();
            $table->string('old_status', 32)->nullable();
            $table->string('new_status', 32);
            $table->string('note')->nullable();
            $table->timestamps();
        });

        Schema::create('absence_warnings', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('subject_key');
            $table->string('subject_name');
            $table->integer('absent_count')->default(0);
            $table->timestamp('warned_at')->nullable();
            $table->timestamps();

            $table->unique(['user_id', 'subject_key']);
        });

        Schema::create('parent_otp_codes', function (Blueprint $table) {
            $table->id();
            $table->string('parent_phone', 50)->index();
            $table->string('otp_code', 10);
            $table->timestamp('expires_at');
            $table->timestamp('used_at')->nullable();
            $table->timestamps();
        });

        Schema::create('telegram_digest_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('student_id')->constrained('users')->cascadeOnDelete();
            $table->date('date');
            $table->string('period', 16);
            $table->timestamp('sent_at');

            $table->unique(['student_id', 'date', 'period'], 'uniq_hs_tg_digest');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('telegram_digest_logs');
        Schema::dropIfExists('parent_otp_codes');
        Schema::dropIfExists('absence_warnings');
        Schema::dropIfExists('attendance_audit_logs');
        Schema::dropIfExists('leave_requests');
        Schema::dropIfExists('announcement_reads');
        Schema::dropIfExists('announcements');
        Schema::dropIfExists('campus_settings');
    }
};

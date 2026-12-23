<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('classes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('subject_name');
            $table->string('subject_code', 50);
            $table->string('classroom', 32)->nullable();
            $table->unsignedTinyInteger('grade_level')->nullable();
            $table->string('shift', 32)->nullable();
            $table->string('room', 100)->nullable();
            $table->string('day_of_week', 50)->nullable();
            $table->string('time', 100)->nullable();
            $table->date('class_date')->nullable();
            $table->string('semester', 50)->default('1');
            $table->string('academic_year', 50)->default('2026-2027');
            $table->integer('student_count')->default(0);
            $table->integer('completed_sessions')->default(0);
            $table->integer('total_sessions')->default(30);
            $table->text('description')->nullable();
            $table->boolean('is_qr_active')->default(false);
            $table->string('qr_token')->nullable();
            $table->string('previous_qr_token')->nullable();
            $table->timestamp('qr_rotated_at')->nullable();
            $table->timestamp('auto_absent_synced_at')->nullable();
            $table->timestamps();

            $table->index(['classroom', 'grade_level', 'shift'], 'idx_hs_classes_match');
            $table->index('class_date', 'idx_hs_classes_date');
        });

        Schema::create('attendances', function (Blueprint $table) {
            $table->id();
            $table->foreignId('class_id')->constrained('classes')->cascadeOnDelete();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->enum('status', ['present', 'late', 'absent', 'excused'])->default('present');
            $table->string('check_in_method', 32)->default('qr');
            $table->date('date');
            $table->timestamp('scanned_at')->nullable();
            $table->string('note')->nullable();
            $table->decimal('scan_lat', 10, 7)->nullable();
            $table->decimal('scan_lng', 10, 7)->nullable();
            $table->integer('distance_meters')->nullable();
            $table->timestamps();

            $table->unique(['class_id', 'user_id', 'date'], 'uniq_hs_att_class_user_date');
            $table->index(['user_id', 'date'], 'idx_hs_att_user_date');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('attendances');
        Schema::dropIfExists('classes');
    }
};

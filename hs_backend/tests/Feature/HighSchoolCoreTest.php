<?php

namespace Tests\Feature;

use App\Models\Attendance;
use App\Models\ClassModel;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class HighSchoolCoreTest extends TestCase
{
    use DatabaseTransactions;

    public function test_classroom_grade_and_shift_isolation(): void
    {
        $teacher = User::create([
            'name' => 'គ្រូ គណិត',
            'email' => 't_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'lecturer',
            'status' => 'active',
        ]);

        $stu10A = User::create([
            'name' => 'សិស្ស 10A',
            'email' => 's10a_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'student',
            'student_code' => 'HS10A-' . rand(100, 999),
            'classroom' => '10A',
            'grade_level' => 10,
            'shift' => 'morning',
            'status' => 'active',
        ]);

        $stu10B = User::create([
            'name' => 'សិស្ស 10B',
            'email' => 's10b_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'student',
            'student_code' => 'HS10B-' . rand(100, 999),
            'classroom' => '10B',
            'grade_level' => 10,
            'shift' => 'afternoon',
            'status' => 'active',
        ]);

        $now = Carbon::now();
        $timeRange = $now->copy()->subMinutes(5)->format('H:i') . ' - ' . $now->copy()->addMinutes(55)->format('H:i');

        $class10A = ClassModel::create([
            'user_id' => $teacher->id,
            'subject_name' => 'គណិតវិទ្យា',
            'subject_code' => 'MATH10-' . rand(100, 999),
            'classroom' => '10A',
            'grade_level' => 10,
            'shift' => 'morning',
            'time' => $timeRange,
            'class_date' => $now->toDateString(),
            'is_qr_active' => true,
            'qr_token' => 'QR-10A-' . Str::random(6),
        ]);

        $listResp = $this->actingAs($stu10A)->getJson('/api/student/classes');
        $listResp->assertStatus(200);
        $ids = collect($listResp->json('data'))->pluck('id')->all();
        $this->assertContains($class10A->id, $ids);

        $wrongScan = $this->actingAs($stu10B)->postJson('/api/attendances/scan', [
            'qr_token' => $class10A->qr_token,
        ]);
        $wrongScan->assertStatus(403);

        $rightScan = $this->actingAs($stu10A)->postJson('/api/attendances/scan', [
            'qr_token' => $class10A->qr_token,
        ]);
        $rightScan->assertStatus(200);
    }

    public function test_teacher_can_bulk_mark_students_without_phones_and_view_monthly_report(): void
    {
        $teacher = User::create([
            'name' => 'គ្រូ រូបវិទ្យា',
            'email' => 't_phys_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'lecturer',
            'status' => 'active',
        ]);

        $s1 = User::create([
            'name' => 'សិស្ស ទី១',
            'email' => 's1_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'student',
            'student_code' => 'HS11-' . rand(100, 999),
            'classroom' => '11A',
            'grade_level' => 11,
            'shift' => 'morning',
            'status' => 'active',
        ]);
        $s2 = User::create([
            'name' => 'សិស្ស ទី២',
            'email' => 's2_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'student',
            'student_code' => 'HS11-' . rand(100, 999),
            'classroom' => '11A',
            'grade_level' => 11,
            'shift' => 'morning',
            'status' => 'active',
        ]);

        $cls = ClassModel::create([
            'user_id' => $teacher->id,
            'subject_name' => 'រូបវិទ្យា',
            'subject_code' => 'PHYS11-' . rand(100, 999),
            'classroom' => '11A',
            'grade_level' => 11,
            'shift' => 'morning',
        ]);

        $today = Carbon::today()->toDateString();
        $bulkResp = $this->actingAs($teacher)->postJson('/api/attendances/manual-bulk', [
            'class_id' => $cls->id,
            'student_ids' => [$s1->id, $s2->id],
            'status' => 'present',
            'date' => $today,
            'note' => 'គ្មានទូរស័ព្ទ (គ្រូកត់ជំនួស)',
        ]);
        $bulkResp->assertStatus(200)->assertJson(['updated_count' => 2]);

        $month = Carbon::today()->format('Y-m');
        $monthlyResp = $this->actingAs($teacher)->getJson("/api/reports/monthly?classroom=11A&grade_level=11&month={$month}");
        $monthlyResp->assertStatus(200);
        $students = $monthlyResp->json('data.students');
        $this->assertCount(2, $students);
        $this->assertEquals(1, $students[0]['summary']['present']);
    }

    public function test_import_normalizes_parent_phone_and_promote_graduated_grade_12(): void
    {
        $admin = User::create([
            'name' => 'នាយកសាលា',
            'email' => 'principal_' . Str::random(5) . '@hs.test',
            'password' => Hash::make('password123'),
            'role' => 'admin',
            'status' => 'active',
        ]);

        $c1 = 'HS12-' . rand(100, 999);
        $impResp = $this->actingAs($admin)->postJson('/api/students/import', [
            'students' => [
                [
                    'student_code' => $c1,
                    'name' => 'សិស្ស ថ្នាក់ទី១២',
                    'classroom' => '12A',
                    'grade_level' => '១២',
                    'study_track' => 'science',
                    'shift' => 'វេនព្រឹក',
                    'parent_phone' => '+855 12 345 678',
                ],
            ],
        ]);
        $impResp->assertStatus(200)->assertJson(['imported_count' => 1]);

        $this->assertDatabaseHas('users', [
            'student_code' => $c1,
            'grade_level' => 12,
            'shift' => 'morning',
            'parent_phone' => '012345678',
        ]);

        $promResp = $this->actingAs($admin)->postJson('/api/students/promote', [
            'classroom' => '12A',
            'from_grade_level' => 12,
        ]);
        $promResp->assertStatus(200);
        $this->assertDatabaseHas('users', [
            'student_code' => $c1,
            'status' => 'graduated',
        ]);
    }
}

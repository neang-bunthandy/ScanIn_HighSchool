<?php

namespace Tests;

use App\Models\CampusSetting;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Illuminate\Support\Facades\DB;

abstract class TestCase extends BaseTestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        if (DB::transactionLevel() > 0) {
            CampusSetting::query()->update([
                'enforce_gps' => false,
                'allow_face_id_checkin' => true,
            ]);
        }
    }
}

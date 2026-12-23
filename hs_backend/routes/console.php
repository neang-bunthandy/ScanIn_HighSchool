<?php

use Illuminate\Support\Facades\Schedule;

Schedule::command('attendance:mark-absent')->everyFiveMinutes();
Schedule::command('telegram:send-parent-digest --period=morning')->dailyAt('11:15');
Schedule::command('telegram:send-parent-digest --period=afternoon')->dailyAt('17:15');

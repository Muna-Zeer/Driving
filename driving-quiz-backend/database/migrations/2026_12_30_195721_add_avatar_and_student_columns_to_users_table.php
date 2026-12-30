<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'device_id')) {
                $table->string('device_id')->nullable()->unique()->after('password');
            }
            if (!Schema::hasColumn('users', 'avatar')) {
                $table->string('avatar')->nullable()->after('phone');
            }
            if (!Schema::hasColumn('users', 'trainer_id')) {
                $table->foreignId('trainer_id')
                    ->nullable()
                    ->after('license_category')
                    ->constrained('users')
                    ->nullOnDelete();
            }
            if (!Schema::hasColumn('users', 'xp_points')) {
                $table->unsignedInteger('xp_points')->default(0)->after('cars_count');
            }
            if (!Schema::hasColumn('users', 'has_sickness')) {
                $table->boolean('has_sickness')->default(false)->after('xp_points');
            }
            if (!Schema::hasColumn('users', 'health_notes')) {
                $table->text('health_notes')->nullable()->after('has_sickness');
            }
            if (!Schema::hasColumn('users', 'completed_lessons')) {
                $table->unsignedInteger('completed_lessons')->default(0)->after('health_notes');
            }
            if (!Schema::hasColumn('users', 'total_lessons')) {
                $table->unsignedInteger('total_lessons')->default(28)->after('completed_lessons');
            }
        });

        // Expand role enum so student, trainer, guest, and admin values all fit
        if (Schema::hasColumn('users', 'role')) {
            DB::statement(
                "ALTER TABLE `users` MODIFY `role` ENUM('guest', 'student', 'trainer', 'admin', 'super_admin') NOT NULL DEFAULT 'guest'"
            );
        }
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (Schema::hasColumn('users', 'trainer_id')) {
                $table->dropConstrainedForeignId('trainer_id');
            }

            foreach ([
                'device_id',
                'avatar',
                'xp_points',
                'has_sickness',
                'health_notes',
                'completed_lessons',
                'total_lessons',
            ] as $column) {
                if (Schema::hasColumn('users', $column)) {
                    $table->dropColumn($column);
                }
            }
        });
    }
};
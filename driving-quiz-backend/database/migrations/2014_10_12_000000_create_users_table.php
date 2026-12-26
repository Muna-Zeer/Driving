<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('email')->unique();
            $table->timestamp('email_verified_at')->nullable();
            $table->string('password')->nullable();
            $table->string('device_id')->unique()->nullable();
            $table->enum('role', ['guest', 'student', 'trainer', 'admin', 'super_admin'])->default('guest');
            $table->string('phone')->nullable();
            $table->string('avatar')->nullable();
            $table->string('driving_school_name')->nullable();
            $table->string('license_category')->nullable();

            $table->foreignId('trainer_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('car_make_model')->nullable();
            $table->string('car_plate_number')->nullable();
            $table->string('transmission_type')->nullable();
            $table->unsignedInteger('cars_count')->default(0);
            $table->unsignedInteger('xp_points')->default(0);

            // Health progress
            $table->boolean('has_sickness')->default(false);
            $table->text('health_notes')->nullable();
            $table->unsignedInteger('completed_lessons')->default(0);
            $table->unsignedInteger('total_lessons')->default(28);
            $table->rememberToken();
            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('users');
    }
};

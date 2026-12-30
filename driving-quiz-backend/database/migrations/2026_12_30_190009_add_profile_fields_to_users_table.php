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
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'phone')) {
                $table->string('phone', 30)->nullable()->after('email');
            }
            if (!Schema::hasColumn('users', 'role')) {
                $table->enum('role', ['student', 'trainer'])->default('student');
            }
            if (!Schema::hasColumn('users', 'driving_school_name')) {
                $table->string('driving_school_name')->nullable();
            }
            if (!Schema::hasColumn('users', 'license_category')) {
                $table->string('license_category', 20)->nullable();
            }
            if (!Schema::hasColumn('users', 'car_make_model')) {
                $table->string('car_make_model')->nullable();
            }
            if (!Schema::hasColumn('users', 'car_plate_number')) {
                $table->string('car_plate_number', 30)->nullable();
            }
            if (!Schema::hasColumn('users', 'transmission_type')) {
                $table->string('transmission_type', 20)->nullable();
            }
            if (!Schema::hasColumn('users', 'cars_count')) {
                $table->unsignedInteger('cars_count')->default(0);
            }
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $columns = [
                'phone',
                'role',
                'driving_school_name',
                'license_category',
                'car_make_model',
                'car_plate_number',
                'transmission_type',
                'cars_count',
            ];

            foreach ($columns as $column) {
                if (Schema::hasColumn('users', $column)) {
                    $table->dropColumn($column);
                }
            }
        });
    }
};
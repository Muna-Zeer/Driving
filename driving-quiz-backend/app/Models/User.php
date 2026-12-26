<?php

namespace App\Models;

// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory, Notifiable;

    /**
     * The attributes that are mass assignable.
     *
     * @var array<int, string>
     */
    protected $fillable = [
    'name',
    'email',
    'password',
    'device_id',
    'role',
    'phone',
    'avatar',
    'driving_school_name',
    'license_category',
    'trainer_id',
    'car_make_model',
    'car_plate_number',
    'transmission_type',
    'cars_count',
    'has_sickness',
    'health_notes',
    'completed_lessons',
    'total_lessons',
    'xp_points',
    'is_admin'
];

protected $casts = [
    'email_verified_at' => 'datetime',
    'has_sickness' => 'boolean',
    'cars_count' => 'integer',
    'completed_lessons' => 'integer',
    'total_lessons' => 'integer',
    'xp_points' => 'integer',
];

public function trainer()
{
    return $this->belongsTo(User::class, 'trainer_id');
}

public function students()
{
    return $this->hasMany(User::class, 'trainer_id');
}
}

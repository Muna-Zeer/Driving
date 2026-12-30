<?php

namespace App\Http\Controllers;

use App\Http\Requests\SaveUserProfileRequest;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;


class UserDashboardProfile extends Controller
{
    /**
     * Display a listing of the resource.
     */
    private const TRAINER_REL_COLUMNS = 'id,name,phone,driving_school_name,car_make_model,car_plate_number,transmission_type';
    public function index() {}

    /**
     * Show the form for creating a new resource.
     */
    public function create()
    {
        //
    }

    /**
     * Store a newly created resource in storage.
     */
    public function store(Request $request)
    {
        //
    }

    /**
     * Display the specified resource.
     */
    public function show(Request $request)
    {
        $user = $request->user()->load('trainer:' . self::TRAINER_REL_COLUMNS);
        return response()->json([
            'status' => true,
            'data' => $this->formatProfile($user),
        ]);
    }

    public function save(SaveUserProfileRequest $request)
    {
        $user = $request->user();
        $isFirstTimeSetUp = $user->role == 'guest' || empty($user->phone);

        $data = $request->validated();
        if ($request->hasFile('avatar')) {
            if ($user->avatar && !str_starts_with($user->avatar, 'http')) {
                Storage::disk('public')->delete($user->avatar);
            }
            $data['avatar'] = $request->file('avatar')->store('avatars', 'public');
        } else {
            unset($data['avatar']);
        }

        if (!array_key_exists('role', $data) && $user->role == 'guest') {
            $data['role'] == 'student';
        }
        if (!empty($data)) {
            $user->fill($data);
            $user->save();
        }
        $user->load([
            'trainer' . (str_starts_with(self::TRAINER_REL_COLUMNS, ':')
                ? self::TRAINER_REL_COLUMNS
                : ':' . self::TRAINER_REL_COLUMNS),
        ]);
        return response()->json([
            'status' => true,
            'message' => $isFirstTimeSetUp ? 'Profile created successfully ' : 'profile updated successfully',
            'data' => $this->formatProfile($user)
        ], $isFirstTimeSetUp ? 201 : 200);
    }
    /**
     * Show the form for editing the specified resource.
     */
    public function edit(string $id)
    {
        //
    }

    /**
     * Update the specified resource in storage.
     */
    public function update(SaveUserProfileRequest $request)
    {
        return $this->save($request);
    }

    private function formatProfile($user): array
    {
        $avatarUrl = $user->avatar ?
            (str_starts_with($user->avatar, 'http') ? $user->avatar : url('storage/' . ltrim($user->avatar, '/'))) : null;
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'role' => $user->role,
            'phone' => $user->phone,
            'avatar_url' => $avatarUrl,
            'driving_school_name' => $user->driving_school_name,
            'license_category' => $user->license_category,
            'trainer_id' => $user->trainer_id,
            'trainer' => $user->trainer ? [
                'id' => $user->trainer->id,
                'name' => $user->trainer->name,
                'phone' => $user->trainer->phone,
                'car_make_model' => $user->trainer->car_make_model,
                'car_plate_number' => $user->trainer->car_plate_number,
                'transmission_type' => $user->trainer->transmission_type,
            ] : null,
            'car_make_model' => $user->car_make_model,
            'car_plate_number' => $user->car_plate_number,
            'transmission_type' => $user->transmission_type,
            'cars_count' => (int) ($user->cars_count ?? 0),
            'has_sickness' => (bool) ($user->has_sickness ?? false),
            'health_notes' => $user->health_notes,
            'completed_lessons' => (int) ($user->completed_lessons ?? 0),
            'total_lessons' => (int) ($user->total_lessons ?? 28),
            'xp_points' => (int) ($user->xp_points ?? 0),
        ];
    }
    /**
     * Remove the specified resource from storage.
     */
    public function destroy(string $id)
    {
        //
    }
}

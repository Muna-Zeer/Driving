<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class SaveUserProfileRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    /**
     * Get the validation rules that apply to the request.
     *
     * @return array<string, \Illuminate\Contracts\Validation\ValidationRule|array<mixed>|string>
     */
    public function prepareForValidation(): void
    {

        if ($this->has('has_sickness')) {
            $val = $this->input('has_sickness');
            if (is_string($val)) {
                $normalized = filter_var($val, FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE);
                if ($normalized !== null) {
                    $this->merge(['has_sickness', $normalized]);
                }
            }
        }
    }
    public function rules(): array
    {
        return [
            'name' => ['sometimes', 'required', 'string', 'max:255'],
            'role' => ['sometimes', 'required', 'in:student,trainer'],
            'phone' => ['sometimes', 'nullable', 'string', 'max:40'],
            'driving_school_name' => ['sometimes', 'nullable', 'string', 'max:255'],
            'license_category' => ['sometimes', 'nullable', 'string', 'max:50'],
            'trainer_id' => ['sometimes', 'nullable', 'integer', 'exists:users,id'],
            'car_make_model' => ['sometimes', 'nullable', 'string', 'max:255'],
            'car_plate_number' => ['sometimes', 'nullable', 'string', 'max:50'],
            'transmission_type' => ['sometimes', 'nullable', 'in:manual,automatic'],
            'cars_count' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:50'],
            'has_sickness' => ['sometimes', 'nullable', 'boolean'],
            'health_notes' => ['sometimes', 'nullable', 'string', 'max:1000'],
            'completed_lessons' => ['sometimes', 'nullable', 'integer', 'min:0'],
            'total_lessons' => ['sometimes', 'nullable', 'integer', 'min:1'],
            'avatar' => ['sometimes', 'nullable', 'image', 'max:4096'],
        ];
    }
}

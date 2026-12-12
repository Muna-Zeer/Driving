<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Level;
use App\Models\Option;
use App\Models\Question;
use App\Models\QuizAttempt;
use App\Models\QuizAttemptAnswer;
use Vinkla\Hashids\Facades\Hashids;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;

class QuizAttemptController extends Controller
{
    private function decodeId($id)
    {
        $decoded = Hashids::decode($id);
        return !empty($decoded) ? $decoded[0] : null;
    }
    private function encodeId($id)
    {
        return Hashids::encode($id);
    }


    //



    public function startQuizAttempt(Request $request)
    {
        $validated = $request->validate([
            'level_id' => 'required|string',
        ]);

        // Decode the encoded level ID.
        $levelId = $this->decodeId($validated['level_id']);

        if (!$levelId || !is_numeric($levelId)) {
            return response()->json([
                'status' => false,
                'message' => 'Invalid level ID.',
            ], 422);
        }

        $userId = auth()->id();

        if (!$userId) {
            return response()->json([
                'status' => false,
                'message' => 'Unauthenticated.',
            ], 401);
        }

        $result = DB::transaction(function () use ($userId, $levelId) {

            $level = Level::where('id', $levelId)
                ->lockForUpdate()
                ->first();

            if (!$level) {
                return [
                    'error' => 'Level not found.',
                    'code' => 404,
                ];
            }

            // Count completed attempts.
            $completedCount = QuizAttempt::where('user_id', $userId)
                ->where('level_id', $levelId)
                ->where('status', 'completed')
                ->count();

            // Find an unfinished attempt.
            $existingAttempt = QuizAttempt::where('user_id', $userId)
                ->where('level_id', $levelId)
                ->where('status', 'in_progress')
                ->lockForUpdate()
                ->latest('id')
                ->first();

            // Resume the unfinished attempt.
            if ($existingAttempt) {

                if (
                    !$existingAttempt->attempt_number ||
                    $existingAttempt->attempt_number < 1
                ) {
                    $existingAttempt->attempt_number = $completedCount + 1;
                    $existingAttempt->save();
                }

                return [
                    'attempt' => $existingAttempt,
                    'completed_attempts' => $completedCount,
                    'resumed' => true,
                ];
            }

            // Maximum three completed attempts.
            if ($completedCount >= 3) {
                return [
                    'error' => 'You have used all three attempts for this level.',
                    'code' => 403,
                ];
            }

            // Create a new attempt.
            $attemptNumber = $completedCount + 1;

            $attempt = QuizAttempt::create([
                'uuid' => (string) Str::uuid(),
                'user_id' => $userId,
                'level_id' => $levelId,
                'attempt_number' => $attemptNumber,
                'status' => 'in_progress',
                'correct_answers' => 0,
                'wrong_answers' => 0,
                'xp_points' => 0,
            ]);

            return [
                'attempt' => $attempt,
                'completed_attempts' => $completedCount,
                'resumed' => false,
            ];
        });

        // Handle errors.
        if (isset($result['error'])) {
            return response()->json([
                'status' => false,
                'message' => $result['error'],
            ], $result['code']);
        }

        $attempt = $result['attempt'];

        $completedAttempts = (int) $result['completed_attempts'];

        // Current attempt is already occupying one of the three slots.
        $remainingAttempts = max(
            0,
            3 - $completedAttempts - 1
        );

        return response()->json([
            'status' => true,

            'message' => $result['resumed']
                ? 'Existing quiz attempt resumed successfully.'
                : 'New quiz attempt started successfully.',

            'data' => [
                'attempt_id' => $attempt->uuid,

                'attempt_number' => (int) $attempt->attempt_number,

                'total_attempts' => 3,

                'completed_attempts' => $completedAttempts,

                'remaining_attempts' => $remainingAttempts,

                'status' => $attempt->status,

                'resumed' => $result['resumed'],

                'correct_answers' => (int) $attempt->correct_answers,

                'wrong_answers' => (int) $attempt->wrong_answers,

                'xp_points' => (int) $attempt->xp_points,
            ],
        ], 200);
    }
    public function submitAnswer(Request $request, string $uuid)
    {
        $validated = $request->validate([
            'question_id' => 'required|string',
            'selected_option' => 'required|string|size:1',
        ]);

        // Decode the encoded question ID.
        try {
            $questionId = $this->decodeId($validated['question_id']);

            if (!is_numeric($questionId) || (int) $questionId <= 0) {
                throw new \Exception('Invalid question ID.');
            }

            $questionId = (int) $questionId;
        } catch (\Throwable $e) {
            throw ValidationException::withMessages([
                'question_id' => ['The provided question ID is invalid.'],
            ]);
        }

        $result = DB::transaction(function () use (
            $request,
            $uuid,
            $validated,
            $questionId
        ) {
            // Find and lock the current attempt.
            $attempt = QuizAttempt::where('uuid', $uuid)
                ->where('user_id', $request->user()->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($attempt->status !== 'in_progress') {
                throw ValidationException::withMessages([
                    'attempt_id' => ['This attempt is not in progress.'],
                ]);
            }

            // Find the question belonging to this level.
            $question = Question::where('id', $questionId)
                ->where('level_id', $attempt->level_id)
                ->firstOrFail();

            // Verify the selected option belongs to this question.
            $option = Option::where('question_id', $question->id)
                ->where('identifier', $validated['selected_option'])
                ->first();

            if (!$option) {
                throw ValidationException::withMessages([
                    'selected_option' => [
                        'The selected option does not belong to this question.',
                    ],
                ]);
            }

            // Evaluate the answer.
            $isCorrect = (bool) $option->is_correct;
            $expectedXp = $isCorrect ? 10 : 0;

            // Lock the existing answer, if autosave already created it.
            $existingAnswer = QuizAttemptAnswer::where('attempt_id', $attempt->id)
                ->where('question_id', $question->id)
                ->lockForUpdate()
                ->first();

            $alreadyAnswered = $existingAnswer !== null;

            // Determine if this answer was already evaluated with the same result.
            $wasAlreadyEvaluated = $existingAnswer !== null
                && $existingAnswer->selected_option === $option->identifier
                && (bool) $existingAnswer->is_correct === $isCorrect
                && (int) $existingAnswer->xp_earned === $expectedXp;

            // XP earned by this submission (not total attempt XP).
            $xpEarned = (!$wasAlreadyEvaluated && $isCorrect)
                ? $expectedXp
                : 0;

            if ($existingAnswer) {
                // Update the autosaved or previous answer.
                $existingAnswer->selected_option = $option->identifier;
                $existingAnswer->is_correct = $isCorrect;
                $existingAnswer->xp_earned = $expectedXp;
                $existingAnswer->save();
            } else {
                // Create a new answer if autosave did not create it.
                QuizAttemptAnswer::create([
                    'attempt_id' => $attempt->id,
                    'question_id' => $question->id,
                    'selected_option' => $option->identifier,
                    'is_correct' => $isCorrect,
                    'xp_earned' => $expectedXp,
                ]);
            }

            // Recalculate statistics using the actual saved answers.
            $stats = DB::table('quiz_attempt_answers')
                ->where('attempt_id', $attempt->id)
                ->selectRaw(
                    'COALESCE(SUM(CASE WHEN is_correct = 1 THEN 1 ELSE 0 END), 0) AS correct_answers'
                )
                ->selectRaw(
                    'COALESCE(SUM(CASE WHEN is_correct = 0 THEN 1 ELSE 0 END), 0) AS wrong_answers'
                )
                ->selectRaw(
                    'COALESCE(SUM(xp_earned), 0) AS xp_points'
                )
                ->first();

            // Synchronize the attempt statistics.
            $attempt->correct_answers = (int) $stats->correct_answers;
            $attempt->wrong_answers = (int) $stats->wrong_answers;
            $attempt->xp_points = (int) $stats->xp_points;

            $attempt->save();
            $attempt->refresh();

            return [
                'already_answered' => $alreadyAnswered,
                'is_correct' => $isCorrect,
                'selected_option' => $option->identifier,
                'xp_earned' => $xpEarned,
                'attempt' => $attempt,
            ];
        });

        $attempt = $result['attempt'];

        return response()->json([
            'status' => true,
            'message' => $result['already_answered']
                ? 'Existing answer evaluated or updated successfully.'
                : 'Answer recorded successfully.',
            'data' => [
                'already_answered' => $result['already_answered'],
                'selected_option' => $result['selected_option'],
                'is_correct' => $result['is_correct'],
                'xp_earned' => $result['xp_earned'],
                'correct_answers' => (int) $attempt->correct_answers,
                'wrong_answers' => (int) $attempt->wrong_answers,
                'xp_points' => (int) $attempt->xp_points,
            ],
        ]);
    }
    public function show($uuid)
    {
        $attempt = QuizAttempt::where('uuid', $uuid)
            ->where('user_id', auth()->id())
            ->first();

        if (!$attempt) {
            return response()->json([
                'status' => false,
                'message' => 'Quiz attempt not found.',
            ], 404);
        }

        $completedCount = QuizAttempt::where('user_id', $attempt->user_id)
            ->where('level_id', $attempt->level_id)
            ->where('status', 'completed')
            ->count();

        return response()->json([
            'status' => true,
            'message' => 'Quiz attempt retrieved successfully.',
            'data' => [
                'attempt_id' => $attempt->uuid,
                'status' => $attempt->status,
                'correct_answers' => (int) ($attempt->correct_answers ?? 0),
                'wrong_answers' => (int) ($attempt->wrong_answers ?? 0),
                'xp_points' => (int) ($attempt->xp_points ?? 0),
                'attempt_number' => (int) $attempt->attempt_number,
                'total_attempts' => 3,
                'completed_attempts' => $completedCount,
                'remaining_attempts' => max(
                    0,
                    3 - $completedCount - ($attempt->status === 'completed' ? 0 : 1)
                ),
            ],
        ], 200);
    }

    public function getProgress(string $uuid)
    {
        $attempt = QuizAttempt::where('uuid', $uuid)
            ->where('user_id', auth()->id())
            ->first();

        if (!$attempt) {
            return response()->json([
                'status' => false,
                'message' => 'Quiz attempt not found.',
            ], 404);
        }

        // Get question IDs belonging to this level.
        $questionIds = Question::where('level_id', $attempt->level_id)
            ->pluck('id');

        $totalQuestions = $questionIds->count();

        // Retrieve answers using the attempt's actual database ID.
        $answers = QuizAttemptAnswer::where('attempt_id', $attempt->id)
            ->whereIn('question_id', $questionIds)
            ->get();

        // Count unique answered questions.
        $answeredQuestions = $answers
            ->pluck('question_id')
            ->unique()
            ->count();

        // Count graded answers only.
        $correctAnswers = $answers
            ->filter(
                fn($answer) =>
                $answer->is_correct !== null &&
                    (bool) $answer->is_correct === true
            )
            ->count();

        $wrongAnswers = $answers
            ->filter(
                fn($answer) =>
                $answer->is_correct !== null &&
                    (bool) $answer->is_correct === false
            )
            ->count();

        $xpPoints = (int) $answers->sum('xp_earned');


        // Return progress without modifying the attempt.
        return response()->json([
            'status' => true,
            'message' => 'Quiz progress retrieved successfully.',

            'data' => [
                'attempt_id' => $attempt->uuid,
                'status' => $attempt->status,

                'total_questions' => $totalQuestions,
                'answered_questions' => $answeredQuestions,

                'correct_answers' => $correctAnswers,
                'wrong_answers' => $wrongAnswers,
                'xp_points' => $xpPoints,

                'answers' => $answers->map(function ($answer) {
                    return [
                        'question_id' => $this->encodeId(
                            $answer->question_id
                        ),

                        'selected_option' => $answer->selected_option,

                        'is_correct' => $answer->is_correct === null
                            ? null
                            : (bool) $answer->is_correct,

                        'xp_earned' => (int) $answer->xp_earned,
                    ];
                })->values(),
            ],
        ]);
    }


    public function saveAnswer(Request $request, string $uuid)
    {
        $validated = $request->validate([
            'question_id' => 'required|string',
            'selected_option' => 'required|string|size:1',
        ]);

        $attempt = QuizAttempt::where('uuid', $uuid)
            ->where('user_id', auth()->id())
            ->first();

        if (!$attempt) {
            return response()->json([
                'status' => false,
                'message' => 'Quiz attempt not found.',
            ], 404);
        }

        if ($attempt->status === 'completed') {
            return response()->json([
                'status' => false,
                'message' => 'This exam attempt is already completed.',
            ], 403);
        }

        // Decode the encoded question ID.
        $questionId = $this->decodeId($validated['question_id']);

        if (!$questionId) {
            return response()->json([
                'status' => false,
                'message' => 'Invalid question ID.',
            ], 422);
        }

        // Confirm that the question exists.
        $question = Question::where('id', $questionId)->where('level_id', $attempt->level_id)->first();

        if (!$question) {
            return response()->json([
                'status' => false,
                'message' => 'Question not found.',
            ], 404);
        }

        $selectedOption = strtoupper($validated['selected_option']);

        $answer = QuizAttemptAnswer::where('attempt_id', $attempt->id)
            ->where('question_id', $questionId)
            ->first();

        // Do not overwrite an answer that has already been checked.
        if ($answer && $answer->is_correct !== null) {
            return response()->json([
                'status' => true,
                'message' => 'Answer was already checked.',
                'data' => [
                    'question_id' => $validated['question_id'],
                    'selected_option' => $answer->selected_option,
                    'is_correct' => $answer->is_correct,
                    'already_checked' => true,
                ],
            ]);
        }

        $answer = QuizAttemptAnswer::updateOrCreate(
            [
                'attempt_id' => $attempt->id,
                'question_id' => $questionId,
            ],
            [
                'selected_option' => $selectedOption,
                'is_correct' => null,
                'answered_at' => now(),
            ]
        );

        return response()->json([
            'status' => true,
            'message' => 'Answer saved successfully.',
            'data' => [
                'question_id' => $validated['question_id'],
                'selected_option' => $answer->selected_option,
                'is_correct' => $answer->is_correct,
                'already_checked' => false,
            ],
        ]);
    }


    public function completeAttempt(string $uuid)
    {
        $result = DB::transaction(function () use ($uuid) {
            $attempt = QuizAttempt::where('uuid', $uuid)
                ->where('user_id', auth()->id())
                ->lockForUpdate()
                ->first();

            if (!$attempt) {
                return [
                    'error' => 'Quiz attempt not found.',
                    'code' => 404,
                ];
            }

            if ($attempt->status === 'completed') {
                return [
                    'attempt' => $attempt,
                    'already_completed' => true,
                ];
            }

            $questions = Question::where('level_id', $attempt->level_id)->get();

            if ($questions->isEmpty()) {
                return [
                    'error' => 'This level has no questions.',
                    'code' => 422,
                ];
            }

            $answers = QuizAttemptAnswer::where('attempt_id', $attempt->id)
                ->whereIn('question_id', $questions->pluck('id'))
                ->get()
                ->keyBy('question_id');

            $unansweredQuestions = [];

            foreach ($questions as $question) {
                if (!$answers->has($question->id)) {
                    $unansweredQuestions[] = $this->encodeId($question->id);
                }
            }

            if (!empty($unansweredQuestions)) {
                return [
                    'error' => 'You must answer all questions before completing the quiz.',
                    'code' => 422,
                    'unanswered_questions' => $unansweredQuestions,
                ];
            }

            foreach ($questions as $question) {
                $answer = $answers->get($question->id);

                if ($answer->is_correct !== null) {
                    continue;
                }

                $option = Option::where('question_id', $question->id)
                    ->where('identifier', $answer->selected_option)
                    ->first();

                if (!$option) {
                    return [
                        'error' => 'An answer contains an invalid option.',
                        'code' => 422,
                        'question_id' => $this->encodeId($question->id),
                    ];
                }

                $isCorrect = (bool) $option->is_correct;

                $answer->is_correct = $isCorrect;
                $answer->xp_earned = $isCorrect ? 10 : 0;
                $answer->save();
            }

            $stats = QuizAttemptAnswer::where('attempt_id', $attempt->id)
                ->whereIn('question_id', $questions->pluck('id'))
                ->selectRaw('COALESCE(SUM(CASE WHEN is_correct = 1 THEN 1 ELSE 0 END), 0) AS correct_answers')
                ->selectRaw('COALESCE(SUM(CASE WHEN is_correct = 0 THEN 1 ELSE 0 END), 0) AS wrong_answers')
                ->selectRaw('COALESCE(SUM(xp_earned), 0) AS xp_points')
                ->first();

            $attempt->correct_answers = (int) $stats->correct_answers;
            $attempt->wrong_answers = (int) $stats->wrong_answers;
            $attempt->xp_points = (int) $stats->xp_points;
            $attempt->status = 'completed';
            $attempt->completed_at = now();
            $attempt->save();

            return [
                'attempt' => $attempt,
                'already_completed' => false,
            ];
        });

        if (isset($result['error'])) {
            return response()->json([
                'status' => false,
                'message' => $result['error'],
                'data' => [
                    'unanswered_questions' => $result['unanswered_questions'] ?? [],
                    'question_id' => $result['question_id'] ?? null,
                ],
            ], $result['code']);
        }

        $attempt = $result['attempt'];

        $completedAttempts = QuizAttempt::where('user_id', $attempt->user_id)
            ->where('level_id', $attempt->level_id)
            ->where('status', 'completed')
            ->count();

        $remainingAttempts = max(0, 3 - $completedAttempts);

        return response()->json([
            'status' => true,
            'message' => $result['already_completed']
                ? 'This quiz attempt was already completed.'
                : 'Quiz attempt completed successfully.',
            'data' => [
                'attempt_id' => $attempt->uuid,
                'attempt_number' => (int) $attempt->attempt_number,
                'total_attempts' => 3,
                'completed_attempts' => $completedAttempts,
                'remaining_attempts' => $remainingAttempts,
                'status' => $attempt->status,
                'correct_answers' => (int) $attempt->correct_answers,
                'wrong_answers' => (int) $attempt->wrong_answers,
                'xp_points' => (int) $attempt->xp_points,
                'completed_at' => $attempt->completed_at,
            ],
        ]);
    }

    public function getAttemptHistory(string $levelId)
    {
        $decodedLevelId = $this->decodeId($levelId);

        if (!$decodedLevelId || !is_numeric($decodedLevelId)) {
            return response()->json([
                'status' => false,
                'message' => 'Invalid level ID.',
            ], 422);
        }

        $attempts = QuizAttempt::where('user_id', auth()->id())
            ->where('level_id', $decodedLevelId)
            ->with(['answers'])
            ->orderBy('attempt_number', 'asc')
            ->get();

        $completedCount = $attempts->where('status', 'completed')->count();

        return response()->json([
            'status' => true,
            'message' => 'Attempt history retrieved successfully.',
            'data' => [
                'total_attempts' => 3,
                'completed_attempts' => $completedCount,
                'remaining_attempts' => max(0, 3 - $completedCount),
                'attempts' => $attempts->map(function ($attempt) {
                    return [
                        'attempt_id' => $attempt->uuid,
                        'attempt_number' => (int) $attempt->attempt_number,
                        'status' => $attempt->status,
                        'correct_answers' => (int) $attempt->correct_answers,
                        'wrong_answers' => (int) $attempt->wrong_answers,
                        'xp_points' => (int) $attempt->xp_points,
                        'completed_at' => $attempt->completed_at,
                        'answers' => $attempt->answers->map(function ($answer) {
                            return [
                                'question_id' => $this->encodeId($answer->question_id),
                                'selected_option' => $answer->selected_option,
                                'is_correct' => $answer->is_correct === null
                                    ? null
                                    : (bool) $answer->is_correct,
                                'xp_earned' => (int) $answer->xp_earned,
                            ];
                        })->values(),
                    ];
                })->values(),
            ],
        ]);
    }
}

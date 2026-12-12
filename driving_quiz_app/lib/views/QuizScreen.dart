import 'dart:convert';
import 'package:driving_quiz_app/models/question_model.dart';
import 'package:driving_quiz_app/services/APIService.dart';
import 'package:driving_quiz_app/services/AdminService.dart';
import 'package:driving_quiz_app/services/QuestionService.dart';
import 'package:driving_quiz_app/views/ManageQuestionDialog.dart';
import 'package:driving_quiz_app/widgets/AppColors.dart';
import 'package:driving_quiz_app/widgets/CustomResponsiveNavbar.dart';
import 'package:driving_quiz_app/widgets/drivingAlerts.dart';
import 'package:driving_quiz_app/widgets/quiz_stats_header.dart';
// import 'package:driving_quiz_app/widgets/quizAttempts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class QuizScreen extends StatefulWidget {
  final String levelId;

  const QuizScreen({Key? key, required this.levelId}) : super(key: key);

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final QuestionService _apiService = QuestionService();
  final baseUrl = APIService.getBaseUrl();
  AdminService _authService = AdminService();
  List<QuestionModel> questions = [];
  bool _isLoading = true;
  bool _isFetching = false;
  bool _refreshRequested = false;
  int currentIndex = 0;
  String? selectedOptionId;
  bool isAnswerChecked = false;

  String currentLocale = "ar";
  bool _isAdmin = false;
  int correctAnswers = 0;
  int wrongAnswers = 0;
  int xpPoints = 0;
  int lastXpEarned = 0;
  final Set<int> _countedQuestionIndices = {};
  final Set<String> _answeredQuestionIds = {};
  QuestionModel get currentQuestion => questions[currentIndex];
  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
  );

  String? attemptUuid;
  bool isSubmittingAnswer = false;
  final Set<String> _answeredQuestions = {};
  final Map<String, String> _savedAnswers = {};
  final Map<String, bool> _answerResults = {};

  bool isCompletingAttempt = false;
  int _attemptNumber = 1;
  int _totalAttempts = 3;
  int _remainingAttempts = 2;

  int totalQuestions = 0;
  int answeredQuestions = 0;
  List<QuizAttemptSummary> _attemptHistory = [];
  int? _selectedAttemptIndex;
  bool _isCompletingRequest = false;
  bool _isAttemptCompleted = false;

  @override
  void initState() {
    super.initState();
    _initAdminRole();
    _initializeQuiz();
  }

  Future<void> _initializeQuiz() async {
    try {
      // This now resumes an existing attempt when available.
      await startQuizAttempt();

      if (!mounted || attemptUuid == null) return;

      // Load the questions.
      await fetchQuestions();

      if (!mounted) return;

      // Restore previously saved answers and statistics.
      await fetchQuizProgress();
      await fetchAttemptHistory();
    } catch (e) {
      debugPrint('Quiz initialization error: $e');
    }
  }

  Future<void> _initAdminRole() async {
    await _authService.loadUserRole();
    setState(() {
      _isAdmin = _authService.isAdmin;
    });
  }

  Future<void> fetchQuestions({
    bool showLoading = false,
  }) async {
    // Prevent multiple requests at the same time.
    if (_isFetching) {
      _refreshRequested = true;

      if (showLoading && mounted) {
        setState(() {
          _isLoading = true;
        });
      }

      return;
    }

    _isFetching = true;

    try {
      do {
        _refreshRequested = false;

        if (!mounted) {
          return;
        }

        if (showLoading) {
          setState(() {
            _isLoading = true;
          });

          showLoading = false;
        }

        // Save the currently displayed question ID.
        String? previousQuestionId;

        if (questions.isNotEmpty &&
            currentIndex >= 0 &&
            currentIndex < questions.length) {
          previousQuestionId = questions[currentIndex].id;
        }

        // Get authentication token.
        final token = await _storage.read(key: 'auth_token');

        if (token == null || token.isEmpty) {
          debugPrint('Authentication token not found.');
          return;
        }

        // Request questions from Laravel API.
        final response = await http.get(
          Uri.parse(
            '$baseUrl/levels/${widget.levelId}/questions',
          ),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        );

        if (!mounted) {
          return;
        }

        if (response.statusCode != 200) {
          debugPrint(
            'Fetch questions failed: ${response.statusCode}',
          );
          debugPrint(response.body);
          return;
        }

        // Decode response.
        final decoded = jsonDecode(response.body);

        if (decoded is! Map) {
          debugPrint('Invalid response format.');
          return;
        }

        final rawData = decoded['data'];

        if (rawData is! List) {
          debugPrint('No questions data found.');
          return;
        }

        // Convert API data into QuestionModel.
        final List<QuestionModel> refreshedQuestions = [];

        for (final item in rawData) {
          if (item is Map) {
            refreshedQuestions.add(
              QuestionModel.fromJson(
                Map<String, dynamic>.from(item),
              ),
            );
          }
        }

        if (!mounted) {
          return;
        }

        // Update questions and restore the current question.
        setState(() {
          questions = refreshedQuestions;

          if (questions.isEmpty) {
            currentIndex = 0;
            selectedOptionId = null;
            isAnswerChecked = false;
          } else {
            // Find the previously displayed question.
            int newIndex = -1;

            if (previousQuestionId != null) {
              newIndex = questions.indexWhere(
                (question) => question.id == previousQuestionId,
              );
            }

            if (newIndex >= 0) {
              currentIndex = newIndex;
            } else if (currentIndex >= questions.length) {
              currentIndex = questions.length - 1;
            } else if (currentIndex < 0) {
              currentIndex = 0;
            }

            // Get current question ID.
            final questionId = questions[currentIndex].id;

            // Restore previously selected answer.
            if (questionId != null) {
              selectedOptionId = _savedAnswers[questionId];

              // Restore answer checked status.
              isAnswerChecked = _answeredQuestionIds.contains(questionId);
            } else {
              selectedOptionId = null;
              isAnswerChecked = false;
            }
          }
        });

        debugPrint('Questions loaded: ${questions.length}');
        debugPrint('Current index: $currentIndex');
        debugPrint('Selected option: $selectedOptionId');

        // Fetch latest attempt statistics.
        if (attemptUuid != null && attemptUuid!.isNotEmpty) {
          await fetchAttemptStats();
          await fetchQuizProgress();
        }
      } while (_refreshRequested && mounted);
    } catch (e, stackTrace) {
      debugPrint('Error fetching questions: $e');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isFetching = false;

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openQuestionForm({
    QuestionModel? question,
  }) async {
    if (!_isAdmin) return;

    final bool? result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => ManageQuestionDialog(
          levelId: widget.levelId,
          question: question?.toJson(),
          key: ValueKey(
            question == null ? 'create-question' : 'edit-${question.id}',
          ),
        ),
      ),
    );

    if (!mounted) return;

    // Refresh ONLY after a successful create/update.
    if (result == true) {
      debugPrint(
        'Question saved successfully. Refreshing QuizScreen...',
      );

      await fetchQuestions();
    }
  }

  void handleDeleteQuestion(BuildContext context, String? hashedId) async {
    try {
      if (hashedId == null || hashedId.isEmpty) {
        print('Error: Question ID is null or empty!');
        return;
      }

      bool isArabic = false;
      try {
        isArabic = Localizations.localeOf(context).languageCode == 'ar';
      } catch (_) {
        isArabic = false;
      }

      if (!context.mounted) return;

      bool confirmDelete = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(isArabic ? 'تأكيد الحذف' : 'Confirm Delete'),
              content: Text(isArabic
                  ? 'هل أنت متأكد من حذف هذا السؤال نهائياً؟ سيتم إعادة ترتيب باقي الأسئلة تلقائياً.'
                  : 'Are you sure you want to delete this Question?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(isArabic ? 'إلغاء' : 'Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(
                    isArabic ? 'حذف' : 'Delete',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ) ??
          false;

      if (!confirmDelete) return;

      final success = await _apiService.deleteQuestion(hashedId);

      if (!context.mounted) return;

      if (success) {
        AppAlerts.showAlert(
          context,
          isArabic ? 'تم حذف السؤال بنجاح' : 'Question deleted successfully',
        );

        await fetchQuestions();
      } else {
        AppAlerts.showError(
          context,
          isArabic ? 'فشل في حذف السؤال' : 'Failed to delete Question',
        );
      }
    } catch (e, stackTrace) {
      print('Exception caught in handleDeleteQuestion: $e');
      print(stackTrace);

      if (!context.mounted) return;
      AppAlerts.showError(
        context,
        'Error: $e',
      );
    }
  }

  Future<void> _checkAnswer() async {
    if (selectedOptionId == null ||
        isAnswerChecked ||
        isSubmittingAnswer ||
        attemptUuid == null) {
      return;
    }

    final questionId = currentQuestion.id;

    // Validate encoded question ID
    if (questionId == null || questionId.isEmpty) {
      throw Exception('Invalid question ID');
    }

    // Prevent duplicate submissions
    if (_answeredQuestionIds.contains(questionId)) {
      setState(() {
        isAnswerChecked = true;
      });
      return;
    }

    setState(() {
      isSubmittingAnswer = true;
    });

    try {
      const storage = FlutterSecureStorage();
      final token = await storage.read(key: 'auth_token');

      if (token == null || token.isEmpty) {
        throw Exception('Authentication token not found.');
      }

      final resolvedBaseUrl = await APIService.getBaseUrl();

      // Send the encoded ID as a String.
      debugPrint('Encoded Question ID: $questionId');
      debugPrint('Selected Option: $selectedOptionId');

      final response = await http.post(
        Uri.parse(
          '$resolvedBaseUrl/quiz-attempts/$attemptUuid/submit-answer',
        ),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'question_id': questionId,
          'selected_option': selectedOptionId,
        }),
      );

      debugPrint('Submit Answer Status: ${response.statusCode}');
      debugPrint('Submit Answer Response: ${response.body}');

      final decoded = jsonDecode(response.body);

      if (response.statusCode != 200 || decoded['status'] != true) {
        throw Exception(
          decoded['message'] ?? 'Failed to submit answer.',
        );
      }

      final data = decoded['data'];

      if (!mounted) return;

      setState(() {
        _savedAnswers[questionId] = selectedOptionId!;
        _answerResults[questionId] = data['is_correct'] == true;
        _answeredQuestionIds.add(questionId);

        correctAnswers = (data['correct_answers'] as num?)?.toInt() ?? 0;
        wrongAnswers = (data['wrong_answers'] as num?)?.toInt() ?? 0;
        xpPoints = (data['xp_points'] as num?)?.toInt() ?? 0;

        lastXpEarned = data['already_answered'] == true
            ? 0
            : ((data['xp_earned'] as num?)?.toInt() ?? 0);

        isAnswerChecked = true;
        isSubmittingAnswer = false;
      });

      // Complete attempt automatically when all questions are answered.
      if (questions.isNotEmpty &&
          _answeredQuestionIds.length >= questions.length &&
          !_isAttemptCompleted) {
        await completeQuizAttempt();
      }
    } catch (e) {
      debugPrint('Submit answer error: $e');

      if (!mounted) return;

      setState(() {
        isSubmittingAnswer = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تسجيل الإجابة: $e'),
        ),
      );
    }
  }

  Future<void> startQuizAttempt() async {
    try {
      const storage = FlutterSecureStorage();
      final token = await storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        throw Exception('Authentication token not found.');
      }

      final resolvedBaseUrl = await APIService.getBaseUrl();

      final response = await http.post(
        Uri.parse('$resolvedBaseUrl/quiz-attempts/start'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'level_id': widget.levelId.toString(),
        }),
      );

      debugPrint('Start Attempt Status: ${response.statusCode}');
      debugPrint('Start Attempt Body: ${response.body}');

      final dynamic decodedJson = jsonDecode(response.body);
      if (decodedJson is! Map) return;
      final Map<String, dynamic> decoded =
          Map<String, dynamic>.from(decodedJson);

      int parseNumber(dynamic value) {
        if (value is int) return value;
        if (value is num) return value.toInt();
        return int.tryParse(value?.toString() ?? '') ?? 0;
      }

      final Map<String, dynamic> data = decoded['data'] is Map
          ? Map<String, dynamic>.from(decoded['data'])
          : <String, dynamic>{};

      final int receivedAttemptNumber = parseNumber(data['attempt_number']);
      final int receivedTotalNumber = parseNumber(data['total_attempts']);
      final int receivedRemainingNumber =
          parseNumber(data['remaining_attempts']);

      final bool attemptsExceeded = decoded['status'] != true ||
          response.statusCode == 403 ||
          response.statusCode == 409 ||
          response.statusCode == 422 ||
          receivedAttemptNumber == 0;

      if (attemptsExceeded) {
        await fetchAttemptHistory();
        if (!mounted) return;
        setState(() {
          _remainingAttempts = 0;
          if (_attemptHistory.isNotEmpty) {
            final lastAttempt = _attemptHistory.last;
            final slot = (lastAttempt.attemptNumber - 1).clamp(0, 2);
            _selectAttemptHistory(slot);
            _isAttemptCompleted = true;
          }
        });
        return;
      }

      final String? receivedAttemptUuid = data['attempt_id']?.toString();
      if (receivedAttemptUuid != null && receivedAttemptUuid.isNotEmpty) {
        await storage.write(
          key: 'active_attempt_uuid_${widget.levelId}',
          value: receivedAttemptUuid,
        );
      }

      if (!mounted) return;

      setState(() {
        if (receivedAttemptUuid != null && receivedAttemptUuid.isNotEmpty) {
          attemptUuid = receivedAttemptUuid;
        }
        _attemptNumber = receivedAttemptNumber;
        _totalAttempts = receivedTotalNumber > 0 ? receivedTotalNumber : 3;
        _remainingAttempts = receivedRemainingNumber;
        _isAttemptCompleted = data['status']?.toString() == 'completed';
        _isCompletingRequest = false;

        if (data.containsKey('correct_answers')) {
          correctAnswers = parseNumber(data['correct_answers']);
        }
        if (data.containsKey('wrong_answers')) {
          wrongAnswers = parseNumber(data['wrong_answers']);
        }
        if (data.containsKey('xp_points')) {
          xpPoints = parseNumber(data['xp_points']);
        }
      });
    } catch (e, stackTrace) {
      debugPrint('Start Quiz Attempt Error: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> completeQuizAttempt() async {
    debugPrint('COMPLETE UUID: $attemptUuid');
    if (attemptUuid == null ||
        attemptUuid!.isEmpty ||
        _isCompletingRequest ||
        _isAttemptCompleted) {
      return;
    }

    setState(() {
      _isCompletingRequest = true;
    });

    try {
      final token = await _storage.read(key: 'auth_token');

      if (token == null || token.isEmpty) {
        throw Exception('Authentication token not found.');
      }

      final resolvedBaseUrl = await APIService.getBaseUrl();

      final response = await http.post(
        Uri.parse('$resolvedBaseUrl/quiz-attempts/$attemptUuid/complete'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final decoded = jsonDecode(response.body);

      debugPrint('========== COMPLETE ATTEMPT ==========');
      debugPrint(response.body);
      debugPrint('======================================');

      if (response.statusCode != 200 || decoded['status'] != true) {
        throw Exception(
          decoded['message'] ?? 'Failed to complete quiz attempt.',
        );
      }

      final data = decoded['data'];

      if (!mounted) return;

      setState(() {
        _isAttemptCompleted = data['status']?.toString() == 'completed';
        correctAnswers = (data['correct_answers'] as num?)?.toInt() ?? 0;
        wrongAnswers = (data['wrong_answers'] as num?)?.toInt() ?? 0;
        xpPoints = (data['xp_points'] as num?)?.toInt() ?? 0;
        _attemptNumber = (data['attempt_number'] as num?)?.toInt() ?? 1;
        _totalAttempts = (data['total_attempts'] as num?)?.toInt() ?? 3;
        _remainingAttempts = (data['remaining_attempts'] as num?)?.toInt() ?? 0;
      });

      debugPrint('Attempt completed: $_isAttemptCompleted');
      debugPrint('Remaining attempts: $_remainingAttempts');
    } catch (e) {
      debugPrint('Complete attempt error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isCompletingRequest = false;
        });
      }
    }
  }

  void _goToQuestion(int index) {
    if (index < 0 || index >= questions.length) return;
    if (isSubmittingAnswer) return;

    final questionId = questions[index].id.toString();
    final savedAnswer = _savedAnswers[questionId];

    setState(() {
      currentIndex = index;
      selectedOptionId = savedAnswer;
      isAnswerChecked = _answeredQuestionIds.contains(questionId);
    });

    debugPrint('========== NAVIGATION ==========');
    debugPrint('Index: $index');
    debugPrint('Question ID: $questionId');
    debugPrint('Selected Option: $selectedOptionId');
    debugPrint('Checked: $isAnswerChecked');
    debugPrint('================================');
  }

  void _selectOption(String optionId) {
    if (isAnswerChecked || isSubmittingAnswer) return;

    final questionId = currentQuestion.id.toString();

    if (questionId.isEmpty || attemptUuid == null) return;

    setState(() {
      selectedOptionId = optionId;
      _savedAnswers[questionId] = optionId;
    });

    debugPrint('========== SELECT OPTION ==========');
    debugPrint('Question ID: $questionId');
    debugPrint('Selected Option: $optionId');
    debugPrint('Saved Answers: $_savedAnswers');
    debugPrint('=================================');

    // Save immediately in the database.
    _saveAnswerToDatabase(
      questionId: questionId,
      selectedOption: optionId,
    );
  }

  Future<void> fetchAttemptStats() async {
    if (attemptUuid == null || attemptUuid!.isEmpty) return;

    try {
      final accessToken = await _storage.read(key: 'auth_token');

      if (accessToken == null || accessToken.isEmpty) {
        debugPrint('Fetch stats: token not found');
        return;
      }

      final resolvedBaseUrl = await APIService.getBaseUrl();

      final response = await http.get(
        Uri.parse('$resolvedBaseUrl/quiz-attempts/$attemptUuid'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      );

      debugPrint('Stats response: ${response.body}');

      if (response.statusCode != 200) {
        debugPrint('Failed to fetch attempt statistics');
        return;
      }

      final decoded = jsonDecode(response.body);
      final data = decoded['data'];

      if (data == null || !mounted) return;

      setState(() {
        correctAnswers = (data['correct_answers'] as num?)?.toInt() ?? 0;
        wrongAnswers = (data['wrong_answers'] as num?)?.toInt() ?? 0;
        xpPoints = (data['xp_points'] as num?)?.toInt() ?? 0;
        _attemptNumber = (data['attempt_number'] as num?)?.toInt() ?? 1;
        _totalAttempts = (data['total_attempts'] as num?)?.toInt() ?? 3;
        _remainingAttempts = (data['remaining_attempts'] as num?)?.toInt() ?? 0;

        if (data['status'] != null) {
          _isAttemptCompleted = data['status'].toString() == 'completed';
        }
      });

      debugPrint('Attempt number: $_attemptNumber');
      debugPrint('Remaining: $_remainingAttempts');
      debugPrint('Completed: $_isAttemptCompleted');
    } catch (e, stackTrace) {
      debugPrint('Fetch attempt stats error: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> fetchQuizProgress() async {
    if (attemptUuid == null || attemptUuid!.isEmpty) return;

    try {
      const storage = FlutterSecureStorage();
      final token = await storage.read(key: 'auth_token');

      if (token == null || token.isEmpty) {
        throw Exception('Authentication token not found.');
      }

      final resolvedBaseUrl = await APIService.getBaseUrl();

      final response = await http.get(
        Uri.parse('$resolvedBaseUrl/quiz-attempts/$attemptUuid/progress'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint('========== PROGRESS RESPONSE ==========');
      debugPrint('Status: ${response.statusCode}');
      debugPrint('Body: ${response.body}');
      debugPrint('=======================================');

      final decoded = jsonDecode(response.body);

      if (response.statusCode != 200 || decoded['status'] != true) {
        throw Exception(
          decoded['message'] ?? 'Failed to retrieve quiz progress.',
        );
      }

      final data = decoded['data'];

      if (data == null) {
        throw Exception('Progress data is null.');
      }

      // Restore saved answers.
      final List<dynamic> answers = data['answers'] as List<dynamic>? ?? [];

      final Map<String, String> restoredAnswers = {};
      final Map<String, bool> restoredResults = {};
      final Set<String> restoredAnsweredIds = {};

      for (final item in answers) {
        if (item is! Map) continue;

        final answer = Map<String, dynamic>.from(item);

        final questionId = answer['question_id']?.toString();
        final selectedOption = answer['selected_option']?.toString();

        if (questionId == null ||
            questionId.isEmpty ||
            selectedOption == null ||
            selectedOption.isEmpty) {
          continue;
        }

        restoredAnswers[questionId] = selectedOption;
        restoredAnsweredIds.add(questionId);

        final isCorrect = answer['is_correct'];

        if (isCorrect != null) {
          restoredResults[questionId] =
              isCorrect == true || isCorrect == 1 || isCorrect == '1';
        }
      }

      // Read attempt information.
      final int total = (data['total_questions'] as num?)?.toInt() ?? 0;
      final int answered = (data['answered_questions'] as num?)?.toInt() ??
          restoredAnsweredIds.length;
      final int correct = (data['correct_answers'] as num?)?.toInt() ?? 0;
      final int wrong = (data['wrong_answers'] as num?)?.toInt() ?? 0;
      final int xp = (data['xp_points'] as num?)?.toInt() ?? 0;
      final String attemptStatus = data['status']?.toString() ?? 'in_progress';
      final bool completed = attemptStatus == 'completed';

      if (!mounted) return;

      setState(() {
        correctAnswers = correct;
        wrongAnswers = wrong;
        xpPoints = xp;
        totalQuestions = total;
        answeredQuestions = answered;
        _isAttemptCompleted = completed;

        _savedAnswers
          ..clear()
          ..addAll(restoredAnswers);

        _answerResults
          ..clear()
          ..addAll(restoredResults);

        _answeredQuestionIds
          ..clear()
          ..addAll(restoredAnsweredIds);

        if (questions.isNotEmpty &&
            currentIndex >= 0 &&
            currentIndex < questions.length) {
          final currentQuestionId = questions[currentIndex].id;

          if (currentQuestionId != null) {
            selectedOptionId = _savedAnswers[currentQuestionId];
            isAnswerChecked = _answeredQuestionIds.contains(currentQuestionId);
          } else {
            selectedOptionId = null;
            isAnswerChecked = false;
          }
        }
      });

      debugPrint('========== RESTORED PROGRESS ==========');
      debugPrint('Attempt UUID: $attemptUuid');
      debugPrint('Status: $attemptStatus');
      debugPrint('Completed: $_isAttemptCompleted');
      debugPrint('Total questions: $totalQuestions');
      debugPrint('Answered questions: $answeredQuestions');
      debugPrint('Restored answer IDs: ${_savedAnswers.length}');
      debugPrint('Correct: $correctAnswers');
      debugPrint('Wrong: $wrongAnswers');
      debugPrint('XP: $xpPoints');
      debugPrint('=======================================');

      // Complete only if all questions have been answered.
      if (totalQuestions > 0 &&
          answered >= totalQuestions &&
          !completed &&
          !_isAttemptCompleted &&
          !_isCompletingRequest) {
        await completeQuizAttempt();

        if (mounted) {
          await fetchAttemptStats();
        }
      }
    } catch (e, stackTrace) {
      debugPrint('Fetch quiz progress error: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<bool> _saveAnswerToDatabase({
    required String questionId,
    required String selectedOption,
  }) async {
    if (attemptUuid == null || attemptUuid!.isEmpty) {
      return false;
    }

    try {
      final token = await _storage.read(key: 'auth_token');

      if (token == null || token.isEmpty) {
        return false;
      }

      final baseUrl = await APIService.getBaseUrl();

      final response = await http.post(
        Uri.parse(
          '$baseUrl/quiz-attempts/$attemptUuid/save-answer',
        ),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'question_id': questionId,
          'selected_option': selectedOption,
        }),
      );

      final decoded = jsonDecode(response.body);

      if (response.statusCode == 200 && decoded['status'] == true) {
        debugPrint('Answer autosaved successfully: $questionId');
        return true;
      }

      debugPrint('Autosave failed: ${response.body}');
      return false;
    } catch (e) {
      debugPrint('Autosave error: $e');
      return false;
    }
  }

  Future<void> _handleRetryQuiz() async {
    if (_remainingAttempts <= 0 || _isLoading) return;

    setState(() {
      _isLoading = true;
      _isAttemptCompleted = false;
      _isCompletingRequest = false;
      _selectedAttemptIndex = null;
      currentIndex = 0;
      selectedOptionId = null;
      isAnswerChecked = false;
      correctAnswers = 0;
      wrongAnswers = 0;
      xpPoints = 0;
      lastXpEarned = 0;
      answeredQuestions = 0;
      _savedAnswers.clear();
      _answerResults.clear();
      _answeredQuestionIds.clear();
      _countedQuestionIndices.clear();
      attemptUuid = null;
    });

    await _storage.delete(key: 'active_attempt_uuid_${widget.levelId}');
    await _initializeQuiz();
    await fetchAttemptHistory();

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> fetchAttemptHistory() async {
    debugPrint('CALLING FETCH ATTEMPT HISTORY');
    try {
      const storage = FlutterSecureStorage();
      final token = await storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) return;

      final baseUrl = await APIService.getBaseUrl();
      final response = await http.get(
        Uri.parse('$baseUrl/levels/${widget.levelId}/attempts/history'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      debugPrint('Attempt history status: ${response.statusCode}');
      debugPrint('Attempt history body: ${response.body}');

      if (response.statusCode != 200) return;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['status'] != true) return;

      final data = decoded['data'];
      if (data is! Map) return;

      final rawList = data['attempts'] as List<dynamic>? ?? [];
      final List<QuizAttemptSummary> parsed = [];

      for (final item in rawList) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final rawAnswers = map['answers'] as List<dynamic>? ?? [];

        parsed.add(
          QuizAttemptSummary(
            attemptUuid: map['attempt_id']?.toString() ?? '',
            attemptNumber: (map['attempt_number'] as num?)?.toInt() ?? 1,
            status: map['status']?.toString() ?? 'in_progress',
            correctAnswers: (map['correct_answers'] as num?)?.toInt() ?? 0,
            wrongAnswers: (map['wrong_answers'] as num?)?.toInt() ?? 0,
            xpPoints: (map['xp_points'] as num?)?.toInt() ?? 0,
            answers: rawAnswers
                .whereType()
                .map((a) => Map<String, dynamic>.from(a))
                .toList(),
          ),
        );
      }

      if (!mounted) return;

      final int? historyTotal = (data['total_attempts'] as num?)?.toInt();
      final int? historyRemaining =
          (data['remaining_attempts'] as num?)?.toInt();

      setState(() {
        _attemptHistory = parsed;

        if (historyTotal != null && historyTotal > 0) {
          _totalAttempts = historyTotal;
        }
        if (historyRemaining != null) {
          _remainingAttempts = historyRemaining;
        }

        if (parsed.isNotEmpty) {
          final activeMatchIndex = parsed.indexWhere(
            (a) => a.attemptUuid == attemptUuid,
          );
          final selectedSummary =
              activeMatchIndex >= 0 ? parsed[activeMatchIndex] : parsed.last;

          _selectedAttemptIndex =
              (selectedSummary.attemptNumber - 1).clamp(0, _totalAttempts - 1);
        }
      });
    } catch (e) {
      debugPrint('Fetch attempt history error: $e');
    }
  }

  void _selectAttemptHistory(int slotIndex) {
    final targetAttemptNumber = slotIndex + 1;

    QuizAttemptSummary? match;
    for (final attempt in _attemptHistory) {
      if (attempt.attemptNumber == targetAttemptNumber) {
        match = attempt;
        break;
      }
    }

    if (match == null && slotIndex >= 0 && slotIndex < _attemptHistory.length) {
      match = _attemptHistory[slotIndex];
    }

    if (match == null) return;

    final selected = match;
    final Map<String, String> restoredAnswers = {};
    final Map<String, bool> restoredResults = {};
    final Set<String> restoredAnsweredIds = {};

    for (final ans in selected.answers) {
      final qId = ans['question_id']?.toString();
      final opt = ans['selected_option']?.toString();
      if (qId == null || qId.isEmpty || opt == null || opt.isEmpty) continue;

      restoredAnswers[qId] = opt;
      restoredAnsweredIds.add(qId);
      if (ans['is_correct'] != null) {
        restoredResults[qId] =
            ans['is_correct'] == true || ans['is_correct'] == 1;
      }
    }

    setState(() {
      _selectedAttemptIndex = slotIndex;
      attemptUuid = selected.attemptUuid;
      _attemptNumber = targetAttemptNumber;
      _isAttemptCompleted = selected.status == 'completed';
      correctAnswers = selected.correctAnswers;
      wrongAnswers = selected.wrongAnswers;
      xpPoints = selected.xpPoints;
      lastXpEarned = 0;

      _savedAnswers
        ..clear()
        ..addAll(restoredAnswers);
      _answerResults
        ..clear()
        ..addAll(restoredResults);
      _answeredQuestionIds
        ..clear()
        ..addAll(restoredAnsweredIds);

      if (questions.isNotEmpty &&
          currentIndex >= 0 &&
          currentIndex < questions.length) {
        final currentQId = questions[currentIndex].id;
        selectedOptionId =
            currentQId != null ? _savedAnswers[currentQId] : null;
        isAnswerChecked =
            currentQId != null && _answeredQuestionIds.contains(currentQId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        appBar: CustomResponsiveNavbar(),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
          ),
        ),
      );
    }

    if (questions.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: const CustomResponsiveNavbar(),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.quiz_outlined,
                  size: 64, color: AppColors.textSecondary),
              const SizedBox(height: 16),
              Text(
                currentLocale == "ar"
                    ? "لا توجد أسئلة متاحة"
                    : "No Questions available",
                style: const TextStyle(
                    fontSize: 18,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600),
              ),
              if (_isAdmin) ...[
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: AppColors.textLight,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    _openQuestionForm();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة سؤال جديد'),
                )
              ]
            ],
          ),
        ),
      );
    }

    final currentQuestion = questions[currentIndex];

    final Set<int> availableSlots = {};
    for (int i = 0; i < _attemptHistory.length; i++) {
      availableSlots.add(i);
      final numSlot = _attemptHistory[i].attemptNumber - 1;
      if (numSlot >= 0 && numSlot < _totalAttempts) {
        availableSlots.add(numSlot);
      }
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomResponsiveNavbar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                QuizStatsHeader(
                  correctAnswers: correctAnswers,
                  wrongAnswers: wrongAnswers,
                  xpPoints: xpPoints,
                  lastXpEarned: lastXpEarned,
                  attemptNumber: _attemptNumber,
                  totalAttempts: _totalAttempts,
                  remainingAttempts: _remainingAttempts,
                  isCompleted: _isAttemptCompleted,
                  selectedAttemptIndex: _selectedAttemptIndex,
                  availableAttemptIndices: availableSlots,
                  onSelectAttempt: _selectAttemptHistory,
                  onRetry: _handleRetryQuiz,
                ),
                const SizedBox(height: 12),

                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (_isAdmin) ...[
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        color: AppColors.primaryGreen,
                                      ),
                                      tooltip: 'Edit question',
                                      onPressed: () {
                                        _openQuestionForm(
                                          question: currentQuestion,
                                        );
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.red,
                                      ),
                                      tooltip: 'Delete question',
                                      onPressed: () {
                                        handleDeleteQuestion(
                                          context,
                                          currentQuestion.id,
                                        );
                                      },
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: () => _openQuestionForm(),
                                      icon: const Icon(Icons.add, size: 17),
                                      label: const Text('إضافة سؤال'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primaryGreen,
                                        foregroundColor: AppColors.textLight,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                        const SizedBox(height: 20),

                        if (currentQuestion.imageUrl != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 200,
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Image.network(
                                currentQuestion.imageUrl!,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Center(
                                  child: Icon(Icons.broken_image,
                                      color: AppColors.textSecondary, size: 48),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // Question Title
                        Text(
                          currentQuestion.getTitle(currentLocale),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Divider(color: AppColors.border, height: 1),
                        const SizedBox(height: 24),

                        // Options Area
                        ...currentQuestion.options.asMap().entries.map((entry) {
                          int idx = entry.key;
                          var option = entry.value;
                          String optionLetter =
                              idx < currentQuestion.options.length && idx < 4
                                  ? ['A', 'B', 'C', 'D'][idx]
                                  : '${idx + 1}';
                          bool isSelected =
                              selectedOptionId == option.identifier.toString();

                          Color bgColor = AppColors.surface;
                          Color borderColor = AppColors.border;
                          Color textColor = AppColors.textPrimary;

                          if (isAnswerChecked) {
                            if (option.isCorrect) {
                              bgColor = AppColors.success.withOpacity(0.15);
                              borderColor = AppColors.success;
                              textColor = AppColors.success;
                            } else if (isSelected && !option.isCorrect) {
                              bgColor = AppColors.error.withOpacity(0.15);
                              borderColor = AppColors.error;
                              textColor = AppColors.error;
                            }
                          } else if (isSelected) {
                            bgColor = AppColors.primaryGreen.withOpacity(0.1);
                            borderColor = AppColors.primaryGreen;
                          }

                          // 👈 Extract option image url safely from the option model
                          final String optionImageUrl = option.imageUrl ?? '';

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: GestureDetector(
                              onTap: () {
                                _selectOption(option.identifier.toString());
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: borderColor, width: 1.5),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            option.getText(currentLocale),
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontSize: 16,
                                              color: textColor,
                                              fontWeight: isSelected ||
                                                      (isAnswerChecked &&
                                                          option.isCorrect)
                                                  ? FontWeight.w600
                                                  : FontWeight.normal,
                                            ),
                                          ),

                                          // 👈 Display option image underneath the text if it exists
                                          if (optionImageUrl.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Image.network(
                                                optionImageUrl,
                                                width: 80,
                                                height: 80,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error,
                                                        stackTrace) =>
                                                    const Icon(
                                                        Icons.broken_image,
                                                        color: AppColors
                                                            .textSecondary,
                                                        size: 32),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Row(
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? AppColors.primaryGreen
                                                : AppColors.background,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border:
                                                Border.all(color: borderColor),
                                          ),
                                          child: Text(
                                            optionLetter,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: isSelected
                                                  ? AppColors.textLight
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Bottom Action Buttons
                Row(
                  children: [
                    // PREVIOUS
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.surface,
                          foregroundColor: AppColors.textPrimary,
                          disabledBackgroundColor: AppColors.surface,
                          disabledForegroundColor: Colors.grey,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: AppColors.border),
                          ),
                        ),
                        onPressed: currentIndex > 0 && !isSubmittingAnswer
                            ? () => _goToQuestion(currentIndex - 1)
                            : null,
                        child: const Text(
                          'السابق',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),
// CHECK ANSWER
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          disabledBackgroundColor: Colors.grey.shade300,
                          foregroundColor: AppColors.textLight,
                          disabledForegroundColor: Colors.grey.shade600,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: selectedOptionId != null &&
                                !isAnswerChecked &&
                                !isSubmittingAnswer
                            ? _checkAnswer
                            : null,
                        child: isSubmittingAnswer
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'تحقق من الإجابة',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // NEXT
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.surface,
                          foregroundColor: AppColors.textPrimary,
                          disabledBackgroundColor: AppColors.surface,
                          disabledForegroundColor: Colors.grey,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: AppColors.border),
                          ),
                        ),
                        onPressed: currentIndex < questions.length - 1 &&
                                !isSubmittingAnswer
                            ? () => _goToQuestion(currentIndex + 1)
                            : null,
                        child: const Text(
                          'التالي',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  margin: const EdgeInsets.only(bottom: 24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Wrap(
                    textDirection: TextDirection.ltr,
                    spacing: 5,
                    runSpacing: 5,
                    children: List.generate(questions.length, (index) {
                      final bool isSelected = currentIndex == index;
                      final String? questionId = questions[index].id;
                      final bool? isCorrect = questionId != null
                          ? _answerResults[questionId]
                          : null;

                      Color fillColor;
                      Color borderColor;
                      Color textColor;
                      if (isCorrect == true) {
                        fillColor = AppColors.secondarySage;
                        borderColor = isSelected
                            ? Colors.green.shade300
                            : Colors.green.shade200;
                        textColor = Colors.white;
                      } else if (isCorrect == false) {
                        fillColor = const Color.fromARGB(255, 246, 151, 151);
                        borderColor = isSelected
                            ? Colors.red.shade300
                            : Colors.red.shade200;
                        textColor = Colors.white;
                      } else if (isSelected) {
                        fillColor = AppColors.primaryGreen;
                        borderColor = AppColors.primaryGreen;
                        textColor = AppColors.textLight;
                      } else {
                        fillColor = AppColors.surface;
                        borderColor = AppColors.border;
                        textColor = AppColors.textPrimary;
                      }
                      return GestureDetector(
                        onTap: isSubmittingAnswer
                            ? null
                            : () => _goToQuestion(index),
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: fillColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: borderColor,
                              width: isSelected ? 2 : 1,
                            ),
                            boxShadow: [
                              if (isSelected)
                                BoxShadow(
                                  color: fillColor.withValues(alpha: 0.25),
                                  blurRadius: 5,
                                  offset: const Offset(0, 2),
                                ),
                            ],
                          ),
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: isSelected
                                  ? AppColors.textLight
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

class QuizAttemptSummary {
  final String attemptUuid;
  final int attemptNumber;
  final String status;
  final int correctAnswers;
  final int wrongAnswers;
  final int xpPoints;
  final List<dynamic> answers;

  const QuizAttemptSummary({
    required this.attemptUuid,
    required this.attemptNumber,
    required this.status,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.xpPoints,
    required this.answers,
  });
}

class QuizStatsHeader extends StatelessWidget {
  final int correctAnswers;
  final int wrongAnswers;
  final int xpPoints;
  final int lastXpEarned;

  final int attemptNumber;
  final int totalAttempts;
  final int? remainingAttempts;

  final bool isCompleted;
  final VoidCallback? onRetry;
  final ValueChanged<int>? onSelectAttempt;
  final int? selectedAttemptIndex;
  final Set<int> availableAttemptIndices;
  final TextDirection? textDirection;

  const QuizStatsHeader({
    super.key,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.xpPoints,
    required this.lastXpEarned,
    this.attemptNumber = 1,
    this.totalAttempts = 3,
    this.remainingAttempts,
    this.isCompleted = false,
    this.onRetry,
    this.onSelectAttempt,
    this.selectedAttemptIndex,
    this.availableAttemptIndices = const {0},
    this.textDirection = TextDirection.ltr,
  });

  int get _completedAttempts {
    if (totalAttempts <= 0) return 0;
    final raw = isCompleted ? attemptNumber : attemptNumber - 1;
    return raw.clamp(0, totalAttempts);
  }

  int get _effectiveRemainingAttempts {
    if (totalAttempts <= 0) return 0;
    if (remainingAttempts != null) {
      return remainingAttempts!.clamp(0, totalAttempts);
    }
    return (totalAttempts - _completedAttempts).clamp(0, totalAttempts);
  }

  Widget _buildSegmentedAttemptBar(int completed) {
    final slots = totalAttempts > 0 ? totalAttempts : 3;
    final activeSlot =
        (selectedAttemptIndex ?? (attemptNumber - 1)).clamp(0, slots - 1);

    return Row(
      children: List.generate(slots, (index) {
        final isAttemptCompleted = index < completed;
        final isSelected = index == activeSlot;
        final existsInHistory = availableAttemptIndices.contains(index);

        Color barColor;
        if (isAttemptCompleted) {
          barColor = Colors.green.shade600;
        } else if (existsInHistory) {
          barColor = Colors.blue.shade500;
        } else {
          barColor = Colors.grey.shade200;
        }

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: index < slots - 1 ? 6 : 0,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: existsInHistory && onSelectAttempt != null
                  ? () => onSelectAttempt!(index)
                  : null,
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: isSelected ? 9 : 7,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(10),
                      border: isSelected
                          ? Border.all(
                              color: const Color.fromARGB(255, 208, 225, 249),
                              width: 1.5,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '#${index + 1}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                      color: existsInHistory
                          ? (isSelected
                              ? const Color.fromARGB(255, 173, 198, 228)
                              : Colors.black87)
                          : Colors.black38,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildAttemptCard() {
    final completed = _completedAttempts;
    final remaining = _effectiveRemainingAttempts;
    final bool canRetry = remaining > 0 && onRetry != null;

    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.assignment_rounded,
                  color: Colors.blue.shade700,
                  size: 23,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Exam Attempts',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  '$remaining remaining',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: remaining > 0 ? Colors.green.shade700 : Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isCompleted
                      ? 'Attempt $attemptNumber completed'
                      : 'Attempt $attemptNumber of $totalAttempts',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  '$completed/$totalAttempts completed',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildSegmentedAttemptBar(completed),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: canRetry ? onRetry : null,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(
                  remaining > 0
                      ? 'Retry Exam ($remaining remaining)'
                      : 'No Attempts Remaining',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  disabledForegroundColor: Colors.grey.shade600,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStat({
    required IconData icon,
    required Color color,
    required String label,
    required int value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 5),
            TweenAnimationBuilder<double>(
              key: ValueKey(value),
              tween: Tween<double>(
                begin: value == 0 ? 0 : (value - 1).toDouble(),
                end: value.toDouble(),
              ),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, animationValue, child) {
                return Text(
                  animationValue.round().toString(),
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                );
              },
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatisticsCard() {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'Your Performance',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildStat(
                  icon: Icons.bolt_rounded,
                  color: Colors.amber.shade700,
                  label: 'XP Points',
                  value: xpPoints,
                ),
                const SizedBox(width: 8),
                _buildStat(
                  icon: Icons.cancel_rounded,
                  color: Colors.red,
                  label: 'Wrong',
                  value: wrongAnswers,
                ),
                const SizedBox(width: 8),
                _buildStat(
                  icon: Icons.check_circle_rounded,
                  color: Colors.green,
                  label: 'Correct',
                  value: correctAnswers,
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (child, animation) {
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.8),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                );
              },
              child: lastXpEarned > 0
                  ? Text(
                      '+$lastXpEarned XP',
                      key: ValueKey(lastXpEarned),
                      style: const TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    )
                  : const SizedBox(
                      key: ValueKey('no-xp'),
                      height: 18,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAttemptCard(),
        const SizedBox(height: 10),
        _buildStatisticsCard(),
      ],
    );

    if (textDirection == null) {
      return content;
    }

    return Directionality(
      textDirection: textDirection!,
      child: content,
    );
  }
}
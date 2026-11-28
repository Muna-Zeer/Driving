import 'package:flutter/material.dart';

class QuizStatsHeader extends StatelessWidget {
  final int correctAnswers;
  final int wrongAnswers;
  final int xpPoints;
  final int lastXpEarned;

  final int attemptNumber;
  final int totalAttempts;
  final int remainingAttempts;

  final bool isCompleted;
  final VoidCallback? onRetry;

  const QuizStatsHeader({
    super.key,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.xpPoints,
    required this.lastXpEarned,
    this.attemptNumber = 1,
    this.totalAttempts = 3,
    this.remainingAttempts = 2,
    this.isCompleted = false,
    this.onRetry,
  });

  // CARD 1: Exam Attempts
  Widget _buildAttemptCard() {
    final completedAttempts = attemptNumber > 0 ? attemptNumber - 1 : 0;

    final progress = totalAttempts > 0
        ? (completedAttempts / totalAttempts).clamp(0.0, 1.0)
        : 0.0;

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
                  '$remainingAttempts remaining',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: remainingAttempts > 0
                        ? Colors.green.shade700
                        : Colors.red,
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
                  '$completedAttempts/$totalAttempts completed',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 9),

            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Colors.green.shade600,
                ),
              ),
            ),

            // Retry button
            if (isCompleted) ...[
              const SizedBox(height: 15),
              if (remainingAttempts > 0)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(
                      'Retry Exam (${remainingAttempts} remaining)',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Text(
                    'You have used all your exam attempts.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  // Individual statistic
  Widget _buildStat({
    required IconData icon,
    required Color color,
    required String label,
    required int value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 13,
          horizontal: 5,
        ),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: color.withOpacity(0.18),
          ),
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

  // CARD 2: Quiz Statistics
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
              alignment: Alignment.centerLeft,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAttemptCard(),
        const SizedBox(height: 10),
        _buildStatisticsCard(),
      ],
    );
  }
}

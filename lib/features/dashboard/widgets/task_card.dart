import 'package:flutter/material.dart';
import 'package:paceshift/models/task_model.dart';

class TaskCard extends StatelessWidget {
  final StudyTask task;
  final VoidCallback onComplete;
  final VoidCallback onSkip;

  const TaskCard({
    super.key,
    required this.task,
    required this.onComplete,
    required this.onSkip,
  });

  void _showActionSheet(BuildContext context) {
    if (task.status != TaskStatus.pending) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                task.moduleTitle,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                task.description,
                style: const TextStyle(fontSize: 14, color: Colors.white54),
              ),
              const SizedBox(height: 8),
              Text(
                '${task.estimatedMinutes} minutes',
                style: const TextStyle(fontSize: 13, color: Colors.white38),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onComplete();
                  },
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Mark Complete'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF4ECDC4),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onSkip();
                  },
                  icon: const Icon(Icons.skip_next_rounded),
                  label: const Text('Skip for Now'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFF6B6B),
                    side: const BorderSide(color: Color(0xFFFF6B6B), width: 0.5),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = task.status == TaskStatus.completed;
    final isSkipped = task.status == TaskStatus.skipped;
    final isDone = isCompleted || isSkipped;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey(task.id),
        direction: isDone
            ? DismissDirection.none
            : DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            onComplete();
          } else {
            onSkip();
          }
          return false; // Don't remove from list
        },
        background: _buildSwipeBackground(
          alignment: Alignment.centerLeft,
          color: const Color(0xFF4ECDC4),
          icon: Icons.check_circle_outline,
          label: 'Complete',
        ),
        secondaryBackground: _buildSwipeBackground(
          alignment: Alignment.centerRight,
          color: const Color(0xFFFF6B6B),
          icon: Icons.skip_next_rounded,
          label: 'Skip',
        ),
        child: GestureDetector(
          onTap: () => _showActionSheet(context),
          child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDone
                ? const Color(0xFF1E1E2A).withValues(alpha: 0.5)
                : const Color(0xFF1E1E2A),
            borderRadius: BorderRadius.circular(16),
            border: isCompleted
                ? Border.all(color: const Color(0xFF4ECDC4).withValues(alpha: 0.3))
                : null,
          ),
          child: Row(
            children: [
              // Status indicator
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isCompleted
                      ? const Color(0xFF4ECDC4).withValues(alpha: 0.2)
                      : isSkipped
                          ? const Color(0xFFFF6B6B).withValues(alpha: 0.2)
                          : const Color(0xFF6C63FF).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isCompleted
                      ? Icons.check_rounded
                      : isSkipped
                          ? Icons.close_rounded
                          : Icons.play_arrow_rounded,
                  color: isCompleted
                      ? const Color(0xFF4ECDC4)
                      : isSkipped
                          ? const Color(0xFFFF6B6B)
                          : const Color(0xFF6C63FF),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.moduleTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: isDone ? Colors.white38 : Colors.white,
                        decoration:
                            isCompleted ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      task.description,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDone ? Colors.white24 : Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),

              // Duration chip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${task.estimatedMinutes}m',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDone ? Colors.white24 : Colors.white54,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildSwipeBackground({
    required Alignment alignment,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (alignment == Alignment.centerRight) ...[
            Text(label,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w600, fontSize: 14)),
            const SizedBox(width: 8),
          ],
          Icon(icon, color: color, size: 24),
          if (alignment == Alignment.centerLeft) ...[
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w600, fontSize: 14)),
          ],
        ],
      ),
    );
  }
}

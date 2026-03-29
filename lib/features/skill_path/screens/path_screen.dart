import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:paceshift/features/skill_path/widgets/path_painter.dart';
import 'package:paceshift/features/skill_path/widgets/path_node.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/services/api_service.dart';

class _ModuleNode {
  final String title;
  final bool isCompleted;
  final bool isCurrent;
  const _ModuleNode(this.title, this.isCompleted, this.isCurrent);
}

class PathScreen extends ConsumerStatefulWidget {
  const PathScreen({super.key});

  @override
  ConsumerState<PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends ConsumerState<PathScreen> {
  List<_ModuleNode> _modules = [];
  int _currentIndex = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = ref.read(userSessionProvider);
    if (session == null) return;

    try {
      final api = ApiService();
      final data =
          await api.getSkillPath(session.uid, courseId: session.courseId);
      final mods = data['modules'] as List<dynamic>? ?? [];
      _currentIndex = (data['current_index'] as num?)?.toInt() ?? 0;
      _modules = mods
          .map((m) => _ModuleNode(
                m['title'] as String? ?? '',
                m['is_completed'] as bool? ?? false,
                m['is_current'] as bool? ?? false,
              ))
          .toList();
    } catch (_) {
      // leave empty
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skill Path'),
        leading: const BackButton(),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _modules.isEmpty
              ? const Center(
                  child: Text('No modules yet. Upload a syllabus first!',
                      style: TextStyle(color: Colors.white38)))
              : SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: CustomPaint(
                      painter: SkillPathPainter(
                        nodeCount: _modules.length,
                        currentIndex: _currentIndex,
                      ),
                      child: SizedBox(
                        width: 260,
                        child: Column(
                          children: [
                            for (int i = 0; i < _modules.length; i++) ...[
                              PathNode(
                                title: _modules[i].title,
                                isCompleted: _modules[i].isCompleted,
                                isCurrent: _modules[i].isCurrent,
                                index: i,
                              ),
                              if (i < _modules.length - 1)
                                const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:paceshift/providers/user_session_provider.dart';
import 'package:paceshift/services/api_service.dart';

class UploadSyllabusScreen extends ConsumerStatefulWidget {
  const UploadSyllabusScreen({super.key});

  @override
  ConsumerState<UploadSyllabusScreen> createState() =>
      _UploadSyllabusScreenState();
}

class _UploadSyllabusScreenState extends ConsumerState<UploadSyllabusScreen> {
  final _textController = TextEditingController();
  final _urlController = TextEditingController();
  bool _isLoading = false;
  bool _useUrl = false;
  String? _error;

  @override
  void dispose() {
    _textController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = ref.read(userSessionProvider);
    if (session == null) {
      context.go('/login');
      return;
    }

    final url = _useUrl ? _urlController.text.trim() : null;
    final text = !_useUrl ? _textController.text.trim() : null;

    if ((url == null || url.isEmpty) && (text == null || text.isEmpty)) {
      setState(() => _error = 'Please paste your syllabus or enter a URL');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final api = ApiService();
      final data = await api.uploadCourse(
        uid: session.uid,
        sourceUrl: url,
        rawText: text,
      );
      final courseId = data['course_id'] as String? ?? '';
      await ref.read(userSessionProvider.notifier).setCourseId(courseId);

      if (mounted) context.go('/onboarding/goals');
    } catch (e) {
      setState(() => _error = 'Failed to parse syllabus: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import Your Course')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Paste your syllabus or a course URL',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Paste Text'),
                    selected: !_useUrl,
                    onSelected: (_) => setState(() => _useUrl = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('URL'),
                    selected: _useUrl,
                    onSelected: (_) => setState(() => _useUrl = true),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _useUrl
                    ? TextField(
                        controller: _urlController,
                        decoration: InputDecoration(
                          hintText: 'https://example.com/course-syllabus',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: const Color(0xFF1E1E2A),
                        ),
                      )
                    : TextField(
                        controller: _textController,
                        maxLines: null,
                        expands: true,
                        textAlignVertical: TextAlignVertical.top,
                        decoration: InputDecoration(
                          hintText:
                              'Week 1: Introduction to Machine Learning\nWeek 2: Linear Regression\nWeek 3: Classification...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: const Color(0xFF1E1E2A),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 13)),
                ),
              FilledButton(
                onPressed: _isLoading ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Parse Syllabus',
                        style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

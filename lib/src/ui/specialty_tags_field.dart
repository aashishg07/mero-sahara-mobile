import 'package:flutter/material.dart';

const kDefaultSpecialties = [
  'hospital visits', 'elderly care', 'pharmacy & medicine pickup', 'government offices',
  'document submission', 'grocery shopping', 'local errands', 'accompanying to appointments',
];

/// Chip-style tag input for assistant specialties (e.g. "hospital visits").
///
/// - Type and press Enter/comma/“Add” to create a chip; tap a chip's ✕ to remove.
/// - [suggestions] (from `AssistantRepository.specialtySuggestions()`) appear as tappable ideas, but
///   free text is always allowed — the server normalizes (lower-case, de-dupe, <= 20 tags, <= 40 chars).
/// - Send [onChanged]'s list straight to the API (`specialties: [...]`).
class SpecialtyTagsField extends StatefulWidget {
  const SpecialtyTagsField({
    super.key,
    required this.initial,
    required this.onChanged,
    this.suggestions = const [],
    this.label = 'Your specialties',
    this.hint = 'e.g. hospital visits, elderly care',
    this.errorText,
    this.maxTags = 20,
    this.maxTagLength = 40,
  });

  final List<String> initial;
  final ValueChanged<List<String>> onChanged;
  final List<String> suggestions;
  final String label, hint;

  /// Pass `ApiError.fieldErrors['specialties']?.first` to show the server's message.
  final String? errorText;
  final int maxTags, maxTagLength;

  @override
  State<SpecialtyTagsField> createState() => _SpecialtyTagsFieldState();
}

class _SpecialtyTagsFieldState extends State<SpecialtyTagsField> {
  late final List<String> _tags = [...widget.initial];
  final _c = TextEditingController();
  String? _local;

  void _add(String raw) {
    for (final part in raw.split(RegExp(r'[,;\n]'))) {
      final t = part.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
      if (t.isEmpty || _tags.contains(t)) continue;
      if (t.length > widget.maxTagLength) {
        setState(() => _local = 'Each tag can be at most ${widget.maxTagLength} characters');
        return;
      }
      if (_tags.length >= widget.maxTags) {
        setState(() => _local = 'At most ${widget.maxTags} tags');
        return;
      }
      _tags.add(t);
    }
    _c.clear();
    setState(() => _local = null);
    widget.onChanged(List.unmodifiable(_tags));
  }

  void _remove(String t) {
    setState(() => _tags.remove(t));
    widget.onChanged(List.unmodifiable(_tags));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ideas = widget.suggestions.where((s) => !_tags.contains(s.toLowerCase())).take(8).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: _c,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          errorText: _local ?? widget.errorText,
          suffixIcon: IconButton(icon: const Icon(Icons.add), tooltip: 'Add', onPressed: () => _add(_c.text)),
        ),
        onSubmitted: _add,
        onChanged: (v) {
          if (v.endsWith(',')) _add(v);
        },
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final t in _tags) InputChip(label: Text(t), onDeleted: () => _remove(t)),
      ]),
      if (ideas.isNotEmpty) ...[
        const SizedBox(height: 8),
        const Text('Suggestions'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final s in ideas) ActionChip(label: Text(s), onPressed: () => _add(s)),
        ]),
      ],
    ]);
  }
}

import 'package:flutter/material.dart';

import 'specialty_tags_field.dart';

/// Qualifications + years of experience + specialty tags. Shared by the
/// assistant signup step and the profile editor. Field errors use the API keys.
class AssistantWorkFields extends StatelessWidget {
  const AssistantWorkFields({
    super.key,
    required this.qualifications,
    required this.years,
    required this.initialTags,
    required this.onTags,
    this.suggestions = const [],
    this.errors = const {},
    this.showLocalErrors = false,
    this.tags = const [],
  });

  final TextEditingController qualifications, years;
  final List<String> initialTags;
  final List<String> tags; // current tags, for local validation display only
  final ValueChanged<List<String>> onTags;
  final List<String> suggestions;
  final Map<String, List<String>> errors;
  final bool showLocalErrors;

  @override
  Widget build(BuildContext context) {
    String? q = errors['qualifications']?.first;
    if (q == null && showLocalErrors && qualifications.text.trim().isEmpty) {
      q = 'Tell us about your qualifications and experience.';
    }
    String? s = errors['specialties']?.first;
    if (s == null && showLocalErrors && tags.isEmpty) {
      s = 'Add at least one specialty (e.g. hospital visits).';
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: qualifications,
        minLines: 3,
        maxLines: 8,
        maxLength: 3000,
        textCapitalization: TextCapitalization.sentences,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(
          labelText: 'Qualifications & experience',
          hintText: 'Education, training, certificates, past work',
          alignLabelWithHint: true,
          errorText: q,
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: years,
        keyboardType: TextInputType.number,
        maxLength: 2,
        decoration: InputDecoration(
          labelText: 'Years of experience (optional)',
          counterText: '',
          errorText: errors['years_of_experience']?.first,
        ),
      ),
      const SizedBox(height: 16),
      SpecialtyTagsField(
        initial: initialTags,
        suggestions: suggestions.isEmpty ? kDefaultSpecialties : suggestions,
        label: 'Specialties',
        hint: 'Type and press Enter or comma',
        errorText: s,
        onChanged: onTags,
      ),
    ]);
  }
}

int? parseYears(String s) {
  return int.tryParse(s.trim())?.clamp(0, 70);
}

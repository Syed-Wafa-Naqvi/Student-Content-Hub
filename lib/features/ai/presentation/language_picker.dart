import 'package:flutter/material.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/models/ai_models.dart';

bool detectAmbiguousUrduPrompt(String input) {
  final lower = input.toLowerCase();
  final mentionsUrduOrTranslate = lower.contains('urdu') ||
      lower.contains('translate') ||
      lower.contains('tarjuma') ||
      lower.contains('اردو');
  if (!mentionsUrduOrTranslate) return false;
  final specifiesVariant = lower.contains('roman') ||
      lower.contains('nastaliq') ||
      lower.contains('script') ||
      lower.contains('rasm') ||
      lower.contains('hindi') ||
      lower.contains('arabic') ||
      lower.contains('spanish') ||
      lower.contains('french');
  return !specifiesVariant;
}

Future<StudyLanguage?> showUrduScriptChoiceDialog(BuildContext context) {
  return showDialog<StudyLanguage>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          // @color App: UI color styling
          Icon(Icons.translate_rounded, color: VaultColors.terracotta),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Choose Translation Format',
              style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Would you like the explanation in Roman Urdu or Nastaliq Urdu (اردو)?',
            // @color App: UI color styling
            style: TextStyle(fontSize: 13, color: VaultColors.mutedText),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              // @color App: UI color styling
              backgroundColor: VaultColors.terracotta,
              // @color App: UI color styling
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            // @button App: user tap action
            onPressed: () => Navigator.pop(ctx, StudyLanguage.romanUrdu),
            icon: const Icon(Icons.abc_rounded),
            label: const Text('Roman Urdu (Aasan Lafzon Mein)', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              // @color App: UI color styling
              backgroundColor: VaultColors.forestGreen,
              // @color App: UI color styling
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            // @button App: user tap action
            onPressed: () => Navigator.pop(ctx, StudyLanguage.nastaliqUrdu),
            icon: const Icon(Icons.translate_rounded),
            label: const Text('Nastaliq Urdu (اردو رسم الخط)', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      actions: [
        TextButton(
          // @button App: user tap action
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}

// @screen StudyLanguageSelector: StudyLanguageSelector widget
class StudyLanguageSelector extends StatelessWidget {
  final StudyLanguage selected;
  final ValueChanged<StudyLanguage> onChanged;
  final TextEditingController? customController;
  final bool showCustomOption;

  const StudyLanguageSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.customController,
    this.showCustomOption = true,
  });

  @override
  Widget build(BuildContext context) {
    final options = [
      StudyLanguage.english,
      StudyLanguage.romanUrdu,
      StudyLanguage.nastaliqUrdu,
      if (showCustomOption) StudyLanguage.custom,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: options.map((lang) {
            final isSelected = selected == lang;
            return ChoiceChip(
              label: Text(lang.shortLabel, style: const TextStyle(fontSize: 12)),
              selected: isSelected,
              // @color StudyLanguageSelector: UI color styling
              selectedColor: VaultColors.terracotta.withValues(alpha: 0.2),
              labelStyle: TextStyle(
                // @color StudyLanguageSelector: UI color styling
                color: isSelected ? VaultColors.terracotta : null,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
              onSelected: (_) => onChanged(lang),
            );
          }).toList(),
        ),
        if (selected == StudyLanguage.custom && customController != null) ...[
          const SizedBox(height: 8),
          TextField(
            controller: customController,
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Target language (e.g. Arabic, Spanish, Pashto)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ],
    );
  }
}

// @screen StudyLocalizedText: StudyLocalizedText widget
class StudyLocalizedText extends StatelessWidget {
  final String text;
  final StudyLanguage language;
  final TextStyle? style;

  const StudyLocalizedText(
    this.text, {
    super.key,
    required this.language,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: language.isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: SelectableText(
        text,
        style: (style ?? const TextStyle(fontSize: 14, height: 1.55)),
      ),
    );
  }
}


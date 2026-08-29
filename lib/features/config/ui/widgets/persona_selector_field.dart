/// Persona selector. Two `_special` variants -- both store a single string
/// (mirrors `PersonaSelector.vue`):
///   - select_persona
///   - persona_pool          (different button label)
library;

import 'package:flutter/material.dart';

import '../../../../core/i18n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../persona/data/persona_service.dart';
import 'special_picker_sheets.dart';

class PersonaSelectorField extends ConsumerWidget {
  const PersonaSelectorField({
    super.key,
    required this.special,
    required this.value,
    required this.onChanged,
  });

  final String special;
  final dynamic value;
  final ValueChanged<dynamic> onChanged;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final personas = ref.read(personasProvider).valueOrNull ?? const <Persona>[];
    final entries = [
      for (final p in personas)
        PickerEntry(
          id: p.id,
          title: p.id == 'default'
              ? context.trM('common.defaultPersona')
              : p.id,
          subtitle: p.systemPrompt.isEmpty
              ? null
              : p.systemPrompt.length > 100
                  ? '${p.systemPrompt.substring(0, 100)}…'
                  : p.systemPrompt,
          icon: Icons.face_outlined,
        ),
    ];
    final result = await showSinglePickerSheet(
      context: context,
      title: context.trM('common.choosePersona'),
      entries: entries,
      currentValue: value?.toString() ?? '',
      emptyHint: context.trM('common.noPersonas'),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Trigger a fetch in the background so the picker has data on first open.
    ref.watch(personasProvider);
    return SpecialFieldTrigger(
      buttonText: context
          .trM(special == 'persona_pool' ? 'common.choosePool' : 'common.choosePersona'),
      onPressed: () => _open(context, ref),
      previewBuilder: (ctx) {
        final v = value?.toString() ?? '';
        if (v.isEmpty) {
          return Text(
            ctx.trM('common.noneSelected'),
            style: TextStyle(color: Theme.of(ctx).colorScheme.outline),
          );
        }
        return Text(
          v == 'default' ? ctx.trM('common.defaultPersona') : v,
          style: const TextStyle(fontFamily: 'monospace'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/design/widgets/latte_sheet.dart';
import 'package:cafe_latte/design/widgets/paper_panel.dart';
import 'package:cafe_latte/features/device_calendar/data/device_calendar.dart';
import 'package:cafe_latte/features/device_calendar/domain/device_calendar_sync.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// Device-only opt-in with a single confirmation for any number of event types.
class DeviceCalendarSetting extends ConsumerWidget {
  /// Creates the phone calendar setting.
  const DeviceCalendarSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? scope = ref.watch(workspaceProvider.select((w) => w.session?.scope));
    if (scope == null) {
      return const SizedBox.shrink();
    }
    final DeviceCalendarSync calendar = ref.watch(deviceCalendarSyncProvider);
    final Set<String> saved = calendar.selection(scope);
    final String? warning = calendar.warning(scope);

    /// Applies the types confirmed in the sheet, which asks for the calendar permission when needed.
    Future<void> choose() async {
      final Set<String>? selected = await showFSheet<Set<String>>(
        context: context,
        side: .btt,
        mainAxisMaxRatio: .9,
        builder: (_) => _TypesSheet(saved: saved),
      );
      if (selected != null) {
        await calendar.choose(scope, selected);
      }
    }

    return SettingPanel(
      title: translations.deviceCalendar.title,
      hint: translations.deviceCalendar.description,
      children: [
        Text(saved.isEmpty ? translations.deviceCalendar.disabled : calendarTypes.entries.where((item) => saved.contains(item.key)).map((item) => item.value).join(', ')),
        FButton(
          variant: FButtonVariant.outline,
          prefix: const Icon(FLucideIcons.listChecks),
          onPress: calendar.updating ? null : choose,
          child: Text(translations.deviceCalendar.chooseTypes),
        ),
        if (calendar.updating)
          Text(translations.deviceCalendar.updating)
        else if (warning != null) ...[
          Text(warning),
          FButton(
            variant: FButtonVariant.outline,
            onPress: () => calendar.refresh(scope, retry: true),
            child: Text(translations.common.retry),
          ),
        ],
      ],
    );
  }
}

/// Keeps a draft of the copied types, so that the phone calendar only changes once.
class _TypesSheet extends StatefulWidget {
  /// Starts from the [saved] types.
  const _TypesSheet({required this.saved});

  /// Types copied before the sheet opened.
  final Set<String> saved;

  @override
  State<_TypesSheet> createState() => _TypesSheetState();
}

class _TypesSheetState extends State<_TypesSheet> {
  /// Types copied once confirmed.
  late final Set<String> draft = {...widget.saved};

  @override
  Widget build(BuildContext context) => LatteActionSheet(
    title: translations.deviceCalendar.chooseTypes,
    icon: FLucideIcons.calendarDays,
    children: [
      FCheckbox(
        label: Text(translations.deviceCalendar.allTypes),
        value: draft.length == calendarTypes.length,
        onChange: (value) => setState(() {
          draft.clear();
          if (value) {
            draft.addAll(calendarTypes.keys);
          }
        }),
      ),
      for (final type in calendarTypes.entries)
        Padding(
          padding: const EdgeInsets.only(left: LatteSpace.xl),
          child: FCheckbox(
            label: Text(type.value),
            value: draft.contains(type.key),
            onChange: (value) => setState(() => value ? draft.add(type.key) : draft.remove(type.key)),
          ),
        ),
      Text(
        translations.deviceCalendar.typesHint,
        style: TextStyle(color: context.palette.muted),
      ),
      FButton(
        onPress: () => Navigator.pop(context, draft),
        prefix: const Icon(FLucideIcons.check),
        child: Text(translations.deviceCalendar.apply),
      ),
      FButton(
        variant: FButtonVariant.ghost,
        onPress: () => Navigator.pop(context),
        child: Text(translations.common.cancel),
      ),
    ],
  );
}

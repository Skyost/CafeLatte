import 'package:cafe_latte/design/theme/app_theme.dart';
import 'package:cafe_latte/features/device_calendar/data/device_calendar.dart';
import 'package:cafe_latte/features/device_calendar/domain/device_calendar_sync.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';

/// Device-only opt-in with a single confirmation for any number of event types.
class DeviceCalendarSetting extends ConsumerStatefulWidget {
  /// Creates the phone calendar setting.
  const DeviceCalendarSetting({super.key});

  @override
  ConsumerState<DeviceCalendarSetting> createState() => _DeviceCalendarSettingState();
}

class _DeviceCalendarSettingState extends ConsumerState<DeviceCalendarSetting> {
  Set<String>? draft;

  @override
  Widget build(BuildContext context) {
    final String? scope = ref.watch(workspaceProvider.select((w) => w.session?.scope));
    if (scope == null) {
      return const SizedBox.shrink();
    }
    final DeviceCalendarSync calendar = ref.watch(deviceCalendarSyncProvider);
    final Set<String> saved = calendar.selection(scope);
    final Set<String> selected = draft ?? saved;
    final String? warning = calendar.warning(scope);
    final bool allSelected = selected.length == calendarTypes.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          translations.deviceCalendar.title,
          style: const TextStyle(fontWeight: LatteWeight.semibold),
        ),
        const SizedBox(height: LatteSpace.xs),
        Text(
          translations.deviceCalendar.description,
          style: TextStyle(color: context.palette.muted),
        ),
        const SizedBox(height: LatteSpace.md),
        if (draft == null) ...[
          Text(
            saved.isEmpty ? translations.deviceCalendar.disabled : calendarTypes.entries.where((item) => saved.contains(item.key)).map((item) => item.value).join(' · '),
          ),
          const SizedBox(height: LatteSpace.sm),
          FButton(
            variant: FButtonVariant.outline,
            mainAxisSize: MainAxisSize.min,
            prefix: const Icon(FLucideIcons.calendarDays),
            onPress: calendar.updating ? null : () => setState(() => draft = {...saved}),
            child: Text(translations.deviceCalendar.chooseTypes),
          ),
        ] else ...[
          FCheckbox(
            label: Text(translations.deviceCalendar.allTypes),
            value: allSelected,
            onChange: (value) => setState(
              () => draft = value ? calendarTypes.keys.toSet() : <String>{},
            ),
          ),
          for (final type in calendarTypes.entries)
            Padding(
              padding: const EdgeInsets.only(left: LatteSpace.lg, top: LatteSpace.sm),
              child: FCheckbox(
                label: Text(type.value),
                value: selected.contains(type.key),
                onChange: (value) => setState(() {
                  if (value) {
                    draft!.add(type.key);
                  } else {
                    draft!.remove(type.key);
                  }
                }),
              ),
            ),
          const SizedBox(height: LatteSpace.md),
          Text(
            translations.deviceCalendar.typesHint,
            style: TextStyle(color: context.palette.muted),
          ),
          const SizedBox(height: LatteSpace.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FButton(
                mainAxisSize: MainAxisSize.min,
                onPress: () async {
                  setState(() => draft = null);
                  await calendar.choose(scope, selected);
                },
                child: Text(translations.deviceCalendar.apply),
              ),
              FButton(
                mainAxisSize: MainAxisSize.min,
                variant: FButtonVariant.ghost,
                onPress: () => setState(() => draft = null),
                child: Text(translations.common.cancel),
              ),
            ],
          ),
        ],
        if (calendar.updating)
          Padding(
            padding: const EdgeInsets.only(top: LatteSpace.sm),
            child: Text(translations.deviceCalendar.updating),
          )
        else if (warning != null) ...[
          const SizedBox(height: LatteSpace.sm),
          Text(warning),
          FButton(
            variant: FButtonVariant.outline,
            mainAxisSize: MainAxisSize.min,
            onPress: () => calendar.refresh(scope, retry: true),
            child: Text(translations.common.retry),
          ),
        ],
      ],
    );
  }
}

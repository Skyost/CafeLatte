import 'package:cafe_latte/design/widgets/dialogs.dart';
import 'package:cafe_latte/features/notebook/data/entry.dart';
import 'package:cafe_latte/i18n/strings.g.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Name of a school, read from the host of its portal.
String agendaSchoolName(String portal) {
  final String? host = Uri.tryParse(portal)?.host;
  return host == null || host.isEmpty ? portal : host;
}

/// Classes taught in [school], or in every school when it is null.
List<String> agendaClasses(Iterable<Entry> entries, String? school) =>
    entries
        .where(
          (e) => e.kind == 'lesson' && (school == null || e.data['schoolPortal'] == school),
        )
        .map((e) => e.data['group'])
        .whereType<String>()
        .where((g) => g.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

/// Button and dialog that filter the agenda by school and class.
class AgendaFilters extends StatelessWidget {
  /// Creates the agenda filters.
  const AgendaFilters({
    super.key,
    required this.schools,
    required this.school,
    required this.group,
    required this.classesFor,
    required this.onChanged,
  });

  /// Schools found in the notebook.
  final List<String> schools;

  /// Selected school, or null for all of them.
  final String? school;

  /// Selected class, or null for all of them.
  final String? group;

  /// Classes available for a school.
  final List<String> Function(String?) classesFor;

  /// Called with the new school and class.
  final void Function(String?, String?) onChanged;

  /// Number of pickers worth showing: schools only when there are several, classes only when there are some.
  int get _pickerCount => (schools.length > 1 ? 1 : 0) + (classesFor(null).isNotEmpty ? 1 : 0);

  Future<void> _choose(BuildContext context) async {
    String? portal = school;
    String? selectedGroup = group;
    await showLatteDialog<void>(
      context,
      title: translations.agenda.filtersTitle,
      body: StatefulBuilder(
        builder: (context, update) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            _FilterFields(
              direction: Axis.vertical,
              schools: schools,
              classesFor: classesFor,
              school: portal,
              group: selectedGroup,
              onChanged: (s, g) {
                update(() {
                  portal = s;
                  selectedGroup = g;
                });
                onChanged(s, g);
              },
            ),
          ],
        ),
      ),
      actions: (context) => [
        FButton(
          variant: FButtonVariant.outline,
          mainAxisSize: MainAxisSize.min,
          onPress: () {
            onChanged(null, null);
            Navigator.pop(context);
          },
          child: Text(translations.common.reset),
        ),
        FButton(
          mainAxisSize: MainAxisSize.min,
          onPress: () => Navigator.pop(context),
          child: Text(translations.agenda.showAgenda),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final int count = _pickerCount;
      if (count == 0) {
        return const SizedBox.shrink();
      }
      if (count == 1 || box.maxWidth >= 480) {
        return _FilterFields(
          direction: Axis.horizontal,
          schools: schools,
          classesFor: classesFor,
          school: school,
          group: group,
          onChanged: onChanged,
        );
      }
      final String summary = [
        if (school != null) agendaSchoolName(school!),
        ?group,
      ].join(' · ');
      return FButton(
        variant: FButtonVariant.outline,
        mainAxisAlignment: MainAxisAlignment.start,
        onPress: () => _choose(context),
        prefix: const Icon(FLucideIcons.slidersHorizontal),
        child: Text(
          summary.isEmpty ? translations.agenda.filters : translations.agenda.filtersSummary(summary: summary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    },
  );
}

/// The school and class pickers, side by side or one above the other.
class _FilterFields extends StatelessWidget {
  /// Creates the pickers for the current [school] and [group].
  const _FilterFields({
    required this.direction,
    required this.schools,
    required this.classesFor,
    required this.school,
    required this.group,
    required this.onChanged,
  });

  /// Whether the pickers share a row or stack in a column.
  final Axis direction;

  /// Schools found in the notebook.
  final List<String> schools;

  /// Classes available for a school.
  final List<String> Function(String?) classesFor;

  /// Selected school, or null for all of them.
  final String? school;

  /// Selected class, or null for all of them.
  final String? group;

  /// Called with the new school and class.
  final void Function(String?, String?) onChanged;

  @override
  Widget build(BuildContext context) {
    final List<String> groups = classesFor(school);
    final List<Widget> pickers = [
      if (schools.length > 1)
        _FilterPicker(
          title: translations.common.school,
          all: translations.agenda.allSchools,
          options: schools,
          value: school,
          onChange: (value) => onChanged(value, null),
          label: agendaSchoolName,
        ),
      if (classesFor(null).isNotEmpty)
        _FilterPicker(
          title: translations.agenda.group,
          all: groups.isEmpty ? translations.agenda.noGroup : translations.agenda.allGroups,
          options: groups,
          value: groups.contains(group) ? group : null,
          onChange: (value) => onChanged(school, value),
        ),
    ];
    if (direction == Axis.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: pickers,
      );
    }
    return Row(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, picker) in pickers.indexed) Expanded(flex: index == 0 ? 3 : 2, child: picker),
      ],
    );
  }
}

/// A select listing every option after an "all" entry.
class _FilterPicker extends StatelessWidget {
  /// Creates a picker titled [title].
  const _FilterPicker({
    required this.title,
    required this.all,
    required this.options,
    required this.value,
    required this.onChange,
    this.label,
  });

  /// Field label.
  final String title;

  /// Label of the entry that removes the filter.
  final String all;

  /// Values to choose from.
  final List<String> options;

  /// Selected value, or null for all of them.
  final String? value;

  /// Called with the chosen value, or null for all of them.
  final ValueChanged<String?> onChange;

  /// Displayed name of a value, when it differs from the value.
  final String Function(String)? label;

  @override
  Widget build(BuildContext context) => FSelect<String>(
    // The key rebuilds the managed selection when the filter changes elsewhere.
    key: ValueKey((title, value)),
    label: Text(title),
    enabled: options.isNotEmpty,
    items: {
      all: '',
      for (final option in options) label?.call(option) ?? option: option,
    },
    control: FSelectControl.managed(
      initial: value ?? '',
      onChange: (v) => onChange(v == null || v.isEmpty ? null : v),
    ),
  );
}

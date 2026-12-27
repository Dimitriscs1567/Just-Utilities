import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/company.dart';
import '../../../models/projects/payment.dart';
import '../../../models/projects/projects_math.dart';
import '../../../providers/projects/project_actions.dart';
import '../../../providers/shared/formats_providers.dart';
import '../../../utils/formatting.dart';
import 'confirm_dialog.dart';
import 'hours_list.dart';

/// Asks, then deletes [status]'s company with its projects, their hours and
/// its payments; true when it did. Once the user agrees, [leave] goes away
/// from the company's pages first.
Future<bool> deleteCompany(
  BuildContext context,
  WidgetRef ref,
  CompanyStatus status, {
  VoidCallback? leave,
}) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(projectActionsProvider);
  final lines = status.projects.fold(
    0,
    (sum, project) => sum + project.entries.length,
  );
  final parts = [
    if (status.projects.isNotEmpty)
      formats.count(status.projects.length, 'project', 'projects'),
    if (lines > 0) formats.count(lines, 'line of hours', 'lines of hours'),
    if (status.payments.isNotEmpty)
      formats.count(status.payments.length, 'payment', 'payments'),
  ];
  final confirmed = await confirmDelete(
    context,
    title: 'Delete ${status.company.name}?',
    message: parts.isEmpty
        ? 'It has no projects or payments.'
        : 'This deletes its ${joinWithAnd(parts)} from this device. It '
              "can't be undone.",
  );
  if (confirmed) {
    leave?.call();
    await actions.deleteCompany(status.company);
  }
  return confirmed;
}

/// Asks, then deletes [status]'s project with its hours; true when it did.
/// Once the user agrees, [leave] goes away from the project's page first.
Future<bool> deleteProject(
  BuildContext context,
  WidgetRef ref,
  ProjectStatus status,
  Company company, {
  VoidCallback? leave,
}) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(projectActionsProvider);
  final lines = status.entries.length;
  final refill = status.paid > 0
      ? " ${company.name}'s payments then fill its other projects."
      : '';
  final confirmed = await confirmDelete(
    context,
    title: 'Delete ${status.project.name}?',
    message: lines == 0
        ? 'It has no hours.$refill'
        : 'This deletes its '
              '${formats.count(lines, 'line of hours', 'lines of hours')}.'
              '$refill',
  );
  if (confirmed) {
    leave?.call();
    await actions.deleteProject(status.project);
  }
  return confirmed;
}

/// Asks, then deletes [line]; true when it did.
Future<bool> deleteHours(
  BuildContext context,
  WidgetRef ref,
  HoursLine line,
  String currency,
) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(projectActionsProvider);
  final entry = line.entry;
  final confirmed = await confirmDelete(
    context,
    title: 'Delete these hours?',
    message: [
      formats.date(entry.date),
      if (entry.task.isNotEmpty) entry.task,
      formats.hours(entry.hours),
      if (line.cost case final cost?) formats.amount(cost, currency),
    ].join(' · '),
  );
  if (confirmed) await actions.deleteHours(entry);
  return confirmed;
}

/// The projects [payment] is for, as its row and its delete question name
/// them: "App" when one gets it all, else each with its part, and what has
/// no project ("App €300 · €100 oldest first"). Null when it's for no
/// project. A no-break space keeps an amount on its project's line.
String? paymentProjects(
  Payment payment,
  CompanyStatus status,
  Formats formats,
) {
  final code = status.company.currency.code;
  final parts = [
    for (final part in payment.projects)
      if (status.project(part.projectId)?.project.name case final name?)
        (name, part.amount),
  ];
  if (parts.isEmpty) return null;
  final rest = payment.amount - parts.fold(0.0, (sum, part) => sum + part.$2);
  final hasRest = rest >= 0.005;
  if (parts.length == 1 && !hasRest) return parts.single.$1;
  return [
    for (final (name, amount) in parts)
      '$name\u00A0${formats.amount(amount, code)}',
    if (hasRest) '${formats.amount(rest, code)} oldest first',
  ].join(' · ');
}

/// Asks, then deletes [payment] of [status]'s company; true when it did.
Future<bool> deletePayment(
  BuildContext context,
  WidgetRef ref,
  Payment payment,
  CompanyStatus status,
) async {
  final formats = ref.read(formatsProvider);
  final actions = ref.read(projectActionsProvider);
  final confirmed = await confirmDelete(
    context,
    title: 'Delete this payment?',
    message: [
      formats.date(payment.date),
      formats.amount(payment.amount, status.company.currency.code),
      ?paymentProjects(payment, status, formats),
    ].join(' · '),
  );
  if (confirmed) await actions.deletePayment(payment);
  return confirmed;
}

/// [status]'s lines of hours as lists show them.
List<HoursLine> hoursLines(Iterable<ProjectStatus> projects) => [
  for (final status in projects)
    for (final entry in status.entries)
      HoursLine(
        entry: entry,
        project: status.project,
        cost: status.costOf(entry),
      ),
];

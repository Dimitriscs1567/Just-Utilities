import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/projects/company_money.dart';
import '../../../models/projects/payment.dart';
import '../../../models/projects/projects_math.dart';
import '../../../providers/projects/project_actions.dart';
import '../../../providers/projects/projects_providers.dart';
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

/// Asks, then deletes [status]'s project with its hours and what was paid
/// for it; true when it did. Once the user agrees, [leave] goes away from
/// the project's page first.
Future<bool> deleteProject(
  BuildContext context,
  WidgetRef ref,
  ProjectStatus status,
  CompanyStatus company, {
  VoidCallback? leave,
}) async {
  final actions = ref.read(projectActionsProvider);
  final confirmed = await confirmDelete(
    context,
    title: 'Delete ${status.project.name}?',
    message: _deletes(
      status,
      company,
      ref.read(formatsProvider),
      ref.read(companyMoneyProvider(company.company.currency)),
    ),
  );
  if (confirmed) {
    leave?.call();
    await actions.deleteProject(status.project);
  }
  return confirmed;
}

/// What goes with [status]'s project when it's deleted: its hours, the
/// payments that are all for it, and its part of the ones it shares.
String _deletes(
  ProjectStatus status,
  CompanyStatus company,
  Formats formats,
  CompanyMoney money,
) {
  final id = status.project.id!;
  final lines = status.entries.length;
  final own = <Payment>[];
  final shared = <Payment>[];
  for (final payment in company.paymentsOf(id)) {
    (payment.projects.length > 1 ? shared : own).add(payment);
  }
  if (lines == 0 && own.isEmpty && shared.isEmpty) {
    return 'It has no hours or payments.';
  }

  String payments(List<Payment> list) =>
      formats.count(list.length, 'payment', 'payments');
  final whole = [
    if (lines > 0) formats.count(lines, 'line of hours', 'lines of hours'),
    if (own.isNotEmpty)
      '${payments(own)}, '
          '${money.amount(own.fold(0, (sum, payment) => sum + payment.amount))}',
  ];
  final part = money.amount(
    shared.fold(0, (sum, payment) => sum + payment.partOf(id)),
  );
  final ofShared = switch (shared) {
    [final payment] =>
      'of the payment of ${formats.date(payment.date)}, which becomes '
          '${money.amount(payment.amount - payment.partOf(id))}',
    _ => 'of ${payments(shared)} it shares with other projects',
  };
  return [
    if (own.isEmpty && shared.isNotEmpty)
      'This deletes '
          '${[for (final item in whole) 'its $item', 'its $part $ofShared'].join(' and ')}.'
    else ...[
      'This deletes its ${joinWithAnd(whole)}.',
      if (shared.isNotEmpty) 'It also takes its $part out $ofShared.',
    ],
    "It can't be undone.",
  ].join(' ');
}

/// Asks, naming what [line] costs as its row does ([money]), then deletes
/// it; true when it did.
Future<bool> deleteHours(
  BuildContext context,
  WidgetRef ref,
  HoursLine line,
  CompanyMoney money,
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
      if (line.cost case final cost?) money.amount(cost),
    ].join(' · '),
  );
  if (confirmed) await actions.deleteHours(entry);
  return confirmed;
}

/// The projects [payment] belongs to, as its row and its delete question
/// name them: "App" when it's all for one, else each with its part ("App
/// €300 · Support €100"). A no-break space keeps an amount on its
/// project's line. One that waits for its company's first project says so.
String paymentProjects(
  Payment payment,
  CompanyStatus status,
  CompanyMoney money,
) {
  final parts = [
    for (final part in payment.projects)
      if (status.project(part.projectId)?.project.name case final name?)
        (name, part.amount),
  ];
  final waiting = payment.waiting;
  if (parts.isEmpty) return 'No project yet';
  if (parts.length == 1 && waiting == 0) return parts.single.$1;
  return [
    for (final (name, amount) in parts) '$name\u00A0${money.amount(amount)}',
    if (waiting > 0) '${money.amount(waiting)} without a project yet',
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
  final money = ref.read(companyMoneyProvider(status.company.currency));
  final actions = ref.read(projectActionsProvider);
  final confirmed = await confirmDelete(
    context,
    title: 'Delete this payment?',
    message: [
      formats.date(payment.date),
      money.amount(payment.amount),
      paymentProjects(payment, status, money),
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

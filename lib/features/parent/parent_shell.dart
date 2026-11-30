import 'package:flutter/material.dart';

import '../../src/models/models.dart';
import '../../src/ui/kit.dart';
import '../../src/ui/theme.dart';
import '../common/common_screens.dart';
import '../common/emergency_screen.dart';
import '../common/task_detail.dart';
import '../customer/request_screens.dart';

/// Elderly-first: large text, big targets, one primary action per screen.
class ParentShell extends StatelessWidget {
  const ParentShell({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<double>(
      valueListenable: app.textScale,
      builder: (c, scale, _) {
        final mq = MediaQuery.of(c);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1.0) * 1.2 * scale)),
          child: const _ParentHome(),
        );
      },
    );
  }
}

class _ParentHome extends StatelessWidget {
  const _ParentHome();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(context.app.account?.fullName ?? ''),
          actions: [
            IconButton(
              tooltip: 'Text size',
              icon: const Icon(Icons.text_increase),
              onPressed: () {
                final t = context.app.textScale;
                t.value = t.value >= 1.3 ? 1.0 : t.value + 0.15;
              },
            ),
            IconButton(
              tooltip: 'Log out',
              icon: const Icon(Icons.logout),
              onPressed: () async {
                if (await confirm(context, 'Log out?')) context.app.logout();
              },
            ),
          ],
        ),
        body: AsyncView<List<Object>>(
          load: () async {
            final parents = (await context.app.families.parents()).items;
            final tasks = await context.app.tasks.list(active: true);
            return [parents, tasks.items];
          },
          builder: (c, d, reload) {
            final parents = d[0] as List<Parent>;
            final tasks = d[1] as List<Task>;
            final me = parents.isEmpty ? null : parents.first;
            return Pad(children: [
              if (tasks.isNotEmpty)
                _Tile(
                  icon: Icons.event_available,
                  label: tasks.first.title,
                  sub: fmtDate(tasks.first.scheduledAt),
                  filled: true,
                  onTap: () async {
                    await c.push(TaskDetailScreen(taskId: tasks.first.id));
                    reload();
                  },
                ),
              _Tile(
                icon: Icons.add_circle_outline,
                label: 'Ask for help',
                onTap: () {
                  if (me != null && me.canRequest) {
                    c.push(NewRequestScreen(parentId: me.id));
                  } else {
                    showDialog(
                      context: c,
                      builder: (ctx) => AlertDialog(
                        content: const Text('Ask your family to arrange this.', style: TextStyle(fontSize: 20)),
                        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
                      ),
                    );
                  }
                },
              ),
              if (tasks.length > 1)
                for (final t in tasks.skip(1))
                  _Tile(
                    icon: Icons.person_outline,
                    label: t.title,
                    sub: fmtDate(t.scheduledAt),
                    onTap: () => c.push(TaskDetailScreen(taskId: t.id)),
                  ),
              _Tile(icon: Icons.history, label: 'History', onTap: () => c.push(const _History())),
              _Tile(
                icon: Icons.emergency_outlined,
                label: 'Emergency',
                danger: true,
                onTap: () => c.push(EmergencyScreen(parentId: me?.id)),
              ),
              _Tile(icon: Icons.support_agent, label: 'Support', onTap: () => c.push(const SupportScreen())),
            ]);
          },
        ),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.onTap, this.sub, this.filled = false, this.danger = false});
  final IconData icon;
  final String label;
  final String? sub;
  final VoidCallback onTap;
  final bool filled, danger;
  @override
  Widget build(BuildContext context) {
    final bg = filled ? C.primary : (danger ? const Color(0xFFFBE9E7) : C.rose);
    final fg = filled ? Colors.white : (danger ? C.danger : C.primaryDark);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(children: [
              Icon(icon, size: 34, color: fg),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: fg)),
                  if (sub != null && sub!.isNotEmpty)
                    Text(sub!, style: TextStyle(fontSize: 16, color: fg.withValues(alpha: 0.85))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('History')),
        body: AsyncView(
          load: () => context.app.tasks.list(),
          builder: (c, page, _) => Pad(children: [
            if (page.items.isEmpty) const Empty('Nothing yet'),
            for (final t in page.items)
              Row2(
                title: t.title,
                subtitle: fmtDate(t.scheduledAt),
                trailing: StatusChip(t.status),
                onTap: () => c.push(TaskDetailScreen(taskId: t.id)),
              ),
          ]),
        ),
      );
}

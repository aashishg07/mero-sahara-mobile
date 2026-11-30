import 'package:flutter/material.dart';

import '../../src/ui/kit.dart';
import '../common/common_screens.dart';
import '../common/task_detail.dart';
import 'billing_screens.dart';
import 'family_screens.dart';
import 'request_screens.dart';

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});
  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _i, children: [
          const _Home(),
          const ParentsTab(),
          const RequestsTab(),
          const NotificationsTab(),
          _Profile(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: (v) => setState(() => _i = v),
          destinations: [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Parents'),
            NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Requests'),
            alertsDestination(context),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      );
}

class _Home extends StatelessWidget {
  const _Home();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mero Sahara')),
        body: AsyncView(
          load: () => context.app.tasks.list(active: true),
          builder: (c, page, reload) => Pad(children: [
            FilledButton(
                onPressed: () => c.push(const NewRequestScreen()),
                child: const Text('Request help')),
            const SectionTitle('Active'),
            if (page.items.isEmpty) const Empty('No active tasks'),
            for (final t in page.items)
              Row2(
                title: t.title,
                subtitle: [t.parentName, fmtDate(t.scheduledAt)]
                    .where((e) => e != null && e.isNotEmpty)
                    .join(' · '),
                trailing: StatusChip(t.status),
                onTap: () async {
                  await c.push(TaskDetailScreen(taskId: t.id));
                  reload();
                },
              ),
          ]),
        ),
      );
}

class _Profile extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ProfileTab(extra: [
        const SectionTitle('More'),
        Row2(title: 'Invoices', onTap: () => context.push(const InvoicesScreen())),
        Row2(title: 'Families', onTap: () => context.push(const _Families())),
        Row2(title: 'Support', onTap: () => context.push(const SupportScreen())),
      ]);
}

class _Families extends StatelessWidget {
  const _Families();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Families')),
        body: AsyncView(
          load: context.app.families.families,
          builder: (c, fams, _) => Pad(children: [
            for (final f in fams)
              Row2(title: f.name, onTap: () => c.push(FamilyScreen(family: f))),
          ]),
        ),
      );
}

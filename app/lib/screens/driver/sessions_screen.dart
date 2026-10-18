import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/sessions_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/session_card.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    // Re-fetch every 30 seconds so statuses change (Scheduled -> Active -> Expired) on their own
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) context.read<SessionsProvider>().load(silent: true);
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SessionsProvider>(
      builder: (context, p, _) {
        if (p.loading && p.sessions.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (p.error != null && p.sessions.isEmpty) {
          return ErrorView(message: p.error!, onRetry: () => p.load());
        }
        final items = p.sorted;
        return RefreshIndicator(
          onRefresh: () => p.load(silent: true),
          child: items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    Icon(Icons.local_parking, size: 64),
                    SizedBox(height: 12),
                    Text('No parking sessions yet.\nTap "Schedule parking" to start.',
                        textAlign: TextAlign.center),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: items.length,
                  itemBuilder: (_, i) => SessionCard(key: ValueKey(items[i].id), session: items[i]),
                ),
        );
      },
    );
  }
}
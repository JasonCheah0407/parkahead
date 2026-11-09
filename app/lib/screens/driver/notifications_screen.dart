import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/error_view.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  IconData _icon(String type) {
    switch (type) {
      case 'session_started':
        return Icons.play_circle_outline;
      case 'session_expiring':
        return Icons.hourglass_bottom;
      case 'session_expired':
        return Icons.timer_off_outlined;
      case 'summons':
        return Icons.gavel;
      case 'weather':
      case 'weather_alert':
        return Icons.thunderstorm_outlined;
      default:
        return Icons.notifications_none;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationsProvider>(
      builder: (context, p, _) {
        if (p.loading && p.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (p.error != null && p.items.isEmpty) {
          return ErrorView(message: p.error!, onRetry: () => p.load());
        }

        return RefreshIndicator(
          onRefresh: () => p.load(silent: true),
          child: p.items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    Icon(Icons.notifications_none, size: 64),
                    SizedBox(height: 12),
                    Text('No notifications yet.', textAlign: TextAlign.center),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: p.items.length + 1,
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: p.unreadCount > 0 ? p.markAllRead : null,
                          icon: const Icon(Icons.done_all),
                          label: const Text('Mark all as read'),
                        ),
                      );
                    }
                    final n = p.items[i - 1];
                    return ListTile(
                      leading: CircleAvatar(child: Icon(_icon(n.type))),
                      title: Text(
                        n.title,
                        style: TextStyle(
                            fontWeight: n.isRead ? FontWeight.normal : FontWeight.bold),
                      ),
                      subtitle: Text('${n.body}\n${fmtDateTime(n.createdAt)}'),
                      isThreeLine: true,
                      trailing: n.isRead
                          ? null
                          : Icon(Icons.circle,
                              size: 10, color: Theme.of(context).colorScheme.primary),
                      onTap: () => p.markRead(n),
                    );
                  },
                ),
        );
      },
    );
  }
}
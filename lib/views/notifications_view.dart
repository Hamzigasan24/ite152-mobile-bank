import 'package:flutter/material.dart';

import '../controllers/account_controller.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';

class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key, required this.controller});

  final AccountController controller;

  @override
  Widget build(BuildContext context) {
    final text = AppStrings.of(context).text;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final notifications = controller.notifications;
        return Scaffold(
          appBar: AppBar(
            title: Text(text('Notifications')),
            actions: [
              TextButton(
                onPressed: controller.unreadNotificationCount == 0
                    ? null
                    : controller.markAllNotificationsRead,
                child: Text(text('Mark all read')),
              ),
            ],
          ),
          body: notifications.isEmpty
              ? Center(
                  child: Text(
                    text('No notifications yet.'),
                    style: const TextStyle(color: AppTheme.muted),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: controller.loadNotifications,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: notifications.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final notification = notifications[i];
                      final unread = notification['is_read'] != true;
                      final id = notification['id'];
                      return ListTile(
                        title: Text(
                          notification['title']?.toString() ?? '',
                          style: TextStyle(
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(notification['body']?.toString() ?? ''),
                        trailing: unread && id is int
                            ? IconButton(
                                tooltip: text('Mark as read'),
                                icon: const Icon(
                                  Icons.mark_email_read_outlined,
                                ),
                                onPressed: () =>
                                    controller.markNotificationRead(id),
                              )
                            : null,
                      );
                    },
                  ),
                ),
        );
      },
    );
  }
}

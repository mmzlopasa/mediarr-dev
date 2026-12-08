import '../motion.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/session.dart';
import '../services/settings.dart';
import '../scene/scene.dart';
import '../theme.dart';
import 'profile_screen.dart';
import 'account_sheet.dart';
import 'notifications.dart';
import 'upload_screen.dart';
import '../l10n/l10n.dart';

/// The top of every main screen: its title large in the serif, a quiet line under it when there is
/// one, its own action when it has one, notifications and the account in the screen's colour.
/// Uploading lives in the bar's +.
class AppHeader extends ConsumerWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.subtitle,
    this.bell = true,
    this.actions = const [],
  });

  /// Round buttons of the screen's own, before notifications and the account.
  final List<Widget> actions;

  final String title;
  final String? actionLabel;

  /// What the action button does here; without it there is no button.
  final VoidCallback? onAction;

  /// A quiet line under the title: live counts, or a skeleton while they load.
  final Widget? subtitle;

  /// Whether the notifications have a button here.
  final bool bell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider).value;
    final readOnly = ref.watch(settingsProvider).readOnly;
    final actionLabel = this.actionLabel ?? l.appHeaderNew;
    final scene = SceneAccent.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TitleRise(
                  key: ValueKey(title),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, maxLines: 1, style: sceneSerif(50)),
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: DefaultTextStyle.merge(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter Tight',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Palette.haze,
                      ),
                      child: subtitle!,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!readOnly && onAction != null) ...[
                  Tooltip(
                    message: l.appHeaderAdd,
                    child: Semantics(
                      button: true,
                      label: actionLabel,
                      excludeSemantics: true,
                      child: GestureDetector(
                        onTap: onAction,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
                          decoration: BoxDecoration(
                            color: scene.accent,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add, size: 19, color: scene.deep),
                              const SizedBox(width: 4),
                              Text(
                                actionLabel,
                                style: TextStyle(
                                  fontFamily: 'Inter Tight',
                                  color: scene.deep,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                for (final action in actions) ...[
                  action,
                  const SizedBox(width: 10),
                ],
                if (bell) ...[
                  const NotificationBell(),
                  const SizedBox(width: 10),
                ],
                Tooltip(
                  message: l.appHeaderAccount,
                  child: GestureDetector(
                    onTap: () => showAccountSheet(context),
                    child: SizedBox.square(
                      dimension: 44,
                      child: session == null
                          ? const SizedBox()
                          : PersonAvatar(
                              session: session,
                              user: session.user,
                              size: 44,
                              color: scene.accent,
                              ink: scene.deep,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class UploadPage extends StatelessWidget {
  const UploadPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(l.appHeaderBackupAndUpload)),
    body: const UploadScreen(),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediarr_api/api.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'admin/admin_screen.dart';
import '../brand.dart';
import '../services/backup.dart';
import '../services/home_widget.dart';
import '../services/session.dart';
import '../services/settings.dart';
import '../scene/scene.dart';
import '../services/language.dart';
import '../theme.dart';
import 'app_header.dart';
import '../timeline/layout.dart';
import 'backup_screen.dart';
import 'devices_screen.dart';
import 'free_space_screen.dart';
import 'exports_screen.dart';
import 'imports_screen.dart';
import 'profile_screen.dart';
import 'qr_sign_in.dart';
import 'organize_screens.dart';
import 'settings_screen.dart';
import 'storage_template_screen.dart';
import '../l10n/l10n.dart';

/// The account as a tall sheet over the app, on the quiet scene of the brand's colours.
Future<void> showAccountSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (_) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: Stack(
          children: [
            Positioned.fill(child: QuietBackdrop(light: Palette.light)),
            const AccountSheet(),
          ],
        ),
      ),
    );

/// Who is signed in, the server's disk and versions, and the ways further.
class AccountSheet extends ConsumerStatefulWidget {
  const AccountSheet({super.key});

  @override
  ConsumerState<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends ConsumerState<AccountSheet> {
  ServerStatus? _status;
  String? _serverName;
  AccountStats? _stats;
  AssetList? _problems;
  String? _appVersion;
  bool _online = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(
          () => _appVersion = l.accountSheetVersionBuild(
            info.version,
            info.buildNumber,
          ),
        );
      }
    } on MissingPluginException {
      // Only in tests.
    }
    final session = ref.read(sessionProvider).value;
    if (session == null) return;
    try {
      final stats = await session.api.getMyStats();
      if (mounted) setState(() => _stats = stats);
    } on ApiException {
      // The line about the library waits; the rest still shows.
    }
    try {
      // Files the server could not read, told here rather than over the photos.
      final problems = await session.api.listAssets(
        limit: 200,
        status: 'failed',
      );
      if (mounted) setState(() => _problems = problems);
    } on ApiException {
      // Nothing to tell.
    }
    try {
      final methods = await session.api.getAuthMethods();
      if (mounted) setState(() => _serverName = methods?.serverName);
    } on ApiException {
      // The name is only shown when it is known.
    }
    try {
      final status = await session.api.getServerStatus();
      if (mounted) {
        setState(() {
          _status = status;
          _online = true;
        });
      }
    } on ApiException {
      if (mounted) setState(() => _online = false);
    }
  }

  void _push(Widget screen) {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _signOut(Session session) async {
    final navigator = Navigator.of(context);
    // Otherwise the device would keep uploading after signing out.
    final backup = ref.read(backupProvider);
    final notifier = ref.read(sessionProvider.notifier);
    try {
      await backup.disable(session);
    } on MissingPluginException {
      // No native engine on this platform.
    }
    // The widget's server and read-only key would otherwise stay on the phone, and stay valid.
    await HomeWidgetService().forget(session);
    await forgetVaultPin();
    navigator.pop();
    await notifier.signOut();
  }

  Widget _link(String label, String url) => TextButton(
    onPressed: () =>
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    child: Text(label, style: TextStyle(color: Palette.haze)),
  );

  Future<void> _chooseTheme() async {
    final settings = ref.read(settingsProvider);
    final chosen = await showDialog<AppTheme>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l.accountSheetAppearance),
        children: [
          for (final (theme, label) in [
            (AppTheme.dark, l.accountSheetDark),
            (AppTheme.light, l.accountSheetLight),
            (AppTheme.system, l.accountSheetSystem),
          ])
            ListTile(
              title: Text(label),
              trailing: settings.theme == theme
                  ? Icon(Icons.check, color: Palette.gold)
                  : null,
              onTap: () => Navigator.pop(context, theme),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    await ref
        .read(settingsProvider.notifier)
        .change(ref.read(settingsProvider).copyWith(theme: chosen));
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    if (session == null) return const SizedBox.shrink();
    final settings = ref.watch(settingsProvider);
    final language = ref.watch(languageProvider);
    final scene = SceneAccent.of(context);
    final status = _status;
    final total = status?.diskTotalBytes ?? 0;
    final used = status?.diskUsedBytes ?? 0;
    final stats = _stats;
    final quiet = TextStyle(
      fontFamily: 'Inter Tight',
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: Palette.haze,
    );
    final themeName = switch (settings.theme) {
      AppTheme.dark => l.accountSheetDark,
      AppTheme.light => l.accountSheetLight,
      AppTheme.system => l.accountSheetSystem,
    };
    final failed = _problems?.failed ?? 0;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        0,
        10,
        0,
        24 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      children: [
        Center(
          child: Container(
            width: 38,
            height: 5,
            decoration: BoxDecoration(
              color: Palette.line2,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 14, 0),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(l.appHeaderAccount, style: sceneSerif(50)),
                ),
              ),
              GlassCircle(
                tooltip: l.accountSheetClose,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        // Who is signed in, the library in one line, and the server's disk.
        GlassCard(
          radius: 28,
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: l.accountSheetEditProfile,
                child: GestureDetector(
                  onTap: () => _push(const ProfileScreen()),
                  child: PersonAvatar(
                    session: session,
                    user: session.user,
                    size: 60,
                    color: scene.accent,
                    ink: scene.deep,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sceneSerif(25),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      session.user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: quiet,
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: total > 0 ? used / total : 0,
                        color: scene.accent,
                        backgroundColor: Palette.light
                            ? const Color(0x1A28181A)
                            : const Color(0x24FFFFFF),
                        minHeight: 5,
                      ),
                    ),
                    const SizedBox(height: 7),
                    if (stats == null)
                      const SkeletonLine(widthFactor: 0.8)
                    else
                      Text(
                        '${l.accountSheetPhotosAndVideos('${stats.photos + stats.videos}')} · ${l.accountSheetUsed(formatBytes(stats.bytes))}',
                        style: quiet.copyWith(fontSize: 12),
                      ),
                    Text(
                      status == null
                          ? (_online
                                ? l.accountSheetLoading
                                : l.accountSheetServerNoAnswer)
                          : '${l.accountSheetServerDisk}: ${l.accountSheetDiskUsed(formatBytes(used), formatBytes(total))}',
                      style: quiet.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (failed > 0) ...[
          const SizedBox(height: 16),
          SceneGroup(
            children: [
              SceneRow(
                icon: Icons.error_outline,
                label: l.accountSheetFilesFailed(failed),
                danger: true,
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (context) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final asset in _problems!.items)
                          ListTile(
                            title: Text(
                              asset.originalName,
                              style: monoData(13),
                            ),
                            subtitle: Text(asset.error ?? ''),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
        SceneGroup(
          title: l.settingsScreenThisPhone,
          children: [
            SceneRow(
              icon: Icons.cloud_done_outlined,
              label: l.settingsScreenBackup,
              onTap: () => _push(const UploadPage()),
            ),
            SceneRow(
              icon: Icons.lock_outline,
              label: l.appLockTitle,
              value: settings.appLock ? l.accountSheetOn : l.accountSheetOff,
              onTap: () => _push(const AppLockSettings()),
            ),
            SceneRow(
              icon: Icons.contrast,
              label: l.accountSheetAppearance,
              value: themeName,
              onTap: _chooseTheme,
            ),
            SceneRow(
              icon: Icons.language,
              label: l.languageTitle,
              value: appLanguages[language],
              onTap: () => _push(const LanguageSettings()),
            ),
            SceneRow(
              icon: Icons.cleaning_services_outlined,
              label: l.accountSheetFreeUpSpace,
              onTap: () => _push(const FreeSpaceScreen()),
            ),
            SceneRow(
              icon: Icons.settings_outlined,
              label: l.accountSheetSettings,
              onTap: () => _push(const SettingsScreen()),
            ),
          ],
        ),
        SceneGroup(
          title: l.accountSheetProfile,
          children: [
            SceneRow(
              icon: Icons.person_outline,
              label: l.accountSheetProfile,
              onTap: () => _push(const ProfileScreen()),
            ),
            SceneRow(
              icon: Icons.qr_code_2,
              label: l.accountSheetSignInOnAnotherDevice,
              onTap: () => _push(const ShowSignInCodeScreen()),
            ),
            SceneRow(
              icon: Icons.phone_iphone,
              label: l.accountSheetBackupDevices,
              onTap: () => _push(const BackupDevicesScreen()),
            ),
            SceneRow(
              icon: Icons.download_outlined,
              label: l.accountSheetImport,
              onTap: () => _push(const ImportsScreen()),
            ),
            SceneRow(
              icon: Icons.ios_share,
              label: l.accountSheetExport,
              onTap: () => _push(const ExportsScreen()),
            ),
          ],
        ),
        SceneGroup(
          title: l.accountSheetServer,
          children: [
            if (session.user.isAdmin) ...[
              SceneRow(
                icon: Icons.dns_outlined,
                label: l.accountSheetAdministration,
                onTap: () => _push(const AdminScreen()),
              ),
              SceneRow(
                icon: Icons.backup_outlined,
                label: l.accountSheetBackup,
                onTap: () => _push(const BackupScreen()),
              ),
              SceneRow(
                icon: Icons.devices_other_outlined,
                label: l.accountSheetAllBackupDevices,
                onTap: () => _push(const BackupDevicesScreen(all: true)),
              ),
              SceneRow(
                icon: Icons.drive_file_move_outline,
                label: l.accountSheetStorageTemplate,
                onTap: () => _push(const StorageTemplateScreen()),
              ),
            ],
            if (_appVersion != null)
              SceneRow(
                icon: Icons.smartphone,
                label: l.accountSheetAppVersion,
                value: _appVersion,
              ),
            SceneRow(
              icon: Icons.info_outline,
              label: l.accountSheetServerVersion,
              value: status?.version ?? (_online ? null : '—'),
              trailing: status == null && _online
                  ? const SizedBox(width: 64, child: SkeletonLine())
                  : null,
            ),
            if (status?.updateAvailable == true)
              SceneRow(
                icon: Icons.new_releases_outlined,
                label: l.accountSheetNewVersion,
                value: l.accountSheetIsAvailable('${status?.latestVersion}'),
              ),
            if (_serverName != null && _serverName != 'Mediarr')
              SceneRow(
                icon: Icons.dns_outlined,
                label: l.accountSheetServer,
                value: _serverName,
              ),
            SceneRow(
              icon: Icons.link,
              label: l.accountSheetServerAddress,
              value: session.serverUrl,
            ),
            SceneRow(
              icon: Icons.logout,
              label: l.accountSheetSignOut,
              danger: true,
              chevron: false,
              onTap: () => _signOut(session),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Center(child: BrandLogo(size: 16)),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            _link(l.accountSheetDocumentation, 'https://docs.mediarr.app'),
            _link('GitHub', 'https://github.com/mediarr-app/mediarr'),
            TextButton(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Mediarr',
                applicationIcon: const BrandMark(size: 40),
              ),
              child: Text(
                l.accountSheetLicenses,
                style: TextStyle(color: Palette.haze),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

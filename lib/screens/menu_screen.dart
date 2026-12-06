import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:zitface_mobile/widget/glass_card.dart';
import '../widget/unavailable_feature.dart';
import '../widget/profile_avatar.dart';
import '../services/profile_identity.dart';
import '../theme/app_theme.dart';
import '../services/zitface_backend.dart';
import 'groups_screen.dart';
import 'market_screen.dart';
import 'profile_screen.dart';
import 'account_settings_screen.dart';
import 'legal_information_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({
    super.key,
    this.onNavigate,
    this.profile,
    this.onProfileChanged,
  });

  final ValueChanged<int>? onNavigate;
  final ValueListenable<ProfileIdentity>? profile;
  final ValueChanged<ProfileIdentity>? onProfileChanged;

  void _openSection(BuildContext context, int index, Widget fallback) {
    if (onNavigate != null) {
      Navigator.pop(context);
      onNavigate!(index);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => fallback),
      );
    }
  }

  void _unavailable(BuildContext context, String feature) {
    showUnavailableFeature(context, feature);
  }

  Future<void> _reportProblem(BuildContext context) async {
    if (!ZitfaceBackend.isConfigured ||
        ZitfaceBackend.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in to a connected account to submit a report.'),
        ),
      );
      return;
    }
    final detailsController = TextEditingController();
    final handleController = TextEditingController();
    String category = 'Harassment or abuse';
    final report = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Report a safety concern'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(
                    value: 'Harassment or abuse',
                    child: Text('Harassment or abuse'),
                  ),
                  DropdownMenuItem(
                    value: 'Hateful or unsafe content',
                    child: Text('Hateful or unsafe content'),
                  ),
                  DropdownMenuItem(
                    value: 'Spam or fraud',
                    child: Text('Spam or fraud'),
                  ),
                  DropdownMenuItem(
                    value: 'Privacy or identity',
                    child: Text('Privacy or identity'),
                  ),
                  DropdownMenuItem(
                    value: 'Copyright or rights',
                    child: Text('Copyright or rights'),
                  ),
                  DropdownMenuItem(
                    value: 'Technical or account problem',
                    child: Text('Technical or account problem'),
                  ),
                ],
                onChanged: (value) => category = value ?? category,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: handleController,
                decoration: const InputDecoration(
                  labelText: 'Member handle (optional)',
                  hintText: '@handle',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: detailsController,
                maxLines: 5,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'What happened?',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'category': category,
              'handle': handleController.text,
              'details': detailsController.text,
            }),
            child: const Text('Submit report'),
          ),
        ],
      ),
    );
    final details = detailsController.text;
    detailsController.dispose();
    handleController.dispose();
    if (report == null || !context.mounted) return;
    if (details.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Describe the issue in at least 10 characters.'),
        ),
      );
      return;
    }

    try {
      await ZitfaceBackend.submitSafetyReport(
        category: report['category']!,
        targetHandle: report['handle'] ?? '',
        details: report['details'] ?? '',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Report submitted. The operator will review it as soon as possible.',
          ),
        ),
      );
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not submit report: $error')),
        );
      }
    }
  }

  Future<void> _manageBlock(BuildContext context) async {
    if (!ZitfaceBackend.isConfigured ||
        ZitfaceBackend.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in to a connected account to manage blocks.'),
        ),
      );
      return;
    }
    final handleController = TextEditingController();
    bool blocked = true;
    final result = await showDialog<Map<String, Object>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Block or unblock a member'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Blocking hides the member, their content, and conversation. '
              'Either person can still report previous conduct.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: handleController,
              decoration: const InputDecoration(
                labelText: 'Exact member handle',
                hintText: '@handle',
              ),
            ),
            DropdownButtonFormField<bool>(
              initialValue: blocked,
              items: const [
                DropdownMenuItem(value: true, child: Text('Block member')),
                DropdownMenuItem(value: false, child: Text('Unblock member')),
              ],
              onChanged: (value) => blocked = value ?? true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'handle': handleController.text,
              'blocked': blocked,
            }),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    handleController.dispose();
    if (result == null || !context.mounted) return;
    final handle = (result['handle'] as String).trim();
    if (handle.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a member handle.')));
      return;
    }
    final shouldBlock = result['blocked'] as bool;
    try {
      await ZitfaceBackend.setMemberBlocked(
        handle: handle,
        blocked: shouldBlock,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(shouldBlock ? 'Member blocked.' : 'Member unblocked.'),
        ),
      );
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update block: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),

              // Title Header
              Text(
                'Menu',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 16),

              // Profile Card Header Shortcut
              InkWell(
                onTap: () => _openSection(context, 6, const ProfileScreen()),
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  borderRadius: 16,
                  child: Row(
                    children: [
                      ProfileAvatar(
                        radius: 22,
                        name: profile?.value.name ?? '',
                        avatarUrl: profile?.value.avatarUrl ?? '',
                        photoData: profile?.value.photoData ?? '',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile?.value.name.isNotEmpty == true
                                  ? profile!.value.name
                                  : 'Your profile',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'See your profile',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 14,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // All Shortcuts Grid
              Text(
                'All Shortcuts',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.2,
                children: [
                  _buildShortcutCard(
                    context,
                    Icons.groups_outlined,
                    'Groups',
                    'CBU Hubs',
                    () => _openSection(context, 3, const GroupsScreen()),
                  ),
                  _buildShortcutCard(
                    context,
                    Icons.storefront_outlined,
                    'Marketplace',
                    'Campus Buy/Sell',
                    () => _openSection(context, 4, const MarketplaceScreen()),
                  ),
                  _buildShortcutCard(
                    context,
                    Icons.bookmark_outline,
                    'Saved',
                    'Posts & Notes',
                    () => _unavailable(context, 'Saved items'),
                  ),
                  _buildShortcutCard(
                    context,
                    Icons.event_outlined,
                    'Campus Events',
                    'ICTA & Guild',
                    () => _unavailable(context, 'Campus events'),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Settings & Privacy Section
              _buildAccordionSection(
                context,
                icon: Icons.settings_outlined,
                title: 'Settings & Privacy',
                children: [
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: themeNotifier,
                    builder: (context, themeMode, _) => Column(
                      children: [
                        _buildAppearanceOption(
                          icon: Icons.light_mode_outlined,
                          title: 'Light mode',
                          selected: themeMode == ThemeMode.light,
                          context: context,
                          onTap: () => themeNotifier.value = ThemeMode.light,
                        ),
                        _buildAppearanceOption(
                          icon: Icons.dark_mode_outlined,
                          title: 'Dark mode',
                          selected: themeMode == ThemeMode.dark,
                          context: context,
                          onTap: () => themeNotifier.value = ThemeMode.dark,
                        ),
                      ],
                    ),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.lock_outline,
                    'Privacy Shortcuts',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => AccountSettingsScreen(
                          profile: profile?.value,
                          onProfileChanged: onProfileChanged,
                        ),
                      ),
                    ),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.language_outlined,
                    'Language',
                    subtitle: 'English (US)',
                    onTap: () => _unavailable(context, 'Language settings'),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Help & Support Section
              _buildAccordionSection(
                context,
                icon: Icons.help_outline_rounded,
                title: 'Help & Support',
                children: [
                  _buildMenuItem(
                    context,
                    Icons.help_center_outlined,
                    'Help Center',
                    onTap: () => _unavailable(context, 'Help center'),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.report_problem_outlined,
                    'Report a Problem',
                    onTap: () => _reportProblem(context),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.person_off_outlined,
                    'Block a Member',
                    onTap: () => _manageBlock(context),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.article_outlined,
                    'Terms & Policies',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const LegalInformationScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Log Out Button
              GestureDetector(
                onTap: () => _showLogoutDialog(context),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      'Log Out',
                      style: TextStyle(
                        color: AppColors.danger, // Muted warning red accent
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShortcutCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        borderRadius: 14,
        child: Row(
          children: [
            Icon(
              icon,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccordionSection(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 16,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
            collapsedIconColor: Theme.of(context).colorScheme.onSurfaceVariant,
            leading: Icon(icon, color: Theme.of(context).colorScheme.onSurface),
            title: Text(
              title,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context,
    IconData icon,
    String title, {
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(
        icon,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        size: 20,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 13,
        ),
      ),
      trailing: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            )
          : Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 16,
            ),
    );
  }

  Widget _buildAppearanceOption({
    required BuildContext context,
    required IconData icon,
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(
        icon,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        size: 20,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 13,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check_circle, color: AppColors.accent, size: 20)
          : Icon(
              Icons.circle_outlined,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.1),
            ),
          ),
          title: Text(
            'Log Out',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'Are you sure you want to log out of ZITFACE?',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);
                if (!ZitfaceBackend.isConfigured) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Sign-out is unavailable in local demo mode.',
                      ),
                    ),
                  );
                  return;
                }
                try {
                  await ZitfaceBackend.client.auth.signOut();
                } on Exception catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not log out: $error')),
                  );
                }
              },
              child: Text(
                'Log Out',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

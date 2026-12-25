import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/profile_photo_store.dart';
import '../utils/adaptive.dart';
import '../utils/friendly_error.dart';
import '../utils/privacy_policy.dart';
import 'login_screen.dart';

/// Whether [profile] (GET /profile) belongs to an account that never gave the
/// explicit consent to keep health data. A server without the consent field
/// yet (not updated) asks nothing.
bool needsHealthConsent(Map<String, dynamic> profile) =>
    profile.containsKey('health_data_consent_at') && profile['health_data_consent_at'] == null;

/// Asks once for the explicit consent to keep health data (GDPR Art. 9), for
/// accounts made before the sign-up form asked for it. It pops with true once
/// the answer is saved; without consent the person can only log out or
/// delete the account.
class HealthConsentScreen extends StatefulWidget {
  const HealthConsentScreen({super.key, this.userId, this.apiService});

  /// The account asked, so its photo on the phone goes if it is deleted.
  final Object? userId;

  /// For tests; the real [ApiService] otherwise.
  final ApiService? apiService;

  @override
  State<HealthConsentScreen> createState() => _HealthConsentScreenState();
}

class _HealthConsentScreenState extends State<HealthConsentScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  bool _busy = false;

  void _showError(String message) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: colorScheme.onError)),
        backgroundColor: colorScheme.error,
      ),
    );
  }

  Future<void> _agree() async {
    setState(() => _busy = true);
    try {
      await _api.giveHealthConsent();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _showError(AppLocalizations.of(context)!.healthConsentSaveFailed(friendlyError(e)));
      setState(() => _busy = false);
    }
  }

  void _toLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _logOut() async {
    setState(() => _busy = true);
    await _api.logout();
    if (mounted) _toLogin();
  }

  Future<void> _deleteAccount() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: Text(l10n.deleteAccount),
        content: Text(l10n.settingsDeleteAccountConfirm),
        actions: [
          AdaptiveDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          AdaptiveDialogAction(
            isDestructive: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.deleteAccount();
      final userId = widget.userId;
      if (userId != null) {
        try {
          await ProfilePhotoStore.remove(userId);
        } catch (_) {}
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsDeleteAccountSuccess)),
      );
      _toLogin();
    } catch (e) {
      if (!mounted) return;
      _showError(l10n.settingsCouldNotDelete(friendlyError(e)));
      setState(() => _busy = false);
    }
  }

  Future<void> _decline() async {
    final l10n = AppLocalizations.of(context)!;
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: Text(l10n.healthConsentDeclinedTitle),
        content: Text(l10n.healthConsentDeclinedBody),
        actions: [
          AdaptiveDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.healthConsentGoBack),
          ),
          AdaptiveDialogAction(
            onPressed: () => Navigator.of(context).pop('logout'),
            child: Text(l10n.profileLogOut),
          ),
          AdaptiveDialogAction(
            isDestructive: true,
            onPressed: () => Navigator.of(context).pop('delete'),
            child: Text(l10n.deleteAccount),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'logout') await _logOut();
    if (choice == 'delete') await _deleteAccount();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return PopScope(
      // An answer is needed: back would only bring the question again.
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.health_and_safety_outlined, size: 56, color: colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  l10n.healthConsentTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.healthConsentBody,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                if (privacyPolicyUrl() != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () => openPrivacyPolicy(context),
                      child: Text(l10n.healthConsentReadPolicy),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  key: const Key('health_consent_agree'),
                  onPressed: _busy ? null : _agree,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _busy
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: colorScheme.onPrimary),
                        )
                      : Text(
                          l10n.healthConsentAgree,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('health_consent_decline'),
                  onPressed: _busy ? null : _decline,
                  child: Text(l10n.healthConsentNotNow),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

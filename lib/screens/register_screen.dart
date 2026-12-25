import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../utils/adaptive.dart';
import '../utils/age_gate.dart';
import '../utils/privacy_policy.dart';
import '../services/api_service.dart';
import '../services/firebase_service.dart';
import 'onboarding_screen.dart';
import 'widgets/app_text_field.dart';
import '../utils/friendly_error.dart';
import '../l10n/app_localizations.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _apiService = ApiService();

  bool _isLoading = false;

  /// After the first submit, each field checks itself again as it is edited,
  /// so a fixed field loses its error message right away.
  bool _submitted = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  /// Asked before the account exists, so nobody under [minimumAge] gets one.
  DateTime? _birthDate;

  /// The explicit consent to keep health data, which the law asks for.
  bool _healthConsent = false;

  /// A neutral age question: the picker opens on this year's grid, not on a
  /// date that is already old enough, and says nothing about the limit.
  Future<void> _pickBirthDate(FormFieldState<DateTime> field) async {
    final now = DateTime.now();
    final picked = await showAdaptiveDatePicker(
      context: context,
      initialDate: _birthDate ?? now,
      firstDate: DateTime(1900),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked == null) return;
    setState(() => _birthDate = picked);
    field.didChange(picked);
  }

  Future<void> _register() async {
    if (!_submitted) setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      final birthDate = _birthDate!;
      await _apiService.register(
        _nameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text.trim(),
        _confirmPasswordController.text.trim(),
        birthDate: birthDate,
        healthDataConsent: _healthConsent,
      );
      setupFCM(_apiService);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          // The birthday is already given: the next step starts with it.
          builder: (_) => OnboardingScreen(
            initialData: {'birth_date': DateFormat('yyyy-MM-dd').format(birthDate)},
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, fallback: AppLocalizations.of(context)!.registerCouldNotCreate),
              style: TextStyle(color: Theme.of(context).colorScheme.onError)),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildBirthDateField(AppLocalizations l10n, ColorScheme colorScheme) {
    return FormField<DateTime>(
      initialValue: _birthDate,
      validator: (value) {
        if (value == null) return l10n.registerBirthDateRequired;
        if (!isOldEnough(value)) return l10n.ageGateTooYoung(minimumAge);
        return null;
      },
      builder: (field) => InkWell(
        key: const Key('register_birth_date_field'),
        onTap: () => _pickBirthDate(field),
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          isEmpty: field.value == null,
          decoration: InputDecoration(
            labelText: l10n.onboardingBirthDateLabel,
            hintText: l10n.onboardingBirthDateHint,
            prefixIcon: const Icon(Icons.cake_outlined),
            errorText: field.errorText,
            errorMaxLines: 3,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(
            field.value == null
                ? ''
                : DateFormat.yMMMMd(Localizations.localeOf(context).toString()).format(field.value!),
            style: TextStyle(color: colorScheme.onSurface),
          ),
        ),
      ),
    );
  }

  Widget _buildConsentField(AppLocalizations l10n, ColorScheme colorScheme) {
    return FormField<bool>(
      initialValue: _healthConsent,
      validator: (value) => value == true ? null : l10n.healthConsentRequired,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const Key('register_health_consent'),
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              setState(() => _healthConsent = !_healthConsent);
              field.didChange(_healthConsent);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Not a CheckboxListTile: its own tap target would toggle
                  // the box twice inside the InkWell.
                  ExcludeSemantics(
                    child: Checkbox(
                      value: _healthConsent,
                      onChanged: (v) {
                        setState(() => _healthConsent = v ?? false);
                        field.didChange(_healthConsent);
                      },
                    ),
                  ),
                  Expanded(
                    child: Semantics(
                      checked: _healthConsent,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          l10n.healthConsentCheckbox,
                          style: TextStyle(color: colorScheme.onSurface),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (field.hasError)
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 4),
              child: Text(
                field.errorText!,
                style: TextStyle(color: colorScheme.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.registerTitle, style: const TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
      ),
      body: SafeArea(
        // Centered in the full screen height, keyboard or not: centering in
        // what the keyboard left made the form jump as it opened, and the
        // next tap landed in the wrong field.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Center(
            child: Form(
              key: _formKey,
              autovalidateMode: _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.registerHeading,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.registerSubtitle,
                    style: TextStyle(fontSize: 16, color: colorScheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  AppTextField(
                    controller: _nameController,
                    labelText: l10n.fullNameLabel,
                    validator: (value) {
                      if (value == null || value.isEmpty) return l10n.fullNameRequired;
                      if (value.length < 2) return l10n.fullNameTooShort;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _emailController,
                    labelText: l10n.emailLabel,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.isEmpty) return l10n.emailRequired;
                      final emailRegex = RegExp(
                        r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
                      );
                      if (!emailRegex.hasMatch(value)) return l10n.emailInvalid;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _passwordController,
                    labelText: l10n.passwordLabel,
                    obscureText: _obscurePassword,
                    showObscureToggle: _obscurePassword,
                    onObscureToggle: () => setState(() => _obscurePassword = !_obscurePassword),
                    validator: (value) {
                      if (value == null || value.isEmpty) return l10n.registerPasswordRequired;
                      if (value.length < 8) return l10n.passwordTooShort;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _confirmPasswordController,
                    labelText: l10n.confirmPasswordLabel,
                    obscureText: _obscureConfirmPassword,
                    showObscureToggle: _obscureConfirmPassword,
                    onObscureToggle: () =>
                        setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                    validator: (value) {
                      if (value == null || value.isEmpty) return l10n.confirmPasswordRequired;
                      if (value != _passwordController.text) return l10n.passwordsDoNotMatch;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildBirthDateField(l10n, colorScheme),
                  const SizedBox(height: 8),
                  _buildConsentField(l10n, colorScheme),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? CircularProgressIndicator(color: colorScheme.onPrimary)
                        : Text(
                            l10n.registerTitle,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                  ),
                  if (privacyPolicyUrl() != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => openPrivacyPolicy(context),
                      child: Text(
                        l10n.registerPrivacyAgreement,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colorScheme.onSurfaceVariant, decoration: TextDecoration.underline),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Wraps at large text instead of running off the screen.
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.alreadyHaveAccount,
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          l10n.loginLogIn,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

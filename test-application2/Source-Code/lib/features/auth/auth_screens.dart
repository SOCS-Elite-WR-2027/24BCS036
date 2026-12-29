import 'package:material_ui/material_ui.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/state_views.dart';
import 'auth_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authController,
    this.adminPortal = false,
    this.currentBackendUrl,
    this.onConfigureBackendUrl,
    this.onCheckAdminProvisioned,
    this.onBootstrapAdmin,
  });

  final AuthController authController;
  final bool adminPortal;
  final String? currentBackendUrl;
  final Future<String?> Function(String url)? onConfigureBackendUrl;
  final Future<bool?> Function()? onCheckAdminProvisioned;
  final Future<bool> Function({
    required String fullName,
    required String email,
    required String password,
  })? onBootstrapAdmin;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool? _adminProvisioned;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.authController.clearError();
      _refreshAdminStatus();
    });
  }

  Future<void> _refreshAdminStatus() async {
    if (!widget.adminPortal || widget.onCheckAdminProvisioned == null) return;
    final provisioned = await widget.onCheckAdminProvisioned!();
    if (mounted) {
      setState(() => _adminProvisioned = provisioned);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openBackendConfigDialog() async {
    final handler = widget.onConfigureBackendUrl;
    if (handler == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => _BackendUrlDialog(
        initialUrl: widget.currentBackendUrl ?? '',
        onSave: handler,
      ),
    );
    await _refreshAdminStatus();
  }

  Future<void> _openBootstrapAdminDialog() async {
    final handler = widget.onBootstrapAdmin;
    if (handler == null) return;
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => _BootstrapAdminDialog(
        authController: widget.authController,
        onCreate: handler,
      ),
    );
    if (created == true && mounted) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.adminDashboard);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = widget.adminPortal
        ? await widget.authController.loginAsAdmin(
            email: _emailController.text,
            password: _passwordController.text,
          )
        : await widget.authController.login(
            email: _emailController.text,
            password: _passwordController.text,
          );
    if (!mounted || !ok) return;
    final role = widget.authController.session!.role;
    Navigator.of(context).pushReplacementNamed(AppRoutes.homeForRole(role));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.adminPortal ? 'Admin Sign In' : 'Sign In'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTokens.maxAuthWidth),
            child: ListenableBuilder(
              listenable: widget.authController,
              builder: (context, _) {
                final isRemote = widget.authController.isRemoteAuth;
                final error = widget.authController.errorMessage;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(AppTokens.spaceMd),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.adminPortal
                                  ? Icons.admin_panel_settings_outlined
                                  : Icons.car_repair_outlined,
                              size: 40,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        Text(
                          widget.adminPortal
                              ? 'Administrator Portal'
                              : 'Welcome back to BreakdownBuddy',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppTokens.spaceXs),
                        Text(
                          widget.adminPortal
                              ? 'Sign in with a provisioned administrator account.'
                              : 'Sign in to request roadside assistance or manage jobs.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        Center(
                          child: StatusBadge(
                            label: isRemote
                                ? 'Connected to backend authentication server'
                                : 'Local session mode — no remote auth server configured',
                            tone: isRemote
                                ? StatusTone.success
                                : StatusTone.warning,
                            icon: isRemote
                                ? Icons.verified_user_outlined
                                : Icons.info_outline,
                          ),
                        ),
                        if (widget.adminPortal &&
                            isRemote &&
                            _adminProvisioned == false) ...[
                          const SizedBox(height: AppTokens.spaceSm),
                          Container(
                            padding: const EdgeInsets.all(AppTokens.spaceSm),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(
                                AppTokens.radiusSm,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'No administrator account exists yet. Create the initial Admin ID and password to sign in.',
                                  style: TextStyle(
                                    color:
                                        theme.colorScheme.onSecondaryContainer,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                if (widget.onBootstrapAdmin != null) ...[
                                  const SizedBox(height: AppTokens.spaceXs),
                                  AppButton(
                                    label: 'Create Initial Admin Account',
                                    variant: AppButtonVariant.secondary,
                                    onPressed: _openBootstrapAdminDialog,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: AppTokens.spaceMd),
                        AppCard(
                          padding: const EdgeInsets.all(AppTokens.spaceLg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (error != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(AppTokens.spaceSm),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.errorContainer,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusSm,
                                    ),
                                  ),
                                  child: Text(
                                    error,
                                    style: TextStyle(
                                      color: theme.colorScheme.onErrorContainer,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppTokens.spaceMd),
                              ],
                              AppTextField(
                                label: 'Email',
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                prefixIcon: Icons.email_outlined,
                                validator: AuthController.validateEmail,
                              ),
                              const SizedBox(height: AppTokens.spaceMd),
                              AppTextField(
                                label: 'Password',
                                controller: _passwordController,
                                obscureText: true,
                                prefixIcon: Icons.lock_outline,
                                validator: AuthController.validatePassword,
                              ),
                              const SizedBox(height: AppTokens.spaceLg),
                              AppButton(
                                label: 'Sign In',
                                expand: true,
                                isLoading: widget.authController.isBusy,
                                onPressed: (widget.adminPortal && !isRemote)
                                    ? null
                                    : _submit,
                              ),
                              if (widget.adminPortal && !isRemote) ...[
                                const SizedBox(height: AppTokens.spaceSm),
                                Text(
                                  'Admin login requires a configured backend server (API_BASE_URL).',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                              if (widget.onConfigureBackendUrl != null &&
                                  (widget.adminPortal || !isRemote)) ...[
                                const SizedBox(height: AppTokens.spaceXs),
                                AppButton(
                                  label: isRemote
                                      ? 'Change Backend Server URL'
                                      : 'Configure Backend Server URL',
                                  variant: AppButtonVariant.text,
                                  onPressed: _openBackendConfigDialog,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        if (widget.adminPortal)
                          AppButton(
                            label: 'Back to standard sign in',
                            variant: AppButtonVariant.text,
                            onPressed: () => Navigator.of(context)
                                .pushReplacementNamed(AppRoutes.login),
                          )
                        else ...[
                          AppButton(
                            label: 'Need an account? Create one',
                            variant: AppButtonVariant.text,
                            onPressed: () => Navigator.of(context)
                                .pushReplacementNamed(AppRoutes.register),
                          ),
                          AppButton(
                            label: 'Administrator Sign In',
                            variant: AppButtonVariant.text,
                            onPressed: () => Navigator.of(context)
                                .pushReplacementNamed(AppRoutes.adminLogin),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.authController,
  });

  final AuthController authController;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  UserRole _role = UserRole.driver;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await widget.authController.register(
      fullName: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
      role: _role,
    );
    if (!mounted || !ok) return;
    Navigator.of(context).pushReplacementNamed(AppRoutes.homeForRole(_role));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTokens.maxAuthWidth),
            child: ListenableBuilder(
              listenable: widget.authController,
              builder: (context, _) {
                final error = widget.authController.errorMessage;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Join BreakdownBuddy',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppTokens.spaceXs),
                        Text(
                          'Choose Driver for roadside help or Provider to assist stranded drivers.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        AppCard(
                          padding: const EdgeInsets.all(AppTokens.spaceLg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (error != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(AppTokens.spaceSm),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.errorContainer,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusSm,
                                    ),
                                  ),
                                  child: Text(
                                    error,
                                    style: TextStyle(
                                      color: theme.colorScheme.onErrorContainer,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppTokens.spaceMd),
                              ],
                              AppTextField(
                                label: 'Full name',
                                controller: _nameController,
                                prefixIcon: Icons.person_outline,
                                validator: AuthController.validateName,
                              ),
                              const SizedBox(height: AppTokens.spaceMd),
                              AppTextField(
                                label: 'Email',
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                prefixIcon: Icons.email_outlined,
                                validator: AuthController.validateEmail,
                              ),
                              const SizedBox(height: AppTokens.spaceMd),
                              AppTextField(
                                label: 'Password (8+ characters)',
                                controller: _passwordController,
                                obscureText: true,
                                prefixIcon: Icons.lock_outline,
                                validator: AuthController.validatePassword,
                              ),
                              const SizedBox(height: AppTokens.spaceMd),
                              SegmentedButton<UserRole>(
                                segments: const [
                                  ButtonSegment(
                                    value: UserRole.driver,
                                    label: Text('Driver'),
                                    icon: Icon(Icons.directions_car_outlined),
                                  ),
                                  ButtonSegment(
                                    value: UserRole.provider,
                                    label: Text('Provider'),
                                    icon: Icon(Icons.build_outlined),
                                  ),
                                ],
                                selected: {_role},
                                onSelectionChanged: (values) =>
                                    setState(() => _role = values.first),
                              ),
                              const SizedBox(height: AppTokens.spaceLg),
                              AppButton(
                                label: 'Create Account',
                                expand: true,
                                isLoading: widget.authController.isBusy,
                                onPressed: _submit,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        AppButton(
                          label: 'Already have an account? Sign in',
                          variant: AppButtonVariant.text,
                          onPressed: () => Navigator.of(context)
                              .pushReplacementNamed(AppRoutes.login),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BackendUrlDialog extends StatefulWidget {
  const _BackendUrlDialog({
    required this.initialUrl,
    required this.onSave,
  });

  final String initialUrl;
  final Future<String?> Function(String url) onSave;

  @override
  State<_BackendUrlDialog> createState() => _BackendUrlDialogState();
}

class _BackendUrlDialogState extends State<_BackendUrlDialog> {
  late final TextEditingController _urlController =
      TextEditingController(text: widget.initialUrl);
  String? _dialogError;
  bool _saving = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Configure Backend Server'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Enter your deployed BreakdownBuddy backend URL (HTTPS in production).',
          ),
          const SizedBox(height: AppTokens.spaceSm),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'API_BASE_URL',
              hintText: 'https://your-backend.onrender.com',
            ),
          ),
          if (_dialogError != null) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              _dialogError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  setState(() {
                    _saving = true;
                    _dialogError = null;
                  });
                  final err = await widget.onSave(_urlController.text.trim());
                  if (!mounted) return;
                  if (err == null) {
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                  } else {
                    setState(() {
                      _saving = false;
                      _dialogError = err;
                    });
                  }
                },
          child: Text(_saving ? 'Verifying...' : 'Verify & Save'),
        ),
      ],
    );
  }
}

class _BootstrapAdminDialog extends StatefulWidget {
  const _BootstrapAdminDialog({
    required this.authController,
    required this.onCreate,
  });

  final AuthController authController;
  final Future<bool> Function({
    required String fullName,
    required String email,
    required String password,
  }) onCreate;

  @override
  State<_BootstrapAdminDialog> createState() => _BootstrapAdminDialogState();
}

class _BootstrapAdminDialogState extends State<_BootstrapAdminDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController(text: 'System Admin');
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await widget.onCreate(
      fullName: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (!mounted) return;
    if (ok) {
      if (!context.mounted) return;
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = widget.authController.errorMessage ??
            'Unable to create admin account.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create Initial Admin Account'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Set up your administrator email and strong password (8+ chars with uppercase, lowercase, and a digit).',
              ),
              const SizedBox(height: AppTokens.spaceSm),
              AppTextField(
                label: 'Full name',
                controller: _nameController,
                validator: AuthController.validateName,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              AppTextField(
                label: 'Admin Email',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                validator: AuthController.validateEmail,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              AppTextField(
                label: 'Password',
                controller: _passwordController,
                obscureText: true,
                validator: AuthController.validatePassword,
              ),
              const SizedBox(height: AppTokens.spaceSm),
              AppTextField(
                label: 'Confirm Password',
                controller: _confirmController,
                obscureText: true,
                validator: (v) => v != _passwordController.text
                    ? 'Passwords do not match.'
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppTokens.spaceSm),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Creating...' : 'Create & Sign In'),
        ),
      ],
    );
  }
}

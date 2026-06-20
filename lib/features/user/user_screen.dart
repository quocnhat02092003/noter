import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/design.dart';
import '../../data/remote/supabase_providers.dart';

/// The "Tài khoản" tab: email/password login, anonymous quick-try, sync and
/// sign out. Lives in the bottom nav alongside Today / Tasks / Notes.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _registerMode = false;
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = ref.watch(authUserProvider).valueOrNull;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Insets.gutter,
            Insets.lg,
            Insets.gutter,
            Insets.scrollBottom,
          ),
          children: [
            _Header(signedIn: user != null),
            const Gap(Insets.xl),
            _ProfileCard(user: user, configured: auth.isConfigured),
            const Gap(Insets.xl),
            if (!auth.isConfigured)
              const _InfoTile(
                icon: Icons.cloud_off_outlined,
                title: 'Supabase chưa cấu hình',
                subtitle:
                    'Chạy app với --dart-define SUPABASE_URL và '
                    'SUPABASE_ANON_KEY để bật đăng nhập & đồng bộ.',
              )
            else if (user == null)
              _AuthForm(
                formKey: _formKey,
                emailCtrl: _emailCtrl,
                passCtrl: _passCtrl,
                registerMode: _registerMode,
                obscure: _obscure,
                busy: _busy,
                onToggleMode: () =>
                    setState(() => _registerMode = !_registerMode),
                onToggleObscure: () => setState(() => _obscure = !_obscure),
                onSubmit: _submit,
                onAnonymous: _signInAnonymously,
              )
            else
              _SignedInActions(
                busy: _busy,
                onSync: _sync,
                onSignOut: _signOut,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final auth = ref.read(authControllerProvider);
    final email = _emailCtrl.text;
    final password = _passCtrl.text;

    setState(() => _busy = true);
    try {
      if (_registerMode) {
        final needsConfirm = await auth.signUpWithEmail(email, password);
        if (!mounted) return;
        _toast(
          needsConfirm
              ? 'Đã gửi email xác nhận. Kiểm tra hộp thư rồi đăng nhập.'
              : 'Đã tạo tài khoản và đồng bộ.',
        );
      } else {
        await auth.signInWithEmail(email, password);
        if (!mounted) return;
        _toast('Đã đăng nhập và đồng bộ.');
      }
    } on AuthActionException catch (error) {
      if (!mounted) return;
      _toast(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInAnonymously() async {
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider).signInFast();
      if (!mounted) return;
      _toast('Đang dùng thử ẩn danh — dữ liệu đã được đồng bộ.');
    } on AuthActionException catch (error) {
      if (!mounted) return;
      _toast(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sync() async {
    setState(() => _busy = true);
    try {
      await ref.read(authControllerProvider).syncNow();
      if (!mounted) return;
      _toast('Đã đồng bộ.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider).signOut();
    if (!mounted) return;
    _toast('Đã đăng xuất.');
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.signedIn});

  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tài khoản', style: theme.textTheme.headlineMedium),
        const Gap(Insets.xs),
        Text(
          signedIn
              ? 'Dữ liệu của bạn được đồng bộ trên đám mây.'
              : 'Đăng nhập để sao lưu & đồng bộ task, ghi chú.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user, required this.configured});

  final dynamic user;
  final bool configured;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAnonymous = user?.isAnonymous == true;
    final email = user?.email as String?;

    final String title;
    final String subtitle;
    if (user == null) {
      title = 'Chưa đăng nhập';
      subtitle = configured
          ? 'Tạo tài khoản hoặc dùng thử ẩn danh.'
          : 'Cần cấu hình Supabase.';
    } else if (isAnonymous || email == null || email.isEmpty) {
      title = 'Khách (ẩn danh)';
      subtitle = 'Tạo tài khoản email để không mất dữ liệu khi đổi máy.';
    } else {
      title = email;
      subtitle = 'Đã đăng nhập';
    }

    return Container(
      padding: const EdgeInsets.all(Insets.xl),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: Radii.brLg,
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
            child: Icon(
              user == null
                  ? Icons.person_outline_rounded
                  : (isAnonymous
                        ? Icons.person_pin_circle_outlined
                        : Icons.person_rounded),
              color: theme.colorScheme.primary,
              size: 30,
            ),
          ),
          const Gap(Insets.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Gap(Insets.xxs),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

class _AuthForm extends StatelessWidget {
  const _AuthForm({
    required this.formKey,
    required this.emailCtrl,
    required this.passCtrl,
    required this.registerMode,
    required this.obscure,
    required this.busy,
    required this.onToggleMode,
    required this.onToggleObscure,
    required this.onSubmit,
    required this.onAnonymous,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passCtrl;
  final bool registerMode;
  final bool obscure;
  final bool busy;
  final VoidCallback onToggleMode;
  final VoidCallback onToggleObscure;
  final VoidCallback onSubmit;
  final VoidCallback onAnonymous;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: emailCtrl,
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.alternate_email_rounded),
            ),
            validator: (value) {
              final v = value?.trim() ?? '';
              if (v.isEmpty) return 'Nhập email.';
              if (!v.contains('@') || !v.contains('.')) {
                return 'Email không hợp lệ.';
              }
              return null;
            },
          ),
          const Gap(Insets.md),
          TextFormField(
            controller: passCtrl,
            enabled: !busy,
            obscureText: obscure,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => busy ? null : onSubmit(),
            decoration: InputDecoration(
              labelText: 'Mật khẩu',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                onPressed: onToggleObscure,
                icon: Icon(
                  obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              if ((value ?? '').length < 6) {
                return 'Mật khẩu tối thiểu 6 ký tự.';
              }
              return null;
            },
          ),
          const Gap(Insets.lg),
          FilledButton(
            onPressed: busy ? null : onSubmit,
            child: busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(registerMode ? 'Đăng ký' : 'Đăng nhập'),
          ),
          const Gap(Insets.sm),
          TextButton(
            onPressed: busy ? null : onToggleMode,
            child: Text(
              registerMode
                  ? 'Đã có tài khoản? Đăng nhập'
                  : 'Chưa có tài khoản? Đăng ký',
            ),
          ),
          const Gap(Insets.md),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.md),
                child: Text(
                  'hoặc',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const Gap(Insets.md),
          OutlinedButton.icon(
            onPressed: busy ? null : onAnonymous,
            icon: const Icon(Icons.flash_on_rounded),
            label: const Text('Dùng thử ẩn danh'),
          ),
        ],
      ),
    );
  }
}

class _SignedInActions extends StatelessWidget {
  const _SignedInActions({
    required this.busy,
    required this.onSync,
    required this.onSignOut,
  });

  final bool busy;
  final VoidCallback onSync;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _InfoTile(
          icon: Icons.cloud_done_outlined,
          title: 'Đồng bộ Supabase',
          subtitle: 'Task, ghi chú, nét vẽ và liên kết được sao lưu.',
        ),
        const Gap(Insets.lg),
        FilledButton.icon(
          onPressed: busy ? null : onSync,
          icon: busy
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync_rounded),
          label: const Text('Đồng bộ ngay'),
        ),
        const Gap(Insets.sm),
        OutlinedButton.icon(
          onPressed: busy ? null : onSignOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Đăng xuất'),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(Insets.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: Radii.brLg,
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const Gap(Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const Gap(Insets.xxs),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

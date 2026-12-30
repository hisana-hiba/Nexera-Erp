import 'package:flutter/material.dart';

import '../../../ui/app_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../ui/art.dart';
import '../../../ui/kit.dart';
import '../model/login_state.dart';
import '../viewmodel/login_view_model.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key, this.notice, this.domain});

  final String? notice;
  final String? domain;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  late final LoginViewModel _model;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late String _workspace;
  var _useWelcome = false;

  @override
  void initState() {
    super.initState();
    _model = LoginViewModel(context.read<SessionViewModel>());
    _workspace = workspaceLabel(widget.domain);
    _email = TextEditingController();
    _password = TextEditingController();
  }

  @override
  void dispose() {
    _model.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _expired => widget.notice != null && !_useWelcome;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
          ),
          child: Scaffold(
            backgroundColor: AppColors.bg,
            body: _expired ? _expiredBody() : _welcomeBody(),
          ),
        );
      },
    );
  }

  Widget _welcomeBody() {
    final state = _model.state;
    return ListView(
      padding: EdgeInsets.only(
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        const _PhotoHeader(child: NexLogo(size: 26, color: Colors.white)),
        const Text(
          'Welcome back',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontFeatures: AppTheme.lining,
            color: AppColors.primaryDark,
            fontSize: 34,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Sign in to your workspace',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 16),
        ),
        const SizedBox(height: 22),
        _AuthForm(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.domain != null) ...[
                _DomainLine(domain: widget.domain!),
                const SizedBox(height: 14),
              ],
              const NexLabel('Workspace'),
              NexSelect(
                value: _workspace,
                icon: NexIcons.layersOutlined,
                onTap: () => nexPick(
                  context,
                  title: 'Workspace',
                  options: [_workspace],
                  onPick: (value) => setState(() => _workspace = value),
                ),
              ),
              const SizedBox(height: 14),
              const NexLabel('Email'),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                onChanged: _model.setEmail,
                decoration: const InputDecoration(
                  hintText: 'you@company.com',
                  prefixIcon: Icon(NexIcons.mailOutline),
                ),
              ),
              const SizedBox(height: 14),
              const NexLabel('Password'),
              TextField(
                controller: _password,
                obscureText: state.obscure,
                onChanged: _model.setPassword,
                onSubmitted: (_) => _model.submit(),
                decoration: InputDecoration(
                  hintText: '••••••••',
                  prefixIcon: const Icon(NexIcons.lockOutline),
                  suffixIcon: IconButton(
                    onPressed: _model.toggleObscure,
                    icon: Icon(
                      state.obscure
                          ? NexIcons.visibilityOutlined
                          : NexIcons.visibilityOffOutlined,
                    ),
                  ),
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: 10),
                Text(
                  state.error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              NexButton(
                state.submitting ? 'Signing in…' : 'Sign in',
                onPressed: state.submitting ? null : _model.submit,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _expiredBody() {
    final state = _model.state;
    return ListView(
      padding: EdgeInsets.only(
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _PhotoHeader(
          title: 'Session expired',
          onBack: () => setState(() => _useWelcome = true),
          child: const NexLogo(size: 26, color: Colors.white),
        ),
        const Text(
          'Please sign in again',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontFeatures: AppTheme.lining,
            color: AppColors.primaryDark,
            fontSize: 28,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 6),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(NexIcons.schedule, size: 18, color: AppColors.primary),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'Your session has ended.',
                style: TextStyle(color: AppColors.muted, fontSize: 16),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _AuthForm(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ExpiredField(
                icon: NexIcons.layersOutlined,
                label: 'Workspace',
                value: _workspace,
                trailing: const Icon(NexIcons.keyboardArrowDownRounded, size: 16, color: AppColors.muted),
                onTap: () => nexPick(
                  context,
                  title: 'Workspace',
                  options: [_workspace],
                  onPick: (value) => setState(() => _workspace = value),
                ),
              ),
              const SizedBox(height: 10),
              _ExpiredField(
                icon: NexIcons.mailOutline,
                label: 'Email',
                value: _email.text,
                field: TextField(
                  controller: _email,
                  onChanged: (value) {
                    _model.setEmail(value);
                    setState(() {});
                  },
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    fillColor: Colors.transparent,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _ExpiredField(
                icon: NexIcons.lockOutline,
                label: 'Password',
                highlight: state.error != null,
                field: TextField(
                  controller: _password,
                  obscureText: state.obscure,
                  onChanged: _model.setPassword,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '••••••••',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    fillColor: Colors.transparent,
                    suffixIcon: IconButton(
                      onPressed: _model.toggleObscure,
                      icon: Icon(
                        state.obscure
                            ? NexIcons.visibilityOutlined
                            : NexIcons.visibilityOffOutlined,
                      ),
                    ),
                  ),
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Icon(
                      NexIcons.errorOutline,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Incorrect password. Try again.',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              NexButton(
                state.submitting ? 'Signing in…' : 'Sign in',
                onPressed: state.submitting ? null : _model.submit,
              ),
              const SizedBox(height: 10),
              NexButton(
                'Use another account',
                outline: true,
                onPressed: () => setState(() => _useWelcome = true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DomainLine extends StatelessWidget {
  const _DomainLine({required this.domain});

  final String domain;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          NexIcons.languageOutlined,
          size: 18,
          color: AppColors.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            workspaceLabel(domain),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        InkWell(
          onTap: () => context.read<SessionViewModel>().clearDomain(),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Change',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Service illustration with the logo, ending in a rounded sheet edge.
class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({required this.child, this.title, this.onBack});

  final Widget child;
  final String? title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final tall = NexLayout.heightOf(context) * 0.36;
    final side = NexLayout.gutter(context) + 6;
    return SizedBox(
      height: top + tall.clamp(190.0, 360.0),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const NexBackdrop(),
          Positioned(
            right: 4,
            top: top + (title == null ? 4 : 44),
            bottom: 40,
            width:
                NexLayout.widthOf(context) *
                (NexLayout.widthOf(context) < 400 ? 0.48 : 0.62),
            child: const ServiceScene(workbench: true),
          ),
          if (title != null)
            Positioned(
              left: side,
              right: side,
              top: top + 12,
              child: Row(
                children: [
                  NexRoundButton(
                    icon: NexIcons.arrowBackRounded,
                    background: Colors.white,
                    color: AppColors.deep,
                    onTap: onBack,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Positioned(left: side, right: side, bottom: 54, child: child),
          const Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 34,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AppRadius.sheet),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps the sign-in fields at a comfortable width on wide screens.
class _AuthForm extends StatelessWidget {
  const _AuthForm({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: NexLayout.gutter(context) + 6,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _ExpiredField extends StatelessWidget {
  const _ExpiredField({
    required this.icon,
    required this.label,
    this.value,
    this.field,
    this.trailing,
    this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? field;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.field,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(
              color: highlight ? AppColors.danger : Colors.transparent,
              width: highlight ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    if (field != null)
                      field!
                    else
                      Text(
                        value ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

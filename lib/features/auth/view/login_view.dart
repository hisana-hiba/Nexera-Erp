import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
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
        return Scaffold(
          backgroundColor: _expired ? AppColors.bg : const Color(0xFFFFF1F5),
          body: SafeArea(
            child: _expired ? _expiredBody() : _welcomeBody(),
          ),
        );
      },
    );
  }

  Widget _welcomeBody() {
    final state = _model.state;
    final gutter = NexLayout.gutter(context) + 4;
    return NexResponsiveBody(
      child: ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
          child: const NexLogo(size: 26),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: const _WelcomeHeader(),
        ),
        const SizedBox(height: 8),
        Container(
          margin: EdgeInsets.fromLTRB(NexLayout.gutter(context), 8, NexLayout.gutter(context), 0),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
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
                  prefixIcon: Icon(Icons.mail_outline),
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
                  suffixIcon: IconButton(
                    onPressed: _model.toggleObscure,
                    icon: Icon(state.obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
              ),
              if (state.error != null) ...[
                const SizedBox(height: 10),
                Text(state.error!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 16),
              NexButton(
                state.submitting ? 'Signing in…' : 'Sign in',
                onPressed: state.submitting ? null : _model.submit,
              ),
            ],
          ),
        ),
      ],
    ),
    );
  }

  Widget _expiredBody() {
    final state = _model.state;
    return NexResponsiveBody(
      child: ListView(
      padding: NexLayout.pagePadding(context, top: 4),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => _useWelcome = true),
              icon: const Icon(Icons.chevron_left_rounded, size: 28),
            ),
            const Expanded(
              child: Text(
                'Session expired',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Center(child: NexLogo(size: 28)),
        const SizedBox(height: 16),
        const NexCard(
          child: Column(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.soft,
                child: Icon(Icons.schedule, color: AppColors.primary),
              ),
              SizedBox(height: 12),
              Text('Please sign in again', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text('Your session has ended.', style: TextStyle(color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ExpiredField(
          icon: Icons.layers_outlined,
          label: 'Workspace',
          value: _workspace,
          trailing: const Icon(Icons.keyboard_arrow_down_rounded),
          onTap: () => nexPick(
            context,
            title: 'Workspace',
            options: [_workspace],
            onPick: (value) => setState(() => _workspace = value),
          ),
        ),
        const SizedBox(height: 10),
        _ExpiredField(
          icon: Icons.mail_outline,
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
          icon: Icons.lock_outline,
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
                icon: Icon(state.obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              ),
            ),
          ),
        ),
        if (state.error != null) ...[
          const SizedBox(height: 8),
          const Row(
            children: [
              Icon(Icons.error_outline, size: 16, color: AppColors.primary),
              SizedBox(width: 6),
              Expanded(
                child: Text('Incorrect password. Try again.', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        NexButton(state.submitting ? 'Signing in…' : 'Sign in', onPressed: state.submitting ? null : _model.submit),
        const SizedBox(height: 10),
        NexButton('Use another account', outline: true, onPressed: () => setState(() => _useWelcome = true)),
      ],
    ),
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
        const Icon(Icons.language_outlined, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            workspaceLabel(domain),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        InkWell(
          onTap: () => context.read<SessionViewModel>().clearDomain(),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text('Change', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 340;
        final artWidth = compact ? 120.0 : 168.0;
        return SizedBox(
          height: compact ? 148 : 168,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(right: artWidth * 0.72),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back',
                      style: TextStyle(
                        fontSize: compact ? 26 : 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Sign in to your workspace',
                      style: TextStyle(color: AppColors.muted, fontSize: 16),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: SizedBox(
                  width: artWidth,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    alignment: Alignment.topRight,
                    child: const _DeskArt(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DeskArt extends StatelessWidget {
  const _DeskArt();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 168,
      height: 160,
      child: Stack(
        children: [
          const Positioned(right: 8, top: 6, child: Icon(Icons.settings, color: Color(0xFFF7B4C6), size: 28)),
          Positioned(
            right: 0,
            top: 18,
            child: Container(
              width: 36,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFF7B4C6)),
              ),
              child: const Icon(Icons.checklist, color: AppColors.primary, size: 18),
            ),
          ),
          Positioned(
            left: 18,
            bottom: 18,
            child: Container(
              width: 92,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(0xFF3D4454),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: const NexLogo(size: 18, showWord: false),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              width: 46,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(Icons.home_repair_service, color: Colors.white, size: 16),
            ),
          ),
          Positioned(
            left: 36,
            top: 8,
            child: Column(
              children: [
                const CircleAvatar(radius: 16, backgroundColor: Color(0xFFF6C7A1), child: Icon(Icons.face, color: Color(0xFF6B3A22), size: 18)),
                Container(
                  width: 54,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(8)),
                  ),
                  child: const Icon(Icons.construction, color: Colors.white, size: 16),
                ),
              ],
            ),
          ),
        ],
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
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: highlight ? AppColors.primary : AppColors.line, width: highlight ? 1.4 : 1),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    if (field != null) field! else Text(value ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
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

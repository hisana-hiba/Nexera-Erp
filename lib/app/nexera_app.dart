import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:http/http.dart' as http;

import '../core/api/api_client.dart';
import '../core/repository/erp_repository.dart';
import '../core/session/session_store.dart';
import '../core/session/session_view_model.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/view/domain_view.dart';
import '../features/auth/view/login_view.dart';
import '../features/shell/view/app_shell.dart';

Widget buildApp({http.Client? httpClient, SessionStore? sessionStore}) {
  final repository = ErpRepository(ApiClient(httpClient: httpClient));
  final session =
      SessionViewModel(repository, sessionStore ?? MemorySessionStore());
  repository.onSessionExpired = session.expire;
  return MultiProvider(
    providers: [
      Provider<ErpRepository>.value(value: repository),
      ChangeNotifierProvider<SessionViewModel>.value(value: session),
    ],
    child: const NexeraApp(),
  );
}

class NexeraApp extends StatelessWidget {
  const NexeraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionViewModel>();
    final signedIn = session.isSignedIn;
    return MaterialApp(
      key: ValueKey(signedIn),
      title: 'NexEra Technician',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      scrollBehavior: const AppScrollBehavior(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.2,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: !session.ready
          ? const Scaffold(
              backgroundColor: AppColors.bg,
              body: Center(child: CircularProgressIndicator()),
            )
          : signedIn
              ? const AppShell()
              : session.domain == null
                  ? const DomainView()
                  : LoginView(notice: session.message, domain: session.domain!),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/sync_crypto.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/arc_toast.dart';
import '../widgets/my_arc_logo.dart';

/// Full-screen first-run Welcome + Optional Google Encrypted Backup + 3 Motivational
/// Quote Screens + Interactive 5-Tab App Tour Guide.
class OnboardingOverlay extends StatefulWidget {
  const OnboardingOverlay({super.key});

  @override
  State<OnboardingOverlay> createState() => _OnboardingOverlayState();
}

class _OnboardingOverlayState extends State<OnboardingOverlay> {
  late final PageController _pageCtrl;
  late final TextEditingController _nameCtrl;
  int _currentPage = 0;
  bool _signingIn = false;

  static const _quotes = [
    _QuoteSlideData(
      badge: 'MOMENTUM • 1 / 3',
      quote:
          'Small daily arcs compound into extraordinary trajectories. You never need to finish everything today — only begin with calm intention.',
      author: 'The Feel-Good Momentum Principle',
      icon: Icons.wb_twilight_rounded,
      accent: ArcColors.brandSky,
    ),
    _QuoteSlideData(
      badge: 'RHYTHM • 2 / 3',
      quote:
          'We are what we repeatedly do. Miss a day without guilt, protect your peace, and return the next morning with quiet focus.',
      author: 'Compassionate Consistency',
      icon: Icons.auto_graph_rounded,
      accent: ArcColors.emerald,
    ),
    _QuoteSlideData(
      badge: 'CLARITY • 3 / 3',
      quote:
          'Your mind is for having ideas, not holding them. Catch fleeting thoughts, clip what inspires you, and lock your private reflections.',
      author: 'Trusted Personal System',
      icon: Icons.auto_awesome_rounded,
      accent: ArcColors.violet,
    ),
  ];

  static const _tourSlides = [
    _TourSlideData(
      stepLabel: 'APP TOUR • 1 / 5',
      title: 'Unified Tasks, Projects & Habits',
      subtitle:
          'Tasks and daily habits now live in one streamlined Todoist-grade command center.',
      icon: Icons.wb_sunny_rounded,
      accent: ArcColors.amber,
      bullets: [
        'Smart NLP learns your habits: type "Submit lab report tomorrow 5pm p1 #study !"',
        'Dedicated Project views (Personal, Study, Work, Deen) show clear workspace progress',
        '1-tap Namaz pills & integrated Habits scope for Quran, Books, Exercise, and more',
      ],
    ),
    _TourSlideData(
      stepLabel: 'APP TOUR • 2 / 5',
      title: 'Notes & Readwise Web Catcher',
      subtitle:
          'Replace Google Keep & Readwise with rich Markdown blocks, web clips, and checklists.',
      icon: Icons.sticky_note_2_rounded,
      accent: ArcColors.brandSky,
      bullets: [
        'Format with # Headings, > Quote callouts, bold/italic, code, and live - [ ] checklists',
        'Paste any article URL to strip tracking links and save clean web clips & highlights',
        'Attach voice recordings or PDFs, pin color-coded cards, or convert any note into a Task',
      ],
    ),
    _TourSlideData(
      stepLabel: 'APP TOUR • 3 / 5',
      title: 'Focused Time-Blocked Calendar',
      subtitle:
          'See your Month, 7-day Week grid, and hourly Day timeline in complete harmony.',
      icon: Icons.calendar_month_rounded,
      accent: ArcColors.teal,
      bullets: [
        'Tap directly on any hour slot in Day or Week view to schedule an event or task',
        'Events, timed tasks, Namaz schedule markers, and a live Now indicator in one place',
        'Attach room locations, meeting URLs, and lecture PDFs directly to calendar blocks',
      ],
    ),
    _TourSlideData(
      stepLabel: 'APP TOUR • 4 / 5',
      title: '5-Minute Start & Deep Focus',
      subtitle:
          'Beat procrastination effortlessly with the Feel-Good 5-Minute Rule.',
      icon: Icons.timer_rounded,
      accent: ArcColors.coral,
      bullets: [
        'Commit to just 5 minutes — when momentum kicks in, extend to 25m Pomodoro in 1 tap',
        'Timestamp-accurate background countdown with soothing felt-piano completion chimes',
        'Log how each session made you feel (Energized, Neutral, or Drained)',
      ],
    ),
    _TourSlideData(
      stepLabel: 'APP TOUR • 5 / 5',
      title: 'Auto-Locking Journal, Search & Widgets',
      subtitle:
          'Zero-knowledge privacy where it counts, instant access everywhere else.',
      icon: Icons.lock_rounded,
      accent: ArcColors.violet,
      bullets: [
        'AES-256-GCM Encrypted Journal auto-locks the moment My Arc closes or minimizes',
        'Global Search (Ctrl+F) finds any task, note, web clip, or event — never private journal entries',
        '6 Android Home-Screen Widgets + Desktop Widget Hub (Ctrl+Shift+M) on Windows & Linux',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final initialName = state.userName == 'Friend' ? '' : state.userName;
    _nameCtrl = TextEditingController(text: initialName);
    _currentPage = state.onboardingTourOnly ? (1 + _quotes.length) : 0;
    _pageCtrl = PageController(initialPage: _currentPage);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  int get _totalPages => 1 + _quotes.length + _tourSlides.length;

  Future<void> _commitNameIfEntered(AppState state) async {
    final clean = _nameCtrl.text.trim();
    if (clean.isNotEmpty && clean != state.userName) {
      await state.updateProfile(name: clean);
    }
  }

  Future<void> _goNext(AppState state) async {
    if (_currentPage == 0) {
      await _commitNameIfEntered(state);
    }
    if (_currentPage + 1 < _totalPages) {
      await _pageCtrl.nextPage(
        duration: state.animDuration(const Duration(milliseconds: 260)),
        curve: Curves.easeOutCubic,
      );
    } else {
      await _finish(state);
    }
  }

  Future<void> _goBack(AppState state) async {
    final minPage = state.onboardingTourOnly ? (1 + _quotes.length) : 0;
    if (_currentPage > minPage) {
      await _pageCtrl.previousPage(
        duration: state.animDuration(const Duration(milliseconds: 220)),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _finish(AppState state) async {
    await _commitNameIfEntered(state);
    await state.completeOnboarding();
  }

  Future<void> _handleGoogleSignIn(BuildContext context, AppState state) async {
    if (_signingIn) return;
    await _commitNameIfEntered(state);
    setState(() => _signingIn = true);
    try {
      var res = state.googleConnected
          ? await state.syncWithGoogleDrive()
          : await state.connectGoogle();
      if (!context.mounted) return;

      // Update name field if Google account supplied user's real name
      if (state.userName != 'Friend' && _nameCtrl.text.trim().isEmpty) {
        _nameCtrl.text = state.userName;
      }

      for (var i = 0; i < 2; i++) {
        if (!context.mounted) return;
        if (res.status == SyncStatus.needsCreate) {
          final ok = await _promptCreateSyncPassphrase(context, state);
          if (!ok) break;
        } else if (res.status == SyncStatus.needsUnlock) {
          final ok = await _promptUnlockSyncPassphrase(context, state);
          if (!ok) break;
        } else {
          break;
        }
        res = await state.syncWithGoogleDrive();
      }

      if (!context.mounted) return;
      ArcToast.show(context, res.message, icon: Icons.cloud_done_rounded);
      if (state.googleConnected) {
        await _goNext(state);
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  Future<bool> _promptCreateSyncPassphrase(BuildContext context, AppState state) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    String? err;
    final String? pass;
    try {
      pass = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: const Text('Create Sync Passphrase'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your tasks, notes, habits, and vault are AES-256-GCM encrypted on your device '
                  'before uploading to Google Drive. Choose a passphrase (min 8 characters).',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: c1,
                  obscureText: true,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Passphrase'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: c2,
                  obscureText: true,
                  decoration: InputDecoration(labelText: 'Confirm passphrase', errorText: err),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
              FilledButton(
                onPressed: () {
                  if (c1.text.trim().length < 8) {
                    setS(() => err = 'Use at least 8 characters');
                  } else if (c1.text != c2.text) {
                    setS(() => err = 'Passphrases do not match');
                  } else {
                    Navigator.pop(ctx, c1.text);
                  }
                },
                child: const Text('Encrypt & Continue'),
              ),
            ],
          ),
        ),
      );
    } finally {
      c1.dispose();
      c2.dispose();
    }
    if (pass == null || !context.mounted) return false;
    final recovery = await state.createSyncVault(pass);
    if (!context.mounted) return true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        var copied = false;
        return StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: const Text('Save Your One-Time Recovery Key'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Keep this Recovery Key somewhere safe. If you ever forget your sync passphrase, '
                  'this is the only way to decrypt your Google Drive backup.',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  recovery,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: recovery));
                    setS(() => copied = true);
                  },
                  icon: Icon(copied ? Icons.check_rounded : Icons.copy_rounded, size: 16),
                  label: Text(copied ? 'Copied' : 'Copy Recovery Key'),
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("I've Saved It"),
              ),
            ],
          ),
        );
      },
    );
    return true;
  }

  Future<bool> _promptUnlockSyncPassphrase(BuildContext context, AppState state) async {
    final ctrl = TextEditingController();
    String? err;
    try {
      while (true) {
        if (!context.mounted) return false;
        final secret = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Unlock Existing Drive Backup'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Found your encrypted My Arc backup on Google Drive. Enter your sync passphrase or Recovery Key to restore & sync.',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  obscureText: true,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Passphrase or Recovery Key',
                    errorText: err,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text),
                child: const Text('Unlock & Restore'),
              ),
            ],
          ),
        );
        if (secret == null) return false;
        if (await state.unlockSyncVault(secret)) return true;
        ctrl.clear();
        err = 'Incorrect passphrase or Recovery Key';
      }
    } finally {
      ctrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    final minPage = state.onboardingTourOnly ? (1 + _quotes.length) : 0;
    final visibleDots = _totalPages - minPage;
    final activeDot = (_currentPage - minPage).clamp(0, visibleDots - 1);
    final isLastPage = _currentPage == _totalPages - 1;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
              child: Column(
                children: [
                  // Top Bar: Logo + Skip button
                  Row(
                    children: [
                      const MyArcLogo(size: 28),
                      const SizedBox(width: 9),
                      Text(
                        'My Arc',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const Spacer(),
                      if (!isLastPage)
                        TextButton(
                          onPressed: () => _finish(state),
                          child: Text(
                            _currentPage == 0 ? 'Skip Setup' : 'Skip Tour',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Main Slide Content
                  Expanded(
                    child: PageView.builder(
                      controller: _pageCtrl,
                      physics: state.onboardingTourOnly
                          ? const ClampingScrollPhysics()
                          : const BouncingScrollPhysics(),
                      onPageChanged: (idx) {
                        if (state.onboardingTourOnly && idx < minPage) {
                          _pageCtrl.jumpToPage(minPage);
                          return;
                        }
                        setState(() => _currentPage = idx);
                      },
                      itemCount: _totalPages,
                      itemBuilder: (ctx, index) {
                        if (index == 0) {
                          return _buildWelcomeSlide(ctx, state);
                        }
                        final quoteIdx = index - 1;
                        if (quoteIdx < _quotes.length) {
                          return _buildQuoteSlide(ctx, _quotes[quoteIdx]);
                        }
                        final tourIdx = quoteIdx - _quotes.length;
                        return _buildTourSlide(ctx, _tourSlides[tourIdx]);
                      },
                    ),
                  ),

                  const SizedBox(height: 14),
                  // Bottom Navigation Controls
                  Row(
                    children: [
                      if (_currentPage > minPage)
                        OutlinedButton(
                          onPressed: () => _goBack(state),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: theme.colorScheme.onSurface,
                            side: BorderSide(color: theme.colorScheme.outline),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Back'),
                        )
                      else
                        const SizedBox(width: 56),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(visibleDots, (i) {
                                  final sel = i == activeDot;
                                  return AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: sel ? 16 : 6,
                                    height: 6,
                                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                                    decoration: BoxDecoration(
                                      color: sel
                                          ? ArcColors.brandSky
                                          : theme.colorScheme.onSurface
                                              .withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _goNext(state),
                        icon: Icon(
                          isLastPage ? Icons.rocket_launch_rounded : Icons.arrow_forward_rounded,
                          size: 16,
                        ),
                        label: Text(
                          isLastPage
                              ? 'Start My Arc'
                              : (_currentPage == 0 && !state.googleConnected
                                  ? 'Continue'
                                  : 'Next'),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: ArcColors.brandAzure,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
    );
  }

  Widget _buildWelcomeSlide(BuildContext context, AppState state) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ArcColors.brandSky.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: ArcColors.brandSky.withValues(alpha: 0.3)),
              ),
              child: const MyArcLogo(size: 46),
            ),
            const SizedBox(height: 20),
            Text(
              'Welcome to My Arc',
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your calm, high-craft daily workspace for tasks, habits, rich notes, time-blocking, deep focus, and private encrypted reflection.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodySmall?.color,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            Text('WHAT SHOULD WE CALL YOU?', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _goNext(state),
              decoration: const InputDecoration(
                hintText: 'Your name (e.g. Raees)',
                prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 20),
            Text('ENCRYPTED CLOUD BACKUP (OPTIONAL)', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        state.googleConnected
                            ? Icons.cloud_done_rounded
                            : Icons.shield_outlined,
                        color: state.googleConnected
                            ? ArcColors.emerald
                            : ArcColors.brandSky,
                        size: 21,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          state.googleConnected
                              ? 'Google Drive Sync Active'
                              : 'Zero-Knowledge Google Drive Sync',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    state.googleConnected
                        ? 'Signed in as ${state.userEmail.isNotEmpty ? state.userEmail : state.userName}. Your encrypted data stays in sync across Android, Windows & Linux.'
                        : 'Sign in with your Google account to automatically fetch your profile and sync end-to-end AES-256-GCM encrypted backups in your private Drive app folder.',
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  if (!state.googleConnected)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: (!state.googleSignInAvailable || _signingIn)
                            ? null
                            : () => _handleGoogleSignIn(context, state),
                        icon: _signingIn
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.account_circle_outlined, size: 19),
                        label: Text(
                          !state.googleSignInAvailable
                              ? 'Google Sign-In (available in release builds)'
                              : (_signingIn
                                  ? 'Signing in to Google...'
                                  : 'Sign in with Google & Backup'),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurface,
                          side: BorderSide(
                            color: ArcColors.brandSky.withValues(alpha: 0.6),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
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

  Widget _buildQuoteSlide(BuildContext context, _QuoteSlideData data) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: data.accent.withValues(alpha: 0.35)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: data.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(data.icon, color: data.accent, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    data.badge,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: data.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                '“${data.quote}”',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.42,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 2,
                    color: data.accent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      data.author,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTourSlide(BuildContext context, _TourSlideData data) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: data.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(data.icon, color: data.accent, size: 25),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    data.stepLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: data.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                data.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                data.subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.textTheme.bodySmall?.color,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              ...data.bullets.map(
                (b) => Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 17,
                          color: data.accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          b,
                          style: theme.textTheme.bodyMedium?.copyWith(height: 1.38),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuoteSlideData {
  final String badge;
  final String quote;
  final String author;
  final IconData icon;
  final Color accent;

  const _QuoteSlideData({
    required this.badge,
    required this.quote,
    required this.author,
    required this.icon,
    required this.accent,
  });
}

class _TourSlideData {
  final String stepLabel;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final List<String> bullets;

  const _TourSlideData({
    required this.stepLabel,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.bullets,
  });
}


import "dart:async";

import "package:bis_alazhar/app/theme.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/features/focus_mode/blocked_apps_screen.dart";
import "package:bis_alazhar/core/features/focus_mode/focus_blocker_service.dart";
import "package:bis_alazhar/core/features/focus_mode/focus_interruption_screen.dart";
import "package:bis_alazhar/core/utils/responsive.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:shared_preferences/shared_preferences.dart";

enum FocusSessionState {
  idle,
  running,
  paused,
  completed,
}

class FocusSessionManager {
  static Duration computeRemaining({
    required Duration duration,
    required DateTime sessionStart,
  }) {
    final elapsed = DateTime.now().difference(sessionStart);
    final remaining = duration - elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  static DateTime resumeStartTime({
    required Duration duration,
    required Duration remaining,
  }) {
    final elapsed = duration - remaining;
    return DateTime.now().subtract(elapsed);
  }
}

class FocusModeScreen extends StatefulWidget {
  const FocusModeScreen({super.key});

  @override
  State<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends State<FocusModeScreen> {
  static const Duration kFocusDefaultDuration = Duration(minutes: 25);
  static const List<Duration> _durationOptions = [
    Duration(minutes: 15),
    Duration(minutes: 25),
    Duration(minutes: 45),
    Duration(minutes: 60),
  ];

  Timer? _ticker;
  Duration _duration = kFocusDefaultDuration;
  Duration _remaining = kFocusDefaultDuration;
  DateTime? _sessionStart;
  FocusSessionState _sessionState = FocusSessionState.idle;
  int _selectedDurationIndex = 1;
  int _completedSessions = 0;
  int _totalFocusSeconds = 0;
  final FocusBlockerService _blocker = FocusBlockerService.instance;
  StreamSubscription<String>? _blockedSub;
  Set<String> _blockedApps = {};
  bool _accessibilityEnabled = false;
  bool _showingInterruption = false;

  bool get _isRunning => _sessionState == FocusSessionState.running;
  bool get _isPaused => _sessionState == FocusSessionState.paused;
  bool get _isIdle => _sessionState == FocusSessionState.idle;
  bool get _isCompleted => _sessionState == FocusSessionState.completed;

  @override
  void initState() {
    super.initState();
    _restoreSession();
    _initBlocking();
    _startBlockedAppListener();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _blockedSub?.cancel();
    super.dispose();
  }

  Future<void> _initBlocking() async {
    final blocked = await FocusBlockerCache.loadBlockedApps();
    final accessEnabled = await _blocker.isAccessibilityEnabled();
    if (!mounted) return;
    setState(() {
      _blockedApps = blocked;
      _accessibilityEnabled = accessEnabled;
    });
    await _setBlockingActive(_isRunning);
  }

  void _startBlockedAppListener() {
    _blockedSub?.cancel();
    _blockedSub = _blocker.blockedAppStream.listen(_handleBlockedApp);
    unawaited(_checkPendingBlockedApp());
  }

  Future<void> _checkPendingBlockedApp() async {
    final pending = await _blocker.consumeLastBlockedApp();
    if (pending != null && pending.isNotEmpty) {
      _handleBlockedApp(pending);
    }
  }

  void _handleBlockedApp(String packageName) {
    if (!_isRunning || _showingInterruption) return;
    _showingInterruption = true;
    final remaining = _sessionStart != null
        ? FocusSessionManager.computeRemaining(
            duration: _duration,
            sessionStart: _sessionStart!,
          )
        : _remaining;
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => FocusInterruptionScreen(
              remaining: remaining,
              onReturn: () => Navigator.of(context).pop(),
              onEnd: _endSessionFromInterruption,
            ),
          ),
        )
        .whenComplete(() {
      _showingInterruption = false;
    });
  }

  void _endSessionFromInterruption() {
    unawaited(_cancelSession());
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _setBlockingActive(bool active) async {
    await _blocker.setBlockedApps(_blockedApps);
    await _blocker.setSessionActive(active);
  }

  Future<void> _restoreSession() async {
    final snapshot = await FocusSessionCache.load();
    final restoredDuration = snapshot.duration;
    final durationIndex = _durationOptions.indexWhere((d) => d == restoredDuration);
    var nextState = snapshot.state;
    var remaining = snapshot.remaining;
    var sessionStart = snapshot.sessionStart;
    var totalFocusSeconds = snapshot.totalFocusSeconds;

    if (nextState == FocusSessionState.running && sessionStart != null) {
      final computed = FocusSessionManager.computeRemaining(
        duration: restoredDuration,
        sessionStart: sessionStart,
      );
      final elapsedSinceSnapshot =
          (remaining.inSeconds - computed.inSeconds).clamp(0, remaining.inSeconds);
      totalFocusSeconds += elapsedSinceSnapshot;
      if (computed.inSeconds <= 0) {
        await _applyCompletionFromRestore(
          snapshot: snapshot,
          duration: restoredDuration,
          totalFocusSeconds: totalFocusSeconds,
        );
        return;
      }
      remaining = computed;
    }

    if (nextState == FocusSessionState.running && sessionStart == null) {
      nextState = FocusSessionState.paused;
    }

    if (!mounted) return;
    setState(() {
      _duration = restoredDuration;
      _remaining = remaining;
      _sessionStart = sessionStart;
      _sessionState = nextState;
      _selectedDurationIndex = durationIndex == -1 ? 1 : durationIndex;
      _completedSessions = snapshot.completedSessions;
      _totalFocusSeconds = totalFocusSeconds;
    });

    if (nextState == FocusSessionState.running) {
      _startTicker();
      unawaited(_setBlockingActive(true));
    } else {
      unawaited(_setBlockingActive(false));
    }
  }

  Future<void> _applyCompletionFromRestore({
    required FocusSessionSnapshot snapshot,
    required Duration duration,
    required int totalFocusSeconds,
  }) async {
    final nextCompleted = snapshot.completedSessions + 1;
    if (!mounted) return;
    setState(() {
      _duration = duration;
      _remaining = Duration.zero;
      _sessionStart = null;
      _sessionState = FocusSessionState.completed;
      _selectedDurationIndex = _durationOptions.indexWhere((d) => d == duration);
      if (_selectedDurationIndex == -1) {
        _selectedDurationIndex = 1;
      }
      _completedSessions = nextCompleted;
      _totalFocusSeconds = totalFocusSeconds;
    });
    FocusSessionCache.saveSession(
      sessionStart: null,
      duration: duration,
      remaining: Duration.zero,
      sessionState: FocusSessionState.completed,
      completedSessions: nextCompleted,
      totalFocusSeconds: totalFocusSeconds,
    );
    unawaited(_setBlockingActive(false));
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _stopTicker() {
    _ticker?.cancel();
  }

  void _tick() {
    if (!_isRunning || _sessionStart == null) return;
    final nextRemaining = FocusSessionManager.computeRemaining(
      duration: _duration,
      sessionStart: _sessionStart!,
    );
    if (nextRemaining.inSeconds <= 0) {
      _completeSession();
      return;
    }
    final deltaSeconds = _remaining.inSeconds - nextRemaining.inSeconds;
    if (deltaSeconds > 0) {
      _totalFocusSeconds += deltaSeconds;
    }
    if (!mounted) return;
    setState(() {
      _remaining = nextRemaining;
    });
    FocusSessionCache.saveSession(
      sessionStart: _sessionStart,
      duration: _duration,
      remaining: _remaining,
      sessionState: _sessionState,
      completedSessions: _completedSessions,
      totalFocusSeconds: _totalFocusSeconds,
    );
  }

  Future<void> _beginSession() async {
    if (_isRunning) return;
    final connected = await _blocker.isAccessibilityConnected();
    if (!connected) {
      await _blocker.openAccessibilitySettings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "من فضلك عطّل خدمة إمكانية الوصول ثم فعّلها مرة أخرى",
            ),
          ),
        );
      }
      return;
    }
    HapticFeedback.lightImpact();
    final duration = _durationOptions[_selectedDurationIndex];
    final now = DateTime.now();
    if (!mounted) return;
    setState(() {
      _duration = duration;
      _remaining = duration;
      _sessionStart = now;
      _sessionState = FocusSessionState.running;
    });
    FocusSessionCache.saveSession(
      sessionStart: now,
      duration: _duration,
      remaining: _remaining,
      sessionState: _sessionState,
      completedSessions: _completedSessions,
      totalFocusSeconds: _totalFocusSeconds,
    );
    _startTicker();
    unawaited(_setBlockingActive(true));
  }

  void _pauseSession() {
    if (!_isRunning || _sessionStart == null) return;
    HapticFeedback.lightImpact();
    final nextRemaining = FocusSessionManager.computeRemaining(
      duration: _duration,
      sessionStart: _sessionStart!,
    );
    _stopTicker();
    if (!mounted) return;
    setState(() {
      _remaining = nextRemaining;
      _sessionStart = null;
      _sessionState = FocusSessionState.paused;
    });
    FocusSessionCache.saveSession(
      sessionStart: null,
      duration: _duration,
      remaining: _remaining,
      sessionState: _sessionState,
      completedSessions: _completedSessions,
      totalFocusSeconds: _totalFocusSeconds,
    );
    unawaited(_setBlockingActive(false));
  }

  void _resumeSession() {
    if (!_isPaused) return;
    HapticFeedback.lightImpact();
    final start = FocusSessionManager.resumeStartTime(
      duration: _duration,
      remaining: _remaining,
    );
    if (!mounted) return;
    setState(() {
      _sessionStart = start;
      _sessionState = FocusSessionState.running;
    });
    FocusSessionCache.saveSession(
      sessionStart: start,
      duration: _duration,
      remaining: _remaining,
      sessionState: _sessionState,
      completedSessions: _completedSessions,
      totalFocusSeconds: _totalFocusSeconds,
    );
    _startTicker();
    unawaited(_setBlockingActive(true));
  }

  void _resetSession() {
    _stopTicker();
    final duration = _durationOptions[_selectedDurationIndex];
    if (!mounted) return;
    setState(() {
      _duration = duration;
      _remaining = duration;
      _sessionStart = null;
      _sessionState = FocusSessionState.idle;
    });
    FocusSessionCache.saveSession(
      sessionStart: null,
      duration: _duration,
      remaining: _remaining,
      sessionState: _sessionState,
      completedSessions: _completedSessions,
      totalFocusSeconds: _totalFocusSeconds,
    );
    unawaited(_setBlockingActive(false));
  }

  Future<void> _cancelSession() async {
    HapticFeedback.lightImpact();
    _resetSession();
  }

  Future<void> _completeSession() async {
    _stopTicker();
    final nextCompleted = _completedSessions + 1;
    final remainingSeconds = _remaining.inSeconds;
    if (!mounted) return;
    setState(() {
      _completedSessions = nextCompleted;
      _sessionStart = null;
      _remaining = Duration.zero;
      _sessionState = FocusSessionState.completed;
    });
    if (remainingSeconds > 0) {
      _totalFocusSeconds += remainingSeconds;
    }
    FocusSessionCache.saveSession(
      sessionStart: null,
      duration: _duration,
      remaining: _remaining,
      sessionState: _sessionState,
      completedSessions: _completedSessions,
      totalFocusSeconds: _totalFocusSeconds,
    );
    unawaited(_setBlockingActive(false));
  }

  void _setDurationIndex(int index) {
    if (!_isIdle && !_isCompleted) return;
    final duration = _durationOptions[index];
    if (!mounted) return;
    setState(() {
      _selectedDurationIndex = index;
      _duration = duration;
      _remaining = duration;
    });
    FocusSessionCache.saveSession(
      sessionStart: null,
      duration: _duration,
      remaining: _remaining,
      sessionState: _sessionState,
      completedSessions: _completedSessions,
      totalFocusSeconds: _totalFocusSeconds,
    );
  }

  Future<void> _openBlockedApps() async {
    final result = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) => BlockedAppsScreen(
          initialBlockedApps: _blockedApps,
          sessionActive: _isRunning,
        ),
      ),
    );
    final accessEnabled = await _blocker.isAccessibilityEnabled();
    if (!mounted) return;
    final resolved = result ?? await FocusBlockerCache.loadBlockedApps();
    setState(() {
      _blockedApps = resolved;
      _accessibilityEnabled = accessEnabled;
    });
    await FocusBlockerCache.saveBlockedApps(resolved);
    await _setBlockingActive(_isRunning);
  }

  Future<void> _handleClose() async {
    if (_isRunning || _isPaused) {
      final shouldEnd = await _showExitDialog();
      if (!shouldEnd) return;
      await _cancelSession();
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<bool> _showExitDialog() async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withAlpha(140),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.white.withAlpha(16)),
          ),
          title: Text(
            "\u0647\u0644 \u062a\u0631\u064a\u062f \u0625\u0646\u0647\u0627\u0621 \u062c\u0644\u0633\u0629 \u0627\u0644\u062a\u0631\u0643\u064a\u0632\u061f",
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                "\u0627\u0633\u062a\u0645\u0631 \u0641\u064a \u0627\u0644\u062c\u0644\u0633\u0629",
                style: TextStyle(color: Colors.white.withAlpha(200)),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: cs.primary),
              child: const Text("\u0625\u0646\u0647\u0627\u0621 \u0627\u0644\u062c\u0644\u0633\u0629"),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  String _formatTotalMinutes(int totalSeconds) {
    final minutes = totalSeconds / 60.0;
    if (minutes < 10) return minutes.toStringAsFixed(1);
    return minutes.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = Responsive.rs(context, 18, min: 14, max: 22);
    final ringSize = Responsive.rs(context, 300, min: 240, max: 330);
    final sectionGap = Responsive.rs(context, 22, min: 16, max: 26);
    final double progress =
        _duration.inSeconds == 0 ? 0.0 : _remaining.inSeconds / _duration.inSeconds;
    final double ringProgress = _isCompleted ? 1.0 : (_isIdle ? 0.0 : progress);

    Widget stateActions;
    if (_isIdle) {
      stateActions = _FocusPrimaryButton(
        label: "\u0627\u0628\u062f\u0623 \u0627\u0644\u062c\u0644\u0633\u0629",
        onTap: _beginSession,
      );
    } else if (_isCompleted) {
      stateActions = _FocusPrimaryButton(
        label: "\u0627\u0628\u062f\u0623 \u062c\u0644\u0633\u0629 \u062c\u062f\u064a\u062f\u0629",
        onTap: _beginSession,
      );
    } else {
      stateActions = _SessionControls(
        isRunning: _isRunning,
        onPause: _pauseSession,
        onResume: _resumeSession,
        onReset: _resetSession,
        onCancel: _cancelSession,
      );
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontal,
                          vertical: Responsive.rs(context, 12, min: 8, max: 16),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _FocusHeader(onClose: _handleClose),
                            SizedBox(height: sectionGap),
                    _FocusDurationSelector(
                      options: _durationOptions,
                      selectedIndex: _selectedDurationIndex,
                      enabled: _isIdle || _isCompleted,
                      onSelect: _setDurationIndex,
                    ),
                    SizedBox(height: Responsive.rs(context, 10, min: 8, max: 12)),
                    _FocusInlineButton(
                      label: _accessibilityEnabled
                          ? "\u0627\u0644\u062a\u0637\u0628\u064a\u0642\u0627\u062a \u0627\u0644\u0645\u062d\u062c\u0648\u0628\u0629"
                          : "\u062a\u0641\u0639\u064a\u0644 \u062d\u0638\u0631 \u0627\u0644\u062a\u0637\u0628\u064a\u0642\u0627\u062a",
                      onTap: _openBlockedApps,
                    ),
                    SizedBox(height: sectionGap),
                            SizedBox(
                              width: ringSize,
                              height: ringSize,
                              child: FocusTimerRing(
                                progress: ringProgress,
                                remaining: _remaining,
                                accent: colorScheme.primary,
                                state: _sessionState,
                              ),
                            ),
                            SizedBox(height: sectionGap),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              child: SizedBox(
                                key: ValueKey(_sessionState),
                                width: double.infinity,
                                child: stateActions,
                              ),
                            ),
                            SizedBox(height: sectionGap),
    _FocusStatsRow(
      totalMinutesLabel: _formatTotalMinutes(_totalFocusSeconds),
      sessions: _completedSessions,
    ),
                            SizedBox(height: Responsive.rs(context, 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class FocusTimerRing extends StatelessWidget {
  const FocusTimerRing({
    super.key,
    required this.progress,
    required this.remaining,
    required this.accent,
    required this.state,
  });

  final double progress;
  final Duration remaining;
  final Color accent;
  final FocusSessionState state;

  @override
  Widget build(BuildContext context) {
    final ringStroke = Responsive.rs(context, 12, min: 9, max: 14);
    final badgeRadius = Responsive.rs(context, 22, min: 18, max: 24);

    return Stack(
      alignment: Alignment.center,
      children: [
        TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 420),
          tween: Tween(begin: progress, end: progress),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            final colorScheme = Theme.of(context).colorScheme;
            return CustomPaint(
              painter: _RingPainter(
                progress: value,
                trackColor: colorScheme.onSurface.withAlpha(26),
                progressColor: accent,
                strokeWidth: ringStroke,
              ),
              child: const SizedBox.expand(),
            );
          },
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _buildContent(context, badgeRadius),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, double badgeRadius) {
    final colorScheme = Theme.of(context).colorScheme;
    if (state == FocusSessionState.idle) {
      return Column(
        key: const ValueKey("idle"),
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "\u062c\u0627\u0647\u0632 \u0644\u0644\u062a\u0631\u0643\u064a\u0632\u061f",
            style: TextStyle(
              color: colorScheme.onSurface.withAlpha(180),
              fontSize: Responsive.font(context, 16, min: 14, max: 18),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    if (state == FocusSessionState.completed) {
      return TweenAnimationBuilder<double>(
        key: const ValueKey("completed"),
        duration: const Duration(milliseconds: 420),
        tween: Tween(begin: 0.92, end: 1),
        curve: Curves.easeOutBack,
        builder: (context, value, child) {
          return Transform.scale(scale: value, child: child);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "\u{1F389} \u0623\u062d\u0633\u0646\u062a!",
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: Responsive.font(context, 20, min: 18, max: 22),
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: Responsive.rs(context, 8, min: 6, max: 10)),
            Text(
              "\u0623\u0646\u0647\u064a\u062a \u062c\u0644\u0633\u0629 \u062a\u0631\u0643\u064a\u0632 \u0628\u0646\u062c\u0627\u062d",
              style: TextStyle(
                color: colorScheme.onSurface.withAlpha(160),
                fontSize: Responsive.font(context, 13, min: 11, max: 14),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      key: const ValueKey("running"),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "\u0645\u062a\u0628\u0642\u064a \u0645\u0646 \u0627\u0644\u0648\u0642\u062a",
          style: TextStyle(
            color: colorScheme.onSurface.withAlpha(150),
            fontSize: Responsive.font(context, 13, min: 11, max: 14),
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: Responsive.rs(context, 8, min: 6, max: 10)),
        Text(
          _formatDuration(remaining),
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: Responsive.font(context, 44, min: 36, max: 52),
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        SizedBox(height: Responsive.rs(context, 12, min: 10, max: 14)),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.rs(context, 14, min: 12, max: 16),
            vertical: Responsive.rs(context, 6, min: 5, max: 7),
          ),
          decoration: BoxDecoration(
            color: colorScheme.surface.withAlpha(200),
            borderRadius: BorderRadius.circular(badgeRadius),
            border: Border.all(color: colorScheme.onSurface.withAlpha(26)),
          ),
          child: Text(
            "Pomodoro Session \u{1F525}",
            style: TextStyle(
              color: colorScheme.onSurface.withAlpha(190),
              fontSize: Responsive.font(context, 12, min: 11, max: 13),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, "0");
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, "0");
    final hours = duration.inHours;
    if (hours > 0) {
      return "${hours.toString().padLeft(2, "0")}:$minutes";
    }
    return "$minutes:$seconds";
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    final sweep = 2 * 3.141592653589793 * progress.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -3.141592653589793 / 2,
      sweep,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

class _FocusHeader extends StatelessWidget {
  const _FocusHeader({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final size = Responsive.rs(context, 44, min: 38, max: 48);
    return SizedBox(
      height: size,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.center,
            child: Text(
              "\u0648\u0636\u0639 \u0627\u0644\u062a\u0631\u0643\u064a\u0632",
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: Responsive.font(context, 20, min: 18, max: 22),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: onClose,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.surface.withAlpha(220),
                  border: Border.all(color: colorScheme.onSurface.withAlpha(22)),
                ),
                child: Icon(
                  Icons.close_rounded,
                  color: colorScheme.onSurface.withAlpha(180),
                  size: Responsive.rs(context, 22, min: 18, max: 24),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusDurationSelector extends StatelessWidget {
  const _FocusDurationSelector({
    required this.options,
    required this.selectedIndex,
    required this.enabled,
    required this.onSelect,
  });

  final List<Duration> options;
  final int selectedIndex;
  final bool enabled;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Responsive.rs(context, 10, min: 8, max: 12),
      children: List.generate(options.length, (index) {
        final duration = options[index];
        final isSelected = index == selectedIndex;
        final label = "${duration.inMinutes} \u062f\u0642\u064a\u0642\u0629";
        return ChoiceChip(
          label: Text(label),
          selected: isSelected,
          onSelected: enabled ? (_) => onSelect(index) : null,
          selectedColor: colorScheme.primary.withAlpha(40),
          backgroundColor: colorScheme.surface.withAlpha(200),
          side: BorderSide(color: colorScheme.onSurface.withAlpha(isSelected ? 30 : 16)),
          labelStyle: TextStyle(
            color: isSelected ? colorScheme.primary : colorScheme.onSurface.withAlpha(160),
            fontWeight: FontWeight.w700,
            fontSize: Responsive.font(context, 12, min: 11, max: 13),
          ),
        );
      }),
    );
  }
}

class _SessionControls extends StatelessWidget {
  const _SessionControls({
    required this.isRunning,
    required this.onPause,
    required this.onResume,
    required this.onReset,
    required this.onCancel,
  });

  final bool isRunning;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onReset;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final gap = Responsive.rs(context, 12, min: 8, max: 14);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _FocusControlButton(
                label: isRunning
                    ? "\u0625\u064a\u0642\u0627\u0641 \u0645\u0624\u0642\u062a"
                    : "\u0627\u0633\u062a\u0643\u0645\u0627\u0644",
                onTap: isRunning ? onPause : onResume,
              ),
            ),
            SizedBox(width: gap),
            Expanded(
              child: _FocusControlButton(
                label: "\u0625\u0639\u0627\u062f\u0629",
                onTap: onReset,
              ),
            ),
          ],
        ),
        SizedBox(height: gap),
        _FocusActionButton(
          label: "\u0625\u0644\u063a\u0627\u0621 \u0627\u0644\u062c\u0644\u0633\u0629",
          onTap: onCancel,
        ),
      ],
    );
  }
}

class _FocusPrimaryButton extends StatelessWidget {
  const _FocusPrimaryButton({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final height = Responsive.rs(context, 56, min: 48, max: 60);
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.primaryBlue,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              Responsive.rs(context, 16, min: 12, max: 18),
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: Responsive.font(context, 15, min: 13, max: 16),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _FocusInlineButton extends StatelessWidget {
  const _FocusInlineButton({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = Responsive.rs(context, 14, min: 12, max: 16);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        hoverColor: colorScheme.onSurface.withAlpha(12),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.rs(context, 14, min: 12, max: 16),
            vertical: Responsive.rs(context, 8, min: 6, max: 10),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: colorScheme.surface,
            border: Border.all(color: colorScheme.onSurface.withAlpha(16)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: colorScheme.onSurface.withAlpha(200),
              fontWeight: FontWeight.w700,
              fontSize: Responsive.font(context, 12, min: 11, max: 13),
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusControlButton extends StatelessWidget {
  const _FocusControlButton({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = Responsive.rs(context, 18, min: 14, max: 20);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        hoverColor: colorScheme.onSurface.withAlpha(12),
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: Responsive.rs(context, 12, min: 10, max: 14),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: colorScheme.surface,
            border: Border.all(color: colorScheme.onSurface.withAlpha(16)),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurface.withAlpha(210),
                fontWeight: FontWeight.w700,
                fontSize: Responsive.font(context, 12, min: 11, max: 13),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusStatsRow extends StatelessWidget {
  const _FocusStatsRow({
    required this.totalMinutesLabel,
    required this.sessions,
  });

  final String totalMinutesLabel;
  final int sessions;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final gap = Responsive.rs(context, 14, min: 10, max: 16);
    return Row(
      children: [
        Expanded(
          child: _FocusStatCard(
            title: "\u0625\u062c\u0645\u0627\u0644\u064a \u0627\u0644\u062a\u0631\u0643\u064a\u0632",
            value: "$totalMinutesLabel \u062f\u0642\u064a\u0642\u0629",
            icon: Icons.timer_rounded,
            accent: colorScheme.primary,
          ),
        ),
        SizedBox(width: gap),
        Expanded(
          child: _FocusStatCard(
            title: "\u0627\u0644\u062c\u0644\u0633\u0627\u062a \u0627\u0644\u0645\u0643\u062a\u0645\u0644\u0629",
            value: sessions.toString(),
            icon: Icons.check_circle_rounded,
            accent: AppTheme.homeAccent,
          ),
        ),
      ],
    );
  }
}

class _FocusStatCard extends StatelessWidget {
  const _FocusStatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final radius = Responsive.rs(context, 24, min: 20, max: 28);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.rs(context, 14, min: 12, max: 16),
        vertical: Responsive.rs(context, 16, min: 12, max: 18),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.onSurface.withAlpha(16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 30 : 10),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                icon,
                color: accent,
                size: Responsive.rs(context, 20, min: 18, max: 22),
              ),
              Text(
                title,
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(170),
                  fontSize: Responsive.font(context, 11, min: 9, max: 12),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: Responsive.rs(context, 12, min: 10, max: 14)),
          Text(
            value,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: Responsive.font(context, 17, min: 15, max: 20),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusActionButton extends StatelessWidget {
  const _FocusActionButton({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final height = Responsive.rs(context, 56, min: 48, max: 60);
    final radius = Responsive.rs(context, 20, min: 16, max: 24);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        hoverColor: colorScheme.onSurface.withAlpha(12),
        child: Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: colorScheme.surface,
            border: Border.all(color: colorScheme.onSurface.withAlpha(18)),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurface,
              fontSize: Responsive.font(context, 14, min: 12, max: 16),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FocusSessionSnapshot {
  const FocusSessionSnapshot({
    required this.sessionStart,
    required this.duration,
    required this.remaining,
    required this.state,
    required this.completedSessions,
    required this.totalFocusSeconds,
  });

  final DateTime? sessionStart;
  final Duration duration;
  final Duration remaining;
  final FocusSessionState state;
  final int completedSessions;
  final int totalFocusSeconds;
}

class FocusSessionCache {
  static const _keyStart = "focus_session_start";
  static const _keyDuration = "focus_session_duration";
  static const _keyRemaining = "focus_session_remaining";
  static const _keyCompleted = "focus_completed_sessions";
  static const _keyTotalMinutes = "focus_total_minutes";
  static const _keyTotalSeconds = "focus_total_seconds";
  static const _keyState = "focus_session_state";

  static Future<FocusSessionSnapshot> load() async {
    final prefs = await SharedPreferences.getInstance();
    final durationSeconds =
        prefs.getInt(_keyDuration) ?? _FocusModeScreenState.kFocusDefaultDuration.inSeconds;
    final remainingSeconds =
        prefs.getInt(_keyRemaining) ?? _FocusModeScreenState.kFocusDefaultDuration.inSeconds;
    final startMs = prefs.getInt(_keyStart);
    final completed = prefs.getInt(_keyCompleted) ?? 0;
    final totalSeconds = prefs.getInt(_keyTotalSeconds);
    final totalMinutes = prefs.getInt(_keyTotalMinutes) ?? 0;
    final stateRaw = prefs.getString(_keyState);

    final duration = Duration(seconds: durationSeconds);
    final remaining = Duration(seconds: remainingSeconds);
    final sessionStart =
        startMs == null ? null : DateTime.fromMillisecondsSinceEpoch(startMs);

    return FocusSessionSnapshot(
      sessionStart: sessionStart,
      duration: duration,
      remaining: remaining,
      state: _parseState(stateRaw),
      completedSessions: completed,
      totalFocusSeconds: totalSeconds ?? (totalMinutes * 60),
    );
  }

  static FocusSessionState _parseState(String? raw) {
    for (final value in FocusSessionState.values) {
      if (value.name == raw) return value;
    }
    return FocusSessionState.idle;
  }

  static Future<void> saveSession({
    required DateTime? sessionStart,
    required Duration duration,
    required Duration remaining,
    required FocusSessionState sessionState,
    required int completedSessions,
    required int totalFocusSeconds,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (sessionStart == null) {
      await prefs.remove(_keyStart);
    } else {
      await prefs.setInt(_keyStart, sessionStart.millisecondsSinceEpoch);
    }
    await prefs.setInt(_keyDuration, duration.inSeconds);
    await prefs.setInt(_keyRemaining, remaining.inSeconds);
    await prefs.setInt(_keyCompleted, completedSessions);
    await prefs.setInt(_keyTotalSeconds, totalFocusSeconds);
    await prefs.setInt(_keyTotalMinutes, totalFocusSeconds ~/ 60);
    await prefs.setString(_keyState, sessionState.name);
  }
}

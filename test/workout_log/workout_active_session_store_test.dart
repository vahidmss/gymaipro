import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/workout_log/services/workout_active_session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('total workout timer persists across reload (simulating Back/re-entry)', () async {
    final store = WorkoutActiveSessionStore.instance;
    final t0 = DateTime(2026, 12, 19, 10, 0, 0);

    final started = await store.startOrResume(
      userId: 'u1',
      dateKey: '2026-12-19',
      sessionTitle: 'سینه و پشت بازو',
      now: t0,
    );
    expect(started.computeElapsedSeconds(t0), 0);

    // 12 minutes later (after exiting and re-entering screen)
    final t1 = t0.add(const Duration(minutes: 12, seconds: 34));
    final reloaded = await store.load(
      'u1',
      expectedDateKey: '2026-12-19',
      now: t1,
    );
    expect(reloaded, isNotNull);
    expect(reloaded!.sessionTitle, 'سینه و پشت بازو');
    expect(reloaded.computeElapsedSeconds(t1), 12 * 60 + 34);
  });

  test('pause and resume accumulate elapsed seconds accurately', () async {
    final store = WorkoutActiveSessionStore.instance;
    final t0 = DateTime(2026, 12, 19, 10, 0, 0);
    await store.startOrResume(userId: 'u1', dateKey: '2026-12-19', now: t0);

    final tPause = t0.add(const Duration(seconds: 95));
    final paused = await store.pauseTimer('u1', now: tPause);
    expect(paused!.isPaused, isTrue);
    expect(paused.computeElapsedSeconds(tPause.add(const Duration(minutes: 5))), 95);

    final tResume = tPause.add(const Duration(minutes: 5));
    final resumed = await store.resumeTimer('u1', now: tResume);
    expect(resumed!.isPaused, isFalse);
    expect(resumed.computeElapsedSeconds(tResume.add(const Duration(seconds: 25))), 120);
  });

  test('rest timer state persists and expires cleanly', () async {
    final store = WorkoutActiveSessionStore.instance;
    final t0 = DateTime(2026, 12, 19, 10, 0, 0);
    await store.startOrResume(userId: 'u1', dateKey: '2026-12-19', now: t0);

    await store.updateRestState(
      userId: 'u1',
      restSessionActive: true,
      restRunning: true,
      restTotalSeconds: 90,
      restPausedRemainingSeconds: 90,
      restEndTime: t0.add(const Duration(seconds: 90)),
      now: t0,
    );

    final mid = await store.load('u1', now: t0.add(const Duration(seconds: 30)));
    expect(mid!.computeRestRemainingSeconds(t0.add(const Duration(seconds: 30))), 60);
    expect(mid.computeRestRemainingSeconds(t0.add(const Duration(seconds: 95))), 0);
  });

  test('stale sessions older than 6 hours auto-expire and clear', () async {
    final store = WorkoutActiveSessionStore.instance;
    final t0 = DateTime(2026, 12, 19, 8, 0, 0);
    await store.startOrResume(userId: 'u1', dateKey: '2026-12-19', now: t0);

    final after7h = t0.add(const Duration(hours: 7));
    final loaded = await store.load('u1', now: after7h);
    expect(loaded, isNull);
  });

  test('hasLoggedSets flag persists via startOrResume and markSetLogged', () async {
    final store = WorkoutActiveSessionStore.instance;
    final t0 = DateTime(2026, 12, 19, 10, 0, 0);
    final started = await store.startOrResume(
      userId: 'u1',
      dateKey: '2026-12-19',
      now: t0,
    );
    expect(started.hasLoggedSets, isFalse);

    final marked = await store.markSetLogged(
      'u1',
      now: t0.add(const Duration(seconds: 30)),
    );
    expect(marked, isNotNull);
    expect(marked!.hasLoggedSets, isTrue);

    final reloaded = await store.load(
      'u1',
      expectedDateKey: '2026-12-19',
      now: t0.add(const Duration(minutes: 2)),
    );
    expect(reloaded!.hasLoggedSets, isTrue);
  });

  test('sessions are isolated per user and cleared on finish', () async {
    final store = WorkoutActiveSessionStore.instance;
    final t0 = DateTime(2026, 12, 19, 10, 0, 0);
    await store.startOrResume(userId: 'u1', dateKey: '2026-12-19', now: t0);
    await store.startOrResume(userId: 'u2', dateKey: '2026-12-19', now: t0);

    await store.clear('u1');
    expect(await store.load('u1', now: t0), isNull);
    expect(await store.load('u2', now: t0), isNotNull);
  });
}
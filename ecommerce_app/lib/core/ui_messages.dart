import 'package:flutter/foundation.dart';

/// One voice for every save / remove / update result shown to the user.
///
/// Before this existed the same failure arrived in five different shapes —
/// *"Save failed."*, *"Failed to save Kaarigar — your entries are still here."*,
/// *"Could not save this address: a raw exception"* — so the user could never
/// tell at a glance what broke or whether their typing survived.
///
/// Three rules, applied everywhere:
///
///  1. always name **what** the message is about;
///  2. on failure, say that **nothing typed was lost** and how to retry;
///  3. never put a raw exception on screen — [report] keeps it for the console.
class UiMessages {
  const UiMessages._();

  // ── create ──────────────────────────────────────────────────────────────

  static String created(String what) => '$what created.';

  static String createFailed(String what) => _why('create', what, null);

  // ── update / save ───────────────────────────────────────────────────────

  static String saved(String what) => '$what saved.';

  static String saveFailed(String what) => _why('save', what, null);

  static String updated(String what) => '$what updated.';

  static String updateFailed(String what) => _why('update', what, null);

  /// The shared shape of every "this failed but nothing was lost" line.
  ///
  /// `detail` sits between the reassurance and the retry instruction so the
  /// sentence still reads in one breath: *"Couldn't save Customer — your
  /// entries are still here. Phone already registered. Press Save to retry."*
  static String _why(String verb, String what, String? detail) {
    final head = "Couldn't $verb $what — your entries are still here.";
    return detail == null ? '$head Press Save to retry.' : '$head $detail Press Save to retry.';
  }

  // ── remove ──────────────────────────────────────────────────────────────

  static String removed(String what) => '$what removed.';

  static String removeFailed(String what) =>
      "Couldn't remove $what — nothing was changed. Please try again.";

  // ── generic action (nothing was typed, so no "entries are still here") ──

  static String actionDone(String what) => '$what done.';

  static String actionFailed(String what) =>
      "Couldn't $what — nothing was changed. Please try again.";

  /// Raw failure detail belongs in the console, never on screen.
  ///
  /// Returns a short, human line so a call site can still log it without
  /// interpolating an exception into a [SnackBar].
  static String report(String context, Object error) {
    debugPrint('[$context] $error');
    return error is Exception ? 'Something went wrong.' : '$error';
  }

  /// Failure line for an error the caller has already logged.
  ///
  /// [detail] is an optional *sanitised* reason the user genuinely needs
  /// (e.g. "No matching metal rate has been published") — never a raw
  /// exception.
  static String saveFailedWhy(String what, {String? detail}) =>
      _why('save', what, detail);

  /// [saveFailedWhy] for an edit to something that already exists.
  static String updateFailedWhy(String what, {String? detail}) =>
      _why('update', what, detail);

  /// Turns an optional backend reason into something safe to show.
  ///
  /// Returns `null` when the value is empty, looks like a raw exception, or is
  /// long enough to be a stack trace — the caller then falls back to the
  /// generic [saveFailed] line.
  static String? safeDetail(String? raw) {
    if (raw == null) return null;
    final first = raw.trim().split(RegExp(r'[\r\n]')).first.trim();
    if (first.isEmpty || first.length > 140) return null;
    const leaky = [
      'Exception',
      'SocketException',
      'HandshakeException',
      'ClientException',
      'TimeoutException',
      'Bad state',
      'FormatException',
      'dart:',
      'package:',
      '#0 ',
    ];
    if (leaky.any(first.contains)) return null;
    return first;
  }
}

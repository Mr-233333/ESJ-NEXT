import 'dart:async';

import 'package:anx_reader/service/esj/client.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum EsjSessionStatus {
  idle,
  checking,
  signedIn,
  signedOut,
  expired,
  unavailable,
  signingIn,
  signingOut,
  localSignOut,
  signOutIncomplete,
}

class EsjSessionState {
  const EsjSessionState(this.status, {this.profile, this.problem});

  final EsjSessionStatus status;
  final EsjProfile? profile;
  final EsjProblem? problem;

  bool get busy =>
      status == EsjSessionStatus.checking ||
      status == EsjSessionStatus.signingIn ||
      status == EsjSessionStatus.signingOut;
}

final esjCatalogRevisionProvider = StateProvider<int>((ref) => 0);

final esjCatalogPausedProvider = Provider<bool>((ref) {
  final status = ref.watch(esjSessionProvider.select((state) => state.status));
  return status == EsjSessionStatus.signingIn ||
      status == EsjSessionStatus.signingOut ||
      status == EsjSessionStatus.signOutIncomplete ||
      status == EsjSessionStatus.expired;
});

final esjSessionProvider =
    NotifierProvider<EsjSession, EsjSessionState>(EsjSession.new);

class EsjSession extends Notifier<EsjSessionState> {
  final _client = EsjClient();
  Future<void>? _check;
  bool _disposed = false;
  bool _cancelled = false;
  EsjSessionState? _beforeLogin;

  @override
  EsjSessionState build() {
    ref.onDispose(() {
      _disposed = true;
      _client.cancelCheck();
    });
    return const EsjSessionState(EsjSessionStatus.idle);
  }

  Future<void> check({bool requested = false}) async {
    if (_check case final pending?) return pending;
    if (state.busy) return;
    if (!requested &&
        (state.status == EsjSessionStatus.localSignOut ||
            state.status == EsjSessionStatus.signOutIncomplete)) {
      return;
    }

    final previous = state;
    _cancelled = false;
    state = EsjSessionState(
      EsjSessionStatus.checking,
      profile: previous.profile,
    );

    final operation = _client.check().then((result) {
      if (_disposed) return;
      if (_cancelled) {
        state = previous;
      } else {
        _usePageResult(result, previous);
      }
    });

    _check = operation;
    try {
      await operation;
    } finally {
      _check = null;
    }
  }

  void cancelCheck() {
    if (_check == null) return;
    _cancelled = true;
    _client.cancelCheck();
  }

  bool beginLogin() {
    if (state.busy ||
        state.profile != null ||
        state.status == EsjSessionStatus.signOutIncomplete) {
      return false;
    }
    _beforeLogin = state;
    state = const EsjSessionState(EsjSessionStatus.signingIn);
    _invalidateCatalog();
    return true;
  }

  void finishLogin(EsjPageResult? result) {
    final previous = _beforeLogin;
    if (_disposed || previous == null) return;
    _beforeLogin = null;
    if (result == null) {
      state = previous;
    } else {
      _usePageResult(result, previous, invalidate: false);
    }
    _invalidateCatalog();
  }

  Future<void> signOut() async {
    if (state.busy) return;
    _update(const EsjSessionState(EsjSessionStatus.signingOut));
    _invalidateCatalog();
    final result = await _client.signOut();
    if (_disposed) return;
    final status = !result.local
        ? EsjSessionStatus.signOutIncomplete
        : result.remote
            ? EsjSessionStatus.signedOut
            : EsjSessionStatus.localSignOut;
    _update(EsjSessionState(status));
    _invalidateCatalog();
  }

  void _invalidateCatalog() =>
      ref.read(esjCatalogRevisionProvider.notifier).state++;

  void catalogExpired() {
    if (ref.read(esjCatalogPausedProvider)) return;
    _update(const EsjSessionState(EsjSessionStatus.expired));
    _invalidateCatalog();
  }

  void retryCatalog() {
    if (state.status == EsjSessionStatus.expired) {
      _update(const EsjSessionState(EsjSessionStatus.signedOut));
    }
  }

  void _usePageResult(EsjPageResult result, EsjSessionState previous,
      {bool invalidate = true}) {
    if (invalidate &&
        ((result.signedOut && previous.profile != null) ||
            (result.profile != null && previous.profile == null))) {
      _invalidateCatalog();
    }
    if (result.profile case final profile?) {
      _update(EsjSessionState(EsjSessionStatus.signedIn, profile: profile));
    } else if (result.signedOut) {
      _update(EsjSessionState(
        previous.profile != null || previous.status == EsjSessionStatus.expired
            ? EsjSessionStatus.expired
            : EsjSessionStatus.signedOut,
      ));
    } else {
      _update(EsjSessionState(
        EsjSessionStatus.unavailable,
        profile: previous.profile,
        problem: result.problem,
      ));
    }
  }

  void _update(EsjSessionState next) {
    final oldAvatar = state.profile?.avatar;
    state = next;
    if (oldAvatar != null && !identical(oldAvatar, next.profile?.avatar)) {
      unawaited(MemoryImage(oldAvatar).evict());
    }
  }
}

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/features/sync/sync_triggers.dart';

void main() {
  test('calls onOnline only when the connection comes back', () async {
    final changes = StreamController<List<ConnectivityResult>>();
    var calls = 0;
    final watcher = ConnectivityWatcher(changes: changes.stream, onOnline: () => calls++);

    changes
      ..add([ConnectivityResult.none]) // offline
      ..add([ConnectivityResult.wifi]) // back online → sync
      ..add([ConnectivityResult.wifi, ConnectivityResult.mobile]) // still online
      ..add([ConnectivityResult.none]) // offline again
      ..add([ConnectivityResult.mobile]); // back online → sync
    await Future<void>.delayed(Duration.zero);

    expect(calls, 2);
    await watcher.dispose();
    await changes.close();
  });

  test('errors from the plugin are ignored', () async {
    final changes = StreamController<List<ConnectivityResult>>();
    var calls = 0;
    final watcher = ConnectivityWatcher(changes: changes.stream, onOnline: () => calls++);

    changes
      ..addError(Exception('no plugin'))
      ..add([ConnectivityResult.wifi]);
    await Future<void>.delayed(Duration.zero);

    expect(calls, 1);
    await watcher.dispose();
    await changes.close();
  });
}

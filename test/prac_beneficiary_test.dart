import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bus_koi/core/services/connectivity_service.dart';
import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/repo/beneficiary_local_db.dart';
import 'package:bus_koi/prac/repo/beneficiary_repository.dart';
import 'package:bus_koi/prac/ui/beneficiary_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Tracks "server" state across requests so a GET after a POST reflects
/// what was just created — matching how `json-server` actually behaves.
/// (A GET that always answered `[]` regardless of prior POSTs made the sync
/// service's post-push reconciliation wrongly conclude a just-created
/// record had been deleted remotely, and delete it locally.)
class _FakeServerState {
  final List<Map<String, dynamic>> items = [];
  int nextId = 11;
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this._state);

  final _FakeServerState _state;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _FakeHttpClientRequest(200, () => jsonEncode(_state.items));

  @override
  Future<HttpClientRequest> postUrl(Uri url) async =>
      _FakeHttpClientRequest(201, null, onRequestBody: (body) {
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        final created = {...decoded, 'id': _state.nextId++};
        _state.items.add(created);
        return jsonEncode(created);
      });

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    if (method.toUpperCase() == 'POST') {
      return postUrl(url);
    }
    return getUrl(url);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.statusCode, this._staticBody, {this.onRequestBody});

  final int statusCode;
  final String Function()? _staticBody;
  final String Function(String requestBody)? onRequestBody;

  final List<int> _requestBytes = [];

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Encoding encoding = utf8;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  bool bufferOutput = true;

  @override
  int contentLength = -1;

  @override
  void add(List<int> data) {
    _requestBytes.addAll(data);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _requestBytes.addAll(chunk);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final responseBody = onRequestBody != null
        ? onRequestBody!(utf8.decode(_requestBytes))
        : _staticBody!.call();
    return _FakeHttpClientResponse(statusCode, responseBody);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this.statusCode, this.body);

  @override
  final int statusCode;
  final String body;

  @override
  int get contentLength => utf8.encode(body).length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => '';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([utf8.encode(body)]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBeneficiaryLocalDb extends BeneficiaryLocalDb {
  final Map<int, LocalBeneficiaryRecord> _localStore = {};
  final Map<int, Beneficiary> _remoteStore = {};

  @override
  Future<List<Beneficiary>> getAll() async => _localStore.values
      .where((r) => r.syncStatus != SyncStatus.pendingDelete)
      .map((r) => r.beneficiary)
      .toList();

  @override
  Future<List<LocalBeneficiaryRecord>> getAllLocalRecords() async =>
      _localStore.values.toList();

  @override
  Future<List<Beneficiary>> getAllRemote() async =>
      _remoteStore.values.toList();

  @override
  Future<Beneficiary?> getById(int id) async {
    final rec = _localStore[id];
    if (rec == null || rec.syncStatus == SyncStatus.pendingDelete) return null;
    return rec.beneficiary;
  }

  @override
  Future<LocalBeneficiaryRecord?> getLocalRecordById(int id) async =>
      _localStore[id];

  @override
  Future<int> nextTempId() async {
    if (_localStore.isEmpty) return -1;
    final minId = _localStore.keys.reduce((a, b) => a < b ? a : b);
    return (minId < 0 ? minId : 0) - 1;
  }

  @override
  Future<int> getPendingCount() async =>
      _localStore.values.where((r) => r.isPending).length;

  @override
  Future<Set<int>> getPendingIds() async => _localStore.values
      .where((r) => r.isPending)
      .map((r) => r.beneficiary.id)
      .toSet();

  @override
  Future<void> upsertAll(
    List<Beneficiary> items, {
    bool replaceAll = false,
  }) async {
    if (replaceAll) {
      _localStore.removeWhere((_, r) => r.syncStatus == SyncStatus.synced);
    }
    for (final item in items) {
      _localStore[item.id] = LocalBeneficiaryRecord(
        beneficiary: item,
        syncStatus: SyncStatus.synced,
      );
    }
  }

  @override
  Future<void> replaceRemoteAll(List<Beneficiary> items) async {
    _remoteStore.clear();
    for (final item in items) {
      _remoteStore[item.id] = item;
    }
  }

  @override
  Future<void> upsert(
    Beneficiary item, {
    SyncStatus syncStatus = SyncStatus.synced,
  }) async {
    _localStore[item.id] = LocalBeneficiaryRecord(
      beneficiary: item,
      syncStatus: syncStatus,
    );
  }

  @override
  Future<void> upsertRemote(Beneficiary item) async {
    _remoteStore[item.id] = item;
  }

  @override
  Future<void> replaceLocalId(int oldTempId, Beneficiary created) async {
    _localStore.remove(oldTempId);
    _localStore[created.id] = LocalBeneficiaryRecord(
      beneficiary: created,
      syncStatus: SyncStatus.synced,
    );
    _remoteStore[created.id] = created;
  }

  @override
  Future<void> deleteById(int id) async {
    _localStore.remove(id);
  }

  @override
  Future<void> deleteRemoteById(int id) async {
    _remoteStore.remove(id);
  }

  @override
  Future<void> clear() async {
    _localStore.clear();
    _remoteStore.clear();
  }

  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('Adding a beneficiary pops back and inserts into list', (
    tester,
  ) async {
    // One shared state for the whole test: `createHttpClient` below runs
    // again for every `HttpClient()` package:http constructs (once per
    // top-level http.get/post call), so a state created inside it would be
    // a fresh, empty one each time instead of a shared fake "server".
    final serverState = _FakeServerState();
    await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<BeneficiaryRepository>(
              create: (_) =>
                  BeneficiaryRepository(localDb: _FakeBeneficiaryLocalDb()),
            ),
            Provider<ConnectivityService>(create: (_) => ConnectivityService()),
          ],
          child: const MaterialApp(home: BeneficiaryFlow()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Name'), 'Alice');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'alice@example.com',
      );
      await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '123456');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Address'),
        '123 Main St',
      );

      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();

      if (find.byType(SnackBar).evaluate().isNotEmpty) {
        final snackBarText = tester
            .widget<Text>(
              find.descendant(
                of: find.byType(SnackBar),
                matching: find.byType(Text),
              ),
            )
            .data;
        fail('Unexpected SnackBar: $snackBarText');
      }

      expect(find.text('Beneficiary List'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
    }, createHttpClient: (_) => _FakeHttpClient(serverState));
  });
}

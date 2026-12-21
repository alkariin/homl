import 'dart:async';
import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:homl/data/models/device_session.dart';
import 'package:homl/data/models/user.dart';
import 'package:homl/data/local/local_lock.dart';
import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/local/local_transfer.dart';

import 'package:homl/data/sync/outbox.dart';
import 'package:homl/helpers/biometric_storage.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/local_storage_manager.dart';
import 'package:homl/helpers/pin_verifier.dart';
import 'package:homl/helpers/server_address.dart';

import 'api.dart';

/// Exception thrown when login fails
class UserRequestFailure implements Exception {}

/// Exception thrown when the access token is not found
class UserNotFoundFailure implements Exception {}

class UserOtherFailure implements Exception {}

/// Exception thrown when the password-reset code is wrong or expired
class ResetCodeInvalidFailure implements Exception {}

/// Exception thrown when the server takes no new accounts (its operator set
/// REGISTRATION_OPEN=false)
class RegistrationClosedFailure implements Exception {}

/// Exception thrown when the signed-in devices cannot be read or signed out
/// (the server out of reach, or refusing).
class SessionsRequestFailure implements Exception {}

class UsersRepository {
  final Api? _injectedApi;

  /// The Api singleton by default; injectable so the tests can drive the
  /// repository against a fake HTTP adapter (see Api.internal).
  ///
  /// Resolved lazily on purpose: building the singleton restores the session
  /// from the secure storage, which the widget/cubit tests do not have — they
  /// stub the repository methods and must never touch the network.
  late final Api apiInstance = _injectedApi ?? Api();

  /// The homl server check behind [changeServer]; injectable for the tests.
  final Future<ServerCheck> Function(String apiBaseUrl) _checkServer;

  UsersRepository(
      {Api? api, Future<ServerCheck> Function(String apiBaseUrl)? checkServer})
      : _injectedApi = api,
        _checkServer = checkServer ?? _defaultCheck;

  static Future<ServerCheck> _defaultCheck(String apiBaseUrl) =>
      checkServer(apiBaseUrl);

  /// Points the app at [apiBaseUrl] (the login screen: signed out), once a
  /// homl server answered there; the check is returned either way.
  ///
  /// Moving to another server wipes what this device kept, the changes not
  /// sent yet included: account ids repeat from one server to the next, so
  /// those kept "for the same account's next sign-in" could otherwise reach
  /// someone else's account there.
  Future<ServerCheck> changeServer(String apiBaseUrl) async {
    final check = await _checkServer(apiBaseUrl);
    if (check.outcome != ServerCheckOutcome.ok) return check;

    if (apiBaseUrl != ServerAddress.current) {
      await LocalStorageManager.clearDataCaches();
      Outbox.instance.forget();
    }
    await ServerAddress.save(apiBaseUrl);
    apiInstance.useServer(apiBaseUrl);
    return check;
  }

  /// Starts using the app without a server (homl-web/docs/local-mode.md):
  /// the data of the no-server mode already on this device, or a fresh
  /// account in [language]. Signed out only. What a previous session left
  /// in the local store goes: the data shown from now on is this device's.
  /// [startOver] first deletes the device data, for data that cannot be
  /// opened any more ([LocalDataUnreadable]).
  Future<void> useWithoutServer(Language language,
      {bool startOver = false}) async {
    if (startOver) {
      await LocalServer.instance.erase();
      await LocalLock.disable();
    }
    await LocalServer.instance.open(language: language.name);
    // Back to the device data: it no longer waits for an account.
    await LocalTransfer.cancel();
    await LocalStorageManager.clearDataCaches();
    Outbox.instance.forget();
    await LocalMode.set(true);
    // Through its lock: data left waiting for an account is still guarded.
    await apiInstance.openLocal();
  }

  /// Erases the no-server data of this device for good, and goes back to
  /// the login screen ([AuthenticationStatus.localDataErased]). The PIN and
  /// fingerprint of the no-server mode go with it.
  Future<void> eraseLocalData() async {
    await LocalServer.instance.erase();
    await LocalLock.disable();
    await LocalTransfer.cancel();
    await LocalMode.set(false);
    await LocalStorageManager.clearDataCaches();
    Outbox.instance.forget();
    apiInstance.useNetwork();
    apiInstance.updateStatus(AuthenticationStatus.localDataErased);
  }

  /// Leaves the no-server mode for a server: the sign-in screen, the device
  /// data kept to move into the next account signed in ([LocalTransfer]).
  Future<void> leaveLocalMode() async {
    await LocalTransfer.markForNextAccount();
    await LocalMode.set(false);
    await LocalStorageManager.clearDataCaches();
    Outbox.instance.forget();
    apiInstance.useNetwork();
    apiInstance.updateStatus(AuthenticationStatus.unauthenticated);
  }

  Future<AuthenticationStatus> login(String username, String password) async {
    late Response<dynamic> response;
    try {
      response = await apiInstance.api.post('/login', data: {
        'username': username,
        'password': password,
      });
    } on DioException catch (err) {
      if (err.response?.statusCode == 401) {
        throw UserRequestFailure();
      }
      throw UserOtherFailure();
    }

    if (response.data == null || !response.data!.containsKey('refresh_token')) {
      throw UserNotFoundFailure();
    }

    await LocalStorageManager.setValue(
        LocalStorageKey.refreshToken, response.data!['refresh_token']);
    apiInstance.accessToken = response.data!['access_token'];
    apiInstance.updateStatus(AuthenticationStatus.authenticated);

    return AuthenticationStatus.authenticated;
  }

  /// Whether the server takes new accounts, asked before the sign-up form is
  /// shown. Null when it cannot tell — offline, or a server older than the
  /// route: the form is then shown and the sign-up itself has the last word.
  Future<bool?> isRegistrationOpen() async {
    try {
      final response = await apiInstance.api.get<dynamic>('/registration');
      final data = response.data;
      final open = data is Map ? data['open'] : null;
      return open is bool ? open : null;
    } on DioException catch (err) {
      log('Registration status unavailable',
          name: 'UsersRepository', error: err);
      return null;
    }
  }

  Future<AuthenticationStatus> register(
      String username, String password, Language language) async {
    late Response<dynamic> response;
    try {
      response = await apiInstance.api.post('/registration', data: {
        'username': username,
        'password': password,
        'language': language.name,
      });
    } on DioException catch (err) {
      if (err.response?.data?['error']?['code'] == 'REGISTRATION_CLOSED') {
        throw RegistrationClosedFailure();
      }
      rethrow;
    }

    if (response.data == null || !response.data!.containsKey('refresh_token')) {
      throw UserNotFoundFailure();
    }

    await LocalStorageManager.setValue(
        LocalStorageKey.refreshToken, response.data!['refresh_token']);
    apiInstance.accessToken = response.data!['access_token'];
    apiInstance.updateStatus(AuthenticationStatus.authenticated);

    return AuthenticationStatus.authenticated;
  }

  /// The account's signed-in devices, this one first (`current`).
  Future<List<DeviceSession>> listSessions() async {
    try {
      final response = await apiInstance.api.get<List<dynamic>>('/sessions');
      return [
        for (final session in response.data ?? const [])
          DeviceSession.fromJson(Map<String, dynamic>.from(session as Map)),
      ];
    } on DioException catch (_) {
      throw SessionsRequestFailure();
    }
  }

  /// Signs device session [id] out: its next request is refused.
  Future<void> revokeSession(String id) async {
    try {
      await apiInstance.api.delete<void>('/sessions/$id');
    } on DioException catch (err) {
      // Gone already: what was asked is done.
      if (err.response?.statusCode == 404) return;
      throw SessionsRequestFailure();
    }
  }

  /// Signs out every device but this one.
  Future<void> revokeOtherSessions() async {
    try {
      await apiInstance.api.delete<void>('/sessions');
    } on DioException catch (_) {
      throw SessionsRequestFailure();
    }
  }

  Future<void> logout() async {
    try {
      await apiInstance.api.post('/logout'); // doesn't work without await
    } catch (err) {
      // Offline or server error: still clear the local session below.
      log('Logout request failed', name: 'UsersRepository', error: err);
    } finally {
      // The stored E2EE seed survives on purpose so the same user unlocks
      // again on the next login; only the in-memory keys are dropped.
      await _endSession(AuthenticationStatus.unauthenticated);
    }
  }

  /// Deletes the account server-side — the password is re-checked there — then
  /// wipes every trace of it on this device. A superset of [logout]: the E2EE
  /// seed, the PIN keypair and the biometric entry die with the account.
  Future<void> deleteAccount(String password) async {
    try {
      await apiInstance.api.delete('/account', data: {'password': password});
    } on DioException catch (err) {
      if (err.response?.statusCode == 401) {
        throw UserRequestFailure();
      }
      throw UserOtherFailure();
    }

    try {
      // The biometric keypair lives outside the secure storage box, and may
      // simply not exist on this device.
      await removeStorageFile();
    } catch (err) {
      log('Biometric storage cleanup failed',
          name: 'UsersRepository', error: err);
    }
    await LocalStorageManager.clearAll();
    await _endSession(AuthenticationStatus.accountDeleted);
  }

  /// Ends the local session: forget the tokens, the cached data and the
  /// offline PIN, lock the in-memory E2EE keys and broadcast the new status so
  /// the app navigates.
  Future<void> _endSession(AuthenticationStatus status) =>
      apiInstance.endSession(status);

  /// Requests a password-reset code by email. The server always answers 204,
  /// whether or not the account exists, so success reveals nothing.
  Future<void> requestPasswordReset(String email) async {
    try {
      await apiInstance.api.post('/resetPassword', data: {'username': email});
    } on DioException {
      throw UserOtherFailure();
    }
  }

  /// Exchanges the emailed 6-digit code for a new password and a session.
  Future<void> confirmPasswordReset(
      String email, String code, String newPassword) async {
    late Response<dynamic> response;
    try {
      response = await apiInstance.api.post('/confirmResetPassword', data: {
        'username': email,
        'code': code,
        'password': newPassword,
      });
    } on DioException catch (err) {
      if (err.response?.data?['error']?['code'] == 'RESET_CODE_INVALID') {
        throw ResetCodeInvalidFailure();
      }
      throw UserOtherFailure();
    }

    if (response.data == null || !response.data!.containsKey('refresh_token')) {
      throw UserOtherFailure();
    }

    await LocalStorageManager.setValue(
        LocalStorageKey.refreshToken, response.data!['refresh_token']);
    apiInstance.accessToken = response.data!['access_token'];
    apiInstance.updateStatus(AuthenticationStatus.authenticated);
  }

  Future<void> updatePassword(String oldPassword, String newPassword) async {
    late Response<dynamic> response;
    try {
      response = await apiInstance.api.put('/password',
          data: {'oldPassword': oldPassword, 'newPassword': newPassword});
    } on DioException catch (err) {
      if (err.response?.statusCode == 401) {
        throw UserRequestFailure();
      }
      throw UserOtherFailure();
    }

    if (response.data == null || !response.data.containsKey('refresh_token')) {
      throw UserOtherFailure();
    }

    await LocalStorageManager.setValue(
        LocalStorageKey.refreshToken, response.data['refresh_token']);
    apiInstance.accessToken = response.data['access_token'];
  }

  /// Sets up (or removes) the PIN / fingerprint factor. [biometricKeyPair]:
  /// the keypair just created for the fingerprint.
  Future<User> secureAuth(User user, {String? biometricKeyPair}) async {
    late Response<Map<String, dynamic>> response;
    try {
      response = await apiInstance.api
          .put<Map<String, dynamic>>('/secureAuth', data: user.toJson());
    } on DioException catch (err) {
      if (err.response?.statusCode == 401) {
        throw UserRequestFailure();
      }
      throw UserOtherFailure();
    }

    if (response.data == null) {
      throw UserOtherFailure();
    }

    // The new factor is the session's from now on: the next refreshes carry
    // it, and a new PIN is the one to check offline.
    final pin = user.isPinEnabled ? user.pin : null;
    apiInstance.holdSecondFactor(
        pin: pin,
        biometricKeyPair: user.isFingerprintEnabled ? biometricKeyPair : null);
    if (pin != null) {
      await PinVerifier.store(pin);
    } else {
      await PinVerifier.clear();
    }

    return User.fromJson(response.data!);
  }
}

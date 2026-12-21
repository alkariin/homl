import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:developer';

import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/repositories/users.repository.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/server_reachability.dart';

part 'login_state.dart';

class LoginCubit extends Cubit<LoginState> {
  final UsersRepository _usersRepository;

  // Dev-only prefill, injected with --dart-define (see run-local.sh). Both
  // default to the empty string in regular builds, keeping the fields blank.
  static const _devUsername = String.fromEnvironment('DEV_USERNAME');
  static const _devPassword = String.fromEnvironment('DEV_PASSWORD');

  LoginCubit(this._usersRepository)
      : super(const LoginState(
            username: _devUsername, password: _devPassword));

  void usernameChanged(String username) {
    emit(state.update(username: username));
  }

  void passwordChanged(String password) {
    emit(state.update(password: password));
  }

  /// Opens the app without a server, on the data of this device (a fresh
  /// account in [language] the first time, or in place of data that cannot
  /// be opened with [startOver]).
  Future<LocalStart> useWithoutServer(Language language,
      {bool startOver = false}) async {
    try {
      await _usersRepository.useWithoutServer(language, startOver: startOver);
      return LocalStart.started;
    } on LocalDataUnreadable catch (err) {
      log('The device data cannot be opened', name: 'LoginCubit', error: err);
      return LocalStart.unreadable;
    } catch (err) {
      log('Could not start without a server', name: 'LoginCubit', error: err);
      return LocalStart.failed;
    }
  }

  Future<void> submit() async {
    if (state.status == LoginStatus.submitting) return;
    if (state.username.isNotEmpty && state.password.isNotEmpty) {
      // Reset the flags so a second failed attempt re-triggers the listener.
      emit(state.update(
          isLoginIncorrect: false,
          isServerUnreachable: false,
          status: LoginStatus.submitting));
      try {
        await _usersRepository.login(state.username, state.password);
        emit(state.update(status: LoginStatus.editing));
      } on UserRequestFailure catch (err) {
        log('Login request failed', name: 'LoginCubit', error: err);
        emit(state.update(
            isLoginIncorrect: true, status: LoginStatus.editing));
      } on UserNotFoundFailure catch (err) {
        log('Login failed: user not found', name: 'LoginCubit', error: err);
        emit(state.update(
            isLoginIncorrect: true, status: LoginStatus.editing));
      } catch (err) {
        log('Unexpected login error', name: 'LoginCubit', error: err);
        // No answer from the server: say so rather than blame the password.
        final unreachable = ServerReachability.instance.isOffline;
        emit(state.update(
            isLoginIncorrect: !unreachable,
            isServerUnreachable: unreachable,
            status: LoginStatus.editing));
      }
    }
  }
}

/// How starting without a server went.
enum LocalStart {
  started,

  /// The device data is there but cannot be opened any more (its key is
  /// gone): it can only be replaced by a fresh journal.
  unreadable,

  /// Anything else, a storage failure say: trying again may work.
  failed,
}

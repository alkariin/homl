part of 'app_cubit.dart';

class AppState extends Equatable {
  final Language locale; // only language used when unlogged
  final AppMessage? errorModal;

  /// Light, dark or as the system: a preference of this device, not of the
  /// account (see [AppCubit.updateThemeMode]).
  final ThemeMode themeMode;

  /// Plain or ivory, on top of [themeMode]: a preference of this device too
  /// (see [AppCubit.updateColorTheme]).
  final ColorTheme colorTheme;

  const AppState(
      {required this.locale,
      this.errorModal,
      this.themeMode = ThemeMode.system,
      this.colorTheme = ColorTheme.plain});

  AppState copyWith(
      {Language? locale,
      AppMessage? errorModal,
      bool clearErrorModal = false,
      ThemeMode? themeMode,
      ColorTheme? colorTheme}) {
    return AppState(
      locale: locale ?? this.locale,
      errorModal: clearErrorModal ? null : (errorModal ?? this.errorModal),
      themeMode: themeMode ?? this.themeMode,
      colorTheme: colorTheme ?? this.colorTheme,
    );
  }

  @override
  List<Object?> get props => [locale, errorModal, themeMode, colorTheme];
}

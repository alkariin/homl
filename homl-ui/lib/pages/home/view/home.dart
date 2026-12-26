import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/data/repositories/categories.repository.dart';
import 'package:homl/data/repositories/events.repository.dart';

import 'package:homl/components/app_bar_mark.dart';
import 'package:homl/components/update_notice.dart';
import 'package:homl/components/pending_changes.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/tags.repository.dart';
import 'package:homl/data/sync/outbox.dart';
import 'package:homl/helpers/app_message.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/server_reachability.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/pages/account/view/export_reminder_dialog.dart';
import 'package:homl/pages/categories/categories.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/home/view/home_drawer.dart';
import 'package:homl/pages/home/view/local_switch.dart';
import 'package:homl/pages/insert/bloc/insert_cubit.dart';
import 'package:homl/pages/insert/insert.dart';
import 'package:homl/pages/list/bloc/list_cubit.dart';
import 'package:homl/pages/list/list.dart';

class HomePage extends StatefulWidget {
  final String username;

  const HomePage({super.key, required this.username});

  static Route<void> route(String username) {
    return MaterialPageRoute<void>(
        builder: (_) => HomePage(username: username));
  }

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // Created once for the lifetime of the page, not on every build.
  final EventsRepository _eventsRepository = EventsRepository();
  final CategoriesRepository _categoriesRepository = CategoriesRepository();
  final TagsRepository _tagsRepository = TagsRepository();

  @override
  void dispose() {
    _eventsRepository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
        providers: [
          RepositoryProvider<EventsRepository>.value(value: _eventsRepository),
          RepositoryProvider<CategoriesRepository>.value(
              value: _categoriesRepository),
          RepositoryProvider<TagsRepository>.value(value: _tagsRepository),
        ],
        child: MultiBlocProvider(
            providers: [
              BlocProvider(
                  create: (BuildContext context) => HomeCubit(
                      context.read<SettingsRepository>(),
                      _eventsRepository,
                      _categoriesRepository,
                      _tagsRepository,
                      widget.username)),
              BlocProvider(
                  create: (BuildContext context) =>
                      ListCubit(context.read<HomeCubit>())),
              // Provided here rather than by the Add tab: the app bar mark
              // lives above the PageView and follows the tags of the event
              // being written. The edit route, outside this scope, still
              // creates its own (seeded from the event).
              BlocProvider(
                  create: (BuildContext context) =>
                      InsertCubit(_eventsRepository, _tagsRepository)),
            ],
            child: BlocBuilder<HomeCubit, HomeState>(builder: (context, state) {
              return HomeView(state.settings.defaultScreen);
            })));
  }
}

class HomeView extends StatefulWidget {
  final bool defaultView;

  const HomeView(this.defaultView, {super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  late final PageController _pageController;

  /// True once the user changed the tab himself: the async-loaded
  /// defaultScreen setting must not override an explicit navigation.
  bool _userNavigated = false;

  /// Set while we drive the PageView ourselves (a created event sends the user
  /// back to the list, the defaultScreen setting arrives late): the resulting
  /// page change is not a user navigation and must not wipe the toast we just
  /// showed.
  bool _ownPageChange = false;

  /// Stored name of the tag being typed in the visible tab's field, watched
  /// by the app bar mark. Cleared on a tab change: the mark then falls back
  /// to the tags chosen in the tab the user lands on.
  final ValueNotifier<String?> _typedTag = ValueNotifier(null);

  late final AppLifecycleListener _lifecycle;

  /// An event was just created on the Add tab: the export reminder looks at
  /// the count once the shared events include it (see [_remindToExport]).
  bool _eventJustCreated = false;
  bool _reminding = false;

  @override
  void initState() {
    super.initState();
    // defaultScreen setting: false opens on Search, true on Add.
    _currentIndex = widget.defaultView ? 2 : 1;
    // The controller must start on the same page as the selected tab,
    // otherwise the PageView shows page 0 while the nav bar says otherwise.
    _pageController = PageController(initialPage: _currentIndex);
    // Back in the foreground after a while: the data may have changed on
    // another device.
    _lifecycle = AppLifecycleListener(
        onResume: () => context.read<HomeCubit>().refreshIfStale());
    // Signed in after leaving the no-server mode: the device data moves
    // into the account (local_switch.dart).
    if (!LocalMode.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(moveDeviceDataToAccount(context));
      });
    }
  }

  @override
  void didUpdateWidget(covariant HomeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The settings arrive asynchronously: apply the new default tab as long
    // as the user has not navigated on his own yet.
    if (widget.defaultView != oldWidget.defaultView && !_userNavigated) {
      setState(() {
        _currentIndex = widget.defaultView ? 2 : 1;
      });
      if (_pageController.hasClients) {
        _ownPageChange = true;
        _pageController.jumpToPage(_currentIndex);
      }
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _pageController.dispose();
    _typedTag.dispose();
    super.dispose();
  }

  /// Offers an export once the account holds enough events
  /// (helpers/export_reminder.dart). Looked at right after a creation, and
  /// again once the reloaded events include it, whichever sees it first.
  Future<void> _remindToExport() async {
    if (!_eventJustCreated || _reminding) return;
    _reminding = true;
    try {
      // Without a server, this device holds the only copy: the reminder
      // comes back every 50 events.
      await remindToExport(context, context.read<HomeCubit>(),
          repeat: LocalMode.enabled);
    } finally {
      _reminding = false;
    }
  }

  /// The Search tab's view switch: the event list, or the timeline of
  /// the periods among the same results. The icon shows the view a tap
  /// leads to.
  Widget _viewSwitch() {
    return BlocBuilder<ListCubit, ListState>(
      buildWhen: (previous, current) => previous.timeline != current.timeline,
      builder: (context, state) {
        final localization = AppLocalizations.of(context)!;
        return IconButton(
          tooltip: state.timeline
              ? localization.list_showList
              : localization.list_showTimeline,
          icon: FaIcon(
              state.timeline
                  ? FontAwesomeIcons.listUl
                  : FontAwesomeIcons.chartGantt,
              size: 18),
          onPressed: () => context.read<ListCubit>().toggleTimeline(),
        );
      },
    );
  }

  /// The app bar mark, fed by the tags of the visible tab: the search
  /// filters, the tags of the event being written, or nothing on the
  /// Categories tab, which has no tag field.
  Widget _mark() {
    return BlocBuilder<HomeCubit, HomeState>(builder: (context, home) {
      switch (_currentIndex) {
        case 1:
          return BlocBuilder<ListCubit, ListState>(
              builder: (context, state) => AppBarMark(
                  tagNames: state.chosenTagNames(home.categories),
                  typedTag: _typedTag,
                  accentColorOf: home.markAccentFor));
        case 2:
          return BlocBuilder<InsertCubit, InsertState>(
              builder: (context, state) => AppBarMark(
                  tagNames: state.tagNames,
                  typedTag: _typedTag,
                  accentColorOf: home.markAccentFor));
        default:
          return AppBarMark(
              tagNames: const [], accentColorOf: home.markAccentFor);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    var localization = AppLocalizations.of(context)!;

    final tabTitles = [
      localization.nav_categories,
      localization.nav_search,
      localization.nav_add,
    ];

    return MultiBlocListener(
      listeners: [
        BlocListener<HomeCubit, HomeState>(
          listener: (context, state) {
            final homeCubit = context.read<HomeCubit>();
            if (state.modal != null) {
              showToast(context, state.modal!.localize(localization),
                      duration: const Duration(seconds: 5))
                  .closed
                  .then((_) {
                homeCubit.endModal();
              });
            }
          },
        ),
        // The events reloaded with the one just created.
        BlocListener<HomeCubit, HomeState>(
          listenWhen: (previous, current) =>
              _eventJustCreated &&
              current.events.length > previous.events.length,
          listener: (context, state) {
            unawaited(_remindToExport()
                .whenComplete(() => _eventJustCreated = false));
          },
        ),
      ],
      child: Scaffold(
        appBar: AppBar(
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu_rounded),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          title: Text(tabTitles[_currentIndex]),
          actions: [
            const UpdateNoticeButton(),
            BlocSelector<HomeCubit, HomeState, OutboxCounts>(
                selector: (state) => state.pendingChanges,
                builder: (context, counts) => PendingChangesButton(
                    counts: counts,
                    onChanged: () => context.read<HomeCubit>().init())),
            BlocSelector<HomeCubit, HomeState, DateTime?>(
                selector: (state) => state.lastSyncedAt,
                builder: (context, lastSyncedAt) =>
                    OfflineIndicator(lastSyncedAt: lastSyncedAt)),
            if (_currentIndex == 1) _viewSwitch(),
            _mark(),
            const SizedBox(width: 16)
          ],
        ),
        body: PageView(
          controller: _pageController,
          children: [
            // "Show the events" on a category's page leads to the list.
            CategoriesPage(onShowEvents: (category) {
              context.read<ListCubit>().showCategory(category);
              _userNavigated = true;
              _ownPageChange = true;
              _pageController.animateToPage(1,
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.ease);
            }),
            ListPage(typedTag: _typedTag),
            // A created event brings the user back to the list.
            InsertView(
              typedTag: _typedTag,
              onCreated: () {
                _eventJustCreated = true;
                unawaited(_remindToExport());
                _ownPageChange = true;
                _pageController.animateToPage(1,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.ease);
              },
            ),
          ],
          onPageChanged: (index) {
            // A change we did not trigger ourselves is a user swipe: the
            // toast of the tab he is leaving does not belong to the new
            // one. Our own moves keep it (the "event created"
            // confirmation rides along to the list).
            if (_ownPageChange) {
              _ownPageChange = false;
            } else {
              dismissToasts(context);
            }
            // The field of the tab being left keeps its text; its
            // suggestion is not what the mark must show here.
            _typedTag.value = null;
            setState(() {
              if (index != _currentIndex) _userNavigated = true;
              _currentIndex = index;
            });
          },
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: context.homl.card,
            border:
                Border(top: BorderSide(color: context.homl.rule, width: 0.5)),
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            backgroundColor: Colors.transparent,
            elevation: 0,
            showSelectedLabels: false,
            showUnselectedLabels: false,
            selectedItemColor: context.homl.ink,
            unselectedItemColor: context.homl.ink.withValues(alpha: 0.3),
            iconSize: 22,
            onTap: (index) {
              dismissToasts(context);
              setState(() {
                _userNavigated = true;
                _currentIndex = index;
                _ownPageChange = true;
                _pageController.animateToPage(index,
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.ease);
              });
            },
            items: [
              BottomNavigationBarItem(
                  icon: const FaIcon(FontAwesomeIcons.tags),
                  label: localization.nav_categories),
              BottomNavigationBarItem(
                  icon: const FaIcon(FontAwesomeIcons.magnifyingGlass),
                  label: localization.nav_search),
              BottomNavigationBarItem(
                  icon: const FaIcon(FontAwesomeIcons.plus, size: 26),
                  label: localization.nav_add),
            ],
          ),
        ),
        drawer: const HomeDrawer(),
      ),
    );
  }
}

/// Shown in the app bar while the server cannot be reached: the screens run
/// on the data saved on this device, changes need a connection. Tapping it
/// says so, with the date of that data when known.
class OfflineIndicator extends StatelessWidget {
  final DateTime? lastSyncedAt;

  const OfflineIndicator({super.key, this.lastSyncedAt});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Reachability>(
      stream: ServerReachability.instance.stream,
      initialData: ServerReachability.instance.value,
      builder: (context, snapshot) {
        if (snapshot.data != Reachability.offline) {
          return const SizedBox.shrink();
        }
        final localization = AppLocalizations.of(context)!;
        final syncedAt = lastSyncedAt;
        final message = syncedAt == null
            ? localization.offline_explanation
            : localization.offline_explanationSince(
                DateFormat.MMMd(Localizations.localeOf(context).toString())
                    .add_Hm()
                    .format(syncedAt));
        return IconButton(
          tooltip: localization.offline_title,
          icon: const Icon(Icons.cloud_off_outlined),
          onPressed: () =>
              showToast(context, message, duration: const Duration(seconds: 6)),
        );
      },
    );
  }
}

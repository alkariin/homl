// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get global_unexpectedError => 'Erreur inattendue';

  @override
  String get global_serverUnreachable =>
      'Serveur injoignable : cette action nécessite une connexion.';

  @override
  String get account => 'Sécurité';

  @override
  String get account_logout => 'Se déconnecter';

  @override
  String get account_updatePassword => 'Mettre à jour le mot de passe';

  @override
  String get account_currentPassword => 'Mot de passe actuel';

  @override
  String get account_enterPassword => 'Entrer le nouveau mot de passe';

  @override
  String get account_repeatPassword => 'Répéter le mot de passe';

  @override
  String get account_fingerprintSwitchText =>
      'Activer le verrouillage par empreinte';

  @override
  String get account_fingerprintSwitchError =>
      'Impossible d\'utiliser l\'authentification biométrique sur cet appareil.';

  @override
  String get account_pinSwitchText => 'Ajouter un code PIN';

  @override
  String get account_pinSwitchError => 'Le code PIN n\'a pas pu être configuré';

  @override
  String get account_enterPin => 'Entrer le code PIN';

  @override
  String get account_pinEnabled => 'Le code PIN a été activé';

  @override
  String get account_pinDisabled => 'Le code PIN a été désactivé';

  @override
  String get account_pinIncorrect => 'Le code PIN est incorrect';

  @override
  String get account_pinOfflineUnavailable =>
      'Serveur injoignable. Ton PIN fonctionnera hors ligne une fois que tu l\'auras saisi ici avec une connexion.';

  @override
  String get account_returnToLogin => 'Retour à la connexion';

  @override
  String get account_passwordUpdated => 'Votre mot de passe a été mis à jour';

  @override
  String get account_passwordIncorrect => 'Le mot de passe est incorrect';

  @override
  String get account_passwordUpdateError =>
      'Une erreur est survenue pendant la mise à jour, réessayez plus tard';

  @override
  String get account_currentPasswordError => 'Entrez votre mot de passe actuel';

  @override
  String get account_passwordsNotIdentical =>
      'Les mots de passe ne sont pas identiques';

  @override
  String get account_deleteAccount => 'Supprimer mon compte';

  @override
  String get account_deleteAccountTitle => 'Supprimer votre compte ?';

  @override
  String get account_deleteAccountWarning =>
      'Ceci supprime définitivement votre compte ainsi que tous vos événements, tags et catégories, sur tous vos appareils. Cette action est irréversible. Saisissez votre mot de passe pour confirmer.';

  @override
  String get account_deleteAccountError =>
      'Le compte n\'a pas pu être supprimé, réessayez plus tard';

  @override
  String get account_deleted => 'Votre compte a été supprimé';

  @override
  String get account_sessions => 'Appareils connectés';

  @override
  String get sessions_thisDevice => 'Cet appareil';

  @override
  String sessions_lastActive(String date) {
    return 'Actif le $date';
  }

  @override
  String sessions_signedIn(String date) {
    return 'Connecté le $date';
  }

  @override
  String get sessions_signedInUnknown =>
      'Connecté avant le suivi des appareils';

  @override
  String sessions_app(String version) {
    return 'app $version';
  }

  @override
  String get sessions_unknownDevice => 'Appareil inconnu';

  @override
  String get sessions_signOut => 'Déconnecter';

  @override
  String get sessions_signOutTitle => 'Déconnecter cet appareil ?';

  @override
  String get sessions_signOutInfo =>
      'Il lui faudra le mot de passe pour se reconnecter. Ses modifications pas encore envoyées l\'attendent jusque-là.';

  @override
  String get sessions_signOutOthers => 'Déconnecter tous les autres appareils';

  @override
  String get sessions_signOutOthersTitle =>
      'Déconnecter tous les autres appareils ?';

  @override
  String get sessions_failed =>
      'Impossible de lister les appareils : il faut une connexion.';

  @override
  String get sessions_retry => 'Réessayer';

  @override
  String get sessions_actionFailed =>
      'Ça n\'a pas marché : réessaie quand le serveur est joignable.';

  @override
  String get sessions_activityNote =>
      'La dernière activité est mise à jour environ toutes les dix minutes d\'utilisation. L\'adresse est celle de ce moment-là.';

  @override
  String get login_usernameLabel => 'identifiant';

  @override
  String get login_passwordLabel => 'mot de passe';

  @override
  String get login_submit => 'connexion';

  @override
  String get login_register => 'Créer un compte';

  @override
  String get login_incorrectCredentials => 'Email ou mot de passe incorrect';

  @override
  String get login_serverUnreachable =>
      'Serveur injoignable. Vérifie ta connexion et réessaie.';

  @override
  String get login_invalidEmail => 'L\'email n\'est pas valide';

  @override
  String get login_invalidPassword =>
      'Doit contenir au moins un chiffre, une majuscule et une minuscule, un caractère spécial, et au moins 8 caractères';

  @override
  String get login_forgotPassword => 'Mot de passe oublié ?';

  @override
  String get login_pinLocked =>
      'Votre PIN a été bloqué après trop de tentatives. Veuillez vous connecter avec votre mot de passe.';

  @override
  String get login_server => 'Serveur';

  @override
  String get login_serverChoose => 'Choisir un serveur';

  @override
  String get login_serverLabel => 'Adresse du serveur';

  @override
  String get login_serverHint => 'ex. http://192.168.1.10:8090';

  @override
  String get login_serverInvalid =>
      'Saisissez une adresse comme http://192.168.1.10:8090';

  @override
  String get login_serverNoAnswer => 'Aucun serveur ne répond à cette adresse.';

  @override
  String get login_serverNotHoml =>
      'Quelque chose répond à cette adresse, mais ce n\'est pas un serveur homl.';

  @override
  String get login_serverUntrusted =>
      'Le certificat de ce serveur n\'est pas reconnu par l\'appareil.';

  @override
  String get login_serverCleartext =>
      'Connexion non chiffrée : à utiliser uniquement sur votre réseau domestique.';

  @override
  String login_serverConnected(String version) {
    return 'Connecté à homl $version';
  }

  @override
  String get login_serverConnectedNoVersion => 'Connecté au serveur';

  @override
  String get forgot_title => 'Réinitialiser le mot de passe';

  @override
  String get forgot_emailInstructions =>
      'Entrez votre adresse email et nous vous enverrons un code à 6 chiffres.';

  @override
  String get forgot_sendCode => 'Envoyer le code';

  @override
  String get forgot_codeInstructions =>
      'Entrez le code à 6 chiffres reçu par email et choisissez un nouveau mot de passe.';

  @override
  String get forgot_newPasswordLabel => 'Nouveau mot de passe';

  @override
  String get forgot_confirmPasswordLabel => 'Confirmer le mot de passe';

  @override
  String get forgot_submit => 'Réinitialiser le mot de passe';

  @override
  String get forgot_resendCode => 'Renvoyer le code';

  @override
  String get forgot_invalidCode => 'Le code est invalide ou a expiré';

  @override
  String account_pinAttemptsRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tentatives restantes',
      one: '1 tentative restante',
    );
    return '$_temp0';
  }

  @override
  String get biometric_failedTitle =>
      'Échec de l\'authentification par empreinte';

  @override
  String get biometric_failedMessage =>
      'Nous n\'avons pas pu vérifier votre empreinte digitale.';

  @override
  String get biometric_retry => 'Réessayer';

  @override
  String get biometric_usePassword => 'Utiliser mon mot de passe';

  @override
  String get register_submit => 'Créer un compte';

  @override
  String get register_failure => 'L\'inscription a échoué';

  @override
  String get register_closedTitle => 'Inscriptions fermées';

  @override
  String get register_closedInfo =>
      'Ce serveur n\'accepte pas de nouveaux comptes. La personne qui l\'administre peut ouvrir les inscriptions.';

  @override
  String get register_backToLogin => 'Retour à la connexion';

  @override
  String get settings_language => 'Langue';

  @override
  String get settings_selectLanguage => 'Sélectionner la langue';

  @override
  String get settings_homeTab => 'Écran d\'accueil';

  @override
  String get settings_selectHomeTab => 'Sélectionner l\'écran d\'accueil';

  @override
  String get settings_appearance => 'Apparence';

  @override
  String get settings_selectAppearance => 'Sélectionner l\'apparence';

  @override
  String get settings_themeSystem => 'Comme le système';

  @override
  String get settings_themeLight => 'Clair';

  @override
  String get settings_themeDark => 'Sombre';

  @override
  String get settings_themeMode => 'Mode';

  @override
  String get settings_colorTheme => 'Thème';

  @override
  String get settings_colorThemePlain => 'Uni';

  @override
  String get settings_colorThemeIvory => 'Ivoire';

  @override
  String get settings_about => 'À propos';

  @override
  String settings_versionApp(String version) {
    return 'App $version';
  }

  @override
  String settings_versionServer(String version) {
    return 'Serveur $version';
  }

  @override
  String get settings_versionServerUnavailable => 'Serveur injoignable';

  @override
  String get global_cancel => 'Annuler';

  @override
  String get global_save => 'Enregistrer';

  @override
  String get global_delete => 'Supprimer';

  @override
  String get global_close => 'Fermer';

  @override
  String get global_undo => 'Annuler';

  @override
  String get global_update => 'Mettre à jour';

  @override
  String get e2ee_cancel => 'Annuler';

  @override
  String get e2ee_continue => 'Continuer';

  @override
  String get account_e2eeSwitchText =>
      'Chiffrement de bout en bout (seul cet appareil peut lire)';

  @override
  String get account_e2eeEnableTitle => 'Chiffrer vos données';

  @override
  String get account_e2eeEnableWarning =>
      'Vos tags, catégories et notes seront chiffrés sur cet appareil avec une clé que vous seul possédez. Le serveur ne pourra plus les lire. Si vous perdez la clé et sa phrase de récupération, les données seront définitivement perdues.';

  @override
  String get account_e2eeDisableTitle => 'Désactiver le chiffrement';

  @override
  String get account_e2eeDisableWarning =>
      'Vos données resteront chiffrées sur le serveur, mais celui-ci pourra de nouveau les lire. Continuer ?';

  @override
  String get account_e2eeEnabled => 'Chiffrement activé';

  @override
  String get account_e2eeDisabled => 'Chiffrement désactivé';

  @override
  String get account_e2eeError =>
      'Échec du changement de chiffrement, réessayez plus tard';

  @override
  String get account_e2eeMnemonicTitle => 'Votre phrase de récupération';

  @override
  String get account_e2eeMnemonicHint =>
      'Notez ces 12 mots et conservez-les en lieu sûr. C\'est le seul moyen de récupérer vos données sur un autre appareil ou après une réinstallation. Nous ne pouvons pas les récupérer à votre place.';

  @override
  String get account_e2eeMnemonicSkip => 'Ignorer (risqué)';

  @override
  String get account_e2eeMnemonicSaved => 'C\'est noté';

  @override
  String account_e2eeMnemonicCount(int count) {
    return '$count mots';
  }

  @override
  String get account_e2eeMnemonicCopy => 'Copier';

  @override
  String get account_e2eeMnemonicCopied => 'Phrase de récupération copiée';

  @override
  String get e2ee_lockedTitle => 'Données chiffrées';

  @override
  String get e2ee_lockedExplanation =>
      'Ce compte est chiffré de bout en bout, mais cet appareil n\'a pas de clé. Saisissez votre phrase de récupération pour déverrouiller vos données, ou supprimez-les pour repartir de zéro.';

  @override
  String get e2ee_restoreHint => 'Phrase de récupération (12 mots)';

  @override
  String get e2ee_restoreButton => 'Déverrouiller';

  @override
  String get e2ee_restoreInvalid =>
      'Cette phrase est valide mais ne correspond pas à ce compte. Elle vient peut-être d\'un autre compte ou d\'une activation annulée.';

  @override
  String get e2ee_restoreMalformed =>
      'Ce n\'est pas une phrase de récupération valide : vérifiez les fautes de frappe ou l\'autocorrection (12 mots anglais en minuscules).';

  @override
  String get e2ee_restoreUnknownWords => 'Mots absents du dictionnaire';

  @override
  String e2ee_restoreWordCount(int count) {
    return 'Vous avez saisi $count mots — une phrase de récupération en compte exactement 12.';
  }

  @override
  String get e2ee_restoreChecksum =>
      'Les 12 mots existent, mais la somme de contrôle échoue : deux mots sont probablement inversés, ou l\'un a été remplacé par un mot proche du dictionnaire.';

  @override
  String get e2ee_purgeButton => 'Supprimer mes données chiffrées';

  @override
  String get e2ee_purgeConfirmTitle => 'Tout supprimer ?';

  @override
  String get e2ee_purgeConfirmText =>
      'Ceci supprime définitivement tous vos événements, tags et catégories chiffrés et désactive le chiffrement. Cette action est irréversible.';

  @override
  String get e2ee_purgeConfirmAction => 'Supprimer';

  @override
  String get nav_categories => 'Catégories';

  @override
  String get nav_search => 'Rechercher';

  @override
  String get nav_add => 'Ajouter';

  @override
  String get insert_tagInputLabel => 'Ajouter un tag';

  @override
  String insert_newTagCategoryTitle(String tag) {
    return 'Nouveau tag \"$tag\" : choisir une catégorie';
  }

  @override
  String get insert_descriptionLabel => 'Description';

  @override
  String get insert_submit => 'Créer l\'événement';

  @override
  String get insert_eventCreated => 'Événement créé';

  @override
  String get insert_emptyError => 'Ajouter un tag ou une description';

  @override
  String get insert_periodSingleDay => 'Un jour';

  @override
  String get insert_periodClosed => 'Période';

  @override
  String get insert_periodOngoing => 'En cours';

  @override
  String get insert_dateLabel => 'Date';

  @override
  String get insert_dateFromLabel => 'Du';

  @override
  String get insert_dateToLabel => 'Au';

  @override
  String get insert_dateSinceLabel => 'Depuis';

  @override
  String insert_moreMonths(int count) {
    return '+ $count mois';
  }

  @override
  String get list_filterLabel => 'Tag ou texte';

  @override
  String get list_filterHint => '-Bob, \"plage\"';

  @override
  String get activity_title => 'Activité';

  @override
  String get activity_lastYear => '12 derniers mois';

  @override
  String get activity_pickYear => 'Choisir une année';

  @override
  String get activity_less => 'Moins';

  @override
  String get activity_more => 'Plus';

  @override
  String activity_day(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements',
      one: '1 événement',
      zero: 'Aucun événement',
    );
    return '$_temp0 · $date';
  }

  @override
  String get list_showTimeline => 'Afficher la frise';

  @override
  String get list_showList => 'Afficher la liste';

  @override
  String get timeline_empty =>
      'Aucune période ici. Un événement avec une date de fin, ou encore en cours, apparaît sur la frise.';

  @override
  String timeline_singleDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements d\'un seul jour ne sont pas affichés',
      one: '1 événement d\'un seul jour n\'est pas affiché',
    );
    return '$_temp0';
  }

  @override
  String get list_noEvents => 'Aucun événement trouvé';

  @override
  String get list_editEvent => 'Modifier l\'événement';

  @override
  String get list_deleteEventTitle => 'Supprimer l\'événement ?';

  @override
  String get list_deleteEventInfo =>
      'Cet événement et sa description seront définitivement supprimés.';

  @override
  String get list_eventUpdated => 'Événement mis à jour';

  @override
  String get list_groupAny => 'au moins un';

  @override
  String get list_groupAll => 'tous';

  @override
  String get list_groupAnyTooltip =>
      'Les événements avec au moins un de ses tags. Toucher pour tous.';

  @override
  String get list_groupAllTooltip =>
      'Les événements avec tous ses tags. Toucher pour au moins un.';

  @override
  String list_categoryTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'les $count tags',
      one: 'son seul tag',
    );
    return '$_temp0';
  }

  @override
  String get list_onThisDay => 'Ce jour-là';

  @override
  String get list_ongoingEnd => 'Terminer';

  @override
  String get list_ongoingStartedToday => 'Commencé aujourd\'hui';

  @override
  String list_ongoingMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count autres',
      one: '1 autre',
    );
    return '$_temp0';
  }

  @override
  String get list_ongoingLess => 'Voir moins';

  @override
  String get list_lastTime => 'Dernière fois :';

  @override
  String get list_lastTimeNow => 'en ce moment';

  @override
  String list_eventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements',
      one: '1 événement',
    );
    return '$_temp0';
  }

  @override
  String list_thisYearCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cette année',
      zero: 'aucun cette année',
    );
    return '$_temp0';
  }

  @override
  String get event_ongoing => 'En cours';

  @override
  String get event_endToday => 'Terminer aujourd\'hui';

  @override
  String get event_endOtherDay => 'Autre date…';

  @override
  String get event_endedToday => 'Terminé aujourd\'hui';

  @override
  String event_endedOn(String date) {
    return 'Terminé le $date';
  }

  @override
  String event_durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours',
      one: '1 jour',
    );
    return '$_temp0';
  }

  @override
  String event_durationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mois',
      one: '1 mois',
    );
    return '$_temp0';
  }

  @override
  String event_durationYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ans',
      one: '1 an',
    );
    return '$_temp0';
  }

  @override
  String event_sinceDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'depuis $count jours',
      one: 'depuis 1 jour',
    );
    return '$_temp0';
  }

  @override
  String event_sinceMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'depuis $count mois',
      one: 'depuis 1 mois',
    );
    return '$_temp0';
  }

  @override
  String event_sinceYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'depuis $count ans',
      one: 'depuis 1 an',
    );
    return '$_temp0';
  }

  @override
  String event_daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count jours',
      one: 'hier',
      zero: 'aujourd\'hui',
    );
    return '$_temp0';
  }

  @override
  String event_monthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count mois',
      one: 'il y a 1 mois',
    );
    return '$_temp0';
  }

  @override
  String event_yearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count ans',
      one: 'il y a 1 an',
    );
    return '$_temp0';
  }

  @override
  String get categories_newCategory => 'Nouvelle catégorie';

  @override
  String get categories_newShort => 'Nouvelle';

  @override
  String get categories_findTag => 'Trouver un tag';

  @override
  String categories_findTagIn(String category) {
    return 'Trouver dans $category';
  }

  @override
  String get categories_noTagFound => 'Aucun tag trouvé';

  @override
  String categories_groupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count groupes',
      one: '1 groupe',
    );
    return '$_temp0';
  }

  @override
  String categories_showEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Voir les $count événements',
      one: 'Voir l\'événement',
    );
    return '$_temp0';
  }

  @override
  String get categories_sort => 'Trier les tags';

  @override
  String get categories_sortUsage => 'Plus utilisés';

  @override
  String get categories_sortName => 'De A à Z';

  @override
  String get categories_actions => 'Modifier ou supprimer';

  @override
  String get categories_editCategory => 'Modifier la catégorie';

  @override
  String get categories_deleteCategory => 'Supprimer la catégorie ?';

  @override
  String get categories_deleteMoveTags =>
      'Déplacer les tags vers la catégorie Autres';

  @override
  String get categories_categoryName => 'Nom';

  @override
  String get categories_defaultDates => 'Dates';

  @override
  String get categories_defaultPersons => 'Personnes';

  @override
  String get categories_defaultOthers => 'Autres';

  @override
  String get categories_color => 'Couleur';

  @override
  String categories_tagCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags',
      one: '1 tag',
      zero: 'Aucun tag',
    );
    return '$_temp0';
  }

  @override
  String get categories_newTag => 'Nouveau tag';

  @override
  String get categories_browseTags => 'Parcourir les tags';

  @override
  String get categories_pickTag => 'Choisir un tag';

  @override
  String get categories_pickAll => 'Tout';

  @override
  String get categories_pickAllTooltip => 'Chercher toute la catégorie';

  @override
  String get categories_renameTag => 'Renommer le tag';

  @override
  String get categories_deleteTag => 'Supprimer le tag';

  @override
  String get categories_addSynonym => 'Ajouter un synonyme';

  @override
  String get categories_detachSynonym => 'Détacher le synonyme';

  @override
  String get categories_synonymName => 'Synonyme';

  @override
  String get categories_synonyms => 'Synonymes';

  @override
  String get categories_renameSynonym => 'Renommer le synonyme';

  @override
  String get categories_deleteSynonymTitle => 'Supprimer le synonyme ?';

  @override
  String categories_deleteSynonymInfo(String synonym, String tag) {
    return 'Les événements tagués \"$synonym\" seront déplacés vers \"$tag\".';
  }

  @override
  String get categories_moveTag => 'Déplacer vers une autre catégorie';

  @override
  String categories_moveTagTitle(String tag) {
    return 'Déplacer \"$tag\" vers';
  }

  @override
  String get categories_makeSynonym => 'En faire un synonyme de…';

  @override
  String categories_makeSynonymPick(String tag) {
    return '\"$tag\" devient un synonyme de';
  }

  @override
  String categories_makeSynonymTitle(String tag, String parent) {
    return 'Faire de \"$tag\" un synonyme de \"$parent\" ?';
  }

  @override
  String categories_makeSynonymInfo(String tag, String parent) {
    return 'Une recherche de \"$parent\" trouvera aussi les événements tagués \"$tag\".';
  }

  @override
  String categories_makeSynonymMoves(String category) {
    return 'Il passe dans la catégorie $category.';
  }

  @override
  String categories_makeSynonymFollowers(int count, String parent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ses $count synonymes deviennent aussi des synonymes de \"$parent\".',
      one: 'Son synonyme devient aussi un synonyme de \"$parent\".',
    );
    return '$_temp0';
  }

  @override
  String get categories_makeSynonymConfirm => 'En faire un synonyme';

  @override
  String categories_deleteTagTitle(String tag) {
    return 'Supprimer \"$tag\" ?';
  }

  @override
  String categories_deleteTagEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements utilisent ce tag.',
      one: '1 événement utilise ce tag.',
      zero: 'Aucun événement n\'utilise ce tag.',
    );
    return '$_temp0';
  }

  @override
  String categories_deleteTagSynonyms(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ses $count synonymes seront aussi supprimés.',
      one: 'Son synonyme sera aussi supprimé.',
    );
    return '$_temp0';
  }

  @override
  String categories_deleteTagExclusiveEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count d\'entre eux ne garderont que leur date.',
      one: '1 d\'entre eux ne gardera que sa date.',
    );
    return '$_temp0';
  }

  @override
  String get categories_deleteTagKeepEvents =>
      'Conserver ces événements, retirer le tag';

  @override
  String get categories_deleteTagDeleteEvents => 'Supprimer ces événements';

  @override
  String categories_deleteCategoryTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cette catégorie a $count tags.',
      one: 'Cette catégorie a 1 tag.',
      zero: 'Cette catégorie n\'a aucun tag.',
    );
    return '$_temp0';
  }

  @override
  String categories_deleteCategoryEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements les utilisent.',
      one: '1 événement les utilise.',
      zero: 'Aucun événement ne les utilise.',
    );
    return '$_temp0';
  }

  @override
  String get categories_deleteCategoryDeleteTags =>
      'Supprimer les tags, conserver les événements';

  @override
  String get categories_deleteCategoryDeleteAll =>
      'Supprimer les tags et leurs événements';

  @override
  String categories_deleteCategoryDeleteAllDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements utilisent ces tags et seront supprimés.',
      one: '1 événement utilise ces tags et sera supprimé.',
    );
    return '$_temp0';
  }

  @override
  String get categories_deleteTagNameConflict =>
      'Un de ces tags ou groupes existe déjà dans Autres. Renomme-le, ou supprime les tags au lieu de les déplacer.';

  @override
  String get categories_tagNameConflict =>
      'Cette catégorie a déjà un tag portant ce nom. Choisis-en un autre.';

  @override
  String get categories_groups => 'Groupes';

  @override
  String get categories_newGroup => 'Nouveau groupe';

  @override
  String get categories_editGroup => 'Modifier le groupe';

  @override
  String get categories_deleteGroup => 'Supprimer le groupe';

  @override
  String get categories_groupHint =>
      'Taper son nom ajoute tous ses tags à un événement, et cherche les événements qui en ont au moins un.';

  @override
  String get categories_groupMembers => 'Tags du groupe';

  @override
  String get categories_groupNeedsMembers => 'Choisis au moins un tag.';

  @override
  String get categories_groupNameTaken =>
      'Un tag ou un groupe porte déjà ce nom.';

  @override
  String get categories_groupNameReserved => 'Ce nom est réservé aux dates.';

  @override
  String get categories_groupNameConflict =>
      'Cette catégorie a déjà un groupe portant ce nom. Choisis-en un autre.';

  @override
  String get categories_groupEmpty => 'Plus aucun tag';

  @override
  String categories_deleteGroupTitle(String group) {
    return 'Supprimer \"$group\" ?';
  }

  @override
  String get categories_deleteGroupInfo =>
      'Seul le groupe disparaît : ses tags et leurs événements restent.';

  @override
  String get categories_ungrouped => 'Sans groupe';

  @override
  String categories_groupLastTag(String tag) {
    return '$tag est le dernier tag de ce groupe : le retirer supprime le groupe.';
  }

  @override
  String get offline_title => 'Hors ligne';

  @override
  String get offline_explanation =>
      'Serveur injoignable. Tu consultes les données enregistrées sur cet appareil ; les modifications nécessitent une connexion. L\'app se reconnecte toute seule.';

  @override
  String offline_explanationSince(String date) {
    return 'Serveur injoignable. Tu consultes les données enregistrées sur cet appareil (mises à jour le $date) ; les modifications nécessitent une connexion. L\'app se reconnecte toute seule.';
  }

  @override
  String get sync_savedOffline =>
      'Enregistré sur cet appareil. Ce sera envoyé dès que le serveur sera joignable.';

  @override
  String get sync_sent =>
      'Tes modifications faites hors ligne ont été envoyées.';

  @override
  String get sync_restored =>
      'Un événement supprimé sur un autre appareil avait été modifié ici : il est revenu, avec tes modifications.';

  @override
  String get sync_kept =>
      'Un élément que tu avais supprimé avait été modifié sur un autre appareil : il a été gardé.';

  @override
  String get sync_conflicts =>
      'Tes modifications hors ligne ont remplacé celles faites sur les mêmes événements depuis un autre appareil.';

  @override
  String get sync_parked =>
      'Certaines modifications n\'ont pas pu être envoyées : vois les modifications en attente.';

  @override
  String get sync_dropped =>
      'Une modification faite hors ligne a été abandonnée : ce qu\'elle modifiait avait été supprimé sur un autre appareil.';

  @override
  String get sync_pendingChangesFirst =>
      'Des modifications faites hors ligne attendent encore : envoie-les ou abandonne-les d\'abord.';

  @override
  String get pending_title => 'Modifications en attente';

  @override
  String get pending_info =>
      'Faites sur cet appareil pendant que le serveur était injoignable. Elles partent dès qu\'il répond.';

  @override
  String get pending_sendNow => 'Envoyer maintenant';

  @override
  String get pending_retry => 'Réessayer';

  @override
  String get pending_discard => 'Abandonner';

  @override
  String get pending_createEvent => 'Nouvel événement';

  @override
  String get pending_updateEvent => 'Événement modifié';

  @override
  String get pending_deleteEvent => 'Événement supprimé';

  @override
  String get pending_createTag => 'Nouveau tag';

  @override
  String get pending_updateTag => 'Tag modifié';

  @override
  String get pending_deleteTag => 'Tag supprimé';

  @override
  String get pending_createCategory => 'Nouvelle catégorie';

  @override
  String get pending_updateCategory => 'Catégorie modifiée';

  @override
  String get pending_deleteCategory => 'Catégorie supprimée';

  @override
  String get pending_createGroup => 'Nouveau groupe de tags';

  @override
  String get pending_updateGroup => 'Groupe de tags modifié';

  @override
  String get pending_deleteGroup => 'Groupe de tags supprimé';

  @override
  String get pending_waiting => 'En attente';

  @override
  String get pending_refused => 'Refusée par le serveur';

  @override
  String get pending_missingTag => 'Utilise un tag qui n\'a pas pu être créé';

  @override
  String get pending_missingParent =>
      'A besoin d\'une catégorie ou d\'un groupe qui n\'a pas pu être créé';

  @override
  String get pending_encryptionChanged =>
      'Le chiffrement a changé sur un autre appareil';

  @override
  String get pending_dataReplaced =>
      'Les données du serveur ont été remplacées (restauration d\'une sauvegarde)';

  @override
  String get logout_pendingTitle => 'Modifications non envoyées';

  @override
  String get logout_pendingConfirm => 'Se déconnecter quand même';

  @override
  String logout_pendingInfo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count modifications faites hors ligne ne sont pas encore sur le serveur. Te déconnecter les fait perdre.',
      one:
          '1 modification faite hors ligne n\'est pas encore sur le serveur. Te déconnecter la fait perdre.',
    );
    return '$_temp0';
  }

  @override
  String get account_exportData => 'Exporter mes données';

  @override
  String get account_exportDataHint =>
      'Un fichier avec tes catégories, tags et événements';

  @override
  String get account_importData => 'Importer des données';

  @override
  String get account_importDataHint =>
      'Ajouter le contenu d\'un fichier exporté';

  @override
  String get export_title => 'Exporter tes données';

  @override
  String get export_info =>
      'Le fichier contient tes catégories, tags et événements. Quiconque l\'obtient peut les lire, sauf s\'il est protégé par un mot de passe.';

  @override
  String get export_passwordSwitch => 'Protéger par un mot de passe';

  @override
  String get export_password => 'Mot de passe';

  @override
  String get export_passwordRepeat => 'Répète le mot de passe';

  @override
  String get export_passwordTooShort => 'Au moins 8 caractères';

  @override
  String get export_passwordHint =>
      'Sans ce mot de passe, personne ne peut ouvrir le fichier, pas même toi : il ne peut pas être récupéré.';

  @override
  String get export_e2eeWarning =>
      'Ton compte est chiffré de bout en bout : sans mot de passe, ce fichier contient tes données en clair.';

  @override
  String get export_confirm => 'Exporter';

  @override
  String get export_saved => 'Export enregistré';

  @override
  String get export_failed => 'L\'export a échoué, réessaie plus tard';

  @override
  String exportReminder_title(int count) {
    return 'Déjà $count événements !';
  }

  @override
  String get exportReminder_body =>
      'Ton journal grandit. Une bonne habitude à prendre : l\'exporter de temps en temps dans un fichier protégé par un mot de passe, que tu gardes de ton côté. Personne n\'est jamais tout à fait à l\'abri d\'un téléphone perdu, d\'un disque qui lâche ou d\'un pirate : ta propre copie te couvre quoi qu\'il arrive.';

  @override
  String get exportReminder_later => 'Plus tard';

  @override
  String get exportReminder_export => 'Exporter maintenant';

  @override
  String get import_passwordTitle => 'Fichier protégé';

  @override
  String get import_passwordInfo =>
      'Saisis le mot de passe choisi lors de l\'export.';

  @override
  String get import_passwordWrong => 'Mot de passe incorrect';

  @override
  String get import_open => 'Ouvrir';

  @override
  String get import_invalidFile =>
      'Ce fichier n\'est pas un export HOML, ou il est endommagé';

  @override
  String get import_newerVersion =>
      'Ce fichier vient d\'une version plus récente de HOML : mets l\'app à jour pour l\'importer';

  @override
  String get import_confirmTitle => 'Importer ce fichier ?';

  @override
  String import_confirmInfo(String date) {
    return 'Exporté le $date, il contient :';
  }

  @override
  String get import_confirmMerge =>
      'Tout est ajouté à ton compte : ce qui existe déjà est ignoré, et rien n\'est modifié ni supprimé.';

  @override
  String import_countCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count catégories',
      one: '1 catégorie',
    );
    return '$_temp0';
  }

  @override
  String import_countTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags',
      one: '1 tag',
    );
    return '$_temp0';
  }

  @override
  String import_countGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count groupes de tags',
      one: '1 groupe de tags',
    );
    return '$_temp0';
  }

  @override
  String import_countEvents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements',
      one: '1 événement',
    );
    return '$_temp0';
  }

  @override
  String get import_confirm => 'Importer';

  @override
  String import_progress(int done, int total) {
    return 'Import en cours… $done sur $total';
  }

  @override
  String get import_keepOpen =>
      'Garde l\'app ouverte jusqu\'à la fin de l\'import.';

  @override
  String get import_doneTitle => 'Import terminé';

  @override
  String get import_doneAdded => 'Ajouté :';

  @override
  String get import_doneNothing =>
      'Rien de nouveau : ton compte contenait déjà tout.';

  @override
  String import_doneExisting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements étaient déjà là.',
      one: '1 événement était déjà là.',
    );
    return '$_temp0';
  }

  @override
  String import_doneSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count éléments ont été refusés par le serveur (un nom de tag réservé, par exemple) et laissés de côté.',
      one:
          '1 élément a été refusé par le serveur (un nom de tag réservé, par exemple) et laissé de côté.',
    );
    return '$_temp0';
  }

  @override
  String get import_interrupted =>
      'Connexion perdue : l\'import s\'est arrêté. Importe à nouveau le même fichier pour le terminer, ce qui est déjà là sera ignoré.';

  @override
  String get update_available => 'Mise à jour disponible';

  @override
  String update_title(String release) {
    return 'homl $release est disponible';
  }

  @override
  String update_body(String release, String installed) {
    return 'Ton serveur tourne déjà en $release, cette app est encore en $installed. Mets-la à jour depuis Obtainium, ou télécharge l\'APK sur la page de la version.';
  }

  @override
  String get update_later => 'Plus tard';

  @override
  String get update_open => 'Page de la version';

  @override
  String get update_openFailed => 'Impossible d\'ouvrir la page de la version.';

  @override
  String get update_serverNeeded => 'Mise à jour du serveur nécessaire';

  @override
  String update_serverBody(String server, String minimum) {
    return 'Le serveur tourne en $server, et cette app a besoin d\'au moins $minimum : certaines fonctions peuvent échouer tant que le serveur n\'est pas mis à jour.';
  }

  @override
  String get update_serverClose => 'OK';

  @override
  String list_monthCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count événements',
      one: '1 événement',
    );
    return '$_temp0';
  }

  @override
  String get legal_title => 'Conditions et confidentialité';

  @override
  String legal_updated(String date) {
    return 'Dernière mise à jour : $date';
  }

  @override
  String get legal_termsHeading => 'Conditions d\'utilisation';

  @override
  String get legal_privacyHeading => 'Protection des données';

  @override
  String get legal_termsServiceTitle => 'Le service';

  @override
  String get legal_termsServiceBody =>
      'HOML est un journal personnel : tu y notes les événements de ta vie, tu les relies à des tags et des catégories, et tu parcours ton propre historique. Ces conditions s\'appliquent à ton utilisation de l\'app et du serveur HOML auquel tu te connectes.';

  @override
  String get legal_termsOperatorTitle => 'Qui l\'exploite';

  @override
  String get legal_termsOperatorBody =>
      'HOML est un logiciel libre et auto-hébergé. Chaque serveur est installé et géré par son exploitant — la personne ou l\'organisation qui l\'administre —, indépendamment des auteurs du logiciel. L\'exploitant du serveur choisi à la connexion est responsable de ton compte et de tes données.';

  @override
  String get legal_termsAccountTitle => 'Ton compte';

  @override
  String get legal_termsAccountBody =>
      'Il te faut une adresse e-mail valide et un mot de passe. Ton compte est personnel. Tu dois avoir au moins 16 ans, ou l\'accord d\'un parent ou d\'un représentant légal. Garde en lieu sûr ton mot de passe, ton PIN et, si tu actives le chiffrement de bout en bout, ta phrase de récupération : sans elle, personne ne peut récupérer tes données chiffrées.';

  @override
  String get legal_termsUseTitle => 'Utilisation';

  @override
  String get legal_termsUseBody =>
      'Utilise HOML dans le respect de la loi. N\'y stocke pas de contenus illicites, n\'essaie pas de perturber le serveur ni d\'accéder aux comptes d\'autres personnes. Quand tu écris sur d\'autres personnes, respecte leur vie privée.';

  @override
  String get legal_termsContentTitle => 'Tes contenus';

  @override
  String get legal_termsContentBody =>
      'Tes événements, tags et catégories t\'appartiennent. L\'exploitant ne les utilise que pour faire fonctionner le service. Tu peux les exporter à tout moment depuis la page Sécurité.';

  @override
  String get legal_termsAvailabilityTitle => 'Disponibilité';

  @override
  String get legal_termsAvailabilityBody =>
      'Le service est fourni « en l\'état », sans garantie de disponibilité ni d\'absence d\'erreurs. L\'exploitant peut le modifier, l\'interrompre ou y mettre fin. Exporte régulièrement tes données : le fichier est ta propre sauvegarde.';

  @override
  String get legal_termsLiabilityTitle => 'Responsabilité';

  @override
  String get legal_termsLiabilityBody =>
      'Dans la mesure permise par la loi, ni l\'exploitant ni les auteurs du logiciel ne répondent des pertes de données ou des dommages indirects résultant de l\'utilisation du service. Le logiciel lui-même est distribué sous la licence GNU Affero General Public License v3, sans garantie.';

  @override
  String get legal_termsEndTitle => 'Fermer ton compte';

  @override
  String get legal_termsEndBody =>
      'Tu peux supprimer ton compte à tout moment depuis la page Sécurité : tes données sont alors effacées du serveur. L\'exploitant peut fermer un compte qui enfreint ces conditions.';

  @override
  String get legal_termsLawTitle => 'Modifications et droit applicable';

  @override
  String get legal_termsLawBody =>
      'Ces conditions peuvent évoluer avec l\'app ; la version en vigueur est celle affichée ici, datée en haut de cette page. Elles sont régies par le droit suisse.';

  @override
  String get legal_privacyControllerTitle => 'Responsable';

  @override
  String get legal_privacyControllerBody =>
      'Le responsable du traitement de tes données est l\'exploitant du serveur auquel tu te connectes. Adresse-lui toute question ou demande concernant tes données. Les auteurs du logiciel n\'ont accès ni à ton serveur ni à tes données.';

  @override
  String get legal_privacyDataTitle => 'Données traitées';

  @override
  String get legal_privacyDataBody =>
      '• Compte : ton adresse e-mail, ton mot de passe (uniquement stocké haché), ta langue et tes préférences.\n• Contenus : tes événements (dates et descriptions), tags, catégories et groupes de tags.\n• Sécurité : pour chaque appareil connecté, la plateforme et la version de l\'app, son adresse IP, la date de connexion et de dernière activité ; ton PIN, stocké haché, ou la clé publique qui vérifie ton empreinte — l\'empreinte elle-même ne quitte jamais ton appareil.\n• Journaux techniques : le serveur enregistre chaque requête (heure, adresse IP, adresse appelée) pour fonctionner et se protéger.';

  @override
  String get legal_privacyPurposesTitle => 'Finalités';

  @override
  String get legal_privacyPurposesBody =>
      'Uniquement pour fournir le service (enregistrer, synchroniser et afficher tes contenus), sécuriser ton compte (connexion, appareils connectés, limitation des tentatives répétées) et t\'envoyer les e-mails nécessaires, comme un code de réinitialisation du mot de passe. La base légale est l\'exécution du contrat — fournir le service que tu as demandé en créant ton compte — et l\'intérêt légitime de l\'exploitant à le sécuriser. Aucune publicité, aucun pistage, aucune mesure d\'audience, aucune revente de données.';

  @override
  String get legal_privacySecurityTitle => 'Chiffrement';

  @override
  String get legal_privacySecurityBody =>
      'Les noms de catégories et de tags et les descriptions d\'événements sont chiffrés au repos sur le serveur. Avec le chiffrement de bout en bout (optionnel, dans la page Sécurité), ils sont chiffrés sur ton appareil et le serveur ne peut pas les lire ; les dates de tes événements restent lisibles par le serveur. Les connexions sont chiffrées quand le serveur est joint en HTTPS ; l\'app te prévient quand ce n\'est pas le cas.';

  @override
  String get legal_privacyDeviceTitle => 'Sur ton appareil';

  @override
  String get legal_privacyDeviceBody =>
      'Pour fonctionner hors ligne, l\'app garde une copie de tes données sur ton appareil, chiffrée avec une clé qui ne le quitte jamais. Te déconnecter l\'efface.\n\nSans serveur (une option de l\'écran de connexion), tes données sont uniquement sur ton appareil, chiffrées de la même façon, et ne sont envoyées nulle part. Personne d\'autre n\'en garde une copie : c\'est à toi de les exporter régulièrement. Les effacer depuis la page Sécurité les supprime définitivement.';

  @override
  String get legal_privacySharingTitle => 'Partage';

  @override
  String get legal_privacySharingBody =>
      'Tes données ne sont transmises à personne, sauf : au fournisseur d\'e-mail qu\'utilise l\'exploitant pour envoyer les e-mails de l\'app (il voit ton adresse et le message), à l\'hébergeur du serveur si l\'exploitant en utilise un, et aux autorités lorsque la loi l\'exige. L\'app ne contacte aucun autre service : le lien vers une nouvelle version ne s\'ouvre que si tu le touches.';

  @override
  String get legal_privacyRetentionTitle => 'Durée de conservation';

  @override
  String get legal_privacyRetentionBody =>
      'Tes données sont conservées tant que ton compte existe. Supprimer ton compte les efface du serveur ; elles peuvent subsister dans les sauvegardes de l\'exploitant jusqu\'à leur remplacement (28 jours par défaut). Une session d\'appareil prend fin après six mois sans utilisation, un code de réinitialisation après 15 minutes. La durée de conservation des journaux techniques dépend de la configuration du serveur.';

  @override
  String get legal_privacyRightsTitle => 'Tes droits';

  @override
  String get legal_privacyRightsBody =>
      'Selon la loi fédérale sur la protection des données (LPD) et, si tu te trouves dans l\'Union européenne, le RGPD, tu peux accéder à tes données, les faire rectifier ou effacer, les recevoir dans un format portable et t\'opposer à leur traitement. L\'essentiel se fait dans l\'app : tout modifier, exporter tes données, supprimer ton compte. Pour le reste, contacte l\'exploitant. Tu peux aussi déposer une plainte auprès d\'une autorité de surveillance : le PFPDT en Suisse, ou l\'autorité de ton pays dans l\'UE.';

  @override
  String get legal_privacyChangesTitle => 'Modifications';

  @override
  String get legal_privacyChangesBody =>
      'Cette politique peut évoluer avec l\'app ; la date en haut de cette page indique sa dernière mise à jour.';

  @override
  String get register_legalNotice =>
      'En créant un compte, tu acceptes les conditions d\'utilisation et la politique de protection des données.';

  @override
  String get login_useWithoutServer => 'Utiliser sans serveur';

  @override
  String get localMode_title => 'Utiliser HOML sans serveur';

  @override
  String get localMode_intro =>
      'Pas de compte, pas de serveur : HOML tourne sur ce téléphone seul.';

  @override
  String get localMode_onlyHere =>
      'Tes données restent uniquement sur ce téléphone. Personne d\'autre n\'en garde une copie.';

  @override
  String get localMode_responsible =>
      'Tu en es responsable : si le téléphone est perdu, cassé ou réinitialisé, ou l\'app désinstallée, elles sont perdues.';

  @override
  String get localMode_export =>
      'Exporte-les régulièrement (page Sécurité) et garde le fichier en lieu sûr, ailleurs que sur ce téléphone.';

  @override
  String get localMode_understood =>
      'J\'ai compris que mes données sont uniquement sur cet appareil';

  @override
  String get localMode_start => 'Commencer';

  @override
  String get localMode_cannotOpen =>
      'Les données de cet appareil ne peuvent pas être ouvertes';

  @override
  String get localMode_drawerIdentity => 'Sur cet appareil uniquement';

  @override
  String get localMode_drawerTitle => 'Sans serveur';

  @override
  String get localMode_drawerOn =>
      'Tes données restent sur ce téléphone. Exporte-les régulièrement.';

  @override
  String get localMode_about =>
      'Sans serveur : les données sont sur cet appareil';

  @override
  String get localMode_erase => 'Effacer les données de cet appareil';

  @override
  String get localMode_eraseTitle => 'Tout effacer ?';

  @override
  String get localMode_eraseInfo =>
      'Tes catégories, tags et événements sur cet appareil sont supprimés définitivement. Sans serveur, il n\'en existe aucune autre copie : exporte-les d\'abord si tu veux les garder.';

  @override
  String get localMode_eraseConfirm => 'Effacer';

  @override
  String get localMode_erased => 'Les données de cet appareil ont été effacées';

  @override
  String get localMode_unreadableTitle => 'Commencer un nouveau journal ?';

  @override
  String get localMode_unreadableInfo =>
      'Les données gardées sur cet appareil sans serveur ne peuvent plus être ouvertes : leur clé a disparu, par exemple après une restauration de l\'app depuis une sauvegarde. Plus rien ne peut les lire. Commencer un nouveau journal, vide, à leur place ?';

  @override
  String get localMode_startOver => 'Recommencer';

  @override
  String get localSwitch_intro =>
      'Ton compte continue sans serveur : HOML tourne alors sur ce téléphone seul.';

  @override
  String get localSwitch_account =>
      'Tes données sont copiées sur ce téléphone, puis ta session est fermée. Ton compte sur le serveur reste tel quel.';

  @override
  String get localSwitch_drawerOff =>
      'Garder tes données uniquement sur ce téléphone';

  @override
  String get localSwitch_toDevice => 'Copie de tes données sur ce téléphone…';

  @override
  String get localSwitch_pendingChanges =>
      'Des changements attendent encore d\'être envoyés : réessaie une fois qu\'ils le sont.';

  @override
  String get localSwitch_offline =>
      'Le serveur est injoignable : réessaie quand il répond.';

  @override
  String get localSwitch_toDeviceFailed =>
      'Tes données n\'ont pas pu être toutes copiées sur ce téléphone. Ton compte sur le serveur n\'a pas changé.';

  @override
  String get localSwitch_leaveTitle => 'Utiliser à nouveau un serveur ?';

  @override
  String get localSwitch_leaveInfo =>
      'Connecte-toi ou crée un compte sur un serveur : les données de ce téléphone y sont alors ajoutées, sans doublons, puis effacées de ce téléphone. D\'ici là, elles restent ici, et « Utiliser sans serveur » sur l\'écran de connexion les ramène.';

  @override
  String get localSwitch_leave => 'Continuer';

  @override
  String get localSwitch_waiting =>
      'Connecte-toi ou crée un compte : les données de ce téléphone y seront ajoutées.';

  @override
  String get localSwitch_toAccount =>
      'Ajout des données de ce téléphone à ton compte…';

  @override
  String get localSwitch_toAccountDone =>
      'Les données de ce téléphone sont maintenant dans ton compte';

  @override
  String localSwitch_toAccountPartly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count éléments n\'ont pas pu être ajoutés à ton compte : les données restent sur ce téléphone (« Utiliser sans serveur » sur l\'écran de connexion)',
      one:
          '1 élément n\'a pas pu être ajouté à ton compte : les données restent sur ce téléphone (« Utiliser sans serveur » sur l\'écran de connexion)',
    );
    return '$_temp0';
  }

  @override
  String get localSwitch_toAccountLater =>
      'Les données de ce téléphone n\'ont pas encore pu être toutes ajoutées : nouvel essai au prochain démarrage';

  @override
  String account_pinWait(String time) {
    return 'Trop d\'essais : attends $time';
  }

  @override
  String get account_pinForgot => 'Code PIN oublié ?';

  @override
  String get localLock_resetTitle => 'Effacer les données pour revenir ?';

  @override
  String get localLock_resetInfo =>
      'Sans serveur, rien ne peut lever le verrou : le seul moyen de revenir dans l\'app est d\'effacer les données de cet appareil. Tes catégories, tags et événements sont alors supprimés définitivement, sauf si tu les as exportés.';

  @override
  String get localLock_noFingerprint => 'L\'empreinte ne fonctionne pas ?';

  @override
  String get localLock_choosePin => 'Choisis un code PIN';

  @override
  String get localLock_confirmPin => 'Saisis-le à nouveau';

  @override
  String get localLock_pinMismatch =>
      'Les deux codes PIN diffèrent : rien n\'a changé';

  @override
  String get localLock_info =>
      'Vérifié sur cet appareil uniquement. Un code PIN oublié ne peut pas être récupéré : seul l\'effacement des données rouvre l\'app.';
}

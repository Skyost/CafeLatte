///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import

part of 'strings.g.dart';

// Path: <root>
typedef AppLocalizationsFr = AppLocalizations; // ignore: unused_element

class AppLocalizations with BaseTranslations<AppLocale, AppLocalizations> {
  /// Returns the current translations of the given [context].
  ///
  /// Usage:
  /// final translations = AppLocalizations.of(context);
  static AppLocalizations of(BuildContext context) => InheritedLocaleData.of<AppLocale, AppLocalizations>(context).translations;

  /// You can call this constructor and build your own translation instance of this locale.
  /// Constructing via the enum [AppLocale.build] is preferred.
  AppLocalizations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, AppLocalizations>? meta})
    : assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
      _meta =
          meta ??
          TranslationMetadata(
            locale: AppLocale.fr,
            overrides: overrides ?? {},
            cardinalResolver: cardinalResolver,
            ordinalResolver: ordinalResolver,
          ) {
    _meta.setFlatMapFunction(_flatMapFunction);
  }

  /// Metadata for the translations of <fr>.
  final TranslationMetadata<AppLocale, AppLocalizations> _meta;
  @override
  TranslationMetadata<AppLocale, AppLocalizations> get $meta => _meta;

  /// Access flat map
  dynamic operator [](String key) => _meta.getTranslation(key);

  late final AppLocalizations _root = this; // ignore: unused_field

  AppLocalizations $copyWith({TranslationMetadata<AppLocale, AppLocalizations>? meta}) => AppLocalizations(meta: meta ?? this.$meta);

  // Translations
  late final AppLocalizations$account$fr account = AppLocalizations$account$fr.internal(_root);
  late final AppLocalizations$agenda$fr agenda = AppLocalizations$agenda$fr.internal(_root);
  late final AppLocalizations$appearance$fr appearance = AppLocalizations$appearance$fr.internal(_root);
  late final AppLocalizations$backup$fr backup = AppLocalizations$backup$fr.internal(_root);
  late final AppLocalizations$board$fr board = AppLocalizations$board$fr.internal(_root);
  late final AppLocalizations$bookmarks$fr bookmarks = AppLocalizations$bookmarks$fr.internal(_root);
  late final AppLocalizations$common$fr common = AppLocalizations$common$fr.internal(_root);
  late final AppLocalizations$core$fr core = AppLocalizations$core$fr.internal(_root);
  late final AppLocalizations$courses$fr courses = AppLocalizations$courses$fr.internal(_root);
  late final AppLocalizations$deviceCalendar$fr deviceCalendar = AppLocalizations$deviceCalendar$fr.internal(_root);
  late final AppLocalizations$editor$fr editor = AppLocalizations$editor$fr.internal(_root);
  late final AppLocalizations$holidays$fr holidays = AppLocalizations$holidays$fr.internal(_root);
  late final AppLocalizations$home$fr home = AppLocalizations$home$fr.internal(_root);
  late final AppLocalizations$journal$fr journal = AppLocalizations$journal$fr.internal(_root);
  late final AppLocalizations$notebook$fr notebook = AppLocalizations$notebook$fr.internal(_root);
  late final AppLocalizations$reminders$fr reminders = AppLocalizations$reminders$fr.internal(_root);
  late final AppLocalizations$school$fr school = AppLocalizations$school$fr.internal(_root);
  late final AppLocalizations$search$fr search = AppLocalizations$search$fr.internal(_root);
  late final AppLocalizations$settings$fr settings = AppLocalizations$settings$fr.internal(_root);
  late final AppLocalizations$signIn$fr signIn = AppLocalizations$signIn$fr.internal(_root);
  late final AppLocalizations$subscription$fr subscription = AppLocalizations$subscription$fr.internal(_root);
}

// Path: account
class AppLocalizations$account$fr {
  AppLocalizations$account$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Le carnet retient la dernière vue choisie sur ce téléphone.'
  String get agendaViewHint => 'Le carnet retient la dernière vue choisie sur ce téléphone.';

  /// fr: 'Autorisez les notifications dans les réglages du téléphone.'
  String get allowNotifications => 'Autorisez les notifications dans les réglages du téléphone.';

  /// fr: 'Autoriser les rappels'
  String get allowReminders => 'Autoriser les rappels';

  /// fr: 'Votre carnet a été supprimé. Vérifiez les copies dans l’application Calendrier du téléphone, à laquelle Café Latte n’a pas pu accéder.'
  String get calendarRemaining => 'Votre carnet a été supprimé. Vérifiez les copies dans l’application Calendrier du téléphone, à laquelle Café Latte n’a pas pu accéder.';

  /// fr: 'Vérifiez les autorisations dans les réglages du téléphone.'
  String get checkPermissions => 'Vérifiez les autorisations dans les réglages du téléphone.';

  /// fr: 'Fermer le carnet local'
  String get closeLocalNotebook => 'Fermer le carnet local';

  /// fr: 'Fiche supprimée'
  String get deletedEntry => 'Fiche supprimée';

  /// fr: 'Supprimer mon compte'
  String get eraseAction => 'Supprimer mon compte';

  /// fr: 'Supprimer définitivement'
  String get eraseConfirm => 'Supprimer définitivement';

  /// fr: 'Effacer votre carnet sur cette instance, ses fichiers et ses liaisons PRONOTE.'
  String get eraseHint => 'Effacer votre carnet sur cette instance, ses fichiers et ses liaisons PRONOTE.';

  /// fr: 'Supprimer le carnet local'
  String get eraseLocalAction => 'Supprimer le carnet local';

  /// fr: 'Effacer les fiches et les fichiers de ce carnet sur ce téléphone.'
  String get eraseLocalHint => 'Effacer les fiches et les fichiers de ce carnet sur ce téléphone.';

  /// fr: 'Les fiches, fichiers et rappels de ce carnet seront effacés de ce téléphone. Pour conserver une copie, sauvegardez d’abord votre carnet. Cette action est définitive.'
  String get eraseLocalPrompt =>
      'Les fiches, fichiers et rappels de ce carnet seront effacés de ce téléphone. Pour conserver une copie, sauvegardez d’abord votre carnet. Cette action est définitive.';

  /// fr: 'Suppression du carnet local'
  String get eraseLocalTitle => 'Suppression du carnet local';

  /// fr: 'Les données du compte {email} sur {origin} seront effacées et ses sessions seront révoquées. Pour conserver une copie, sauvegardez d’abord votre carnet. Si vous avez un abonnement, résiliez-le auprès du service d’achat pour arrêter les prélèvements.'
  String erasePrompt({required Object email, required Object origin}) =>
      'Les données du compte ${email} sur ${origin} seront effacées et ses sessions seront révoquées. Pour conserver une copie, sauvegardez d’abord votre carnet.\n\nSi vous avez un abonnement, résiliez-le auprès du service d’achat pour arrêter les prélèvements.';

  /// fr: 'Suppression du compte'
  String get eraseTitle => 'Suppression du compte';

  /// fr: 'Votre carnet a été supprimé.'
  String get erased => 'Votre carnet a été supprimé.';

  /// fr: 'Rapports d’erreur'
  String get errorReports => 'Rapports d’erreur';

  /// fr: 'Garder la version du téléphone'
  String get keepPhoneVersion => 'Garder la version du téléphone';

  /// fr: 'Garder la version du serveur'
  String get keepServerVersion => 'Garder la version du serveur';

  /// fr: 'Carnet local'
  String get localNotebook => 'Carnet local';

  /// fr: 'Aucune modification en attente.'
  String get noPendingChanges => 'Aucune modification en attente.';

  /// fr: 'Sur le serveur'
  String get onTheServer => 'Sur le serveur';

  /// fr: 'Sur cet appareil'
  String get onThisDevice => 'Sur cet appareil';

  /// fr: 'Sur ce téléphone'
  String get onThisPhone => 'Sur ce téléphone';

  /// fr: '(one) {{n} modification en attente.} (other) {{n} modifications en attente.}'
  String pendingChanges({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: '${n} modification en attente.',
    other: '${n} modifications en attente.',
  );

  /// fr: 'Se reconnecter au serveur'
  String get reconnectToServer => 'Se reconnecter au serveur';

  /// fr: 'Rappel à {reminderMinutes} min'
  String reminderMinutes({required Object reminderMinutes}) => 'Rappel à ${reminderMinutes} min';

  /// fr: 'Rappels'
  String get reminders => 'Rappels';

  /// fr: 'Une notification avant les événements qui ont un rappel.'
  String get remindersHint => 'Une notification avant les événements qui ont un rappel.';

  /// fr: 'Autorisés sur ce téléphone'
  String get remindersOn => 'Autorisés sur ce téléphone';

  /// fr: 'Pour les couper, passez par les réglages du téléphone.'
  String get remindersOnHint => 'Pour les couper, passez par les réglages du téléphone.';

  /// fr: 'Enregistré sur cet appareil.'
  String get savedOnDevice => 'Enregistré sur cet appareil.';

  /// fr: 'Vos établissements, l’emploi du temps et le cahier de textes.'
  String get schoolsHint => 'Vos établissements, l’emploi du temps et le cahier de textes.';

  /// fr: 'Se connecter à ce serveur'
  String get signInToServer => 'Se connecter à ce serveur';

  /// fr: 'Se déconnecter'
  String get signOut => 'Se déconnecter';

  /// fr: 'Synchroniser maintenant'
  String get syncNow => 'Synchroniser maintenant';

  /// fr: 'Carnet synchronisé'
  String get syncedNotebook => 'Carnet synchronisé';

  /// fr: 'Synchronisation'
  String get synchronisation => 'Synchronisation';

  /// fr: 'Synchronisation…'
  String get synchronising => 'Synchronisation…';

  /// fr: 'Deux versions de « {title} »'
  String twoVersionsOf({required Object title}) => 'Deux versions de « ${title} »';
}

// Path: agenda
class AppLocalizations$agenda$fr {
  AppLocalizations$agenda$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Après-midi'
  String get afternoon => 'Après-midi';

  /// fr: 'Toutes les classes'
  String get allGroups => 'Toutes les classes';

  /// fr: 'Tous les établissements'
  String get allSchools => 'Tous les établissements';

  /// fr: 'Agenda du jour'
  String get dayAgenda => 'Agenda du jour';

  /// fr: 'Soirée'
  String get evening => 'Soirée';

  /// fr: 'Filtres'
  String get filters => 'Filtres';

  /// fr: 'Filtres · {summary}'
  String filtersSummary({required Object summary}) => 'Filtres · ${summary}';

  /// fr: 'Filtres de l’agenda'
  String get filtersTitle => 'Filtres de l’agenda';

  /// fr: 'Classe'
  String get group => 'Classe';

  /// fr: 'Cours masqué'
  String get hiddenLesson => 'Cours masqué';

  /// fr: 'Contenu saisi'
  String get filled => 'Contenu saisi';

  /// fr: 'Masquer les jours de week-end libres toute l’année'
  String get hideEmptyWeekends => 'Masquer les jours de week-end libres toute l’année';

  /// fr: 'Travail à faire '
  String get homeworkLabel => 'Travail à faire   ';

  /// fr: 'Options de l’agenda'
  String get options => 'Options de l’agenda';

  /// fr: 'Matinée'
  String get morning => 'Matinée';

  /// fr: 'Aucun événement'
  String get noEvent => 'Aucun événement';

  /// fr: 'Aucun événement.'
  String get noEventSentence => 'Aucun événement.';

  /// fr: 'Aucun événement cette semaine.'
  String get noEventThisWeek => 'Aucun événement cette semaine.';

  /// fr: 'Aucune classe'
  String get noGroup => 'Aucune classe';

  /// fr: 'Tâche'
  String get printedTask => 'Tâche';

  /// fr: 'Période de préparation'
  String get preparationPeriod => 'Période de préparation';

  /// fr: 'Demain'
  String get tomorrow => 'Demain';

  /// fr: 'Cette semaine'
  String get thisWeek => 'Cette semaine';

  /// fr: 'Semaine affichée'
  String get displayedWeek => 'Semaine affichée';

  /// fr: 'Rien à préparer pour cette période.'
  String get nothingToPrepare => 'Rien à préparer pour cette période.';

  /// fr: 'Tout est prêt pour cette période.'
  String get allPrepared => 'Tout est prêt pour cette période.';

  /// fr: 'Tâches terminées ({count})'
  String completedTasks({required Object count}) => 'Tâches terminées (${count})';

  /// fr: 'Voir l’agenda'
  String get showAgenda => 'Voir l’agenda';

  /// fr: 'Agenda de la semaine'
  String get weekAgenda => 'Agenda de la semaine';

  /// fr: 'Emploi du temps de la semaine'
  String get weekTimetable => 'Emploi du temps de la semaine';
}

// Path: appearance
class AppLocalizations$appearance$fr {
  AppLocalizations$appearance$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Sombre'
  String get dark => 'Sombre';

  /// fr: 'Auto suit le réglage clair ou sombre du téléphone.'
  String get hint => 'Auto suit le réglage clair ou sombre du téléphone.';

  /// fr: 'Clair'
  String get light => 'Clair';

  /// fr: 'Auto'
  String get system => 'Auto';

  /// fr: 'Apparence'
  String get title => 'Apparence';
}

// Path: backup
class AppLocalizations$backup$fr {
  AppLocalizations$backup$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Choisir une sauvegarde'
  String get chooseBackup => 'Choisir une sauvegarde';

  /// fr: 'Une pièce jointe de la sauvegarde est incomplète ou endommagée.'
  String get damagedAttachment => 'Une pièce jointe de la sauvegarde est incomplète ou endommagée.';

  /// fr: 'Emportez les fiches et fichiers joints de ce téléphone dans une sauvegarde compatible avec le carnet web. Les documents hébergés uniquement par PRONOTE restent accessibles via l’établissement relié.'
  String get description =>
      'Emportez les fiches et fichiers joints de ce téléphone dans une sauvegarde compatible avec le carnet web. Les documents hébergés uniquement par PRONOTE restent accessibles via l’établissement relié.';

  /// fr: 'La liste des pièces jointes est incohérente.'
  String get inconsistentAttachments => 'La liste des pièces jointes est incohérente.';

  /// fr: 'La sauvegarde contient une fiche invalide.'
  String get invalidEntry => 'La sauvegarde contient une fiche invalide.';

  /// fr: 'Une pièce jointe est absente ou illisible.'
  String get missingAttachment => 'Une pièce jointe est absente ou illisible.';

  /// fr: 'Préparation de la sauvegarde…'
  String get preparingBackup => 'Préparation de la sauvegarde…';

  /// fr: 'Lecture de la sauvegarde…'
  String get readingBackup => 'Lecture de la sauvegarde…';

  /// fr: 'Restaurer'
  String get restore => 'Restaurer';

  /// fr: '{itemsCount} fiche(s) et {filesCount} fichier(s). Les fiches manquantes ou supprimées seront restaurées. Les fiches présentes garderont leur contenu actuel.'
  String restoreSummary({required Object itemsCount, required Object filesCount}) =>
      '${itemsCount} fiche(s) et ${filesCount} fichier(s). Les fiches manquantes ou supprimées seront restaurées. Les fiches présentes garderont leur contenu actuel.';

  /// fr: 'Restaurer dans ce carnet ?'
  String get restoreTitle => 'Restaurer dans ce carnet ?';

  /// fr: 'Fiches restaurées : {count}. Déjà présentes : {countCount}.'
  String restored({required Object count, required Object countCount}) => 'Fiches restaurées : ${count}. Déjà présentes : ${countCount}.';

  /// fr: 'Non restaurées car effacées à la fin de l’année scolaire : {count}.'
  String restoredErased({required Object count}) => 'Non restaurées car effacées à la fin de l’année scolaire : ${count}.';

  /// fr: 'Sauvegarder'
  String get save => 'Sauvegarder';

  /// fr: 'Sauvegarde du carnet'
  String get title => 'Sauvegarde du carnet';

  /// fr: 'Ce format de sauvegarde Café Latte n’est pas pris en charge.'
  String get unsupportedFormat => 'Ce format de sauvegarde Café Latte n’est pas pris en charge.';
}

// Path: board
class AppLocalizations$board$fr {
  AppLocalizations$board$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Fond de l’écran'
  String get background => 'Fond de l’écran';

  /// fr: 'Ajustement du fond'
  String get backgroundFit => 'Ajustement du fond';

  /// fr: 'Remplir l’écran'
  String get fillScreen => 'Remplir l’écran';

  /// fr: 'Afficher l’image entière'
  String get entireImage => 'Afficher l’image entière';

  /// fr: 'Photo Bing'
  String get bing => 'Photo Bing';

  /// fr: 'Tableau vert'
  String get chalk => 'Tableau vert';

  /// fr: 'Horloge numérique'
  String get clock => 'Horloge numérique';

  /// fr: 'Horloge analogique'
  String get analog => 'Horloge analogique';

  /// fr: 'Affiche l’heure sur un cadran à aiguilles.'
  String get analogHint => 'Affiche l’heure sur un cadran à aiguilles.';

  /// fr: 'Afficher les titres des modules'
  String get showModuleTitles => 'Afficher les titres des modules';

  /// fr: 'Opacité des cartes'
  String get cardOpacity => 'Opacité des cartes';

  /// fr: 'Aligner sur les repères'
  String get snap => 'Aligner sur les repères';

  /// fr: 'Œuvre de Cleveland'
  String get cleveland => 'Œuvre de Cleveland';

  /// fr: 'Affiche l’heure et la date du jour.'
  String get clockHint => 'Affiche l’heure et la date du jour.';

  /// fr: 'Afficher les secondes'
  String get showSeconds => 'Afficher les secondes';

  /// fr: '{count} colonnes'
  String columnCount({required Object count}) => '${count} colonnes';

  /// fr: 'Colonnes'
  String get columns => 'Colonnes';

  /// fr: 'Valider'
  String get confirm => 'Valider';

  /// fr: 'Compte à rebours'
  String get countdown => 'Compte à rebours';

  /// fr: 'Date'
  String get countdownDate => 'Date';

  /// fr: 'Événement'
  String get countdownEvent => 'Événement';

  /// fr: 'le contrôle de géométrie'
  String get countdownEventHint => 'le contrôle de géométrie';

  /// fr: 'J-{count}'
  String dayTotal({required Object count}) => 'J-${count}';

  /// fr: 'jours avant {event}'
  String daysBefore({required Object event}) => 'jours avant ${event}';

  /// fr: 'jours restants'
  String get daysLeft => 'jours restants';

  /// fr: 'Supprimer l’écran'
  String get deleteBoard => 'Supprimer l’écran';

  /// fr: 'Écran « {title} » supprimé.'
  String deleted({required Object title}) => 'Écran « ${title} » supprimé.';

  /// fr: 'Discussion'
  String get discussion => 'Discussion';

  /// fr: 'Tirage au sort'
  String get draw => 'Tirage au sort';

  /// fr: 'Tirer au sort'
  String get drawAction => 'Tirer au sort';

  /// fr: 'Liste vide'
  String get drawEmpty => 'Liste vide';

  /// fr: '{drawn} sur {total}'
  String drawProgress({required Object drawn, required Object total}) => '${drawn} sur ${total}';

  /// fr: 'À qui le tour ?'
  String get drawReady => 'À qui le tour ?';

  /// fr: 'Ajoutez un premier module à projeter.'
  String get emptyHint => 'Ajoutez un premier module à projeter.';

  /// fr: 'Vie de classe'
  String get familyClass => 'Vie de classe';

  /// fr: 'Contenu'
  String get familyContent => 'Contenu';

  /// fr: 'Temps'
  String get familyTime => 'Temps';

  /// fr: 'Former les groupes'
  String get formGroups => 'Former les groupes';

  /// fr: 'Placement libre'
  String get free => 'Placement libre';

  /// fr: 'Utilisez les poignées pour déplacer et redimensionner les modules.'
  String get freeHint => 'Utilisez les poignées pour déplacer et redimensionner les modules.';

  /// fr: 'Grille'
  String get grid => 'Grille';

  /// fr: 'Former'
  String get groupBy => 'Former';

  /// fr: 'un nombre de groupes'
  String get groupByCount => 'un nombre de groupes';

  /// fr: 'des groupes de'
  String get groupBySize => 'des groupes de';

  /// fr: 'Nombre de groupes'
  String get groupCount => 'Nombre de groupes';

  /// fr: 'Groupe {number}'
  String groupName({required Object number}) => 'Groupe ${number}';

  /// fr: 'Élèves par groupe'
  String get groupSize => 'Élèves par groupe';

  /// fr: '{count} groupes'
  String groupTotal({required Object count}) => '${count} groupes';

  /// fr: 'Entre 2 et 30'
  String get groupValueRange => 'Entre 2 et 30';

  /// fr: 'Groupes'
  String get groups => 'Groupes';

  /// fr: 'Liste des élèves · un nom par ligne'
  String get groupsRoster => 'Liste des élèves · un nom par ligne';

  /// fr: 'Consigne'
  String get instruction => 'Consigne';

  /// fr: 'Saisissez une consigne'
  String get instructionRequired => 'Saisissez une consigne';

  /// fr: 'Texte de la consigne'
  String get instructionText => 'Texte de la consigne';

  /// fr: 'Prochaine séance'
  String get lesson => 'Prochaine séance';

  /// fr: 'Affiche la séance en cours, ou la suivante de la journée, avec son contenu et le travail à faire.'
  String get lessonHint => 'Affiche la séance en cours, ou la suivante de la journée, avec son contenu et le travail à faire.';

  /// fr: 'Ensuite'
  String get lessonNext => 'Ensuite';

  /// fr: 'En cours'
  String get lessonNow => 'En cours';

  /// fr: 'Œuvre du Met'
  String get met => 'Œuvre du Met';

  /// fr: '{museum} · {title} · {artist}'
  String artCredit({required Object museum, required Object title, required Object artist}) => '${museum} · ${title} · ${artist}';

  /// fr: 'Module'
  String get module => 'Module';

  /// fr: 'Modules à projeter'
  String get modules => 'Modules à projeter';

  /// fr: 'Déplacer le module'
  String get move => 'Déplacer le module';

  /// fr: 'Déplacer vers le haut'
  String get moveUp => 'Déplacer vers le haut';

  /// fr: 'Nom de l’écran'
  String get name => 'Nom de l’écran';

  /// fr: 'Donnez un nom à cet écran.'
  String get nameRequired => 'Donnez un nom à cet écran.';

  /// fr: 'Image de la NASA'
  String get nasa => 'Image de la NASA';

  /// fr: 'NASA · {innerText}'
  String nasaCredit({required Object innerText}) => 'NASA · ${innerText}';

  /// fr: 'Nouveaux groupes'
  String get newGroups => 'Nouveaux groupes';

  /// fr: 'Commencer une nouvelle ligne'
  String get newRow => 'Commencer une nouvelle ligne';

  /// fr: 'Étape suivante'
  String get nextStep => 'Étape suivante';

  /// fr: 'Aucune autre séance aujourd’hui.'
  String get noLesson => 'Aucune autre séance aujourd’hui.';

  /// fr: 'Aucune séance'
  String get noLessonShort => 'Aucune séance';

  /// fr: 'Aucune étape'
  String get noSteps => 'Aucune étape';

  /// fr: '1 colonne'
  String get oneColumn => '1 colonne';

  /// fr: 'jour avant {event}'
  String oneDayBefore({required Object event}) => 'jour avant ${event}';

  /// fr: 'jour restant'
  String get oneDayLeft => 'jour restant';

  /// fr: 'Passé'
  String get past => 'Passé';

  /// fr: 'Pause'
  String get pause => 'Pause';

  /// fr: 'Photo indisponible · Fond uni'
  String get photoFallback => 'Photo indisponible · Fond uni';

  /// fr: 'Photo indisponible'
  String get photoUnavailable => 'Photo indisponible';

  /// fr: 'Placement des modules'
  String get placement => 'Placement des modules';

  /// fr: 'Étape précédente'
  String get previousStep => 'Étape précédente';

  /// fr: 'Projeter'
  String get project => 'Projeter';

  /// fr: 'QR code'
  String get qr => 'QR code';

  /// fr: 'Adresse'
  String get qrAddress => 'Adresse';

  /// fr: 'Légende · facultative'
  String get qrCaption => 'Légende · facultative';

  /// fr: 'Saisissez une adresse qui commence par https://'
  String get qrInvalid => 'Saisissez une adresse qui commence par https://';

  /// fr: 'Lien du carnet'
  String get qrLink => 'Lien du carnet';

  /// fr: 'Autre adresse'
  String get qrOther => 'Autre adresse';

  /// fr: 'Retirer le module'
  String get removeModule => 'Retirer le module';

  /// fr: 'Redimensionner le module'
  String get resize => 'Redimensionner le module';

  /// fr: 'Nouveau tour'
  String get restartRound => 'Nouveau tour';

  /// fr: 'Liste de tirage · une entrée par ligne'
  String get roster => 'Liste de tirage · une entrée par ligne';

  /// fr: '{count} noms dans la liste'
  String rosterCount({required Object count}) => '${count} noms dans la liste';

  /// fr: '1 nom dans la liste'
  String get rosterOne => '1 nom dans la liste';

  /// fr: 'Tour terminé'
  String get roundDone => 'Tour terminé';

  /// fr: 'Réglages de l’écran'
  String get settings => 'Réglages de l’écran';

  /// fr: 'Silence'
  String get silent => 'Silence';

  /// fr: 'Ardoise bleue'
  String get slate => 'Ardoise bleue';

  /// fr: 'Démarrer'
  String get start => 'Démarrer';

  /// fr: 'Terminée'
  String get stepDone => 'Terminée';

  /// fr: 'Étape {current} sur {total}'
  String stepProgress({required Object current, required Object total}) => 'Étape ${current} sur ${total}';

  /// fr: 'Étapes'
  String get steps => 'Étapes';

  /// fr: 'Étapes · une par ligne'
  String get stepsText => 'Étapes · une par ligne';

  /// fr: 'Chronomètre'
  String get stopwatch => 'Chronomètre';

  /// fr: 'Mesure la durée d’une activité. Démarrez-le pendant la projection.'
  String get stopwatchHint => 'Mesure la durée d’une activité. Démarrez-le pendant la projection.';

  /// fr: 'Minuteur'
  String get timer => 'Minuteur';

  /// fr: 'Minutes'
  String get timerMinutes => 'Minutes';

  /// fr: 'Secondes'
  String get timerSeconds => 'Secondes';

  /// fr: 'Ajouter {amount}'
  String timerAdd({required Object amount}) => 'Ajouter ${amount}';

  /// fr: 'Retirer {amount}'
  String timerRemove({required Object amount}) => 'Retirer ${amount}';

  /// fr: 'Temps restant'
  String get timerRemaining => 'Temps restant';

  /// fr: '(one) {{n} heure} (other) {{n} heures}'
  String timerHourStep({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: '${n} heure',
    other: '${n} heures',
  );

  /// fr: '(one) {{n} minute} (other) {{n} minutes}'
  String timerMinuteStep({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: '${n} minute',
    other: '${n} minutes',
  );

  /// fr: '(one) {{n} seconde} (other) {{n} secondes}'
  String timerSecondStep({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: '${n} seconde',
    other: '${n} secondes',
  );

  /// fr: 'Choisissez une durée entre 1 seconde et 4 heures, avec 0 à 59 secondes.'
  String get timerRange => 'Choisissez une durée entre 1 seconde et 4 heures, avec 0 à 59 secondes.';

  /// fr: 'Aujourd’hui'
  String get today => 'Aujourd’hui';

  /// fr: 'Niveau de voix'
  String get voice => 'Niveau de voix';

  /// fr: 'Chuchotement'
  String get whisper => 'Chuchotement';

  /// fr: 'Largeur du module'
  String get width => 'Largeur du module';
}

// Path: bookmarks
class AppLocalizations$bookmarks$fr {
  AppLocalizations$bookmarks$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Adresse du site'
  String get address => 'Adresse du site';

  /// fr: 'Indiquez une adresse HTTP ou HTTPS sans identifiants.'
  String get addressRequired => 'Indiquez une adresse HTTP ou HTTPS sans identifiants.';

  /// fr: 'Supprimer {title}'
  String delete({required Object title}) => 'Supprimer ${title}';

  /// fr: 'Lien « {title} » supprimé.'
  String deleted({required Object title}) => 'Lien « ${title} » supprimé.';

  /// fr: 'Modifier {title}'
  String edit({required Object title}) => 'Modifier ${title}';

  /// fr: 'Modifier le lien'
  String get editLink => 'Modifier le lien';

  /// fr: 'Aucun lien'
  String get empty => 'Aucun lien';

  /// fr: 'Ajoutez un dossier, une ressource ou le site de votre établissement.'
  String get emptyHint => 'Ajoutez un dossier, une ressource ou le site de votre établissement.';

  /// fr: 'Nom du lien'
  String get name => 'Nom du lien';

  /// fr: 'Indiquez un nom.'
  String get nameRequired => 'Indiquez un nom.';

  /// fr: 'Impossible d’ouvrir ce lien.'
  String get openFailed => 'Impossible d’ouvrir ce lien.';

  /// fr: 'Portail de mon établissement'
  String get schoolPortal => 'Portail de mon établissement';
}

// Path: common
class AppLocalizations$common$fr {
  AppLocalizations$common$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Ajouter un lien'
  String get addLink => 'Ajouter un lien';

  /// fr: 'Agenda'
  String get agenda => 'Agenda';

  /// fr: 'Vue de l’agenda'
  String get agendaView => 'Vue de l’agenda';

  /// fr: 'Café Latte'
  String get appName => 'Café Latte';

  /// fr: 'Retour'
  String get back => 'Retour';

  /// fr: 'Écran'
  String get board => 'Écran';

  /// fr: 'Annuler'
  String get cancel => 'Annuler';

  /// fr: 'Écran de classe'
  String get classBoard => 'Écran de classe';

  /// fr: 'Contenu {index}'
  String contentNumber({required Object index}) => 'Contenu ${index}';

  /// fr: 'Jour'
  String get day => 'Jour';

  /// fr: 'Terminé'
  String get done => 'Terminé';

  /// fr: 'Aller à une date'
  String get goToDate => 'Aller à une date';

  /// fr: 'Travail à faire'
  String get homework => 'Travail à faire';

  /// fr: 'Adresse web invalide.'
  String get invalidUrl => 'Adresse web invalide.';

  /// fr: 'Cahier de textes'
  String get journal => 'Cahier de textes';

  /// fr: 'Séance'
  String get lesson => 'Séance';

  /// fr: 'Contenu de la séance'
  String get lessonContent => 'Contenu de la séance';

  /// fr: 'Cours'
  String get lessons => 'Cours';

  /// fr: 'Pense-bête'
  String get memo => 'Pense-bête';

  /// fr: 'Mon compte'
  String get myAccount => 'Mon compte';

  /// fr: 'Nouvel écran'
  String get newBoard => 'Nouvel écran';

  /// fr: 'Non renseigné'
  String get notProvided => 'Non renseigné';

  /// fr: 'Le carnet ouvert a changé.'
  String get notebookChanged => 'Le carnet ouvert a changé.';

  /// fr: 'Notes'
  String get notes => 'Notes';

  /// fr: 'Ouvrir'
  String get open => 'Ouvrir';

  /// fr: 'Ouvrir PRONOTE'
  String get openPronote => 'Ouvrir PRONOTE';

  /// fr: 'Connexion PRONOTE à renouveler'
  String get pronoteReconnect => 'Connexion PRONOTE à renouveler';

  /// fr: 'Connexion rétablie.'
  String get reconnected => 'Connexion rétablie.';

  /// fr: 'Renouveler la connexion'
  String get renewConnection => 'Renouveler la connexion';

  /// fr: 'Réinitialiser'
  String get reset => 'Réinitialiser';

  /// fr: 'Réessayer'
  String get retry => 'Réessayer';

  /// fr: 'Enregistrer'
  String get save => 'Enregistrer';

  /// fr: 'Scanner le QR'
  String get scanQr => 'Scanner le QR';

  /// fr: 'Établissement'
  String get school => 'Établissement';

  /// fr: 'Rechercher'
  String get search => 'Rechercher';

  /// fr: 'Aujourd’hui'
  String get today => 'Aujourd’hui';

  /// fr: 'Annuler'
  String get undo => 'Annuler';

  /// fr: 'Impossible de joindre le serveur. Vérifiez l’adresse et la connexion.'
  String get unreachable => 'Impossible de joindre le serveur. Vérifiez l’adresse et la connexion.';

  /// fr: 'Semaine'
  String get week => 'Semaine';
}

// Path: core
class AppLocalizations$core$fr {
  AppLocalizations$core$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Les rapports d’erreur Sentry sont désactivés dans cette version mobile.'
  String get diagnosticsDisabled => 'Les rapports d’erreur Sentry sont désactivés dans cette version mobile.';

  /// fr: 'En cas d’erreur, cette version mobile envoie un rapport technique à {host}, y compris en mode local. Le contenu du carnet et les identifiants en sont exclus.'
  String diagnosticsEnabled({required Object host}) =>
      'En cas d’erreur, cette version mobile envoie un rapport technique à ${host}, y compris en mode local. Le contenu du carnet et les identifiants en sont exclus.';
}

// Path: courses
class AppLocalizations$courses$fr {
  AppLocalizations$courses$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Mes séances'
  String get title => 'Mes séances';

  /// fr: 'Nouvelle séance'
  String get newCourse => 'Nouvelle séance';

  /// fr: 'Fiche de séance'
  String get editCourse => 'Fiche de séance';

  /// fr: 'Intitulé de la séance'
  String get courseTitle => 'Intitulé de la séance';

  /// fr: 'Séances'
  String get shortTitle => 'Séances';

  /// fr: 'Séances de l’agenda'
  String get sessionLinks => 'Séances de l’agenda';

  /// fr: 'Autre fiche associée'
  String get otherCourse => 'Autre fiche associée';

  /// fr: 'Cochez les séances qui utilisent cette fiche. Leur contenu reste modifiable dans l’agenda.'
  String get linkHint => 'Cochez les séances qui utilisent cette fiche. Leur contenu reste modifiable dans l’agenda.';

  /// fr: 'Niveau'
  String get level => 'Niveau';

  /// fr: 'Chapitre'
  String get chapter => 'Chapitre';

  /// fr: 'Niveaux'
  String get levels => 'Niveaux';

  /// fr: 'Chapitres'
  String get chapters => 'Chapitres';

  /// fr: 'Classes'
  String get classes => 'Classes';

  /// fr: 'Tous les niveaux'
  String get all => 'Tous les niveaux';

  /// fr: 'Non classé'
  String get unclassified => 'Non classé';

  /// fr: 'Sans chapitre'
  String get noChapter => 'Sans chapitre';

  /// fr: 'Classement'
  String get organization => 'Classement';

  /// fr: 'Depuis l’agenda'
  String get fromAgenda => 'Depuis l’agenda';

  /// fr: 'Importer une séance'
  String get chooseLesson => 'Importer une séance';

  /// fr: 'Matière, classe ou date'
  String get searchLessons => 'Matière, classe ou date';

  /// fr: 'Déjà reliée'
  String get linked => 'Déjà reliée';

  /// fr: 'Ajouter le contenu de la fiche au cahier'
  String get useContent => 'Ajouter le contenu de la fiche au cahier';

  /// fr: 'Fiche dans Mes séances'
  String get link => 'Fiche dans Mes séances';

  /// fr: 'Aucune fiche liée'
  String get noLink => 'Aucune fiche liée';

  /// fr: 'Exporter les fiches avec leurs fichiers'
  String get archive => 'Exporter les fiches avec leurs fichiers';

  /// fr: 'Importer un export de séances'
  String get importArchive => 'Importer un export de séances';

  /// fr: 'Exporter la progression en PDF'
  String get pdf => 'Exporter la progression en PDF';

  /// fr: 'Progression pédagogique'
  String get progression => 'Progression pédagogique';

  /// fr: 'Aucune fiche dans ce classement.'
  String get empty => 'Aucune fiche dans ce classement.';

  /// fr: 'Aucune fiche de séance pour l’instant.'
  String get emptyLibrary => 'Aucune fiche de séance pour l’instant.';

  /// fr: 'Créez une fiche ou importez une séance de votre agenda.'
  String get emptyHint => 'Créez une fiche ou importez une séance de votre agenda.';

  /// fr: 'Les classes de vos séances apparaîtront ici.'
  String get emptyClasses => 'Les classes de vos séances apparaîtront ici.';

  /// fr: 'Aucune séance correspondante.'
  String get emptyLessons => 'Aucune séance correspondante.';

  /// fr: '{count} élément(s) importé(s). Les éléments déjà présents ont été conservés.'
  String imported({required Object count}) => '${count} élément(s) importé(s). Les éléments déjà présents ont été conservés.';

  /// fr: 'Copie de la séance et de ses documents…'
  String get importing => 'Copie de la séance et de ses documents…';

  /// fr: 'Choisissez un export de Mes séances.'
  String get onlyLibrary => 'Choisissez un export de Mes séances.';

  /// fr: 'Nom'
  String get name => 'Nom';

  /// fr: 'Nouveau niveau'
  String get newLevel => 'Nouveau niveau';

  /// fr: 'Nouveau chapitre'
  String get newChapter => 'Nouveau chapitre';

  /// fr: 'Renommer'
  String get rename => 'Renommer';

  /// fr: 'Ce nom existe déjà.'
  String get duplicate => 'Ce nom existe déjà.';

  /// fr: 'Réattribuez d’abord les éléments qui utilisent ce classement.'
  String get inUse => 'Réattribuez d’abord les éléments qui utilisent ce classement.';

  /// fr: 'Déliez les séances associées depuis l’agenda avant de retirer cette fiche.'
  String get linkedCourse => 'Déliez les séances associées depuis l’agenda avant de retirer cette fiche.';

  /// fr: 'Supprimer'
  String get delete => 'Supprimer';

  /// fr: 'Pensez à sauvegarder votre année'
  String get summer => 'Pensez à sauvegarder votre année';

  /// fr: 'Le {date}, les séances et tâches datées de l’année écoulée seront effacées. Vos fiches de séance et leurs documents seront conservés.'
  String summerHint({required Object date}) => 'Le ${date}, les séances et tâches datées de l’année écoulée seront effacées. Vos fiches de séance et leurs documents seront conservés.';

  /// fr: 'Afficher la suite'
  String get more => 'Afficher la suite';
}

// Path: deviceCalendar
class AppLocalizations$deviceCalendar$fr {
  AppLocalizations$deviceCalendar$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Tous les types'
  String get allTypes => 'Tous les types';

  /// fr: 'Appliquer'
  String get apply => 'Appliquer';

  /// fr: 'Le calendrier du téléphone n’a pas pu être mis à jour. Réessayez pour terminer la synchronisation.'
  String get calendarFailed => 'Le calendrier du téléphone n’a pas pu être mis à jour. Réessayez pour terminer la synchronisation.';

  /// fr: 'Le calendrier « Café Latte » est introuvable. Vérifiez les calendriers du téléphone, puis réessayez.'
  String get calendarMissing => 'Le calendrier « Café Latte » est introuvable. Vérifiez les calendriers du téléphone, puis réessayez.';

  /// fr: 'Autorisez l’accès aux calendriers dans les réglages du téléphone, puis réessayez.'
  String get calendarPermission => 'Autorisez l’accès aux calendriers dans les réglages du téléphone, puis réessayez.';

  /// fr: 'Choisir les types'
  String get chooseTypes => 'Choisir les types';

  /// fr: 'Conseils de classe'
  String get councils => 'Conseils de classe';

  /// fr: 'Copiez les événements de ce carnet dans le calendrier « Café Latte » du téléphone. Modifiez-les depuis le carnet.'
  String get description => 'Copiez les événements de ce carnet dans le calendrier « Café Latte » du téléphone. Modifiez-les depuis le carnet.';

  /// fr: 'Désactivé'
  String get disabled => 'Désactivé';

  /// fr: 'Événements'
  String get events => 'Événements';

  /// fr: 'Réf. Café Latte · {ref}'
  String reference({required Object ref}) => 'Réf. Café Latte · ${ref}';

  /// fr: 'Travaux à rendre'
  String get tasks => 'Travaux à rendre';

  /// fr: 'Calendrier du téléphone'
  String get title => 'Calendrier du téléphone';

  /// fr: 'Décocher un type retire ses copies du calendrier. Le service associé au calendrier peut les synchroniser sur vos autres appareils.'
  String get typesHint => 'Décocher un type retire ses copies du calendrier. Le service associé au calendrier peut les synchroniser sur vos autres appareils.';

  /// fr: 'Mise à jour du calendrier…'
  String get updating => 'Mise à jour du calendrier…';
}

// Path: editor
class AppLocalizations$editor$fr {
  AppLocalizations$editor$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'PRONOTE a verrouillé ce cahier pendant votre saisie. Vos modifications restent dans l’éditeur.'
  String get journalNowLocked => 'PRONOTE a verrouillé ce cahier pendant votre saisie. Vos modifications restent dans l’éditeur.';

  /// fr: 'La même partie de la séance a changé dans PRONOTE pendant votre saisie. Garder votre brouillon pour cette partie dans Café Latte ?'
  String get updatedWhileEditing => 'La même partie de la séance a changé dans PRONOTE pendant votre saisie. Garder votre brouillon pour cette partie dans Café Latte ?';

  /// fr: 'Garder mon brouillon'
  String get keepMyDraft => 'Garder mon brouillon';

  /// fr: 'Ajouter un devoir'
  String get addAssignment => 'Ajouter un devoir';

  /// fr: 'Ajouter un contenu'
  String get addContent => 'Ajouter un contenu';

  /// fr: 'Ajouter une échéance'
  String get addDue => 'Ajouter une échéance';

  /// fr: 'Ajouter une tâche'
  String get addTask => 'Ajouter une tâche';

  /// fr: 'Ajouter la tâche'
  String get addThisTask => 'Ajouter la tâche';

  /// fr: '{count} événements ajoutés à l’agenda.'
  String addedEvents({required Object count}) => '${count} événements ajoutés à l’agenda.';

  /// fr: '{count} cours ajoutés à l’agenda.'
  String addedLessons({required Object count}) => '${count} cours ajoutés à l’agenda.';

  /// fr: 'Consigne du devoir'
  String get assignmentText => 'Consigne du devoir';

  /// fr: 'Joindre un fichier'
  String get attachFile => 'Joindre un fichier';

  /// fr: 'Gras'
  String get bold => 'Gras';

  /// fr: 'Liste à puces'
  String get bulletList => 'Liste à puces';

  /// fr: 'Choisir'
  String get choose => 'Choisir';

  /// fr: 'Choisir une échéance'
  String get chooseDue => 'Choisir une échéance';

  /// fr: 'Choisir un type'
  String get chooseType => 'Choisir un type';

  /// fr: 'Le texte groupé a été copié sans type, car PRONOTE lui en associe plusieurs.'
  String get combinedTypesOmitted => 'Le texte groupé a été copié sans type, car PRONOTE lui en associe plusieurs.';

  /// fr: 'Contenu copié. Vous pouvez le coller dans un autre événement.'
  String get contentCopied => 'Contenu copié. Vous pouvez le coller dans un autre événement.';

  /// fr: 'Contenu copié. Certains documents PRONOTE n’ont pas pu être identifiés et ont été omis.'
  String get contentCopiedWithoutDocuments => 'Contenu copié. Certains documents PRONOTE n’ont pas pu être identifiés et ont été omis.';

  /// fr: 'Contenu ajouté au brouillon.'
  String get contentPasted => 'Contenu ajouté au brouillon.';

  /// fr: 'Contenu remplacé dans le brouillon.'
  String get contentReplaced => 'Contenu remplacé dans le brouillon.';

  /// fr: 'Texte du contenu {index}'
  String contentTextNumber({required Object index}) => 'Texte du contenu ${index}';

  /// fr: 'Titre du contenu'
  String get contentTitle => 'Titre du contenu';

  /// fr: 'Titre du contenu {index}'
  String contentTitleNumber({required Object index}) => 'Titre du contenu ${index}';

  /// fr: 'Type de contenu'
  String get contentType => 'Type de contenu';

  /// fr: 'Type du contenu {index}'
  String contentTypeNumber({required Object index}) => 'Type du contenu ${index}';

  /// fr: 'Type du contenu {index} · {title}'
  String contentTypeTitled({required Object index, required Object title}) => 'Type du contenu ${index} · ${title}';

  /// fr: 'Copie'
  String get copy => 'Copie';

  /// fr: 'Copier'
  String get copyAction => 'Copier';

  /// fr: 'La copie dans le presse-papiers a échoué.'
  String get copyFailed => 'La copie dans le presse-papiers a échoué.';

  /// fr: 'Copiez d’abord le contenu d’un événement.'
  String get copyFirst => 'Copiez d’abord le contenu d’un événement.';

  /// fr: 'Délai personnalisé…'
  String get customDelay => 'Délai personnalisé…';

  /// fr: 'Rappel personnalisé'
  String get customReminder => 'Rappel personnalisé';

  /// fr: 'Date'
  String get date => 'Date';

  /// fr: 'Jours'
  String get days => 'Jours';

  /// fr: 'Supprimer'
  String get delete => 'Supprimer';

  /// fr: 'Fiche supprimée.'
  String get deleted => 'Fiche supprimée.';

  /// fr: 'Nom du document'
  String get documentName => 'Nom du document';

  /// fr: 'Donnez un nom au document.'
  String get documentNameRequired => 'Donnez un nom au document.';

  /// fr: 'PRONOTE n’a pas transmis ce document.'
  String get documentNotSent => 'PRONOTE n’a pas transmis ce document.';

  /// fr: 'Ce document est indisponible sur cet appareil.'
  String get documentUnavailable => 'Ce document est indisponible sur cet appareil.';

  /// fr: 'Documents et liens'
  String get documents => 'Documents et liens';

  /// fr: 'Télécharger'
  String get download => 'Télécharger';

  /// fr: 'Échéance'
  String get due => 'Échéance';

  /// fr: 'Échéance et rappel'
  String get dueAndReminder => 'Échéance et rappel';

  /// fr: 'Pour le {due}'
  String dueOn({required Object due}) => 'Pour le ${due}';

  /// fr: 'Dupliquer'
  String get duplicate => 'Dupliquer';

  /// fr: 'Aucun contenu à copier.'
  String get emptyCopy => 'Aucun contenu à copier.';

  /// fr: 'Le fichier est vide.'
  String get emptyFile => 'Le fichier est vide.';

  /// fr: 'Fin'
  String get end => 'Fin';

  /// fr: 'La fin doit suivre le début.'
  String get endBeforeStart => 'La fin doit suivre le début.';

  /// fr: 'Fichier'
  String get file => 'Fichier';

  /// fr: 'Choisissez un fichier de 8 Mo maximum.'
  String get fileTooLarge => 'Choisissez un fichier de 8 Mo maximum.';

  /// fr: 'Choisissez une date après le premier événement.'
  String get firstDateEvent => 'Choisissez une date après le premier événement.';

  /// fr: 'Choisissez une date après le premier cours.'
  String get firstDateLesson => 'Choisissez une date après le premier cours.';

  /// fr: 'Classe ou groupe'
  String get group => 'Classe ou groupe';

  /// fr: 'Ex. 5e B'
  String get groupHint => 'Ex. 5e B';

  /// fr: 'Intertitre'
  String get heading => 'Intertitre';

  /// fr: 'Masquer ce cours de l’agenda'
  String get hideLesson => 'Masquer ce cours de l’agenda';

  /// fr: 'Il reste dans le carnet et se réaffiche depuis l’agenda.'
  String get hideLessonHint => 'Il reste dans le carnet et se réaffiche depuis l’agenda.';

  /// fr: 'Masquer tous les cours « {title} »'
  String hideLessonType({required Object title}) => 'Masquer tous les cours « ${title} »';

  /// fr: 'Règle immédiate pour les séances actuelles et futures du même établissement, ou sans établissement pour un cours local.'
  String get hideLessonTypeHint => 'Règle immédiate pour les séances actuelles et futures du même établissement, ou sans établissement pour un cours local.';

  /// fr: 'Règle immédiate pour les séances actuelles et futures de {school}.'
  String hideLessonTypeSchool({required Object school}) => 'Règle immédiate pour les séances actuelles et futures de ${school}.';

  /// fr: '(one) {Attention, {n} tombe pendant les vacances : {names}. } (other) {Attention, {n} tombent pendant les vacances : {names}. }'
  String holidayClash({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: 'Attention, ${n} tombe pendant les vacances : ${names}. ',
    other: 'Attention, ${n} tombent pendant les vacances : ${names}. ',
  );

  /// fr: 'Indiquez votre zone pour sauter les semaines de vacances scolaires. '
  String get holidayZoneHint => 'Indiquez votre zone pour sauter les semaines de vacances scolaires. ';

  /// fr: 'Vacances scolaires'
  String get holidays => 'Vacances scolaires';

  /// fr: 'Le calendrier des vacances est indisponible. Vérifiez les semaines de vacances après l’ajout. '
  String get holidaysUnavailable => 'Le calendrier des vacances est indisponible. Vérifiez les semaines de vacances après l’ajout. ';

  /// fr: 'Documents du devoir'
  String get homeworkDocuments => 'Documents du devoir';

  /// fr: 'Heures'
  String get hours => 'Heures';

  /// fr: 'Ne pas en tenir compte'
  String get ignoreHolidays => 'Ne pas en tenir compte';

  /// fr: 'Italique'
  String get italic => 'Italique';

  /// fr: 'Saisie indisponible dans PRONOTE'
  String get journalUnavailable => 'Saisie indisponible dans PRONOTE';

  /// fr: 'Vous pouvez modifier votre pense-bête et votre rappel.'
  String get journalUnavailableHint => 'Vous pouvez modifier votre pense-bête et votre rappel.';

  /// fr: 'Déroulé, notions, exercices…'
  String get lessonPlaceholder => 'Déroulé, notions, exercices…';

  /// fr: 'Titre de la séance'
  String get lessonTitle => 'Titre de la séance';

  /// fr: 'Tous les résultats'
  String get libraryAll => 'Tous les résultats';

  /// fr: 'Déjà joint'
  String get libraryAttached => 'Déjà joint';

  /// fr: 'Même classe ou groupe'
  String get libraryClass => 'Même classe ou groupe';

  /// fr: 'Confirmation de PRONOTE'
  String get libraryConfirm => 'Confirmation de PRONOTE';

  /// fr: 'Confirmer la suppression'
  String get libraryConfirmDelete => 'Confirmer la suppression';

  /// fr: '{shown} sur {total}'
  String libraryCount({required Object shown, required Object total}) => '${shown} sur ${total}';

  /// fr: 'Supprimer'
  String get libraryDelete => 'Supprimer';

  /// fr: 'La ressource « {name} » sera supprimée de PRONOTE. Les séances et les devoirs qui utilisent cette ressource peuvent perdre leur pièce jointe.'
  String libraryDeleteImpact({required Object name}) =>
      'La ressource « ${name} » sera supprimée de PRONOTE. Les séances et les devoirs qui utilisent cette ressource peuvent perdre leur pièce jointe.';

  /// fr: 'Supprimer de la bibliothèque ?'
  String get libraryDeleteTitle => 'Supprimer de la bibliothèque ?';

  /// fr: 'Aucun résultat pour cette recherche.'
  String get libraryEmpty => 'Aucun résultat pour cette recherche.';

  /// fr: 'Choisir sur mon appareil'
  String get libraryFiles => 'Choisir sur mon appareil';

  /// fr: 'Joindre la sélection ({count})'
  String libraryJoin({required Object count}) => 'Joindre la sélection (${count})';

  /// fr: 'Les {count} derniers'
  String libraryLast({required Object count}) => 'Les ${count} derniers';

  /// fr: 'Saisir une adresse web'
  String get libraryLink => 'Saisir une adresse web';

  /// fr: 'Gérer la ressource'
  String get libraryManage => 'Gérer la ressource';

  /// fr: 'Gérer {name}'
  String libraryManageNamed({required Object name}) => 'Gérer ${name}';

  /// fr: 'Sélection multiple'
  String get libraryMultiple => 'Sélection multiple';

  /// fr: 'Nom dans PRONOTE'
  String get libraryName => 'Nom dans PRONOTE';

  /// fr: 'Inclure les progressions'
  String get libraryProgressions => 'Inclure les progressions';

  /// fr: 'Supprimer de la bibliothèque'
  String get libraryRemove => 'Supprimer de la bibliothèque';

  /// fr: 'Renommer'
  String get libraryRename => 'Renommer';

  /// fr: 'Le nom est partagé par les séances et les devoirs qui utilisent cette ressource.'
  String get libraryRenameImpact => 'Le nom est partagé par les séances et les devoirs qui utilisent cette ressource.';

  /// fr: 'Collez ces documents PRONOTE dans une séance du même établissement.'
  String get librarySameSchool => 'Collez ces documents PRONOTE dans une séance du même établissement.';

  /// fr: 'Utilisés depuis le'
  String get librarySince => 'Utilisés depuis le';

  /// fr: 'Même matière'
  String get librarySubject => 'Même matière';

  /// fr: 'Ma bibliothèque PRONOTE'
  String get libraryTitle => 'Ma bibliothèque PRONOTE';

  /// fr: 'Ressources indisponibles'
  String get libraryUnavailable => 'Ressources indisponibles';

  /// fr: 'Les conditions de suppression ont changé. Vérifiez à nouveau la ressource.'
  String get libraryWarningChanged => 'Les conditions de suppression ont changé. Vérifiez à nouveau la ressource.';

  /// fr: 'Lien'
  String get link => 'Lien';

  /// fr: 'Adresse du lien'
  String get linkAddress => 'Adresse du lien';

  /// fr: 'Minutes'
  String get minutes => 'Minutes';

  /// fr: 'Nouvelle fiche'
  String get newEntry => 'Nouvelle fiche';

  /// fr: 'Aucun devoir.'
  String get noAssignment => 'Aucun devoir.';

  /// fr: 'Aucun document.'
  String get noDocument => 'Aucun document.';

  /// fr: 'Aucune séance ne tombe pendant les vacances. '
  String get noHolidayClash => 'Aucune séance ne tombe pendant les vacances. ';

  /// fr: 'Aucun contenu de séance saisi.'
  String get noLessonContent => 'Aucun contenu de séance saisi.';

  /// fr: 'Aucun rappel'
  String get noReminder => 'Aucun rappel';

  /// fr: 'Liste numérotée'
  String get numberedList => 'Liste numérotée';

  /// fr: 'Aucun document réutilisable dans la bibliothèque PRONOTE.'
  String get onlyPronoteDocuments => 'Aucun document réutilisable dans la bibliothèque PRONOTE.';

  /// fr: 'Ouverture impossible.'
  String get openFailed => 'Ouverture impossible.';

  /// fr: 'Ouvrez la séance dans votre espace professeur.'
  String get openInTeacherSpace => 'Ouvrez la séance dans votre espace professeur.';

  /// fr: 'Ouvrir le lien'
  String get openLink => 'Ouvrir le lien';

  /// fr: 'Ouverture du document…'
  String get openingDocument => 'Ouverture du document…';

  /// fr: 'Coller'
  String get pasteAction => 'Coller';

  /// fr: 'Coller à la suite'
  String get pasteAppend => 'Coller à la suite';

  /// fr: 'Coller le contenu'
  String get pasteContent => 'Coller le contenu';

  /// fr: 'Ajouter le contenu de « {source} » à la suite'
  String pasteFrom({required Object source}) => 'Ajouter le contenu de « ${source} » à la suite';

  /// fr: 'Options de collage'
  String get pasteOptions => 'Options de collage';

  /// fr: 'Coller et remplacer'
  String get pasteReplace => 'Coller et remplacer';

  /// fr: 'Vous aviez préparé le type « {single} ». Choisissez le contenu auquel il s’applique.'
  String plannedCategory({required Object single}) => 'Vous aviez préparé le type « ${single} ». Choisissez le contenu auquel il s’applique.';

  /// fr: 'Travaux pratiques'
  String get practicalWork => 'Travaux pratiques';

  /// fr: 'Séance précédente · {start}'
  String previousLesson({required Object start}) => 'Séance précédente · ${start}';

  /// fr: 'Document PRONOTE'
  String get pronoteDocument => 'Document PRONOTE';

  /// fr: 'PRONOTE · {host}'
  String pronoteHost({required Object host}) => 'PRONOTE · ${host}';

  /// fr: 'Emploi du temps PRONOTE · Lecture seule'
  String get pronoteReadOnly => 'Emploi du temps PRONOTE · Lecture seule';

  /// fr: 'Reconnectez votre Espace Professeurs pour ouvrir ce document.'
  String get pronoteReconnectDocument => 'Reconnectez votre Espace Professeurs pour ouvrir ce document.';

  /// fr: 'Reconnectez votre Espace Professeurs pour accéder au cahier de textes.'
  String get pronoteReconnectJournal => 'Reconnectez votre Espace Professeurs pour accéder au cahier de textes.';

  /// fr: 'Publiez la séance pour que vos élèves voient son contenu et le travail à faire.'
  String get publishHint => 'Publiez la séance pour que vos élèves voient son contenu et le travail à faire.';

  /// fr: 'Cahier de textes PRONOTE'
  String get publishTitle => 'Cahier de textes PRONOTE';

  /// fr: 'Lecture du calendrier des vacances… '
  String get readingHolidays => 'Lecture du calendrier des vacances… ';

  /// fr: 'Connexion rétablie. Vous pouvez ouvrir le document.'
  String get reconnectedDocument => 'Connexion rétablie. Vous pouvez ouvrir le document.';

  /// fr: 'Rappel'
  String get reminder => 'Rappel';

  /// fr: 'À l’heure prévue'
  String get reminderAtStart => 'À l’heure prévue';

  /// fr: 'La veille'
  String get reminderDayBefore => 'La veille';

  /// fr: '{n} jours avant'
  String reminderDays({required Object n}) => '${n} jours avant';

  /// fr: 'Délai avant l’événement'
  String get reminderDelay => 'Délai avant l’événement';

  /// fr: '{n} h avant'
  String reminderHours({required Object n}) => '${n} h avant';

  /// fr: '{n} min avant'
  String reminderMinutes({required Object n}) => '${n} min avant';

  /// fr: 'Choisissez un délai entre 1 minute et 30 jours.'
  String get reminderRange => 'Choisissez un délai entre 1 minute et 30 jours.';

  /// fr: '3 jours avant'
  String get reminderThreeDays => '3 jours avant';

  /// fr: 'Retirer le devoir'
  String get removeAssignment => 'Retirer le devoir';

  /// fr: 'Retirer ce contenu'
  String get removeContent => 'Retirer ce contenu';

  /// fr: 'Retirer le document'
  String get removeDocument => 'Retirer le document';

  /// fr: 'Enlever la tâche'
  String get removeTask => 'Enlever la tâche';

  /// fr: 'Répétition'
  String get repeat => 'Répétition';

  /// fr: 'Le contenu reste propre à chaque séance.'
  String get repeatContentHint => 'Le contenu reste propre à chaque séance.';

  /// fr: '{count} événements, jusqu’au {date}. '
  String repeatEvents({required Object count, required Object date}) => '${count} événements, jusqu’au ${date}. ';

  /// fr: 'Une semaine sur deux'
  String get repeatEveryOtherWeek => 'Une semaine sur deux';

  /// fr: '{count} cours, jusqu’au {date}. '
  String repeatLessons({required Object count, required Object date}) => '${count} cours, jusqu’au ${date}. ';

  /// fr: 'Une seule fois'
  String get repeatOnce => 'Une seule fois';

  /// fr: 'Jusqu’au'
  String get repeatUntil => 'Jusqu’au';

  /// fr: 'Chaque semaine'
  String get repeatWeekly => 'Chaque semaine';

  /// fr: 'Remplacer par un fichier'
  String get replaceWithFile => 'Remplacer par un fichier';

  /// fr: 'Remplacer par un lien'
  String get replaceWithLink => 'Remplacer par un lien';

  /// fr: 'Salle'
  String get room => 'Salle';

  /// fr: 'Ex. B12'
  String get roomHint => 'Ex. B12';

  /// fr: 'Enregistrer et publier dans PRONOTE'
  String get saveAndPublish => 'Enregistrer et publier dans PRONOTE';

  /// fr: 'Fiche enregistrée. Autorisez les notifications dans les réglages du téléphone.'
  String get savedWithoutNotifications => 'Fiche enregistrée. Autorisez les notifications dans les réglages du téléphone.';

  /// fr: 'Horaires, classe et rappel'
  String get scheduleDetails => 'Horaires, classe et rappel';

  /// fr: 'Ne pas créer celui qui tombe pendant les vacances'
  String get skipHoliday => 'Ne pas créer celui qui tombe pendant les vacances';

  /// fr: 'Ne pas créer les {clashCount} qui tombent pendant les vacances'
  String skipHolidays({required Object clashCount}) => 'Ne pas créer les ${clashCount} qui tombent pendant les vacances';

  /// fr: '(one) {{n} semaine de vacances est sautée : {names}. } (other) {{n} semaines de vacances sont sautées : {names}. }'
  String skippedWeeks({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: '${n} semaine de vacances est sautée : ${names}. ',
    other: '${n} semaines de vacances sont sautées : ${names}. ',
  );

  /// fr: 'Début'
  String get start => 'Début';

  /// fr: 'Barré'
  String get strike => 'Barré';

  /// fr: 'Tâche'
  String get taskChoice => 'Tâche';

  /// fr: 'Devoir sur table'
  String get test => 'Devoir sur table';

  /// fr: 'Heure'
  String get time => 'Heure';

  /// fr: 'Titre'
  String get title => 'Titre';

  /// fr: 'Ex. Mathématiques'
  String get titleHint => 'Ex. Mathématiques';

  /// fr: 'Donnez un titre à la fiche.'
  String get titleRequired => 'Donnez un titre à la fiche.';

  /// fr: 'À préparer'
  String get toPrepare => 'À préparer';

  /// fr: 'Vous pouvez joindre jusqu’à 100 documents et liens par contenu ou devoir.'
  String get tooManyDocuments => 'Vous pouvez joindre jusqu’à 100 documents et liens par contenu ou devoir.';

  /// fr: 'Travaux dirigés'
  String get tutorial => 'Travaux dirigés';

  /// fr: 'Type'
  String get type => 'Type';

  /// fr: 'Souligné'
  String get underline => 'Souligné';

  /// fr: 'Unité'
  String get unit => 'Unité';

  /// fr: 'Voir dans PRONOTE'
  String get viewInPronote => 'Voir dans PRONOTE';
}

// Path: holidays
class AppLocalizations$holidays$fr {
  AppLocalizations$holidays$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Le calendrier des vacances scolaires est momentanément indisponible.'
  String get unavailable => 'Le calendrier des vacances scolaires est momentanément indisponible.';

  /// fr: 'Calendrier scolaire'
  String get calendar => 'Calendrier scolaire';

  /// fr: 'Choisir ma zone de vacances'
  String get chooseZone => 'Choisir ma zone de vacances';

  /// fr: 'Vacances scolaires'
  String get vacations => 'Vacances scolaires';

  /// fr: 'Jours fériés'
  String get publicDays => 'Jours fériés';

  /// fr: 'Jour férié · {name}'
  String dayLabel({required Object name}) => 'Jour férié · ${name}';

  /// fr: 'Ne pas afficher'
  String get off => 'Ne pas afficher';

  /// fr: 'Automatique · {territory}'
  String automatic({required Object territory}) => 'Automatique · ${territory}';

  /// fr: 'Le calendrier des jours fériés est momentanément indisponible.'
  String get publicUnavailable => 'Le calendrier des jours fériés est momentanément indisponible.';
}

// Path: home
class AppLocalizations$home$fr {
  AppLocalizations$home$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Ajouter'
  String get add => 'Ajouter';

  /// fr: 'Type relevé lors de la dernière lecture de PRONOTE.'
  String get categoryRead => 'Type relevé lors de la dernière lecture de PRONOTE.';

  /// fr: 'Le type de contenu n’a pas pu être relu dans PRONOTE.'
  String get categoryUnread => 'Le type de contenu n’a pas pu être relu dans PRONOTE.';

  /// fr: '{notes} fiches sont à comparer.'
  String conflicts({required Object notes}) => '${notes} fiches sont à comparer.';

  /// fr: 'Votre premier écran'
  String get emptyBoards => 'Votre premier écran';

  /// fr: 'Composez un écran avec une consigne, une horloge ou un minuteur.'
  String get emptyBoardsHint => 'Composez un écran avec une consigne, une horloge ou un minuteur.';

  /// fr: 'La journée est libre'
  String get emptyDay => 'La journée est libre';

  /// fr: 'Ajoutez un cours ou un événement à votre agenda.'
  String get emptyDayHint => 'Ajoutez un cours ou un événement à votre agenda.';

  /// fr: 'Choisissez une autre date ou une autre classe.'
  String get emptyFilteredHint => 'Choisissez une autre date ou une autre classe.';

  /// fr: 'Aucune séance pour cette classe'
  String get emptyGroup => 'Aucune séance pour cette classe';

  /// fr: 'Aucune séance dans l’historique'
  String get emptyHistory => 'Aucune séance dans l’historique';

  /// fr: 'Une page libre'
  String get emptyNotes => 'Une page libre';

  /// fr: 'Notez ce qu’il faudra préparer ou rendre.'
  String get emptyNotesHint => 'Notez ce qu’il faudra préparer ou rendre.';

  /// fr: '(one) {{n} événement} (other) {{n} événements}'
  String eventCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: '${n} événement',
    other: '${n} événements',
  );

  /// fr: 'Exporter en PDF'
  String get exportPdf => 'Exporter en PDF';

  /// fr: 'Cacher les cours masqués'
  String get hideHidden => 'Cacher les cours masqués';

  /// fr: 'Historique'
  String get history => 'Historique';

  /// fr: '(one) {{n} séance} (other) {{n} séances}'
  String lessonCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
    n,
    one: '${n} séance',
    other: '${n} séances',
  );

  /// fr: 'Séances au {day}'
  String lessonsOn({required Object day}) => 'Séances au ${day}';

  /// fr: 'Liens'
  String get links => 'Liens';

  /// fr: 'Marquer comme terminée'
  String get markDone => 'Marquer comme terminée';

  /// fr: 'Marquer comme à faire'
  String get markTodo => 'Marquer comme à faire';

  /// fr: 'Mes liens'
  String get myLinks => 'Mes liens';

  /// fr: 'Semaine suivante'
  String get nextWeek => 'Semaine suivante';

  /// fr: 'Une fiche est à comparer.'
  String get oneConflict => 'Une fiche est à comparer.';

  /// fr: 'Ouverture du cours…'
  String get openingLesson => 'Ouverture du cours…';

  /// fr: 'Le PDF n’a pas pu être enregistré.'
  String get pdfFailed => 'Le PDF n’a pas pu être enregistré.';

  /// fr: 'Préparation du PDF…'
  String get preparingPdf => 'Préparation du PDF…';

  /// fr: 'Semaine précédente'
  String get previousWeek => 'Semaine précédente';

  /// fr: 'PRONOTE limite temporairement les connexions. Rouvrez la séance dans quelques minutes pour actualiser son type.'
  String get pronoteRateLimited => 'PRONOTE limite temporairement les connexions. Rouvrez la séance dans quelques minutes pour actualiser son type.';

  /// fr: 'Cette fiche ne figure plus dans votre agenda.'
  String get reminderMissing => 'Cette fiche ne figure plus dans votre agenda.';

  /// fr: 'Ce rappel appartient à un autre carnet.'
  String get reminderOtherNotebook => 'Ce rappel appartient à un autre carnet.';

  /// fr: 'Afficher les cours masqués'
  String get showHidden => 'Afficher les cours masqués';

  /// fr: 'Synchroniser'
  String get sync => 'Synchroniser';

  /// fr: 'Tâches'
  String get tasks => 'Tâches';

  /// fr: 'Semaine du {monday}'
  String weekOf({required Object monday}) => 'Semaine du ${monday}';
}

// Path: journal
class AppLocalizations$journal$fr {
  AppLocalizations$journal$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Comparer {count} séances avec PRONOTE'
  String compareMany({required Object count}) => 'Comparer ${count} séances avec PRONOTE';

  /// fr: 'Comparer une séance avec PRONOTE'
  String get compareOne => 'Comparer une séance avec PRONOTE';

  /// fr: 'Choisissez la version à conserver des deux côtés.'
  String get hint => 'Choisissez la version à conserver des deux côtés.';

  /// fr: 'Conserver Café Latte'
  String get keepCafeLatte => 'Conserver Café Latte';

  /// fr: 'Conserver PRONOTE'
  String get keepPronote => 'Conserver PRONOTE';

  /// fr: 'Versions de la séance'
  String get title => 'Versions de la séance';

  /// fr: 'Toutes les séances sont à jour.'
  String get upToDate => 'Toutes les séances sont à jour.';

  /// fr: '{label} · {value}'
  String valueLine({required Object label, required Object value}) => '${label} · ${value}';
}

// Path: notebook
class AppLocalizations$notebook$fr {
  AppLocalizations$notebook$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Une pièce jointe est indisponible sur cet appareil.'
  String get attachmentUnavailable => 'Une pièce jointe est indisponible sur cet appareil.';

  /// fr: 'Cours annulé'
  String get cancelled => 'Cours annulé';

  /// fr: 'Cette fiche a été modifiée sur un autre appareil.'
  String get changedElsewhere => 'Cette fiche a été modifiée sur un autre appareil.';

  /// fr: 'Cette fiche a changé. Rouvrez-la avant d’enregistrer.'
  String get entryChanged => 'Cette fiche a changé. Rouvrez-la avant d’enregistrer.';

  /// fr: 'La fiche a changé. Consultez les deux versions à nouveau.'
  String get entryChangedCompare => 'La fiche a changé. Consultez les deux versions à nouveau.';

  /// fr: 'La fiche dépasse la taille disponible.'
  String get entryTooLarge => 'La fiche dépasse la taille disponible.';

  /// fr: 'Événement'
  String get event => 'Événement';

  /// fr: 'Un champ dépasse 32 000 caractères.'
  String get fieldTooLong => 'Un champ dépasse 32 000 caractères.';

  /// fr: 'Le transfert du fichier est incomplet.'
  String get incompleteTransfer => 'Le transfert du fichier est incomplet.';

  /// fr: 'Indiquez l’adresse HTTP ou HTTPS de votre serveur, sans chemin.'
  String get invalidOrigin => 'Indiquez l’adresse HTTP ou HTTPS de votre serveur, sans chemin.';

  /// fr: 'Cet élément n’est plus disponible.'
  String get itemUnavailable => 'Cet élément n’est plus disponible.';

  /// fr: 'La séance a changé. Comparez les nouvelles versions.'
  String get lessonChanged => 'La séance a changé. Comparez les nouvelles versions.';

  /// fr: 'Le carnet local n’a pas pu être ouvert.'
  String get localFailed => 'Le carnet local n’a pas pu être ouvert.';

  /// fr: 'Note'
  String get note => 'Note';

  /// fr: 'Prévu · {draft}'
  String planned({required Object draft}) => 'Prévu · ${draft}';

  /// fr: 'Agenda synchronisé avec Café Latte. PRONOTE est indisponible, réessayez plus tard.'
  String get pronoteUnavailable => 'Agenda synchronisé avec Café Latte. PRONOTE est indisponible, réessayez plus tard.';

  /// fr: 'Le serveur a refusé ces fiches : {rejected}. Elles restent sur le téléphone.'
  String rejectedEntries({required Object rejected}) => 'Le serveur a refusé ces fiches : ${rejected}. Elles restent sur le téléphone.';

  /// fr: 'Vérifiez les autorisations de rappel dans les réglages du téléphone.'
  String get reminderPermission => 'Vérifiez les autorisations de rappel dans les réglages du téléphone.';

  /// fr: 'Le serveur a répondu avec le code {statusCode}.'
  String serverStatus({required Object statusCode}) => 'Le serveur a répondu avec le code ${statusCode}.';

  /// fr: 'Le serveur du carnet est momentanément injoignable. Réessayez dans un instant.'
  String get serverUnreachable => 'Le serveur du carnet est momentanément injoignable. Réessayez dans un instant.';

  /// fr: 'La session ou le code a expiré. Demandez un nouveau code.'
  String get sessionExpired => 'La session ou le code a expiré. Demandez un nouveau code.';

  /// fr: 'Synchronisez les modifications du téléphone avant de choisir une version PRONOTE.'
  String get syncBeforeChoosing => 'Synchronisez les modifications du téléphone avant de choisir une version PRONOTE.';

  /// fr: 'Synchronisation indisponible. Vos modifications restent sur cet appareil.'
  String get syncUnavailable => 'Synchronisation indisponible. Vos modifications restent sur cet appareil.';

  /// fr: 'Travail à rendre'
  String get task => 'Travail à rendre';

  /// fr: 'Le titre est limité à 300 caractères.'
  String get titleTooLong => 'Le titre est limité à 300 caractères.';

  /// fr: 'À vérifier'
  String get toCheck => 'À vérifier';

  /// fr: 'Trop de tentatives. Patientez avant de réessayer.'
  String get tooManyAttempts => 'Trop de tentatives. Patientez avant de réessayer.';

  /// fr: 'Une séance peut contenir 300 tâches au maximum.'
  String get tooManyTasks => 'Une séance peut contenir 300 tâches au maximum.';

  /// fr: 'État de PRONOTE inconnu.'
  String get unknownPronoteState => 'État de PRONOTE inconnu.';

  /// fr: 'La réponse du serveur est illisible. Réessayez dans un instant.'
  String get unreadableResponse => 'La réponse du serveur est illisible. Réessayez dans un instant.';
}

// Path: reminders
class AppLocalizations$reminders$fr {
  AppLocalizations$reminders$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Rappels du calendrier'
  String get channelDescription => 'Rappels du calendrier';

  /// fr: 'Agenda'
  String get channelName => 'Agenda';
}

// Path: school
class AppLocalizations$school$fr {
  AppLocalizations$school$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Le compte ouvert a changé.'
  String get accountChanged => 'Le compte ouvert a changé.';

  /// fr: 'Compte professeur lié'
  String get accountLinked => 'Compte professeur lié';

  /// fr: 'Ajouter un établissement…'
  String get addSchool => 'Ajouter un établissement…';

  /// fr: 'La séance est déjà à jour dans PRONOTE.'
  String get alreadyPublished => 'La séance est déjà à jour dans PRONOTE.';

  /// fr: 'Modifié dans PRONOTE et dans Café Latte'
  String get bothChanged => 'Modifié dans PRONOTE et dans Café Latte';

  /// fr: 'Autorisez la caméra ou importez une image du QR.'
  String get cameraPermission => 'Autorisez la caméra ou importez une image du QR.';

  /// fr: 'PRONOTE n’a pas confirmé le type.'
  String get categoryNotConfirmed => 'PRONOTE n’a pas confirmé le type.';

  /// fr: 'Vérifier le PIN'
  String get checkPin => 'Vérifier le PIN';

  /// fr: 'Choisissez le QR d’ajout de compte de votre Espace Professeurs.'
  String get chooseQr => 'Choisissez le QR d’ajout de compte de votre Espace Professeurs.';

  /// fr: 'Choisissez un mode pour renouveler la connexion'
  String get chooseRenewMode => 'Choisissez un mode pour renouveler la connexion';

  /// fr: 'La séance a été modifiée dans PRONOTE depuis votre dernière publication. Choisissez la version à garder.'
  String get conflictHint => 'La séance a été modifiée dans PRONOTE depuis votre dernière publication. Choisissez la version à garder.';

  /// fr: 'Départagez les deux versions dans Paramètres → Synchronisation, puis publiez de nouveau.'
  String get conflictInAccount => 'Départagez les deux versions dans Paramètres → Synchronisation, puis publiez de nouveau.';

  /// fr: 'Deux versions différentes'
  String get conflictTitle => 'Deux versions différentes';

  /// fr: '{changed} cours ajouté(s) ou actualisé(s).'
  String coursesChanged({required Object changed}) => '${changed} cours ajouté(s) ou actualisé(s).';

  /// fr: 'Indiquez vos identifiants PRONOTE.'
  String get credentialsRequired => 'Indiquez vos identifiants PRONOTE.';

  /// fr: 'Avec ce mode, votre identifiant et votre mot de passe transitent par le serveur Café Latte. Vérifiez que cet usage est autorisé avant de les saisir.'
  String get credentialsWarning => 'Avec ce mode, votre identifiant et votre mot de passe transitent par le serveur Café Latte. Vérifiez que cet usage est autorisé avant de les saisir.';

  /// fr: 'Rien n’a été envoyé. Les autres brouillons du cahier PRONOTE n’ont pas été publiés.'
  String get declined => 'Rien n’a été envoyé. Les autres brouillons du cahier PRONOTE n’ont pas été publiés.';

  /// fr: 'Vide'
  String get empty => 'Vide';

  /// fr: 'Portail de l’établissement'
  String get entPortal => 'Portail de l’établissement';

  /// fr: 'Indisponible dans PRONOTE'
  String get fieldUnavailable => 'Indisponible dans PRONOTE';

  /// fr: 'Cadrez le QR d’ajout de compte PRONOTE.'
  String get frameQr => 'Cadrez le QR d’ajout de compte PRONOTE.';

  /// fr: 'Masquer les modes'
  String get hideModes => 'Masquer les modes';

  /// fr: 'Choisissez une image de moins de 12 Mo.'
  String get imageTooLarge => 'Choisissez une image de moins de 12 Mo.';

  /// fr: 'Image trop volumineuse.'
  String get imageTooLargeShort => 'Image trop volumineuse.';

  /// fr: 'Importer'
  String get import => 'Importer';

  /// fr: 'Mis à jour depuis PRONOTE'
  String get imported => 'Mis à jour depuis PRONOTE';

  /// fr: 'PRONOTE n’a renvoyé aucun cahier pour cette séance. Votre préparation reste dans Café Latte.'
  String get journalMissing => 'PRONOTE n’a renvoyé aucun cahier pour cette séance. Votre préparation reste dans Café Latte.';

  /// fr: 'Cahier en lecture seule'
  String get journalReadOnly => 'Cahier en lecture seule';

  /// fr: 'La saisie du cahier est verrouillée dans PRONOTE pour ce créneau. Votre préparation reste dans Café Latte.'
  String get journalReadOnlyHint => 'La saisie du cahier est verrouillée dans PRONOTE pour ce créneau. Votre préparation reste dans Café Latte.';

  /// fr: 'Garder et publier ma version'
  String get keepMine => 'Garder et publier ma version';

  /// fr: 'Publier la version PRONOTE'
  String get keepPronote => 'Publier la version PRONOTE';

  /// fr: 'Conservé dans Café Latte'
  String get keptInCafeLatte => 'Conservé dans Café Latte';

  /// fr: 'Séance publiée dans PRONOTE.'
  String get lessonPublished => 'Séance publiée dans PRONOTE.';

  /// fr: 'La liaison est facultative. Le serveur Café Latte conserve un jeton chiffré pour publier vos séances dans le cahier de textes. Café Latte est indépendant d’Index Éducation, éditeur de PRONOTE.'
  String get linkHint =>
      'La liaison est facultative. Le serveur Café Latte conserve un jeton chiffré pour publier vos séances dans le cahier de textes. Café Latte est indépendant d’Index Éducation, éditeur de PRONOTE.';

  /// fr: 'Relier mon compte professeur'
  String get linkTeacherAccount => 'Relier mon compte professeur';

  /// fr: 'Relier le compte professeur'
  String get linkTeacherAccountShort => 'Relier le compte professeur';

  /// fr: 'Reliez votre compte professeur pour publier dans le cahier de cet établissement.'
  String get linkToPublish => 'Reliez votre compte professeur pour publier dans le cahier de cet établissement.';

  /// fr: 'Compte professeur relié. {changed} cours ajouté(s) ou actualisé(s).'
  String linked({required Object changed}) => 'Compte professeur relié. ${changed} cours ajouté(s) ou actualisé(s).';

  /// fr: 'Mode de connexion'
  String get mode => 'Mode de connexion';

  /// fr: 'Aucun QR lisible dans cette image.'
  String get noReadableQr => 'Aucun QR lisible dans cette image.';

  /// fr: 'Non publié'
  String get notPublished => 'Non publié';

  /// fr: 'Rien n’est encore publié pour cette séance'
  String get nothingPublished => 'Rien n’est encore publié pour cette séance';

  /// fr: 'Ouvrir mon ENT'
  String get openEnt => 'Ouvrir mon ENT';

  /// fr: 'Ouvrir mon portail professeur'
  String get openTeacherPortal => 'Ouvrir mon portail professeur';

  /// fr: 'Mot de passe PRONOTE'
  String get password => 'Mot de passe PRONOTE';

  /// fr: 'PIN de sécurité du compte PRONOTE'
  String get pin => 'PIN de sécurité du compte PRONOTE';

  /// fr: 'Indiquez votre PIN de sécurité.'
  String get pinRequired => 'Indiquez votre PIN de sécurité.';

  /// fr: 'Code UAI ou adresse du portail PRONOTE'
  String get portal => 'Code UAI ou adresse du portail PRONOTE';

  /// fr: 'Impossible d’ouvrir le portail de votre établissement.'
  String get portalFailed => 'Impossible d’ouvrir le portail de votre établissement.';

  /// fr: 'Publication interrompue'
  String get publicationInterrupted => 'Publication interrompue';

  /// fr: 'PRONOTE n’a pas confirmé la publication. Relisez la séance.'
  String get publicationNotConfirmed => 'PRONOTE n’a pas confirmé la publication. Relisez la séance.';

  /// fr: 'Publication partielle. Consultez le détail des rubriques ci-dessus.'
  String get publicationPartial => 'Publication partielle. Consultez le détail des rubriques ci-dessus.';

  /// fr: 'Date de publication dans PRONOTE : {publication}.'
  String publicationDate({required Object publication}) => 'Date de publication dans PRONOTE : ${publication}.';

  /// fr: 'Tout publier'
  String get publishAll => 'Tout publier';

  /// fr: 'Ce cahier PRONOTE contient d’autres éléments en brouillon. Ils seront publiés en même temps que cette séance.'
  String get publishAllDescription => 'Ce cahier PRONOTE contient d’autres éléments en brouillon. Ils seront publiés en même temps que cette séance.';

  /// fr: 'Publier aussi les autres brouillons ?'
  String get publishAllTitle => 'Publier aussi les autres brouillons ?';

  /// fr: 'Publier dans PRONOTE'
  String get publishToPronote => 'Publier dans PRONOTE';

  /// fr: 'Publié dans PRONOTE'
  String get published => 'Publié dans PRONOTE';

  /// fr: 'QR code'
  String get qrCode => 'QR code';

  /// fr: 'Code temporaire du QR'
  String get qrCodeLabel => 'Code temporaire du QR';

  /// fr: 'Indiquez les quatre chiffres choisis pour le QR.'
  String get qrCodeRequired => 'Indiquez les quatre chiffres choisis pour le QR.';

  /// fr: 'Où trouver mon QR code ?'
  String get qrHelp => 'Où trouver mon QR code ?';

  /// fr: 'Ouvrez votre Espace Professeurs PRONOTE, en passant par votre ENT si nécessaire. À côté de votre nom, ouvrez le QR d’ajout de compte mobile et choisissez un code à quatre chiffres. Revenez dans Café Latte, scannez le QR ou importez son image, puis saisissez ce code.'
  String get qrHint =>
      'Ouvrez votre Espace Professeurs PRONOTE, en passant par votre ENT si nécessaire. À côté de votre nom, ouvrez le QR d’ajout de compte mobile et choisissez un code à quatre chiffres. Revenez dans Café Latte, scannez le QR ou importez son image, puis saisissez ce code.';

  /// fr: 'QR professeur lu · {host}'
  String qrRead({required Object host}) => 'QR professeur lu · ${host}';

  /// fr: 'QR trop volumineux.'
  String get qrTooLarge => 'QR trop volumineux.';

  /// fr: 'Rafraîchir la liste des cours'
  String get refreshCourses => 'Rafraîchir la liste des cours';

  /// fr: 'Établissements PRONOTE'
  String get schools => 'Établissements PRONOTE';

  /// fr: 'Enregistrement du choix…'
  String get stepChoice => 'Enregistrement du choix…';

  /// fr: 'Envoi du contenu de la séance…'
  String get stepContent => 'Envoi du contenu de la séance…';

  /// fr: 'Envoi du travail à faire…'
  String get stepHomework => 'Envoi du travail à faire…';

  /// fr: 'Lecture de la séance dans PRONOTE…'
  String get stepRead => 'Lecture de la séance dans PRONOTE…';

  /// fr: 'Changement du type de contenu…'
  String get stepType => 'Changement du type de contenu…';

  /// fr: 'La séance doit être enregistrée sur le serveur Café Latte avant sa publication. Vérifiez votre connexion, puis réessayez.'
  String get syncBeforePublishing => 'La séance doit être enregistrée sur le serveur Café Latte avant sa publication. Vérifiez votre connexion, puis réessayez.';

  /// fr: 'Connexion à PRONOTE'
  String get teacherConnection => 'Connexion à PRONOTE';

  /// fr: 'Un QR de l’Espace Professeurs est requis.'
  String get teacherQrRequired => 'Un QR de l’Espace Professeurs est requis.';

  /// fr: 'Espace Professeurs PRONOTE'
  String get teacherSpace => 'Espace Professeurs PRONOTE';

  /// fr: 'La connexion professeur est indisponible sur ce serveur.'
  String get teacherUnavailable => 'La connexion professeur est indisponible sur ce serveur.';

  /// fr: 'Type de contenu changé dans PRONOTE : {types}.'
  String typesChanged({required Object types}) => 'Type de contenu changé dans PRONOTE : ${types}.';

  /// fr: 'Le type « {type} » n’est pas proposé par cet établissement. Choisissez-en un autre dans la séance, puis publiez de nouveau.'
  String unknownType({required Object type}) => 'Le type « ${type} » n’est pas proposé par cet établissement. Choisissez-en un autre dans la séance, puis publiez de nouveau.';

  /// fr: 'Dissocier'
  String get unlink => 'Dissocier';

  /// fr: 'Les cours resteront dans le carnet. Leur synchronisation sera interrompue.'
  String get unlinkDescription => 'Les cours resteront dans le carnet. Leur synchronisation sera interrompue.';

  /// fr: 'Dissocier cet établissement ?'
  String get unlinkTitle => 'Dissocier cet établissement ?';

  /// fr: 'Compte dissocié.'
  String get unlinked => 'Compte dissocié.';

  /// fr: 'Déjà à jour dans PRONOTE'
  String get upToDate => 'Déjà à jour dans PRONOTE';

  /// fr: 'À modifier directement dans PRONOTE'
  String get usePronote => 'À modifier directement dans PRONOTE';

  /// fr: 'Identifiant PRONOTE'
  String get username => 'Identifiant PRONOTE';

  /// fr: 'Échange avec PRONOTE…'
  String get waitingForPronote => 'Échange avec PRONOTE…';
}

// Path: search
class AppLocalizations$search$fr {
  AppLocalizations$search$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Cherchez dans les cours, les événements, le pense-bête et vos liens. Les accents et les majuscules sont ignorés.'
  String get hint => 'Cherchez dans les cours, les événements, le pense-bête et vos liens. Les accents et les majuscules sont ignorés.';

  /// fr: 'Rien ne correspond à « {text} ». Essayez un autre mot, une classe ou une salle.'
  String noResult({required Object text}) => 'Rien ne correspond à « ${text} ». Essayez un autre mot, une classe ou une salle.';

  /// fr: 'Un cours, une classe, un devoir, une note…'
  String get placeholder => 'Un cours, une classe, un devoir, une note…';
}

// Path: settings
class AppLocalizations$settings$fr {
  AppLocalizations$settings$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Paramètres'
  String get title => 'Paramètres';

  /// fr: 'Agenda et calendriers'
  String get calendars => 'Agenda et calendriers';

  /// fr: 'Mon carnet'
  String get notebook => 'Mon carnet';
}

// Path: signIn
class AppLocalizations$signIn$fr {
  AppLocalizations$signIn$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Paramètres avancés'
  String get advanced => 'Paramètres avancés';

  /// fr: 'Vérification anti-robot'
  String get challenge => 'Vérification anti-robot';

  /// fr: 'Impossible d’ouvrir la vérification de cette instance.'
  String get challengeUnavailable => 'Impossible d’ouvrir la vérification de cette instance.';

  /// fr: 'Consultez vos e-mails'
  String get checkEmails => 'Consultez vos e-mails';

  /// fr: 'Où ranger vos fiches ?'
  String get chooseStorage => 'Où ranger vos fiches ?';

  /// fr: 'Code temporaire'
  String get code => 'Code temporaire';

  /// fr: 'Recevez un code de connexion à usage unique, sans mot de passe.'
  String get codeHint => 'Recevez un code de connexion à usage unique, sans mot de passe.';

  /// fr: 'Saisissez les six chiffres du code.'
  String get codeRequired => 'Saisissez les six chiffres du code.';

  /// fr: 'Si l’adresse {text} est autorisée sur ce serveur, vous y recevrez un code.'
  String codeSent({required Object text}) => 'Si l’adresse ${text} est autorisée sur ce serveur, vous y recevrez un code.';

  /// fr: 'Adresse e-mail'
  String get email => 'Adresse e-mail';

  /// fr: 'En HTTP, votre code de connexion et les données du carnet circulent en clair. Utilisez un réseau de confiance.'
  String get httpWarning => 'En HTTP, votre code de connexion et les données du carnet circulent en clair. Utilisez un réseau de confiance.';

  /// fr: 'Indiquez une adresse e-mail valide.'
  String get invalidEmail => 'Indiquez une adresse e-mail valide.';

  /// fr: 'Impossible d’ouvrir le carnet local.'
  String get localFailed => 'Impossible d’ouvrir le carnet local.';

  /// fr: 'Gratuit, avec les fiches sur cet appareil uniquement.'
  String get offlineHint => 'Gratuit, avec les fiches sur cet appareil uniquement.';

  /// fr: 'Me connecter'
  String get online => 'Me connecter';

  /// fr: 'Synchronisées avec le carnet web et vos autres appareils.'
  String get onlineHint => 'Synchronisées avec le carnet web et vos autres appareils.';

  /// fr: 'Ouvrir mon carnet'
  String get openMyNotebook => 'Ouvrir mon carnet';

  /// fr: 'Politique de confidentialité'
  String get privacy => 'Politique de confidentialité';

  /// fr: 'Impossible d’ouvrir la politique de confidentialité.'
  String get privacyFailed => 'Impossible d’ouvrir la politique de confidentialité.';

  /// fr: 'Demander un autre code'
  String get requestAnotherCode => 'Demander un autre code';

  /// fr: 'Recevoir mon code'
  String get requestCode => 'Recevoir mon code';

  /// fr: 'Rétablir l’adresse par défaut'
  String get resetServer => 'Rétablir l’adresse par défaut';

  /// fr: 'Adresse du serveur'
  String get serverAddress => 'Adresse du serveur';

  /// fr: 'Adresse du carnet web à utiliser pour votre prochaine connexion.'
  String get serverHint => 'Adresse du carnet web à utiliser pour votre prochaine connexion.';

  /// fr: 'Serveur du carnet'
  String get serverSetting => 'Serveur du carnet';

  /// fr: 'Se connecter'
  String get signIn => 'Se connecter';

  /// fr: 'Connexion'
  String get title => 'Connexion';

  /// fr: 'Utiliser hors ligne'
  String get useOffline => 'Utiliser hors ligne';

  /// fr: 'Un instant…'
  String get waiting => 'Un instant…';
}

// Path: subscription
class AppLocalizations$subscription$fr {
  AppLocalizations$subscription$fr.internal(this._root);

  final AppLocalizations _root; // ignore: unused_field

  // Translations

  /// fr: 'Sur {authority}, utilisez le compte {email}.'
  String accountHint({required Object authority, required Object email}) => 'Sur ${authority}, utilisez le compte ${email}.';

  /// fr: 'Votre carnet synchronisé est actif.'
  String get active => 'Votre carnet synchronisé est actif.';

  /// fr: 'Annuel'
  String get annual => 'Annuel';

  /// fr: 'Impossible d’ouvrir le carnet dans le navigateur.'
  String get browserFailed => 'Impossible d’ouvrir le carnet dans le navigateur.';

  /// fr: 'Vérifier mon abonnement'
  String get check => 'Vérifier mon abonnement';

  /// fr: 'Vérification de l’abonnement…'
  String get checking => 'Vérification de l’abonnement…';

  /// fr: 'Accès offert par ce serveur.'
  String get complimentary => 'Accès offert par ce serveur.';

  /// fr: 'La synchronisation est gratuite sur ce serveur.'
  String get freeOnServer => 'La synchronisation est gratuite sur ce serveur.';

  /// fr: 'Aucun abonnement actif sur ce serveur.'
  String get inactive => 'Aucun abonnement actif sur ce serveur.';

  /// fr: 'Périodicité de l’abonnement'
  String get interval => 'Périodicité de l’abonnement';

  /// fr: 'Gérer mon abonnement'
  String get manage => 'Gérer mon abonnement';

  /// fr: 'Gérer mon abonnement sur le web'
  String get manageOnWeb => 'Gérer mon abonnement sur le web';

  /// fr: 'Cet abonnement se gère dans Mon compte sur le carnet web.'
  String get managedOnWeb => 'Cet abonnement se gère dans Mon compte sur le carnet web.';

  /// fr: 'Mensuel'
  String get monthly => 'Mensuel';

  /// fr: 'Aucun abonnement actif retrouvé pour ce compte.'
  String get noActiveSubscription => 'Aucun abonnement actif retrouvé pour ce compte.';

  /// fr: 'Impossible d’ouvrir cette page.'
  String get pageFailed => 'Impossible d’ouvrir cette page.';

  /// fr: 'Votre paiement est en cours de confirmation.'
  String get paymentPending => 'Votre paiement est en cours de confirmation.';

  /// fr: 'Aucune formule n’est disponible pour le moment.'
  String get plansUnavailable => 'Aucune formule n’est disponible pour le moment.';

  /// fr: 'Confidentialité'
  String get privacy => 'Confidentialité';

  /// fr: 'Actualiser'
  String get refresh => 'Actualiser';

  /// fr: 'Renouvellement automatique. Résiliation dans les réglages de votre boutique.'
  String get renewalHint => 'Renouvellement automatique. Résiliation dans les réglages de votre boutique.';

  /// fr: 'Restaurer mes achats'
  String get restorePurchases => 'Restaurer mes achats';

  /// fr: 'Impossible d’ouvrir votre boutique.'
  String get storeFailed => 'Impossible d’ouvrir votre boutique.';

  /// fr: 'La boutique est momentanément indisponible.'
  String get storeUnavailable => 'La boutique est momentanément indisponible.';

  /// fr: 'Souscrire · {priceString} / an'
  String subscribeAnnually({required Object priceString}) => 'Souscrire · ${priceString} / an';

  /// fr: 'Souscrire · {priceString} / mois'
  String subscribeMonthly({required Object priceString}) => 'Souscrire · ${priceString} / mois';

  /// fr: 'Souscrire sur le web'
  String get subscribeOnWeb => 'Souscrire sur le web';

  /// fr: 'Conditions d’utilisation'
  String get terms => 'Conditions d’utilisation';

  /// fr: 'Abonnement au carnet'
  String get title => 'Abonnement au carnet';
}

/// The flat map containing all translations for locale <fr>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on AppLocalizations {
  dynamic _flatMapFunction(String path) {
    return switch (path) {
          'account.agendaViewHint' => 'Le carnet retient la dernière vue choisie sur ce téléphone.',
          'account.allowNotifications' => 'Autorisez les notifications dans les réglages du téléphone.',
          'account.allowReminders' => 'Autoriser les rappels',
          'account.calendarRemaining' => 'Votre carnet a été supprimé. Vérifiez les copies dans l’application Calendrier du téléphone, à laquelle Café Latte n’a pas pu accéder.',
          'account.checkPermissions' => 'Vérifiez les autorisations dans les réglages du téléphone.',
          'account.closeLocalNotebook' => 'Fermer le carnet local',
          'account.deletedEntry' => 'Fiche supprimée',
          'account.eraseAction' => 'Supprimer mon compte',
          'account.eraseConfirm' => 'Supprimer définitivement',
          'account.eraseHint' => 'Effacer votre carnet sur cette instance, ses fichiers et ses liaisons PRONOTE.',
          'account.eraseLocalAction' => 'Supprimer le carnet local',
          'account.eraseLocalHint' => 'Effacer les fiches et les fichiers de ce carnet sur ce téléphone.',
          'account.eraseLocalPrompt' =>
            'Les fiches, fichiers et rappels de ce carnet seront effacés de ce téléphone. Pour conserver une copie, sauvegardez d’abord votre carnet. Cette action est définitive.',
          'account.eraseLocalTitle' => 'Suppression du carnet local',
          'account.erasePrompt' => ({
            required Object email,
            required Object origin,
          }) => 'Les données du compte ${email} sur ${origin} seront effacées et ses sessions seront révoquées. Pour conserver une copie, sauvegardez d’abord votre carnet.\n\nSi vous avez un abonnement, résiliez-le auprès du service d’achat pour arrêter les prélèvements.',
          'account.eraseTitle' => 'Suppression du compte',
          'account.erased' => 'Votre carnet a été supprimé.',
          'account.errorReports' => 'Rapports d’erreur',
          'account.keepPhoneVersion' => 'Garder la version du téléphone',
          'account.keepServerVersion' => 'Garder la version du serveur',
          'account.localNotebook' => 'Carnet local',
          'account.noPendingChanges' => 'Aucune modification en attente.',
          'account.onTheServer' => 'Sur le serveur',
          'account.onThisDevice' => 'Sur cet appareil',
          'account.onThisPhone' => 'Sur ce téléphone',
          'account.pendingChanges' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: '${n} modification en attente.',
            other: '${n} modifications en attente.',
          ),
          'account.reconnectToServer' => 'Se reconnecter au serveur',
          'account.reminderMinutes' => ({required Object reminderMinutes}) => 'Rappel à ${reminderMinutes} min',
          'account.reminders' => 'Rappels',
          'account.remindersHint' => 'Une notification avant les événements qui ont un rappel.',
          'account.remindersOn' => 'Autorisés sur ce téléphone',
          'account.remindersOnHint' => 'Pour les couper, passez par les réglages du téléphone.',
          'account.savedOnDevice' => 'Enregistré sur cet appareil.',
          'account.schoolsHint' => 'Vos établissements, l’emploi du temps et le cahier de textes.',
          'account.signInToServer' => 'Se connecter à ce serveur',
          'account.signOut' => 'Se déconnecter',
          'account.syncNow' => 'Synchroniser maintenant',
          'account.syncedNotebook' => 'Carnet synchronisé',
          'account.synchronisation' => 'Synchronisation',
          'account.synchronising' => 'Synchronisation…',
          'account.twoVersionsOf' => ({required Object title}) => 'Deux versions de « ${title} »',
          'agenda.afternoon' => 'Après-midi',
          'agenda.allGroups' => 'Toutes les classes',
          'agenda.allSchools' => 'Tous les établissements',
          'agenda.dayAgenda' => 'Agenda du jour',
          'agenda.evening' => 'Soirée',
          'agenda.filters' => 'Filtres',
          'agenda.filtersSummary' => ({required Object summary}) => 'Filtres · ${summary}',
          'agenda.filtersTitle' => 'Filtres de l’agenda',
          'agenda.group' => 'Classe',
          'agenda.hiddenLesson' => 'Cours masqué',
          'agenda.filled' => 'Contenu saisi',
          'agenda.hideEmptyWeekends' => 'Masquer les jours de week-end libres toute l’année',
          'agenda.homeworkLabel' => 'Travail à faire   ',
          'agenda.options' => 'Options de l’agenda',
          'agenda.morning' => 'Matinée',
          'agenda.noEvent' => 'Aucun événement',
          'agenda.noEventSentence' => 'Aucun événement.',
          'agenda.noEventThisWeek' => 'Aucun événement cette semaine.',
          'agenda.noGroup' => 'Aucune classe',
          'agenda.printedTask' => 'Tâche',
          'agenda.preparationPeriod' => 'Période de préparation',
          'agenda.tomorrow' => 'Demain',
          'agenda.thisWeek' => 'Cette semaine',
          'agenda.displayedWeek' => 'Semaine affichée',
          'agenda.nothingToPrepare' => 'Rien à préparer pour cette période.',
          'agenda.allPrepared' => 'Tout est prêt pour cette période.',
          'agenda.completedTasks' => ({required Object count}) => 'Tâches terminées (${count})',
          'agenda.showAgenda' => 'Voir l’agenda',
          'agenda.weekAgenda' => 'Agenda de la semaine',
          'agenda.weekTimetable' => 'Emploi du temps de la semaine',
          'appearance.dark' => 'Sombre',
          'appearance.hint' => 'Auto suit le réglage clair ou sombre du téléphone.',
          'appearance.light' => 'Clair',
          'appearance.system' => 'Auto',
          'appearance.title' => 'Apparence',
          'backup.chooseBackup' => 'Choisir une sauvegarde',
          'backup.damagedAttachment' => 'Une pièce jointe de la sauvegarde est incomplète ou endommagée.',
          'backup.description' => 'Emportez les fiches et fichiers joints de ce téléphone dans une sauvegarde compatible avec le carnet web. Les documents hébergés uniquement par PRONOTE restent accessibles via l’établissement relié.',
          'backup.inconsistentAttachments' => 'La liste des pièces jointes est incohérente.',
          'backup.invalidEntry' => 'La sauvegarde contient une fiche invalide.',
          'backup.missingAttachment' => 'Une pièce jointe est absente ou illisible.',
          'backup.preparingBackup' => 'Préparation de la sauvegarde…',
          'backup.readingBackup' => 'Lecture de la sauvegarde…',
          'backup.restore' => 'Restaurer',
          'backup.restoreSummary' => ({
            required Object itemsCount,
            required Object filesCount,
          }) => '${itemsCount} fiche(s) et ${filesCount} fichier(s). Les fiches manquantes ou supprimées seront restaurées. Les fiches présentes garderont leur contenu actuel.',
          'backup.restoreTitle' => 'Restaurer dans ce carnet ?',
          'backup.restored' => ({required Object count, required Object countCount}) => 'Fiches restaurées : ${count}. Déjà présentes : ${countCount}.',
          'backup.restoredErased' => ({required Object count}) => 'Non restaurées car effacées à la fin de l’année scolaire : ${count}.',
          'backup.save' => 'Sauvegarder',
          'backup.title' => 'Sauvegarde du carnet',
          'backup.unsupportedFormat' => 'Ce format de sauvegarde Café Latte n’est pas pris en charge.',
          'board.background' => 'Fond de l’écran',
          'board.backgroundFit' => 'Ajustement du fond',
          'board.fillScreen' => 'Remplir l’écran',
          'board.entireImage' => 'Afficher l’image entière',
          'board.bing' => 'Photo Bing',
          'board.chalk' => 'Tableau vert',
          'board.clock' => 'Horloge numérique',
          'board.analog' => 'Horloge analogique',
          'board.analogHint' => 'Affiche l’heure sur un cadran à aiguilles.',
          'board.showModuleTitles' => 'Afficher les titres des modules',
          'board.cardOpacity' => 'Opacité des cartes',
          'board.snap' => 'Aligner sur les repères',
          'board.cleveland' => 'Œuvre de Cleveland',
          'board.clockHint' => 'Affiche l’heure et la date du jour.',
          'board.showSeconds' => 'Afficher les secondes',
          'board.columnCount' => ({required Object count}) => '${count} colonnes',
          'board.columns' => 'Colonnes',
          'board.confirm' => 'Valider',
          'board.countdown' => 'Compte à rebours',
          'board.countdownDate' => 'Date',
          'board.countdownEvent' => 'Événement',
          'board.countdownEventHint' => 'le contrôle de géométrie',
          'board.dayTotal' => ({required Object count}) => 'J-${count}',
          'board.daysBefore' => ({required Object event}) => 'jours avant ${event}',
          'board.daysLeft' => 'jours restants',
          'board.deleteBoard' => 'Supprimer l’écran',
          'board.deleted' => ({required Object title}) => 'Écran « ${title} » supprimé.',
          'board.discussion' => 'Discussion',
          'board.draw' => 'Tirage au sort',
          'board.drawAction' => 'Tirer au sort',
          'board.drawEmpty' => 'Liste vide',
          'board.drawProgress' => ({required Object drawn, required Object total}) => '${drawn} sur ${total}',
          'board.drawReady' => 'À qui le tour ?',
          'board.emptyHint' => 'Ajoutez un premier module à projeter.',
          'board.familyClass' => 'Vie de classe',
          'board.familyContent' => 'Contenu',
          'board.familyTime' => 'Temps',
          'board.formGroups' => 'Former les groupes',
          'board.free' => 'Placement libre',
          'board.freeHint' => 'Utilisez les poignées pour déplacer et redimensionner les modules.',
          'board.grid' => 'Grille',
          'board.groupBy' => 'Former',
          'board.groupByCount' => 'un nombre de groupes',
          'board.groupBySize' => 'des groupes de',
          'board.groupCount' => 'Nombre de groupes',
          'board.groupName' => ({required Object number}) => 'Groupe ${number}',
          'board.groupSize' => 'Élèves par groupe',
          'board.groupTotal' => ({required Object count}) => '${count} groupes',
          'board.groupValueRange' => 'Entre 2 et 30',
          'board.groups' => 'Groupes',
          'board.groupsRoster' => 'Liste des élèves · un nom par ligne',
          'board.instruction' => 'Consigne',
          'board.instructionRequired' => 'Saisissez une consigne',
          'board.instructionText' => 'Texte de la consigne',
          'board.lesson' => 'Prochaine séance',
          'board.lessonHint' => 'Affiche la séance en cours, ou la suivante de la journée, avec son contenu et le travail à faire.',
          'board.lessonNext' => 'Ensuite',
          'board.lessonNow' => 'En cours',
          'board.met' => 'Œuvre du Met',
          'board.artCredit' => ({required Object museum, required Object title, required Object artist}) => '${museum} · ${title} · ${artist}',
          'board.module' => 'Module',
          'board.modules' => 'Modules à projeter',
          'board.move' => 'Déplacer le module',
          'board.moveUp' => 'Déplacer vers le haut',
          'board.name' => 'Nom de l’écran',
          'board.nameRequired' => 'Donnez un nom à cet écran.',
          'board.nasa' => 'Image de la NASA',
          'board.nasaCredit' => ({required Object innerText}) => 'NASA · ${innerText}',
          'board.newGroups' => 'Nouveaux groupes',
          'board.newRow' => 'Commencer une nouvelle ligne',
          'board.nextStep' => 'Étape suivante',
          'board.noLesson' => 'Aucune autre séance aujourd’hui.',
          'board.noLessonShort' => 'Aucune séance',
          'board.noSteps' => 'Aucune étape',
          'board.oneColumn' => '1 colonne',
          'board.oneDayBefore' => ({required Object event}) => 'jour avant ${event}',
          'board.oneDayLeft' => 'jour restant',
          'board.past' => 'Passé',
          'board.pause' => 'Pause',
          'board.photoFallback' => 'Photo indisponible · Fond uni',
          'board.photoUnavailable' => 'Photo indisponible',
          'board.placement' => 'Placement des modules',
          'board.previousStep' => 'Étape précédente',
          'board.project' => 'Projeter',
          'board.qr' => 'QR code',
          'board.qrAddress' => 'Adresse',
          'board.qrCaption' => 'Légende · facultative',
          'board.qrInvalid' => 'Saisissez une adresse qui commence par https://',
          'board.qrLink' => 'Lien du carnet',
          'board.qrOther' => 'Autre adresse',
          'board.removeModule' => 'Retirer le module',
          'board.resize' => 'Redimensionner le module',
          'board.restartRound' => 'Nouveau tour',
          'board.roster' => 'Liste de tirage · une entrée par ligne',
          'board.rosterCount' => ({required Object count}) => '${count} noms dans la liste',
          'board.rosterOne' => '1 nom dans la liste',
          'board.roundDone' => 'Tour terminé',
          'board.settings' => 'Réglages de l’écran',
          'board.silent' => 'Silence',
          'board.slate' => 'Ardoise bleue',
          'board.start' => 'Démarrer',
          'board.stepDone' => 'Terminée',
          'board.stepProgress' => ({required Object current, required Object total}) => 'Étape ${current} sur ${total}',
          'board.steps' => 'Étapes',
          'board.stepsText' => 'Étapes · une par ligne',
          'board.stopwatch' => 'Chronomètre',
          'board.stopwatchHint' => 'Mesure la durée d’une activité. Démarrez-le pendant la projection.',
          'board.timer' => 'Minuteur',
          'board.timerMinutes' => 'Minutes',
          'board.timerSeconds' => 'Secondes',
          'board.timerAdd' => ({required Object amount}) => 'Ajouter ${amount}',
          'board.timerRemove' => ({required Object amount}) => 'Retirer ${amount}',
          'board.timerRemaining' => 'Temps restant',
          'board.timerHourStep' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: '${n} heure',
            other: '${n} heures',
          ),
          'board.timerMinuteStep' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: '${n} minute',
            other: '${n} minutes',
          ),
          'board.timerSecondStep' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: '${n} seconde',
            other: '${n} secondes',
          ),
          'board.timerRange' => 'Choisissez une durée entre 1 seconde et 4 heures, avec 0 à 59 secondes.',
          'board.today' => 'Aujourd’hui',
          'board.voice' => 'Niveau de voix',
          'board.whisper' => 'Chuchotement',
          'board.width' => 'Largeur du module',
          'bookmarks.address' => 'Adresse du site',
          'bookmarks.addressRequired' => 'Indiquez une adresse HTTP ou HTTPS sans identifiants.',
          'bookmarks.delete' => ({required Object title}) => 'Supprimer ${title}',
          'bookmarks.deleted' => ({required Object title}) => 'Lien « ${title} » supprimé.',
          'bookmarks.edit' => ({required Object title}) => 'Modifier ${title}',
          'bookmarks.editLink' => 'Modifier le lien',
          'bookmarks.empty' => 'Aucun lien',
          'bookmarks.emptyHint' => 'Ajoutez un dossier, une ressource ou le site de votre établissement.',
          'bookmarks.name' => 'Nom du lien',
          'bookmarks.nameRequired' => 'Indiquez un nom.',
          'bookmarks.openFailed' => 'Impossible d’ouvrir ce lien.',
          'bookmarks.schoolPortal' => 'Portail de mon établissement',
          'common.addLink' => 'Ajouter un lien',
          'common.agenda' => 'Agenda',
          'common.agendaView' => 'Vue de l’agenda',
          'common.appName' => 'Café Latte',
          'common.back' => 'Retour',
          'common.board' => 'Écran',
          'common.cancel' => 'Annuler',
          'common.classBoard' => 'Écran de classe',
          'common.contentNumber' => ({required Object index}) => 'Contenu ${index}',
          'common.day' => 'Jour',
          'common.done' => 'Terminé',
          'common.goToDate' => 'Aller à une date',
          'common.homework' => 'Travail à faire',
          'common.invalidUrl' => 'Adresse web invalide.',
          'common.journal' => 'Cahier de textes',
          'common.lesson' => 'Séance',
          'common.lessonContent' => 'Contenu de la séance',
          'common.lessons' => 'Cours',
          'common.memo' => 'Pense-bête',
          'common.myAccount' => 'Mon compte',
          'common.newBoard' => 'Nouvel écran',
          'common.notProvided' => 'Non renseigné',
          'common.notebookChanged' => 'Le carnet ouvert a changé.',
          'common.notes' => 'Notes',
          'common.open' => 'Ouvrir',
          'common.openPronote' => 'Ouvrir PRONOTE',
          'common.pronoteReconnect' => 'Connexion PRONOTE à renouveler',
          'common.reconnected' => 'Connexion rétablie.',
          'common.renewConnection' => 'Renouveler la connexion',
          'common.reset' => 'Réinitialiser',
          'common.retry' => 'Réessayer',
          'common.save' => 'Enregistrer',
          'common.scanQr' => 'Scanner le QR',
          'common.school' => 'Établissement',
          'common.search' => 'Rechercher',
          'common.today' => 'Aujourd’hui',
          'common.undo' => 'Annuler',
          'common.unreachable' => 'Impossible de joindre le serveur. Vérifiez l’adresse et la connexion.',
          'common.week' => 'Semaine',
          'core.diagnosticsDisabled' => 'Les rapports d’erreur Sentry sont désactivés dans cette version mobile.',
          'core.diagnosticsEnabled' => ({
            required Object host,
          }) => 'En cas d’erreur, cette version mobile envoie un rapport technique à ${host}, y compris en mode local. Le contenu du carnet et les identifiants en sont exclus.',
          'courses.title' => 'Mes séances',
          'courses.newCourse' => 'Nouvelle séance',
          'courses.editCourse' => 'Fiche de séance',
          'courses.courseTitle' => 'Intitulé de la séance',
          'courses.shortTitle' => 'Séances',
          'courses.sessionLinks' => 'Séances de l’agenda',
          'courses.otherCourse' => 'Autre fiche associée',
          'courses.linkHint' => 'Cochez les séances qui utilisent cette fiche. Leur contenu reste modifiable dans l’agenda.',
          'courses.level' => 'Niveau',
          'courses.chapter' => 'Chapitre',
          'courses.levels' => 'Niveaux',
          'courses.chapters' => 'Chapitres',
          'courses.classes' => 'Classes',
          'courses.all' => 'Tous les niveaux',
          'courses.unclassified' => 'Non classé',
          'courses.noChapter' => 'Sans chapitre',
          'courses.organization' => 'Classement',
          'courses.fromAgenda' => 'Depuis l’agenda',
          'courses.chooseLesson' => 'Importer une séance',
          'courses.searchLessons' => 'Matière, classe ou date',
          'courses.linked' => 'Déjà reliée',
          'courses.useContent' => 'Ajouter le contenu de la fiche au cahier',
          'courses.link' => 'Fiche dans Mes séances',
          'courses.noLink' => 'Aucune fiche liée',
          'courses.archive' => 'Exporter les fiches avec leurs fichiers',
          'courses.importArchive' => 'Importer un export de séances',
          'courses.pdf' => 'Exporter la progression en PDF',
          'courses.progression' => 'Progression pédagogique',
          'courses.empty' => 'Aucune fiche dans ce classement.',
          'courses.emptyLibrary' => 'Aucune fiche de séance pour l’instant.',
          'courses.emptyHint' => 'Créez une fiche ou importez une séance de votre agenda.',
          'courses.emptyClasses' => 'Les classes de vos séances apparaîtront ici.',
          'courses.emptyLessons' => 'Aucune séance correspondante.',
          'courses.imported' => ({required Object count}) => '${count} élément(s) importé(s). Les éléments déjà présents ont été conservés.',
          'courses.importing' => 'Copie de la séance et de ses documents…',
          'courses.onlyLibrary' => 'Choisissez un export de Mes séances.',
          'courses.name' => 'Nom',
          'courses.newLevel' => 'Nouveau niveau',
          'courses.newChapter' => 'Nouveau chapitre',
          'courses.rename' => 'Renommer',
          'courses.duplicate' => 'Ce nom existe déjà.',
          'courses.inUse' => 'Réattribuez d’abord les éléments qui utilisent ce classement.',
          'courses.linkedCourse' => 'Déliez les séances associées depuis l’agenda avant de retirer cette fiche.',
          'courses.delete' => 'Supprimer',
          'courses.summer' => 'Pensez à sauvegarder votre année',
          'courses.summerHint' => ({required Object date}) => 'Le ${date}, les séances et tâches datées de l’année écoulée seront effacées. Vos fiches de séance et leurs documents seront conservés.',
          'courses.more' => 'Afficher la suite',
          'deviceCalendar.allTypes' => 'Tous les types',
          'deviceCalendar.apply' => 'Appliquer',
          'deviceCalendar.calendarFailed' => 'Le calendrier du téléphone n’a pas pu être mis à jour. Réessayez pour terminer la synchronisation.',
          'deviceCalendar.calendarMissing' => 'Le calendrier « Café Latte » est introuvable. Vérifiez les calendriers du téléphone, puis réessayez.',
          'deviceCalendar.calendarPermission' => 'Autorisez l’accès aux calendriers dans les réglages du téléphone, puis réessayez.',
          'deviceCalendar.chooseTypes' => 'Choisir les types',
          'deviceCalendar.councils' => 'Conseils de classe',
          'deviceCalendar.description' => 'Copiez les événements de ce carnet dans le calendrier « Café Latte » du téléphone. Modifiez-les depuis le carnet.',
          'deviceCalendar.disabled' => 'Désactivé',
          'deviceCalendar.events' => 'Événements',
          'deviceCalendar.reference' => ({required Object ref}) => 'Réf. Café Latte · ${ref}',
          'deviceCalendar.tasks' => 'Travaux à rendre',
          'deviceCalendar.title' => 'Calendrier du téléphone',
          'deviceCalendar.typesHint' => 'Décocher un type retire ses copies du calendrier. Le service associé au calendrier peut les synchroniser sur vos autres appareils.',
          'deviceCalendar.updating' => 'Mise à jour du calendrier…',
          'editor.journalNowLocked' => 'PRONOTE a verrouillé ce cahier pendant votre saisie. Vos modifications restent dans l’éditeur.',
          'editor.updatedWhileEditing' => 'La même partie de la séance a changé dans PRONOTE pendant votre saisie. Garder votre brouillon pour cette partie dans Café Latte ?',
          'editor.keepMyDraft' => 'Garder mon brouillon',
          'editor.addAssignment' => 'Ajouter un devoir',
          'editor.addContent' => 'Ajouter un contenu',
          'editor.addDue' => 'Ajouter une échéance',
          'editor.addTask' => 'Ajouter une tâche',
          'editor.addThisTask' => 'Ajouter la tâche',
          'editor.addedEvents' => ({required Object count}) => '${count} événements ajoutés à l’agenda.',
          'editor.addedLessons' => ({required Object count}) => '${count} cours ajoutés à l’agenda.',
          'editor.assignmentText' => 'Consigne du devoir',
          'editor.attachFile' => 'Joindre un fichier',
          'editor.bold' => 'Gras',
          'editor.bulletList' => 'Liste à puces',
          'editor.choose' => 'Choisir',
          'editor.chooseDue' => 'Choisir une échéance',
          'editor.chooseType' => 'Choisir un type',
          'editor.combinedTypesOmitted' => 'Le texte groupé a été copié sans type, car PRONOTE lui en associe plusieurs.',
          'editor.contentCopied' => 'Contenu copié. Vous pouvez le coller dans un autre événement.',
          'editor.contentCopiedWithoutDocuments' => 'Contenu copié. Certains documents PRONOTE n’ont pas pu être identifiés et ont été omis.',
          'editor.contentPasted' => 'Contenu ajouté au brouillon.',
          'editor.contentReplaced' => 'Contenu remplacé dans le brouillon.',
          'editor.contentTextNumber' => ({required Object index}) => 'Texte du contenu ${index}',
          'editor.contentTitle' => 'Titre du contenu',
          'editor.contentTitleNumber' => ({required Object index}) => 'Titre du contenu ${index}',
          'editor.contentType' => 'Type de contenu',
          'editor.contentTypeNumber' => ({required Object index}) => 'Type du contenu ${index}',
          'editor.contentTypeTitled' => ({required Object index, required Object title}) => 'Type du contenu ${index} · ${title}',
          'editor.copy' => 'Copie',
          'editor.copyAction' => 'Copier',
          'editor.copyFailed' => 'La copie dans le presse-papiers a échoué.',
          'editor.copyFirst' => 'Copiez d’abord le contenu d’un événement.',
          'editor.customDelay' => 'Délai personnalisé…',
          'editor.customReminder' => 'Rappel personnalisé',
          'editor.date' => 'Date',
          'editor.days' => 'Jours',
          'editor.delete' => 'Supprimer',
          'editor.deleted' => 'Fiche supprimée.',
          'editor.documentName' => 'Nom du document',
          'editor.documentNameRequired' => 'Donnez un nom au document.',
          'editor.documentNotSent' => 'PRONOTE n’a pas transmis ce document.',
          'editor.documentUnavailable' => 'Ce document est indisponible sur cet appareil.',
          'editor.documents' => 'Documents et liens',
          'editor.download' => 'Télécharger',
          'editor.due' => 'Échéance',
          'editor.dueAndReminder' => 'Échéance et rappel',
          'editor.dueOn' => ({required Object due}) => 'Pour le ${due}',
          'editor.duplicate' => 'Dupliquer',
          'editor.emptyCopy' => 'Aucun contenu à copier.',
          'editor.emptyFile' => 'Le fichier est vide.',
          'editor.end' => 'Fin',
          'editor.endBeforeStart' => 'La fin doit suivre le début.',
          'editor.file' => 'Fichier',
          'editor.fileTooLarge' => 'Choisissez un fichier de 8 Mo maximum.',
          'editor.firstDateEvent' => 'Choisissez une date après le premier événement.',
          'editor.firstDateLesson' => 'Choisissez une date après le premier cours.',
          'editor.group' => 'Classe ou groupe',
          'editor.groupHint' => 'Ex. 5e B',
          'editor.heading' => 'Intertitre',
          'editor.hideLesson' => 'Masquer ce cours de l’agenda',
          'editor.hideLessonHint' => 'Il reste dans le carnet et se réaffiche depuis l’agenda.',
          'editor.hideLessonType' => ({required Object title}) => 'Masquer tous les cours « ${title} »',
          'editor.hideLessonTypeHint' => 'Règle immédiate pour les séances actuelles et futures du même établissement, ou sans établissement pour un cours local.',
          'editor.hideLessonTypeSchool' => ({required Object school}) => 'Règle immédiate pour les séances actuelles et futures de ${school}.',
          'editor.holidayClash' => ({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: 'Attention, ${n} tombe pendant les vacances : ${names}. ',
            other: 'Attention, ${n} tombent pendant les vacances : ${names}. ',
          ),
          'editor.holidayZoneHint' => 'Indiquez votre zone pour sauter les semaines de vacances scolaires. ',
          'editor.holidays' => 'Vacances scolaires',
          'editor.holidaysUnavailable' => 'Le calendrier des vacances est indisponible. Vérifiez les semaines de vacances après l’ajout. ',
          'editor.homeworkDocuments' => 'Documents du devoir',
          'editor.hours' => 'Heures',
          'editor.ignoreHolidays' => 'Ne pas en tenir compte',
          'editor.italic' => 'Italique',
          'editor.journalUnavailable' => 'Saisie indisponible dans PRONOTE',
          'editor.journalUnavailableHint' => 'Vous pouvez modifier votre pense-bête et votre rappel.',
          'editor.lessonPlaceholder' => 'Déroulé, notions, exercices…',
          'editor.lessonTitle' => 'Titre de la séance',
          'editor.libraryAll' => 'Tous les résultats',
          'editor.libraryAttached' => 'Déjà joint',
          'editor.libraryClass' => 'Même classe ou groupe',
          'editor.libraryConfirm' => 'Confirmation de PRONOTE',
          'editor.libraryConfirmDelete' => 'Confirmer la suppression',
          'editor.libraryCount' => ({required Object shown, required Object total}) => '${shown} sur ${total}',
          'editor.libraryDelete' => 'Supprimer',
          'editor.libraryDeleteImpact' => ({
            required Object name,
          }) => 'La ressource « ${name} » sera supprimée de PRONOTE. Les séances et les devoirs qui utilisent cette ressource peuvent perdre leur pièce jointe.',
          'editor.libraryDeleteTitle' => 'Supprimer de la bibliothèque ?',
          'editor.libraryEmpty' => 'Aucun résultat pour cette recherche.',
          'editor.libraryFiles' => 'Choisir sur mon appareil',
          'editor.libraryJoin' => ({required Object count}) => 'Joindre la sélection (${count})',
          'editor.libraryLast' => ({required Object count}) => 'Les ${count} derniers',
          'editor.libraryLink' => 'Saisir une adresse web',
          'editor.libraryManage' => 'Gérer la ressource',
          'editor.libraryManageNamed' => ({required Object name}) => 'Gérer ${name}',
          'editor.libraryMultiple' => 'Sélection multiple',
          'editor.libraryName' => 'Nom dans PRONOTE',
          'editor.libraryProgressions' => 'Inclure les progressions',
          'editor.libraryRemove' => 'Supprimer de la bibliothèque',
          'editor.libraryRename' => 'Renommer',
          'editor.libraryRenameImpact' => 'Le nom est partagé par les séances et les devoirs qui utilisent cette ressource.',
          'editor.librarySameSchool' => 'Collez ces documents PRONOTE dans une séance du même établissement.',
          'editor.librarySince' => 'Utilisés depuis le',
          'editor.librarySubject' => 'Même matière',
          'editor.libraryTitle' => 'Ma bibliothèque PRONOTE',
          'editor.libraryUnavailable' => 'Ressources indisponibles',
          'editor.libraryWarningChanged' => 'Les conditions de suppression ont changé. Vérifiez à nouveau la ressource.',
          'editor.link' => 'Lien',
          'editor.linkAddress' => 'Adresse du lien',
          'editor.minutes' => 'Minutes',
          'editor.newEntry' => 'Nouvelle fiche',
          'editor.noAssignment' => 'Aucun devoir.',
          'editor.noDocument' => 'Aucun document.',
          'editor.noHolidayClash' => 'Aucune séance ne tombe pendant les vacances. ',
          'editor.noLessonContent' => 'Aucun contenu de séance saisi.',
          'editor.noReminder' => 'Aucun rappel',
          'editor.numberedList' => 'Liste numérotée',
          'editor.onlyPronoteDocuments' => 'Aucun document réutilisable dans la bibliothèque PRONOTE.',
          'editor.openFailed' => 'Ouverture impossible.',
          'editor.openInTeacherSpace' => 'Ouvrez la séance dans votre espace professeur.',
          'editor.openLink' => 'Ouvrir le lien',
          'editor.openingDocument' => 'Ouverture du document…',
          'editor.pasteAction' => 'Coller',
          'editor.pasteAppend' => 'Coller à la suite',
          'editor.pasteContent' => 'Coller le contenu',
          'editor.pasteFrom' => ({required Object source}) => 'Ajouter le contenu de « ${source} » à la suite',
          'editor.pasteOptions' => 'Options de collage',
          'editor.pasteReplace' => 'Coller et remplacer',
          'editor.plannedCategory' => ({required Object single}) => 'Vous aviez préparé le type « ${single} ». Choisissez le contenu auquel il s’applique.',
          'editor.practicalWork' => 'Travaux pratiques',
          'editor.previousLesson' => ({required Object start}) => 'Séance précédente · ${start}',
          'editor.pronoteDocument' => 'Document PRONOTE',
          'editor.pronoteHost' => ({required Object host}) => 'PRONOTE · ${host}',
          'editor.pronoteReadOnly' => 'Emploi du temps PRONOTE · Lecture seule',
          'editor.pronoteReconnectDocument' => 'Reconnectez votre Espace Professeurs pour ouvrir ce document.',
          'editor.pronoteReconnectJournal' => 'Reconnectez votre Espace Professeurs pour accéder au cahier de textes.',
          'editor.publishHint' => 'Publiez la séance pour que vos élèves voient son contenu et le travail à faire.',
          'editor.publishTitle' => 'Cahier de textes PRONOTE',
          'editor.readingHolidays' => 'Lecture du calendrier des vacances… ',
          'editor.reconnectedDocument' => 'Connexion rétablie. Vous pouvez ouvrir le document.',
          'editor.reminder' => 'Rappel',
          'editor.reminderAtStart' => 'À l’heure prévue',
          'editor.reminderDayBefore' => 'La veille',
          'editor.reminderDays' => ({required Object n}) => '${n} jours avant',
          'editor.reminderDelay' => 'Délai avant l’événement',
          'editor.reminderHours' => ({required Object n}) => '${n} h avant',
          'editor.reminderMinutes' => ({required Object n}) => '${n} min avant',
          'editor.reminderRange' => 'Choisissez un délai entre 1 minute et 30 jours.',
          'editor.reminderThreeDays' => '3 jours avant',
          'editor.removeAssignment' => 'Retirer le devoir',
          'editor.removeContent' => 'Retirer ce contenu',
          'editor.removeDocument' => 'Retirer le document',
          'editor.removeTask' => 'Enlever la tâche',
          'editor.repeat' => 'Répétition',
          'editor.repeatContentHint' => 'Le contenu reste propre à chaque séance.',
          'editor.repeatEvents' => ({required Object count, required Object date}) => '${count} événements, jusqu’au ${date}. ',
          'editor.repeatEveryOtherWeek' => 'Une semaine sur deux',
          'editor.repeatLessons' => ({required Object count, required Object date}) => '${count} cours, jusqu’au ${date}. ',
          'editor.repeatOnce' => 'Une seule fois',
          'editor.repeatUntil' => 'Jusqu’au',
          'editor.repeatWeekly' => 'Chaque semaine',
          'editor.replaceWithFile' => 'Remplacer par un fichier',
          'editor.replaceWithLink' => 'Remplacer par un lien',
          'editor.room' => 'Salle',
          'editor.roomHint' => 'Ex. B12',
          'editor.saveAndPublish' => 'Enregistrer et publier dans PRONOTE',
          'editor.savedWithoutNotifications' => 'Fiche enregistrée. Autorisez les notifications dans les réglages du téléphone.',
          'editor.scheduleDetails' => 'Horaires, classe et rappel',
          'editor.skipHoliday' => 'Ne pas créer celui qui tombe pendant les vacances',
          'editor.skipHolidays' => ({required Object clashCount}) => 'Ne pas créer les ${clashCount} qui tombent pendant les vacances',
          'editor.skippedWeeks' => ({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: '${n} semaine de vacances est sautée : ${names}. ',
            other: '${n} semaines de vacances sont sautées : ${names}. ',
          ),
          'editor.start' => 'Début',
          'editor.strike' => 'Barré',
          'editor.taskChoice' => 'Tâche',
          'editor.test' => 'Devoir sur table',
          'editor.time' => 'Heure',
          'editor.title' => 'Titre',
          'editor.titleHint' => 'Ex. Mathématiques',
          'editor.titleRequired' => 'Donnez un titre à la fiche.',
          'editor.toPrepare' => 'À préparer',
          'editor.tooManyDocuments' => 'Vous pouvez joindre jusqu’à 100 documents et liens par contenu ou devoir.',
          'editor.tutorial' => 'Travaux dirigés',
          'editor.type' => 'Type',
          'editor.underline' => 'Souligné',
          'editor.unit' => 'Unité',
          'editor.viewInPronote' => 'Voir dans PRONOTE',
          'holidays.unavailable' => 'Le calendrier des vacances scolaires est momentanément indisponible.',
          _ => null,
        } ??
        switch (path) {
          'holidays.calendar' => 'Calendrier scolaire',
          'holidays.chooseZone' => 'Choisir ma zone de vacances',
          'holidays.vacations' => 'Vacances scolaires',
          'holidays.publicDays' => 'Jours fériés',
          'holidays.dayLabel' => ({required Object name}) => 'Jour férié · ${name}',
          'holidays.off' => 'Ne pas afficher',
          'holidays.automatic' => ({required Object territory}) => 'Automatique · ${territory}',
          'holidays.publicUnavailable' => 'Le calendrier des jours fériés est momentanément indisponible.',
          'home.add' => 'Ajouter',
          'home.categoryRead' => 'Type relevé lors de la dernière lecture de PRONOTE.',
          'home.categoryUnread' => 'Le type de contenu n’a pas pu être relu dans PRONOTE.',
          'home.conflicts' => ({required Object notes}) => '${notes} fiches sont à comparer.',
          'home.emptyBoards' => 'Votre premier écran',
          'home.emptyBoardsHint' => 'Composez un écran avec une consigne, une horloge ou un minuteur.',
          'home.emptyDay' => 'La journée est libre',
          'home.emptyDayHint' => 'Ajoutez un cours ou un événement à votre agenda.',
          'home.emptyFilteredHint' => 'Choisissez une autre date ou une autre classe.',
          'home.emptyGroup' => 'Aucune séance pour cette classe',
          'home.emptyHistory' => 'Aucune séance dans l’historique',
          'home.emptyNotes' => 'Une page libre',
          'home.emptyNotesHint' => 'Notez ce qu’il faudra préparer ou rendre.',
          'home.eventCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: '${n} événement',
            other: '${n} événements',
          ),
          'home.exportPdf' => 'Exporter en PDF',
          'home.hideHidden' => 'Cacher les cours masqués',
          'home.history' => 'Historique',
          'home.lessonCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('fr'))(
            n,
            one: '${n} séance',
            other: '${n} séances',
          ),
          'home.lessonsOn' => ({required Object day}) => 'Séances au ${day}',
          'home.links' => 'Liens',
          'home.markDone' => 'Marquer comme terminée',
          'home.markTodo' => 'Marquer comme à faire',
          'home.myLinks' => 'Mes liens',
          'home.nextWeek' => 'Semaine suivante',
          'home.oneConflict' => 'Une fiche est à comparer.',
          'home.openingLesson' => 'Ouverture du cours…',
          'home.pdfFailed' => 'Le PDF n’a pas pu être enregistré.',
          'home.preparingPdf' => 'Préparation du PDF…',
          'home.previousWeek' => 'Semaine précédente',
          'home.pronoteRateLimited' => 'PRONOTE limite temporairement les connexions. Rouvrez la séance dans quelques minutes pour actualiser son type.',
          'home.reminderMissing' => 'Cette fiche ne figure plus dans votre agenda.',
          'home.reminderOtherNotebook' => 'Ce rappel appartient à un autre carnet.',
          'home.showHidden' => 'Afficher les cours masqués',
          'home.sync' => 'Synchroniser',
          'home.tasks' => 'Tâches',
          'home.weekOf' => ({required Object monday}) => 'Semaine du ${monday}',
          'journal.compareMany' => ({required Object count}) => 'Comparer ${count} séances avec PRONOTE',
          'journal.compareOne' => 'Comparer une séance avec PRONOTE',
          'journal.hint' => 'Choisissez la version à conserver des deux côtés.',
          'journal.keepCafeLatte' => 'Conserver Café Latte',
          'journal.keepPronote' => 'Conserver PRONOTE',
          'journal.title' => 'Versions de la séance',
          'journal.upToDate' => 'Toutes les séances sont à jour.',
          'journal.valueLine' => ({required Object label, required Object value}) => '${label} · ${value}',
          'notebook.attachmentUnavailable' => 'Une pièce jointe est indisponible sur cet appareil.',
          'notebook.cancelled' => 'Cours annulé',
          'notebook.changedElsewhere' => 'Cette fiche a été modifiée sur un autre appareil.',
          'notebook.entryChanged' => 'Cette fiche a changé. Rouvrez-la avant d’enregistrer.',
          'notebook.entryChangedCompare' => 'La fiche a changé. Consultez les deux versions à nouveau.',
          'notebook.entryTooLarge' => 'La fiche dépasse la taille disponible.',
          'notebook.event' => 'Événement',
          'notebook.fieldTooLong' => 'Un champ dépasse 32 000 caractères.',
          'notebook.incompleteTransfer' => 'Le transfert du fichier est incomplet.',
          'notebook.invalidOrigin' => 'Indiquez l’adresse HTTP ou HTTPS de votre serveur, sans chemin.',
          'notebook.itemUnavailable' => 'Cet élément n’est plus disponible.',
          'notebook.lessonChanged' => 'La séance a changé. Comparez les nouvelles versions.',
          'notebook.localFailed' => 'Le carnet local n’a pas pu être ouvert.',
          'notebook.note' => 'Note',
          'notebook.planned' => ({required Object draft}) => 'Prévu · ${draft}',
          'notebook.pronoteUnavailable' => 'Agenda synchronisé avec Café Latte. PRONOTE est indisponible, réessayez plus tard.',
          'notebook.rejectedEntries' => ({required Object rejected}) => 'Le serveur a refusé ces fiches : ${rejected}. Elles restent sur le téléphone.',
          'notebook.reminderPermission' => 'Vérifiez les autorisations de rappel dans les réglages du téléphone.',
          'notebook.serverStatus' => ({required Object statusCode}) => 'Le serveur a répondu avec le code ${statusCode}.',
          'notebook.serverUnreachable' => 'Le serveur du carnet est momentanément injoignable. Réessayez dans un instant.',
          'notebook.sessionExpired' => 'La session ou le code a expiré. Demandez un nouveau code.',
          'notebook.syncBeforeChoosing' => 'Synchronisez les modifications du téléphone avant de choisir une version PRONOTE.',
          'notebook.syncUnavailable' => 'Synchronisation indisponible. Vos modifications restent sur cet appareil.',
          'notebook.task' => 'Travail à rendre',
          'notebook.titleTooLong' => 'Le titre est limité à 300 caractères.',
          'notebook.toCheck' => 'À vérifier',
          'notebook.tooManyAttempts' => 'Trop de tentatives. Patientez avant de réessayer.',
          'notebook.tooManyTasks' => 'Une séance peut contenir 300 tâches au maximum.',
          'notebook.unknownPronoteState' => 'État de PRONOTE inconnu.',
          'notebook.unreadableResponse' => 'La réponse du serveur est illisible. Réessayez dans un instant.',
          'reminders.channelDescription' => 'Rappels du calendrier',
          'reminders.channelName' => 'Agenda',
          'school.accountChanged' => 'Le compte ouvert a changé.',
          'school.accountLinked' => 'Compte professeur lié',
          'school.addSchool' => 'Ajouter un établissement…',
          'school.alreadyPublished' => 'La séance est déjà à jour dans PRONOTE.',
          'school.bothChanged' => 'Modifié dans PRONOTE et dans Café Latte',
          'school.cameraPermission' => 'Autorisez la caméra ou importez une image du QR.',
          'school.categoryNotConfirmed' => 'PRONOTE n’a pas confirmé le type.',
          'school.checkPin' => 'Vérifier le PIN',
          'school.chooseQr' => 'Choisissez le QR d’ajout de compte de votre Espace Professeurs.',
          'school.chooseRenewMode' => 'Choisissez un mode pour renouveler la connexion',
          'school.conflictHint' => 'La séance a été modifiée dans PRONOTE depuis votre dernière publication. Choisissez la version à garder.',
          'school.conflictInAccount' => 'Départagez les deux versions dans Paramètres → Synchronisation, puis publiez de nouveau.',
          'school.conflictTitle' => 'Deux versions différentes',
          'school.coursesChanged' => ({required Object changed}) => '${changed} cours ajouté(s) ou actualisé(s).',
          'school.credentialsRequired' => 'Indiquez vos identifiants PRONOTE.',
          'school.credentialsWarning' => 'Avec ce mode, votre identifiant et votre mot de passe transitent par le serveur Café Latte. Vérifiez que cet usage est autorisé avant de les saisir.',
          'school.declined' => 'Rien n’a été envoyé. Les autres brouillons du cahier PRONOTE n’ont pas été publiés.',
          'school.empty' => 'Vide',
          'school.entPortal' => 'Portail de l’établissement',
          'school.fieldUnavailable' => 'Indisponible dans PRONOTE',
          'school.frameQr' => 'Cadrez le QR d’ajout de compte PRONOTE.',
          'school.hideModes' => 'Masquer les modes',
          'school.imageTooLarge' => 'Choisissez une image de moins de 12 Mo.',
          'school.imageTooLargeShort' => 'Image trop volumineuse.',
          'school.import' => 'Importer',
          'school.imported' => 'Mis à jour depuis PRONOTE',
          'school.journalMissing' => 'PRONOTE n’a renvoyé aucun cahier pour cette séance. Votre préparation reste dans Café Latte.',
          'school.journalReadOnly' => 'Cahier en lecture seule',
          'school.journalReadOnlyHint' => 'La saisie du cahier est verrouillée dans PRONOTE pour ce créneau. Votre préparation reste dans Café Latte.',
          'school.keepMine' => 'Garder et publier ma version',
          'school.keepPronote' => 'Publier la version PRONOTE',
          'school.keptInCafeLatte' => 'Conservé dans Café Latte',
          'school.lessonPublished' => 'Séance publiée dans PRONOTE.',
          'school.linkHint' => 'La liaison est facultative. Le serveur Café Latte conserve un jeton chiffré pour publier vos séances dans le cahier de textes. Café Latte est indépendant d’Index Éducation, éditeur de PRONOTE.',
          'school.linkTeacherAccount' => 'Relier mon compte professeur',
          'school.linkTeacherAccountShort' => 'Relier le compte professeur',
          'school.linkToPublish' => 'Reliez votre compte professeur pour publier dans le cahier de cet établissement.',
          'school.linked' => ({required Object changed}) => 'Compte professeur relié. ${changed} cours ajouté(s) ou actualisé(s).',
          'school.mode' => 'Mode de connexion',
          'school.noReadableQr' => 'Aucun QR lisible dans cette image.',
          'school.notPublished' => 'Non publié',
          'school.nothingPublished' => 'Rien n’est encore publié pour cette séance',
          'school.openEnt' => 'Ouvrir mon ENT',
          'school.openTeacherPortal' => 'Ouvrir mon portail professeur',
          'school.password' => 'Mot de passe PRONOTE',
          'school.pin' => 'PIN de sécurité du compte PRONOTE',
          'school.pinRequired' => 'Indiquez votre PIN de sécurité.',
          'school.portal' => 'Code UAI ou adresse du portail PRONOTE',
          'school.portalFailed' => 'Impossible d’ouvrir le portail de votre établissement.',
          'school.publicationInterrupted' => 'Publication interrompue',
          'school.publicationNotConfirmed' => 'PRONOTE n’a pas confirmé la publication. Relisez la séance.',
          'school.publicationPartial' => 'Publication partielle. Consultez le détail des rubriques ci-dessus.',
          'school.publicationDate' => ({required Object publication}) => 'Date de publication dans PRONOTE : ${publication}.',
          'school.publishAll' => 'Tout publier',
          'school.publishAllDescription' => 'Ce cahier PRONOTE contient d’autres éléments en brouillon. Ils seront publiés en même temps que cette séance.',
          'school.publishAllTitle' => 'Publier aussi les autres brouillons ?',
          'school.publishToPronote' => 'Publier dans PRONOTE',
          'school.published' => 'Publié dans PRONOTE',
          'school.qrCode' => 'QR code',
          'school.qrCodeLabel' => 'Code temporaire du QR',
          'school.qrCodeRequired' => 'Indiquez les quatre chiffres choisis pour le QR.',
          'school.qrHelp' => 'Où trouver mon QR code ?',
          'school.qrHint' => 'Ouvrez votre Espace Professeurs PRONOTE, en passant par votre ENT si nécessaire. À côté de votre nom, ouvrez le QR d’ajout de compte mobile et choisissez un code à quatre chiffres. Revenez dans Café Latte, scannez le QR ou importez son image, puis saisissez ce code.',
          'school.qrRead' => ({required Object host}) => 'QR professeur lu · ${host}',
          'school.qrTooLarge' => 'QR trop volumineux.',
          'school.refreshCourses' => 'Rafraîchir la liste des cours',
          'school.schools' => 'Établissements PRONOTE',
          'school.stepChoice' => 'Enregistrement du choix…',
          'school.stepContent' => 'Envoi du contenu de la séance…',
          'school.stepHomework' => 'Envoi du travail à faire…',
          'school.stepRead' => 'Lecture de la séance dans PRONOTE…',
          'school.stepType' => 'Changement du type de contenu…',
          'school.syncBeforePublishing' => 'La séance doit être enregistrée sur le serveur Café Latte avant sa publication. Vérifiez votre connexion, puis réessayez.',
          'school.teacherConnection' => 'Connexion à PRONOTE',
          'school.teacherQrRequired' => 'Un QR de l’Espace Professeurs est requis.',
          'school.teacherSpace' => 'Espace Professeurs PRONOTE',
          'school.teacherUnavailable' => 'La connexion professeur est indisponible sur ce serveur.',
          'school.typesChanged' => ({required Object types}) => 'Type de contenu changé dans PRONOTE : ${types}.',
          'school.unknownType' => ({required Object type}) => 'Le type « ${type} » n’est pas proposé par cet établissement. Choisissez-en un autre dans la séance, puis publiez de nouveau.',
          'school.unlink' => 'Dissocier',
          'school.unlinkDescription' => 'Les cours resteront dans le carnet. Leur synchronisation sera interrompue.',
          'school.unlinkTitle' => 'Dissocier cet établissement ?',
          'school.unlinked' => 'Compte dissocié.',
          'school.upToDate' => 'Déjà à jour dans PRONOTE',
          'school.usePronote' => 'À modifier directement dans PRONOTE',
          'school.username' => 'Identifiant PRONOTE',
          'school.waitingForPronote' => 'Échange avec PRONOTE…',
          'search.hint' => 'Cherchez dans les cours, les événements, le pense-bête et vos liens. Les accents et les majuscules sont ignorés.',
          'search.noResult' => ({required Object text}) => 'Rien ne correspond à « ${text} ». Essayez un autre mot, une classe ou une salle.',
          'search.placeholder' => 'Un cours, une classe, un devoir, une note…',
          'settings.title' => 'Paramètres',
          'settings.calendars' => 'Agenda et calendriers',
          'settings.notebook' => 'Mon carnet',
          'signIn.advanced' => 'Paramètres avancés',
          'signIn.challenge' => 'Vérification anti-robot',
          'signIn.challengeUnavailable' => 'Impossible d’ouvrir la vérification de cette instance.',
          'signIn.checkEmails' => 'Consultez vos e-mails',
          'signIn.chooseStorage' => 'Où ranger vos fiches ?',
          'signIn.code' => 'Code temporaire',
          'signIn.codeHint' => 'Recevez un code de connexion à usage unique, sans mot de passe.',
          'signIn.codeRequired' => 'Saisissez les six chiffres du code.',
          'signIn.codeSent' => ({required Object text}) => 'Si l’adresse ${text} est autorisée sur ce serveur, vous y recevrez un code.',
          'signIn.email' => 'Adresse e-mail',
          'signIn.httpWarning' => 'En HTTP, votre code de connexion et les données du carnet circulent en clair. Utilisez un réseau de confiance.',
          'signIn.invalidEmail' => 'Indiquez une adresse e-mail valide.',
          'signIn.localFailed' => 'Impossible d’ouvrir le carnet local.',
          'signIn.offlineHint' => 'Gratuit, avec les fiches sur cet appareil uniquement.',
          'signIn.online' => 'Me connecter',
          'signIn.onlineHint' => 'Synchronisées avec le carnet web et vos autres appareils.',
          'signIn.openMyNotebook' => 'Ouvrir mon carnet',
          'signIn.privacy' => 'Politique de confidentialité',
          'signIn.privacyFailed' => 'Impossible d’ouvrir la politique de confidentialité.',
          'signIn.requestAnotherCode' => 'Demander un autre code',
          'signIn.requestCode' => 'Recevoir mon code',
          'signIn.resetServer' => 'Rétablir l’adresse par défaut',
          'signIn.serverAddress' => 'Adresse du serveur',
          'signIn.serverHint' => 'Adresse du carnet web à utiliser pour votre prochaine connexion.',
          'signIn.serverSetting' => 'Serveur du carnet',
          'signIn.signIn' => 'Se connecter',
          'signIn.title' => 'Connexion',
          'signIn.useOffline' => 'Utiliser hors ligne',
          'signIn.waiting' => 'Un instant…',
          'subscription.accountHint' => ({required Object authority, required Object email}) => 'Sur ${authority}, utilisez le compte ${email}.',
          'subscription.active' => 'Votre carnet synchronisé est actif.',
          'subscription.annual' => 'Annuel',
          'subscription.browserFailed' => 'Impossible d’ouvrir le carnet dans le navigateur.',
          'subscription.check' => 'Vérifier mon abonnement',
          'subscription.checking' => 'Vérification de l’abonnement…',
          'subscription.complimentary' => 'Accès offert par ce serveur.',
          'subscription.freeOnServer' => 'La synchronisation est gratuite sur ce serveur.',
          'subscription.inactive' => 'Aucun abonnement actif sur ce serveur.',
          'subscription.interval' => 'Périodicité de l’abonnement',
          'subscription.manage' => 'Gérer mon abonnement',
          'subscription.manageOnWeb' => 'Gérer mon abonnement sur le web',
          'subscription.managedOnWeb' => 'Cet abonnement se gère dans Mon compte sur le carnet web.',
          'subscription.monthly' => 'Mensuel',
          'subscription.noActiveSubscription' => 'Aucun abonnement actif retrouvé pour ce compte.',
          'subscription.pageFailed' => 'Impossible d’ouvrir cette page.',
          'subscription.paymentPending' => 'Votre paiement est en cours de confirmation.',
          'subscription.plansUnavailable' => 'Aucune formule n’est disponible pour le moment.',
          'subscription.privacy' => 'Confidentialité',
          'subscription.refresh' => 'Actualiser',
          'subscription.renewalHint' => 'Renouvellement automatique. Résiliation dans les réglages de votre boutique.',
          'subscription.restorePurchases' => 'Restaurer mes achats',
          'subscription.storeFailed' => 'Impossible d’ouvrir votre boutique.',
          'subscription.storeUnavailable' => 'La boutique est momentanément indisponible.',
          'subscription.subscribeAnnually' => ({required Object priceString}) => 'Souscrire · ${priceString} / an',
          'subscription.subscribeMonthly' => ({required Object priceString}) => 'Souscrire · ${priceString} / mois',
          'subscription.subscribeOnWeb' => 'Souscrire sur le web',
          'subscription.terms' => 'Conditions d’utilisation',
          'subscription.title' => 'Abonnement au carnet',
          _ => null,
        };
  }
}

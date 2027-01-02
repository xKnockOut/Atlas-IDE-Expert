/// <summary>Oberflächentexte des Features Benachrichtigungen auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des
/// Features nicht `Atlas.Plugin.Localization.Strings` ändert, die fast der ganze Kern verwendet; dort bleiben
/// gemeinsame Texte.</remarks>
unit Atlas.Plugin.Notifications.Strings;

interface

{$SCOPEDENUMS ON}

type
  TAtlasNotificationsTextId = (
    NotificationsUnread, NotificationsEmpty, NotificationsAllRead, NotificationsClear, NotificationsFilterAll,
    NotificationsMarkRead, NotificationsModeMenu, NotificationsSourceBuild, NotificationsSourceCheck,
    NotificationsSourceReload, NotificationsSourceServer, NotificationsSourceShortcutTips, NotificationsBuildErrors,
    NotificationsBuildWarnings, NotificationsBuildSucceeded, NotificationsBuildFailed, NotificationsBuildText,
    NotificationsCheckErrors, NotificationsCheckClean, NotificationsGoToError, NotificationsSourceBuildServer,
    NotificationsSourceOpenBuild, NotificationsSourceHidden, NotificationsBuildRejected,
    NotificationsBuildRejectedCodes, NotificationsGoToMessage, NotificationsBuildBaselined,
    NotificationsSourceIssues, NotificationsSourceRuleChecks, NotificationsSourceDebugFiles,
    NotificationsCompare, NotificationsReloaded, NotificationsReloadKept, NotificationsReloadKeptText,
    NotificationsReloadDeleted, NotificationsOpenMessages, NotificationsSourceNotes,
    NotificationsLongBuildDuration, NotificationsSourceBranchSession, NotificationsFilter, NotificationsFilterAny,
    NotificationsFilterUnread, NotificationsFilterRead, NotificationsEmptyUnread, NotificationsEmptyRead,
    NotificationsKeepDay, NotificationsKeepDays, NotificationsMarkReadLink, NotificationsReadMark,
    NotificationsJustNow, NotificationsMinutesAgo, NotificationsHoursAgo, NotificationsYesterday,
    NotificationsSourceChangesCheck, NotificationsSourceRename, NotificationsSourceFuse, NotificationsSourceMemory,
    NotificationsSourcePackages, NotificationsSourceEdition);

  TAtlasNotificationsStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasNotificationsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasNotificationsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasNotificationsTextId] of string = (
    ('%d ungelesen',
     'Keine Benachrichtigungen',
     'Alle als gelesen markieren',
     'Liste leeren',
     'Alle Quellen',
     'Als gelesen markieren',
     'Hinweise von „%s“',
     'Build fertig',
     'Prüfung im Hintergrund',
     'Dateien neu geladen',
     'Server',
     'Tastenkürzel-Tipps',
     'Build fertig: %d Fehler',
     'Build fertig: %d Warnungen',
     'Build fertig',
     'Build fehlgeschlagen',
     '%s: %d Fehler, %d Warnungen, %d Hinweise',
     'Prüfung: %d Fehler',
     'Prüfung: wieder fehlerfrei',
     'Zum Fehler',
     'Build-Server',
     'Bauen beim Öffnen',
     'Ausblenden am Element',
     'Build gilt als gescheitert (build.zeroHints)',
     'Build gilt als gescheitert: %s zählt als Fehler',
     'Zur Meldung',
     '(%d in der Basislinie)',
     'Issues',
     'Prüfregeln aus',
     'Vom Debugger geöffnete Dateien',
     'Vergleichen',
     'Dateien neu geladen: %d',
     'Eigene Änderungen behalten: %s',
     '%s wurde außerhalb geändert und hat ungespeicherte Änderungen; die IDE fragt nach.',
     'Datei gelöscht: %s',
     'Meldungen öffnen',
     'Notizen',
     'Dauer %s',
     'Sitzung je Branch',
     'Filter:',
     'Alle',
     'Ungelesen',
     'Gelesen',
     'Keine ungelesenen Meldungen.',
     'Keine gelesenen Meldungen.',
     'Aufbewahren: 1 Tag',
     'Aufbewahren: %d Tage',
     'Als gelesen',
     'gelesen',
     'gerade eben',
     'vor %d Min.',
     'vor %d Std.',
     'gestern, %s',
     'Änderungen vor dem Commit',
     'Umbenennen und Code-Aktionen',
     'Absturzsicherung',
     'GDI- und USER-Objekte',
     'Atlas-Packages',
     'Delphi-Edition'),
    ('%d unread',
     'No notifications',
     'Mark all as read',
     'Clear list',
     'All sources',
     'Mark as read',
     'Notices from “%s”',
     'Build finished',
     'Background check',
     'Files reloaded',
     'Server',
     'Keyboard shortcut tips',
     'Build finished: %d errors',
     'Build finished: %d warnings',
     'Build finished',
     'Build failed',
     '%s: %d errors, %d warnings, %d hints',
     'Check: %d errors',
     'Check: no errors again',
     'Go to error',
     'Build server',
     'Build on opening',
     'Hiding at the element',
     'Build counts as failed (build.zeroHints)',
     'Build counts as failed: %s counts as an error',
     'Go to message',
     '(%d in the baseline)',
     'Issues',
     'Rule checks off',
     'Files opened by the debugger',
     'Compare',
     'Files reloaded: %d',
     'Own changes kept: %s',
     '%s was changed outside and has unsaved changes; the IDE asks.',
     'File deleted: %s',
     'Open messages',
     'Notes',
     'Duration %s',
     'Session per branch',
     'Filter:',
     'All',
     'Unread',
     'Read',
     'No unread notifications.',
     'No read notifications.',
     'Keep: 1 day',
     'Keep: %d days',
     'Mark as read',
     'read',
     'just now',
     '%d min ago',
     '%d h ago',
     'yesterday, %s',
     'Changes before the commit',
     'Rename and code actions',
     'Crash protection',
     'GDI and USER objects',
     'Atlas packages',
     'Delphi edition'));

{ TAtlasNotificationsStrings }

class function TAtlasNotificationsStrings.Text(AId: TAtlasNotificationsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasNotificationsStrings.Fmt(AId: TAtlasNotificationsTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.

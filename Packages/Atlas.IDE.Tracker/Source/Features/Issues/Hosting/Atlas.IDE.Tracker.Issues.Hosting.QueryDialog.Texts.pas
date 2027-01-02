/// <summary>Texte des Dialogs „Abfrage bearbeiten“ (#1263).</summary>
/// <remarks>
/// Spalten und Felder der Tabelle „Abfragen“ auf der Seite Issue-Tracker heißen wie im Dialog und nehmen dieselben
/// Texte.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Texte des Dialogs, seiner Vorlagen und der Ergebnisse von „Testen“.</summary>
  TAtlasQueryDialogTextId = (Title, Name, Query, AnyConnection, NameTaken, Template, TemplatePick, Test, Testing, Ok,
    Cancel, Found, FoundMore, Empty, TipGerman, NoToken, NotConfigured, Rejected, ProjectUnknown, QueryRejected,
    Unreadable, ServerError, Unreachable, Sent, TemplateCurrentSprint, TemplateCreatedByMe, TemplateRecentlyChanged,
    TemplateWatched, TemplateMentioned, LanguageGerman, LanguageEnglish, RateLimited);

  /// <summary>Liest die Texte des Dialogs in der Sprache der Oberfläche.</summary>
  TAtlasQueryDialogStrings = class
  public
    /// <summary>Text AId.</summary>
    class function Text(AId: TAtlasQueryDialogTextId): string; static;
    /// <summary>Text AId mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasQueryDialogTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Texte je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasQueryDialogTextId] of string = (
    ('Abfrage bearbeiten',
     'Name',
     'Abfrage',
     '(alle)',
     'Den Namen gibt es schon.',
     'Vorlage',
     '(Vorlage einsetzen …)',
     'Testen',
     'Teste … (höchstens 5 s)',
     'OK',
     'Abbrechen',
     '%d Issues gefunden (%d ms): %s',
     'Mehr als %d Issues gefunden (%d ms): %s',
     'Leere Liste (%d ms): Anmeldung und Verbindung stehen, nur passt kein Issue.',
     'Die Oberfläche des Trackers ist deutsch, die Suchbegriffe auch: Versuche „%s“.',
     'Kein Token für diesen Server: bei der Verbindung „Token hinterlegen …“.',
     'Nicht testbar: Verbindung fehlt bzw. bei GitHub das Projekt (owner/repo).',
     'Anmeldung abgelehnt (HTTP %d): Token ungültig, abgelaufen oder ohne Recht.',
     'Projekt unbekannt (HTTP 404): Kürzel bzw. owner/repo prüfen.',
     'Abfrage abgelehnt (HTTP %d): %s',
     'Antwort nicht lesbar (HTTP %d): keine Liste, vielleicht eine Anmeldeseite. Adresse der Verbindung prüfen.',
     'Der Tracker antwortet mit HTTP %d.',
     'Nicht erreichbar (kein Netz oder Zeitgrenze von 5 s).',
     'Gesendet an %s: %s',
     'Aktueller Sprint',
     'Von mir erstellt',
     'Kürzlich geändert',
     'Beobachtet',
     'Erwähnt',
     'Deutsch',
     'Englisch',
     'Abfragelimit erreicht (HTTP %d). Das Token ist in Ordnung; in einigen Minuten noch einmal testen.'),
    ('Edit query',
     'Name',
     'Query',
     '(any)',
     'This name already exists.',
     'Template',
     '(insert template …)',
     'Test',
     'Testing … (at most 5 s)',
     'OK',
     'Cancel',
     '%d issues found (%d ms): %s',
     'More than %d issues found (%d ms): %s',
     'Empty list (%d ms): sign-in and connection work, only no issue matches.',
     'The tracker’s interface is German and so are its search terms: try “%s”.',
     'No token for this server: use “Store token …” at the connection.',
     'Cannot test: the connection is missing, or for GitHub the project (owner/repo).',
     'Sign-in rejected (HTTP %d): token invalid, expired or without permission.',
     'Project unknown (HTTP 404): check the short name or owner/repo.',
     'Query rejected (HTTP %d): %s',
     'Unreadable answer (HTTP %d): not a list, perhaps a sign-in page. Check the connection’s address.',
     'The tracker answers with HTTP %d.',
     'Unreachable (no network or 5 s time limit).',
     'Sent to %s: %s',
     'Current sprint',
     'Created by me',
     'Recently changed',
     'Watched',
     'Mentioned',
     'German',
     'English',
     'Rate limit reached (HTTP %d). The token is fine; test again in a few minutes.'));

{ TAtlasQueryDialogStrings }

class function TAtlasQueryDialogStrings.Text(AId: TAtlasQueryDialogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasQueryDialogStrings.Fmt(AId: TAtlasQueryDialogTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.

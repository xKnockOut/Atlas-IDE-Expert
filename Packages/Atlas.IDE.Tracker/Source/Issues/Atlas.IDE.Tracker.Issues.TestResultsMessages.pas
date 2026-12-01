unit Atlas.IDE.Tracker.Issues.TestResultsMessages;

// Meldungen der Testergebnisse und der CI-Anmeldung auf Deutsch und Englisch (#1455).
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasTestResultsMessageId = (WelcomeTestsTitle, CiLoginNoServer, NotificationsBuildServerRed, CiLoginSaved,
    CiLoginRemoved, CiLoginFailed, CiLoginIncomplete);

  TAtlasTestResultsMessages = class
  public
    class function Text(AId: TAtlasTestResultsMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTestResultsMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTestResultsMessageId] of string = (
    ('Testergebnisse',
     'Build-Server: Das aktive Projekt nennt in seiner .atlas keinen Server (Abschnitt „ci“, „url“).',
     '%s #%d rot: %s',
     'Build-Server: Zugang im Anmeldespeicher von Windows gespeichert.',
     'Build-Server: Zugang aus dem Anmeldespeicher von Windows entfernt.',
     'Build-Server: Der Anmeldespeicher von Windows hat den Zugang nicht übernommen.',
     'Build-Server: Benutzer und API-Token angeben (beide leer entfernt den Zugang).'),
    ('Test results',
     'Build server: the active project names no server in its .atlas (section “ci”, “url”).',
     '%s #%d red: %s',
     'Build server: access stored in the Windows Credential Manager.',
     'Build server: access removed from the Windows Credential Manager.',
     'Build server: the Windows Credential Manager did not accept the access.',
     'Build server: enter user and API token (both empty removes the access).'));

{ TAtlasTestResultsMessages }

class function TAtlasTestResultsMessages.Text(AId: TAtlasTestResultsMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTestResultsMessages.Fmt(AId: TAtlasTestResultsMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.

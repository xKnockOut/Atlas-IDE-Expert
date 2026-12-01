unit Atlas.IDE.Tracker.Issues.FlowMessages;

// Meldungen der Ablauf-Karte (ohne Verbindung, ohne Tracker) auf Deutsch und Englisch.
// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.

interface

{$SCOPEDENUMS ON}

type
  TAtlasFlowMessageId = (FlowOffline, FlowNoTracker);

  TAtlasFlowMessages = class
  public
    class function Text(AId: TAtlasFlowMessageId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasFlowMessageId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFlowMessageId] of string = (
    ('Stand vom %s · %s',
     'Die Ablauf-Karte gibt es für YouTrack mit eingetragenem Projektkürzel.'),
    ('As of %s · %s',
     'The flow map needs YouTrack with a project key.'));

{ TAtlasFlowMessages }

class function TAtlasFlowMessages.Text(AId: TAtlasFlowMessageId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasFlowMessages.Fmt(AId: TAtlasFlowMessageId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.

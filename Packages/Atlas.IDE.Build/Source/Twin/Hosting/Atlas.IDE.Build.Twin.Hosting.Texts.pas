/// <summary>Oberflächentexte des Bau-Zwillings auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Bau-Zwillings (#2303), auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTwinTextId = (
    Title, MsgNoProject, MsgNoScript, MsgBusy, MsgRunning, MsgStarted, MsgStartFailed, MsgBadResult,
    MsgCancelRequested, MsgRestart, MsgDone, MsgDoneCancelled, StatusProgress, StatusTooltip, StatusOk, StatusFailed);

  TAtlasTwinStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasTwinTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTwinTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTwinTextId] of string = (
    ('Bau-Zwilling',
     'Kein Projekt oder keine Projektgruppe geöffnet.',
     'Das Skript Tools\Build-Ide.ps1 wurde nicht gefunden (Einstellung build.twin.script).',
     'In der eigenen IDE läuft gerade ein Build; der Zwilling startet danach.',
     'Der Bau-Zwilling läuft schon.',
     'Bau-Zwilling: %s wird in einer zweiten IDE gebaut (%d Ziele).',
     'Der Bau-Zwilling startet nicht: %s',
     'Der Bau-Zwilling lieferte kein Ergebnis: %s',
     'Bau-Zwilling: Abbruch angefordert, die Bau-IDE wird beendet.',
     'Bau-Zwilling: neuer Stand der Arbeitskopie, der laufende Bau beginnt neu.',
     'Bau-Zwilling: %d von %d ohne Fehler gebaut (%s)',
     'Bau-Zwilling abgebrochen: %d von %d gebaut, %d ohne Fehler (%s)',
     'Zwilling: %d/%d %s',
     'Bau-Zwilling: %d von %d Zielen fertig, laufend %s. Klick bricht ab.',
     'Zwilling ✓',
     'Zwilling ✗ %d'),
    ('Build twin',
     'No project or project group is open.',
     'The script Tools\Build-Ide.ps1 was not found (setting build.twin.script).',
     'A build is running in your own IDE; the twin starts afterwards.',
     'The build twin is already running.',
     'Build twin: %s is built in a second IDE (%d targets).',
     'The build twin does not start: %s',
     'The build twin gave no result: %s',
     'Build twin: cancel requested, the build IDE is closed.',
     'Build twin: the working copy changed, the running build starts over.',
     'Build twin: %d of %d built without errors (%s)',
     'Build twin cancelled: %d of %d built, %d without errors (%s)',
     'Twin: %d/%d %s',
     'Build twin: %d of %d targets done, running %s. A click cancels.',
     'Twin ✓',
     'Twin ✗ %d'));

{ TAtlasTwinStrings }

class function TAtlasTwinStrings.Text(AId: TAtlasTwinTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTwinStrings.Fmt(AId: TAtlasTwinTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.

/// <summary>Oberflächentexte von „Betroffene bauen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte von „Betroffene bauen“ (#565), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Affected.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAffectedTextId = (
    NoGroup, ServerUnavailable, AnswerInvalid, NothingToDo, NotReady, ReasonUnits, ReasonOptions, ReasonNever,
    ReasonDependsOn, Started, StartFailed, DialogTitle, DialogText, DialogBuild, DialogCancel, Pending);

  TAtlasAffectedTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasAffectedTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAffectedTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAffectedTextId] of string = (
    ('Atlas: Es ist keine Projektgruppe geöffnet',
     'Atlas: Der Atlas-Server ist nicht erreichbar',
     'Atlas: Die Antwort des Servers ist nicht lesbar',
     'Atlas: Nichts zu tun; seit dem letzten erfolgreichen Build hat sich in der Gruppe nichts geändert',
     'Atlas: Der Index ist noch nicht fertig; bitte gleich noch einmal versuchen (%s)',
     '%s geändert',
     'Optionen oder Compiler geändert',
     'noch nie gebaut',
     'hängt von %s ab',
     'Atlas: %d von %d Projekten werden gebaut: %s',
     'Atlas: Der Build startete nicht',
     'Atlas: Betroffene Projekte bauen',
     'Diese Projekte der Gruppe haben sich seit ihrem letzten erfolgreichen Build geändert oder hängen von einem ' +
       'geänderten Package ab. Gebaut wird in dieser Reihenfolge.',
     'Bauen',
     'Abbrechen',
     'noch nicht bewertet: %s'),
    ('Atlas: No project group is open',
     'Atlas: The Atlas server cannot be reached',
     'Atlas: The answer of the server cannot be read',
     'Atlas: Nothing to do; nothing in the group has changed since the last successful build',
     'Atlas: The index is not ready yet; please try again in a moment (%s)',
     '%s changed',
     'options or compiler changed',
     'never built',
     'depends on %s',
     'Atlas: Building %d of %d projects: %s',
     'Atlas: The build did not start',
     'Atlas: Build affected projects',
     'These projects of the group changed since their last successful build or depend on a changed package. They ' +
       'are built in this order.',
     'Build',
     'Cancel',
     'not judged yet: %s'));

{ TAtlasAffectedTexts }

class function TAtlasAffectedTexts.Text(AId: TAtlasAffectedTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAffectedTexts.Fmt(AId: TAtlasAffectedTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.

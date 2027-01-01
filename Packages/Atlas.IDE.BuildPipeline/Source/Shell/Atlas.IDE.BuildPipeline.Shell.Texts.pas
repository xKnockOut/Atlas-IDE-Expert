/// <summary>Texte der Shell des Moduls Build-Pipeline auf Deutsch und Englisch (Befehlsnamen,
/// Statusfeld und BuildInfo.inc, #1455).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasBuildPipelineShellTextId = (
    ReleaseCheckCommand, GateStatus, GateStatusHint, CommandSourceInfo, SourceInfoCreated, SourceInfoFailed,
    SourceInfoNoProject, CommandDelivery, CommandBuildEvents);

  TAtlasBuildPipelineShellTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
    class function Text(AId: TAtlasBuildPipelineShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBuildPipelineShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBuildPipelineShellTextId] of string = (
    ('Release-Build prüfen',
     'Gate: %s (%s)',
     'Prüfung vor dem Compile: build.gate = %s für Branch %s (build.gateByBranch). Klick öffnet die Einstellung.',
     'BuildInfo.inc anlegen',
     '%s angelegt. Einbinden mit {$I %s} in einem const-Abschnitt oder auf Unit-Ebene.',
     'BuildInfo.inc konnte nicht angelegt werden: %s',
     'Kein Projekt geöffnet.',
     'Auslieferung prüfen',
     'Build-Ereignisse anzeigen'),
    ('Check release build',
     'Gate: %s (%s)',
     'Check before compiling: build.gate = %s for branch %s (build.gateByBranch). Click opens the setting.',
     'Create BuildInfo.inc',
     '%s created. Include it with {$I %s} in a const section or at unit level.',
     'BuildInfo.inc could not be created: %s',
     'No project open.',
     'Check delivery',
     'Show build events'));

{ TAtlasBuildPipelineShellTexts }

class function TAtlasBuildPipelineShellTexts.Text(AId: TAtlasBuildPipelineShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBuildPipelineShellTexts.Fmt(AId: TAtlasBuildPipelineShellTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;


end.

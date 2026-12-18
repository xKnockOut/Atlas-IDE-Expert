/// <summary>Einmaliges Übersteuern eines blockierten Builds in der IDE: Frage nach dem Abbruch stellen und die Antwort
/// umsetzen.</summary>
/// <remarks>
/// Einmaliges Übersteuern eines blockierten Builds (#2639) in der IDE: Die Teilnehmer der Prüfung vor dem Compile und
/// des Release-Wächters (Atlas.IDE.BuildPipeline.Pipeline.Gate, .ReleaseGuard) melden über OnBlocked, dass ein Build
/// blockiert wurde und die IDE den Abbruch hinter sich hat. Die Shell reiht die Frage hinter das laufende Ereignis ein
/// (nie ein Dialog im Compile-Ereignis), zeigt den Dialog (Atlas.IDE.BuildPipeline.Pipeline.Hosting.
/// GateOverrideDialog) und führt die Antwort aus:
/// - „Einmal trotzdem bauen“: Erlaubnis für dieses Projekt (geteilt von beiden Teilnehmern), Vermerk im Meldungsfenster
///   mit Grund, in der Projekt-Zusammenfassung (Abschnitt gate: Zeit, Branch, Commit, Befundarten, Grund) und im
///   Protokoll ohne Grund, dann derselbe Build noch einmal als Auftrag des Benutzers. Kommt der Build nicht zustande,
///   fällt die Erlaubnis sofort weg.
/// - „Befunde zeigen“: die Atlas-Gruppe des Meldungsfensters; der Build bleibt abgebrochen.
/// - „Abbrechen“: nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.GateOverride;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride;

type
  TAtlasPipelineGateOverride = class
  public
    /// <summary>Erlaubnisse anlegen; beide Teilnehmer teilen sie.</summary>
    class procedure Start; static;
    /// <summary>Erlaubnisse freigeben.</summary>
    class procedure Stop; static;
    /// <summary>Die geteilten Erlaubnisse; nil, solange das Modul nicht läuft.</summary>
    class function Grants: TAtlasGateOverrideGrants; static;
    /// <summary>Empfänger der Frage für OnBlocked der Teilnehmer.</summary>
    class function Asker: TAtlasGateOverrideAskProc; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Projects.Summary,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverrideDialog,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts,
  Atlas.IDE.BuildPipeline.Shell.Builds,
  Atlas.IDE.BuildPipeline.Shell.GateLevel;

var
  GGrants: TAtlasGateOverrideGrants;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Der Auftrag, der den abgebrochenen Build wiederholt: gleiche Datei, Art, Konfiguration und Plattform,
/// ohne Auftraggeber, damit er wie ein Build des Benutzers läuft.</summary>
function JobOf(const AProject: TAtlasCompileProject): TAtlasBuildJob;
begin
  Result := Default(TAtlasBuildJob);
  Result.Project := AProject.FileName;
  Result.Configuration := AProject.Configuration;
  Result.Platform := AProject.Platform;
  if AProject.Kind = TAtlasCompileKind.Build then
  begin
    Result.Kind := TAtlasBuildJobKind.Build;
  end
  else
  begin
    Result.Kind := TAtlasBuildJobKind.Make;
  end;
end;

/// <summary>Vermerk der Entscheidung in der Projekt-Zusammenfassung (Abschnitt gate); ohne Ordner nichts.</summary>
procedure RememberOverride(const AAsk: TAtlasGateOverrideAsk; const AReason: string);
var
  mFolder, mProject: string;
  mVcs: TAtlasProjectVcs;
  mEntry: TAtlasProjectGateOverride;
begin
  mFolder := TAtlasIdeProjectSummaries.Folder;
  if mFolder = '' then
  begin
    Exit;
  end;
  mProject := TAtlasIdeProjectSummaries.ProjectFileOf(AAsk.Project.FileName);
  mVcs := TAtlasPipelineGateLevel.Vcs(mProject);
  mEntry := TAtlasGateOverride.Entry(AAsk.Source, NowUtc, mVcs.Branch, mVcs.Revision, AAsk.Kinds, AReason);
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasProjectSummaries.Update(mFolder, mProject,
        procedure(var ASummary: TAtlasProjectSummary)
        begin
          ASummary.Gate.Remember(mEntry);
        end);
    end);
end;

/// <summary>Vermerke der Entscheidung: Meldungsfenster mit Grund, Zusammenfassung, Protokoll ohne Grund.</summary>
procedure RecordDecision(const AAsk: TAtlasGateOverrideAsk; const AReason: string);
begin
  TAtlasIdeBuildGate.Note(TAtlasGateOverrideTexts.Note(AAsk.Project.FileName, AReason), True);
  RememberOverride(AAsk, AReason);
  TAtlasGuard.Log(TAtlasGateOverrideTexts.LogLine(AAsk));
end;

/// <summary>Einmal trotzdem bauen: Erlaubnis, Vermerke, Neustart; scheitert der Neustart, fällt die Erlaubnis weg.
/// </summary>
procedure BuildOnce(const AAsk: TAtlasGateOverrideAsk; const AReason: string);
var
  mWhy: string;
begin
  GGrants.Grant(AAsk.Project.FileName);
  RecordDecision(AAsk, AReason);
  if not TAtlasPipelineBuilds.StartJob(JobOf(AAsk.Project), nil, mWhy) then
  begin
    GGrants.Revoke(AAsk.Project.FileName);
    TAtlasIdeBuildGate.Note(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.OverrideNotStarted,
      [TAtlasGateOverrideTexts.ProjectName(AAsk.Project.FileName), mWhy]), True);
  end;
end;

procedure Decide(const AAsk: TAtlasGateOverrideAsk);
var
  mAnswer: TAtlasGateOverrideAnswer;
begin
  if GGrants = nil then
  begin
    // Das Modul ist inzwischen gestoppt.
    Exit;
  end;
  mAnswer := TAtlasGateOverrideDialog.Execute(AAsk);
  case mAnswer.Choice of
    TAtlasGateOverrideChoice.BuildOnce:
      BuildOnce(AAsk, mAnswer.Reason);
    TAtlasGateOverrideChoice.ShowFindings:
      TAtlasIdeBuildGate.ShowMessages;
    TAtlasGateOverrideChoice.Cancel: ;
  end;
end;

{ TAtlasPipelineGateOverride }

class procedure TAtlasPipelineGateOverride.Start;
begin
  FreeAndNil(GGrants);
  GGrants := TAtlasGateOverrideGrants.Create(nil);
end;

class procedure TAtlasPipelineGateOverride.Stop;
begin
  FreeAndNil(GGrants);
end;

class function TAtlasPipelineGateOverride.Grants: TAtlasGateOverrideGrants;
begin
  Result := GGrants;
end;

class function TAtlasPipelineGateOverride.Asker: TAtlasGateOverrideAskProc;
begin
  Result :=
    procedure(const AAsk: TAtlasGateOverrideAsk)
    var
      mAsk: TAtlasGateOverrideAsk;
    begin
      mAsk := AAsk;
      // Immer eingereiht: Die IDE meldet den Abbruch noch, im Compile-Ereignis steht kein Dialog.
      TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
        procedure
        begin
          Decide(mAsk);
        end);
    end;
end;

end.

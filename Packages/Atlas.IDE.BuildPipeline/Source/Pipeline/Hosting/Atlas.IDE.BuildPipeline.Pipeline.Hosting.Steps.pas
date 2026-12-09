unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps;

// Schritte der Schrittübersicht eines Builds (#2302) mit Texten in der Sprache der Oberfläche, ohne Open Tools API:
// Der Schritt der Prüfung vor dem Compile und des Release-Wächters aus dem Ergebnis ihres Laufs, die Namen für den
// Compile und für Teilnehmer ohne eigenen Namen sowie Zeilen und Kopfzeilen der Zusammenfassung. Die Ausgabe ins
// Meldungsfenster liegt in Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview;

type
  TAtlasBuildPipelineSteps = class
  public const
    cGateId = 'gate';
    cReleaseGuardId = 'releaseGuard';
    cOtherId = 'other';
  public
    /// <summary>Schritt der Prüfung vor dem Compile; ARan = False: nicht gelaufen (nur Name und Stufe).</summary>
    class function Gate(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel;
      ARan: Boolean): TAtlasBuildStep; static;
    /// <summary>Schritt des Release-Wächters.</summary>
    class function Release(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel;
      ARan: Boolean): TAtlasBuildStep; static;
    /// <summary>Namen für den Compile („Compile (Make, Win64, Debug)“) und Schritte ohne Namen („Anderer
    /// Teilnehmer“); die übrigen bleiben.</summary>
    class function Localized(const ASteps: TAtlasBuildSteps; const AProject: TAtlasCompileProject): TAtlasBuildSteps;
      static;
    /// <summary>Eine Zeile der Zusammenfassung: Zeichen, Name, Kurztext und Dauer; bei NotRun „· Namen: nicht
    /// gelaufen“.</summary>
    class function LineText(const ARow: TAtlasStepRow): string; static;
    /// <summary>Kopfzeile des eingeklappten Ablaufs: „Ablauf: 6 Schritte, 47,8 s“.</summary>
    class function RunHeadline(AStepCount: Integer; ATotalMs: Int64): string; static;
    /// <summary>Dauer als „0,6 s“ (Komma in der deutschen Oberfläche, sonst Punkt), auf Zehntel gerundet.</summary>
    class function Seconds(ADurationMs: Int64): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

const
  cMarks: array[TAtlasStepMark] of string = ('✓', '!', '✗', '·');
  cMsPerTenth = 100;
  cHalfTenthMs = 50;
  cTenthsPerSecond = 10;

class function TAtlasBuildPipelineSteps.Seconds(ADurationMs: Int64): string;
var
  mTenths: Int64;
  mSeparator: string;
begin
  mTenths := (ADurationMs + cHalfTenthMs) div cMsPerTenth;
  mSeparator := '.';
  if TAtlasStrings.Language = TAtlasLanguage.German then
  begin
    mSeparator := ',';
  end;
  Result := IntToStr(mTenths div cTenthsPerSecond) + mSeparator + IntToStr(mTenths mod cTenthsPerSecond) + ' s';
end;

/// <summary>Stufe mit Branch, wenn sie aus der Zuordnung kommt: „block, main“.</summary>
function LevelDetail(const ALevel: TAtlasGateLevel): string;
begin
  Result := TAtlasBuildPipelineSettings.cGateNames[ALevel.Gate];
  if ALevel.ByBranch then
  begin
    Result := Result + ', ' + ALevel.Branch;
  end;
end;

function Base(const AId: string; ATextId: TAtlasBuildPipelineTextId; const ALevel: TAtlasGateLevel): TAtlasBuildStep;
begin
  Result := TAtlasBuildStep.Make(AId, TAtlasBuildPipelineTexts.Text(ATextId), TAtlasBuildStepResult.Passed, '')
    .WithDetail(LevelDetail(ALevel));
end;

/// <summary>Zahl der verschiedenen Dateien unter den Treffern.</summary>
function DistinctFiles(const AFindings: TAtlasGateFindings): Integer;
var
  mFinding: TAtlasGateFinding;
  mFiles: TDictionary<string, Boolean>;
begin
  mFiles := TDictionary<string, Boolean>.Create;
  try
    for mFinding in AFindings do
    begin
      mFiles.AddOrSetValue(UpperCase(mFinding.FileName), True);
    end;
    Result := mFiles.Count;
  finally
    mFiles.Free;
  end;
end;

function GateFindingsText(const AFindings: TAtlasGateFindings): string;
var
  mFiles: Integer;
begin
  mFiles := DistinctFiles(AFindings);
  if Length(AFindings) = 1 then
  begin
    Exit(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepGateFindingOne,
      [ExtractFileName(AFindings[0].FileName)]));
  end;
  if mFiles = 1 then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepGateFindingMany,
      [Length(AFindings), ExtractFileName(AFindings[0].FileName)]);
  end
  else
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepGateFindingMany,
      [Length(AFindings), TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepGateUnits, [mFiles])]);
  end;
end;

class function TAtlasBuildPipelineSteps.Gate(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel;
  ARan: Boolean): TAtlasBuildStep;
begin
  Result := Base(cGateId, TAtlasBuildPipelineTextId.StepGate, ALevel);
  if not ARan then
  begin
    Result.Result := TAtlasBuildStepResult.Skipped;
    Exit;
  end;
  if not AInfo.Ran then
  begin
    Result.Text := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepGateIdle);
    Exit;
  end;
  case AInfo.Outcome of
    TAtlasGateOutcome.Passed:
      Result.Text := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepGatePassed, [AInfo.CheckedUnits]);
    TAtlasGateOutcome.Reported, TAtlasGateOutcome.Blocked:
      Result.Text := GateFindingsText(AInfo.Findings);
    TAtlasGateOutcome.Overridden:
      Result.Text := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepOverridden);
    TAtlasGateOutcome.TimedOut:
      Result.Text := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepGateTimedOut);
  end;
  if AInfo.Outcome = TAtlasGateOutcome.Blocked then
  begin
    Result.Result := TAtlasBuildStepResult.Cancelled;
  end
  else if AInfo.Outcome <> TAtlasGateOutcome.Passed then
  begin
    Result.Result := TAtlasBuildStepResult.Finding;
  end;
  if (Length(AInfo.Findings) > 0) and (AInfo.Outcome in [TAtlasGateOutcome.Reported, TAtlasGateOutcome.Blocked]) then
  begin
    Result := Result.At(AInfo.Findings[0].FileName, AInfo.Findings[0].Problem.StartLine + 1,
      AInfo.Findings[0].Problem.StartCharacter + 1);
  end;
end;

class function TAtlasBuildPipelineSteps.Release(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel;
  ARan: Boolean): TAtlasBuildStep;
begin
  Result := Base(cReleaseGuardId, TAtlasBuildPipelineTextId.StepRelease, ALevel);
  if not ARan then
  begin
    Result.Result := TAtlasBuildStepResult.Skipped;
    Exit;
  end;
  case AInfo.Outcome of
    TAtlasReleaseOutcome.Passed:
      Result.Text := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepReleasePassed);
    TAtlasReleaseOutcome.Reported, TAtlasReleaseOutcome.Blocked:
      Result.Text := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepReleaseFindings,
        [Length(AInfo.Findings)]);
    TAtlasReleaseOutcome.Overridden:
      Result.Text := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepOverridden);
  end;
  if AInfo.Outcome = TAtlasReleaseOutcome.Blocked then
  begin
    Result.Result := TAtlasBuildStepResult.Cancelled;
  end
  else if AInfo.Outcome <> TAtlasReleaseOutcome.Passed then
  begin
    Result.Result := TAtlasBuildStepResult.Finding;
  end;
  if (Length(AInfo.Findings) > 0) and (AInfo.Findings[0].FileName <> '') and (AInfo.Findings[0].Line > 0) then
  begin
    Result := Result.At(AInfo.Findings[0].FileName, AInfo.Findings[0].Line, 1);
  end;
end;

class function TAtlasBuildPipelineSteps.Localized(const ASteps: TAtlasBuildSteps;
  const AProject: TAtlasCompileProject): TAtlasBuildSteps;
var
  mIndex: Integer;
  mKind: string;
  mTextId: TAtlasBuildPipelineTextId;
begin
  Result := Copy(ASteps);
  mKind := TAtlasCompileEvents.KindText(AProject.Kind);
  mKind := UpperCase(Copy(mKind, 1, 1)) + Copy(mKind, 2, MaxInt);
  for mIndex := 0 to High(Result) do
  begin
    if Result[mIndex].Id = TAtlasBuildStepList.cCompileId then
    begin
      mTextId := TAtlasBuildPipelineTextId.StepCompile;
      if Result[mIndex].Result = TAtlasBuildStepResult.Finding then
      begin
        mTextId := TAtlasBuildPipelineTextId.StepCompileFailed;
      end;
      Result[mIndex].Name := TAtlasBuildPipelineTexts.Fmt(mTextId, [mKind, AProject.Platform, AProject.Configuration]);
    end
    else if Result[mIndex].Name = '' then
    begin
      Result[mIndex].Name := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepOther);
    end;
  end;
end;

class function TAtlasBuildPipelineSteps.LineText(const ARow: TAtlasStepRow): string;
begin
  Result := cMarks[ARow.Mark] + ' ';
  if ARow.Mark = TAtlasStepMark.NotRun then
  begin
    Exit(Result + TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.SummaryNotRun, [ARow.Names]));
  end;
  Result := Result + ARow.Name;
  if ARow.Text <> '' then
  begin
    Result := Result + ': ' + ARow.Text;
  end;
  if ARow.DurationMs >= 0 then
  begin
    Result := Result + '  ' + Seconds(ARow.DurationMs);
  end;
end;

class function TAtlasBuildPipelineSteps.RunHeadline(AStepCount: Integer; ATotalMs: Int64): string;
begin
  Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.SummaryStepsHeader,
    [AStepCount, Seconds(ATotalMs)]);
end;

end.

/// <summary>Schritte der Schrittübersicht eines Builds mit Texten in der Sprache der Oberfläche.</summary>
/// <remarks>
/// Schritte der Schrittübersicht eines Builds (#2302) mit Texten in der Sprache der Oberfläche, ohne Open Tools API:
/// Der Schritt der Prüfung vor dem Compile und des Release-Wächters aus dem Ergebnis ihres Laufs, die Namen für den
/// Compile und für Teilnehmer ohne eigenen Namen sowie Zeilen und Kopfzeilen der Zusammenfassung. Die Ausgabe ins
/// Meldungsfenster liegt in Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview;

type
  TAtlasBuildPipelineSteps = class
  public const
    cGateId = 'gate';
    cReleaseGuardId = 'releaseGuard';
    cSdkId = 'sdk';
    cFilesId = 'deployment';
    cOtherId = 'other';
  public
    /// <summary>Schritt der Prüfung vor dem Compile; ARan = False: nicht gelaufen (nur Name und Stufe).</summary>
    class function Gate(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel;
      ARan: Boolean): TAtlasBuildStep; static;
    /// <summary>Schritt des Release-Wächters.</summary>
    class function Release(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel;
      ARan: Boolean): TAtlasBuildStep; static;
    /// <summary>Schritt der Prüfung von SDK (Part = Sdk) oder Bereitstellung (Part = Files) vor dem Bauen (#2659).
    /// </summary>
    class function Delivery(const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel;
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
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

const
  cMarks: array[TAtlasStepMark] of string = ('✓', '!', '✗', '·');
  cMsPerTenth = 100;
  cHalfTenthMs = 50;
  cTenthsPerSecond = 10;
  cDeliveryIds: array[TAtlasDeliveryPart] of string = (TAtlasBuildPipelineSteps.cSdkId,
    TAtlasBuildPipelineSteps.cFilesId);
  cDeliveryNameIds: array[TAtlasDeliveryPart] of TAtlasBuildPipelineTextId = (
    TAtlasBuildPipelineTextId.StepSdk, TAtlasBuildPipelineTextId.StepFiles);
  cDeliveryPassedIds: array[TAtlasDeliveryPart] of TAtlasBuildPipelineTextId = (
    TAtlasBuildPipelineTextId.StepSdkPassed, TAtlasBuildPipelineTextId.StepFilesPassed);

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
      mFiles.AddOrSetValue(TPathKeys.KeyOf(mFinding.FileName), True);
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

/// <summary>Ergebnis eines Schritts nach dem Lauf: abgebrochen (ABlocked), unauffällig (APassed) oder mit Befund; mit
/// Fundstelle, wenn Datei und Zeile (ab 1) bekannt sind.</summary>
function Concluded(const AStep: TAtlasBuildStep; ABlocked, APassed: Boolean; const AFileName: string;
  ALine: Integer): TAtlasBuildStep;
begin
  Result := AStep;
  if ABlocked then
  begin
    Result.Result := TAtlasBuildStepResult.Cancelled;
  end
  else if not APassed then
  begin
    Result.Result := TAtlasBuildStepResult.Finding;
  end;
  if (AFileName <> '') and (ALine > 0) then
  begin
    Result := Result.At(AFileName, ALine, 1);
  end;
end;

/// <summary>Schritt mit dem Zusatz „N Begleitänderungen fehlen“ (#3921), aus „bestanden“ wird damit ein Befund, oder
/// „Begleitänderungen nicht geprüft“.</summary>
function WithCoChange(const AStep: TAtlasBuildStep; const AInfo: TAtlasGateCoChangeInfo): TAtlasBuildStep;
begin
  Result := AStep;
  if AInfo.Skipped then
  begin
    Result.Text := Result.Text + TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepGateCoChangeSkipped);
  end;
  if AInfo.Open = 0 then
  begin
    Exit;
  end;
  if AInfo.Open = 1 then
  begin
    Result.Text := Result.Text + TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepGateCoChangeOne);
  end
  else
  begin
    Result.Text := Result.Text + TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepGateCoChangeMany,
      [AInfo.Open]);
  end;
  if Result.Result = TAtlasBuildStepResult.Passed then
  begin
    Result.Result := TAtlasBuildStepResult.Finding;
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
    Result := WithCoChange(Result, AInfo.CoChange);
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
  Result := WithCoChange(Result, AInfo.CoChange);
end;

class function TAtlasBuildPipelineSteps.Release(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel;
  ARan: Boolean): TAtlasBuildStep;
var
  mFile: string;
  mLine: Integer;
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
  mFile := '';
  mLine := 0;
  if Length(AInfo.Findings) > 0 then
  begin
    mFile := AInfo.Findings[0].FileName;
    mLine := AInfo.Findings[0].Line;
  end;
  Result := Concluded(Result, AInfo.Outcome = TAtlasReleaseOutcome.Blocked, AInfo.Outcome = TAtlasReleaseOutcome.Passed,
    mFile, mLine);
end;

class function TAtlasBuildPipelineSteps.Delivery(const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel;
  ARan: Boolean): TAtlasBuildStep;
var
  mFile: string;
  mLine: Integer;
begin
  Result := Base(cDeliveryIds[AInfo.Part], cDeliveryNameIds[AInfo.Part], ALevel);
  Result.Name := TAtlasBuildPipelineTexts.Fmt(cDeliveryNameIds[AInfo.Part], [AInfo.Platform]);
  if not ARan then
  begin
    Result.Result := TAtlasBuildStepResult.Skipped;
    Exit;
  end;
  case AInfo.Outcome of
    TAtlasDeliveryOutcome.Passed:
      Result.Text := TAtlasBuildPipelineTexts.Text(cDeliveryPassedIds[AInfo.Part]);
    TAtlasDeliveryOutcome.Reported, TAtlasDeliveryOutcome.Blocked:
      Result.Text := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.StepReleaseFindings,
        [Length(AInfo.Findings)]);
    TAtlasDeliveryOutcome.Overridden:
      Result.Text := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.StepOverridden);
  end;
  mFile := '';
  mLine := 0;
  if Length(AInfo.Findings) > 0 then
  begin
    mFile := AInfo.Findings[0].FileName;
    mLine := AInfo.Findings[0].Line;
  end;
  Result := Concluded(Result, AInfo.Outcome = TAtlasDeliveryOutcome.Blocked,
    AInfo.Outcome = TAtlasDeliveryOutcome.Passed, mFile, mLine);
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

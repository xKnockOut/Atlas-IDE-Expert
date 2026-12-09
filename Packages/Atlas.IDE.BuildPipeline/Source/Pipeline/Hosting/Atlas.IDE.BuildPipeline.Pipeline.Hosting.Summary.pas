unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary;

// Schranke für Hinweise und Warnungen in der IDE (#530); die Bewertung steht
// in Atlas.Plugin.Build.Verdict.
// - Zusammenfassung nach einem Build des Benutzers in der Atlas-Gruppe des
//   Meldungsfensters: „Build Kasse erfolgreich, aber 2 Warnungen, 1 Hinweis“
//   und darunter die maßgebliche Meldung als Zeile mit Datei und Position
//   (Doppelklick springt hin). Mit build.summary aus nur dann, wenn
//   build.zeroHints oder build.warningsAsErrors den Build scheitern lassen;
//   dann holt Atlas die Gruppe auch nach vorn, sonst bleibt der Reiter „Build“
//   der IDE vorn.
// - Schrittübersicht (#2302): darunter eine Zeile je Schritt des Ablaufs (Zeichen, Name, Kurztext, Dauer), bei
//   Befund oder Abbruch offen, sonst eingeklappt unter einer Kopfzeile; Zeilen mit Fundstelle springen dorthin.
//   Bricht ein Teilnehmer den Build vor dem Compile ab, hängt der Wächter (TAtlasIdeBuildStepsWatcher) die Zeilen
//   unter die Meldung von Base („Compile abgebrochen – …“, nennt den Teilnehmer).
// Die Meldungen des letzten Builds je Projekt merkt sich Base
// (Atlas.Plugin.Build.LastMessages, #1455).
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Verdict;

type
  /// <summary>Schritte des Laufs eines Projekts (Atlas.Plugin.Build.Events: StepsOf).</summary>
  TAtlasBuildStepsOfFunc = reference to function(const AProjectFile: string): TAtlasBuildSteps;

  TAtlasIdeBuildSummary = class
  public const
    cMessageGroup = 'Atlas';
  public
    /// <summary>Kopfzeile der Zusammenfassung.</summary>
    class function Headline(const AProject: string; const AVerdict: TAtlasBuildVerdict): string; static;
    /// <summary>Zusammenfassung in die Atlas-Gruppe; ASummary = build.summary; ASteps = Ablauf des Builds (#2302).
    /// </summary>
    class procedure Report(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict; ASummary: Boolean; const ASteps: TAtlasBuildSteps); static;
    /// <summary>Ablauf eines Builds, den ein Teilnehmer abgebrochen hat, in die Atlas-Gruppe (nach der Meldung von
    /// Base).</summary>
    class procedure ReportCancelled(const AProject: TAtlasCompileProject; const ASteps: TAtlasBuildSteps); static;
  end;

  /// <summary>Teilnehmer, der nach einem Abbruch vor dem Compile den Ablauf zeigt (#2302). Er reiht die Ausgabe in
  /// den Hauptthread ein: Base schreibt seine Meldung nach dem Ereignis.</summary>
  TAtlasIdeBuildStepsWatcher = class(TAtlasCompileParticipant)
  private
    FStepsOf: TAtlasBuildStepsOfFunc;
  public
    constructor Create(const AStepsOf: TAtlasBuildStepsOfFunc);
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Build.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

/// <summary>Atlas-Gruppe des Meldungsfensters; nicht dauerhaft halten (Hinweis in ToolsAPI), bei Bedarf neu
/// anlegen.</summary>
function AtlasGroup(const AMessages: IOTAMessageServices): IOTAMessageGroup;
begin
  Result := AMessages.GetGroup(TAtlasIdeBuildSummary.cMessageGroup);
  if Result = nil then
  begin
    Result := AMessages.AddMessageGroup(TAtlasIdeBuildSummary.cMessageGroup);
  end;
end;

/// <summary>Eine Zeile des Ablaufs: mit Fundstelle eine Werkzeugmeldung (Doppelklick springt hin), unter AParent
/// als Kind, sonst eine eingerückte Titelzeile.</summary>
procedure AddStepLine(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup;
  const ARow: TAtlasStepRow; AParent: Pointer);
var
  mRef: Pointer;
  mText: string;
begin
  mText := TAtlasBuildPipelineSteps.LineText(ARow);
  if (ARow.Mark <> TAtlasStepMark.NotRun) and (ARow.Step.FileName <> '') and (ARow.Step.Line > 0) then
  begin
    AMessages.AddToolMessage(ARow.Step.FileName, mText, TAtlasIdeBuildSummary.cMessageGroup, ARow.Step.Line,
      ARow.Step.Column, AParent, mRef, AGroup);
  end
  else if AParent <> nil then
  begin
    AMessages.AddToolMessage('', mText, TAtlasIdeBuildSummary.cMessageGroup, 0, 0, AParent, mRef, AGroup);
  end
  else
  begin
    AMessages.AddTitleMessage('  ' + mText, AGroup);
  end;
end;

/// <summary>Zeilen des Ablaufs; ohne AOpen als Kinder unter einer Kopfzeile („Ablauf: 6 Schritte, 47,8 s“).</summary>
procedure AddSteps(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup;
  const ASteps: TAtlasBuildSteps; AOpen: Boolean);
var
  mRow: TAtlasStepRow;
  mParent: Pointer;
begin
  mParent := nil;
  if not AOpen then
  begin
    AMessages.AddToolMessage('', TAtlasBuildPipelineSteps.RunHeadline(Length(ASteps),
      TAtlasBuildStepList.TotalMs(ASteps)), TAtlasIdeBuildSummary.cMessageGroup, 0, 0, nil, mParent, AGroup);
  end;
  for mRow in TAtlasStepOverview.Rows(ASteps) do
  begin
    AddStepLine(AMessages, AGroup, mRow, mParent);
  end;
end;

{ TAtlasIdeBuildSummary }

class function TAtlasIdeBuildSummary.Headline(const AProject: string; const AVerdict: TAtlasBuildVerdict): string;
var
  mName, mCounts: string;
begin
  mName := ChangeFileExt(ExtractFileName(AProject), '');
  mCounts := TAtlasStrings.BuildCounts(AVerdict.Warnings, AVerdict.Hints);
  case AVerdict.Reason of
    TAtlasBuildVerdictReason.CompilerFailed:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.BuildSummaryFailed, [mName, AVerdict.Errors]);
    TAtlasBuildVerdictReason.WarningsAsErrors:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.BuildSummaryRejectedCodes,
        [mName, mCounts, AVerdict.PromotedCode]);
    TAtlasBuildVerdictReason.ZeroHints:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.BuildSummaryRejected, [mName, mCounts]);
  else
    if mCounts = '' then
    begin
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.BuildSummaryClean, [mName]);
    end
    else
    begin
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.BuildSummaryCounts, [mName, mCounts]);
    end;
  end;
  if AVerdict.Baselined > 0 then
  begin
    Result := Result + TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.BuildSummaryBaselined,
      [AVerdict.Baselined]);
  end;
end;

class procedure TAtlasIdeBuildSummary.Report(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict; ASummary: Boolean;
  const ASteps: TAtlasBuildSteps);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
  mLineRef: Pointer;
  mTarget: TAtlasCompilerMessage;
  mRejected, mShowSteps: Boolean;
  mText: string;
begin
  mRejected := (AVerdict.Reason = TAtlasBuildVerdictReason.WarningsAsErrors) or
    (AVerdict.Reason = TAtlasBuildVerdictReason.ZeroHints);
  mShowSteps := TAtlasStepOverview.Shown(ASteps, ASummary, mRejected);
  if not (ASummary or mRejected or mShowSteps) then
  begin
    Exit;
  end;
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mGroup := AtlasGroup(mMessages);
  mMessages.AddTitleMessage(Headline(AProject.FileName, AVerdict), mGroup);
  if (AVerdict.First >= 0) and (AVerdict.First <= High(AMessages)) then
  begin
    mTarget := AMessages[AVerdict.First];
    mText := mTarget.Text;
    if mTarget.Code <> '' then
    begin
      mText := mTarget.Code + ' ' + mText;
    end;
    mMessages.AddToolMessage(mTarget.FileName, mText, TAtlasCompilerMessages.SeverityText(mTarget.Severity),
      mTarget.Line, mTarget.Column, nil, mLineRef, mGroup);
  end;
  if mShowSteps then
  begin
    AddSteps(mMessages, mGroup, TAtlasBuildPipelineSteps.Localized(ASteps, AProject),
      TAtlasStepOverview.Open(ASteps));
  end;
  // Nur ein Build, den Atlas anders bewertet als der Compiler, holt die Gruppe nach vorn.
  if mRejected then
  begin
    mMessages.ShowMessageView(mGroup);
  end;
end;

class procedure TAtlasIdeBuildSummary.ReportCancelled(const AProject: TAtlasCompileProject;
  const ASteps: TAtlasBuildSteps);
var
  mMessages: IOTAMessageServices;
begin
  if (Length(ASteps) = 0) or not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  AddSteps(mMessages, AtlasGroup(mMessages), TAtlasBuildPipelineSteps.Localized(ASteps, AProject), True);
end;

{ TAtlasIdeBuildStepsWatcher }

constructor TAtlasIdeBuildStepsWatcher.Create(const AStepsOf: TAtlasBuildStepsOfFunc);
begin
  inherited Create;
  FStepsOf := AStepsOf;
end;

procedure TAtlasIdeBuildStepsWatcher.CompileCancelled(const AProject: TAtlasCompileProject;
  const AReason: string);
var
  mProject: TAtlasCompileProject;
  mSteps: TAtlasBuildSteps;
begin
  mProject := AProject;
  mSteps := FStepsOf(AProject.FileName);
  if Length(mSteps) = 0 then
  begin
    Exit;
  end;
  // Base schreibt seine Meldung nach dem Ereignis; der Ablauf gehört darunter.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      TAtlasIdeBuildSummary.ReportCancelled(mProject, mSteps);
    end);
end;

end.

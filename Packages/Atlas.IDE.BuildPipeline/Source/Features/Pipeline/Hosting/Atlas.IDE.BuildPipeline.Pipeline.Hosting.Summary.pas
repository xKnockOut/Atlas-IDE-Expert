/// <summary>Schranke für Hinweise und Warnungen in der IDE und Zusammenfassung nach einem Build.</summary>
/// <remarks>
/// Schranke für Hinweise und Warnungen in der IDE (#530); die Bewertung steht in Atlas.Plugin.Build.Verdict.
/// - Zusammenfassung nach einem Build des Benutzers in der Atlas-Gruppe des Meldungsfensters: „Build Kasse erfolgreich,
///   aber 2 Warnungen, 1 Hinweis“ und darunter die maßgebliche Meldung als Zeile mit Datei und Position (Doppelklick
///   springt hin). Mit build.summary aus nur dann, wenn build.zeroHints oder build.warningsAsErrors den Build scheitern
///   lassen; dann holt Atlas die Gruppe auch nach vorn, sonst bleibt der Reiter „Build“ der IDE vorn.
/// - Vergleich (#2637): zwischen Meldung und Schrittübersicht Zeilen zu neuen und weggefallenen Meldungen, Dauer und
///   Größe der Ausgabe gegenüber dem letzten erfolgreichen Build (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Compare);
///   neue Meldungen springen zur Fundstelle.
/// - Schrittübersicht (#2302): darunter eine Zeile je Schritt des Ablaufs (Zeichen, Name, Kurztext, Dauer), bei Befund
///   oder Abbruch offen, sonst eingeklappt unter einer Kopfzeile; Zeilen mit Fundstelle springen dorthin. Bricht ein
///   Teilnehmer den Build vor dem Compile ab, hängt der Wächter (TAtlasIdeBuildStepsWatcher) die Zeilen unter die
///   Meldung von Base („Compile abgebrochen – …“, nennt den Teilnehmer). Die Meldungen des letzten Builds je Projekt
///   merkt sich Base (Atlas.Plugin.Build.LastMessages, #1455). Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Verdict,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview;

type
  /// <summary>Ansicht des Ablaufs nach einem Abbruch von AProject; die Shell baut sie aus den Schritten der
  /// Ereignisse (Logik entscheidet).</summary>
  TAtlasStepViewOfFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasStepView;

  TAtlasIdeBuildSummary = class
  public const
    cMessageGroup = 'Atlas';
  public
    /// <summary>Kopfzeile der Zusammenfassung.</summary>
    class function Headline(const AProject: string; const AVerdict: TAtlasBuildVerdict): string; static;
    /// <summary>Zusammenfassung in die Atlas-Gruppe; ASummary = build.summary; AView = Ablauf des Builds (#2302);
    /// ACompare = Vergleich mit dem letzten erfolgreichen Build (#2637).</summary>
    class procedure Report(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict; ASummary: Boolean; const AView: TAtlasStepView;
      const ACompare: TAtlasCompareView); static;
    /// <summary>Ablauf eines Builds, den ein Teilnehmer abgebrochen hat, in die Atlas-Gruppe (nach der Meldung von
    /// Base).</summary>
    class procedure ReportCancelled(const AView: TAtlasStepView); static;
  end;

  /// <summary>Teilnehmer, der nach einem Abbruch vor dem Compile den Ablauf zeigt (#2302). Er reiht die Ausgabe in
  /// den Hauptthread ein: Base schreibt seine Meldung nach dem Ereignis.</summary>
  TAtlasIdeBuildStepsWatcher = class(TAtlasCompileParticipant)
  private
    FViewOf: TAtlasStepViewOfFunc;
  public
    /// <summary>AViewOf liefert die Ansicht der Schritte zu einem Projekt.</summary>
    constructor Create(const AViewOf: TAtlasStepViewOfFunc);
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Compare,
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
  if (ARow.Mark <> TAtlasStepMark.NotRun) and (ARow.FileName <> '') and (ARow.Line > 0) then
  begin
    AMessages.AddToolMessage(ARow.FileName, mText, TAtlasIdeBuildSummary.cMessageGroup, ARow.Line, ARow.Column,
      AParent, mRef, AGroup);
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

/// <summary>Zeilen des Vergleichs (#2637): neue Meldungen mit Fundstelle als Werkzeugmeldung (Doppelklick springt
/// hin), die übrigen als eingerückte Titelzeilen.</summary>
procedure AddCompare(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup;
  const AView: TAtlasCompareView);
var
  mRow: TAtlasCompareRow;
  mRef: Pointer;
begin
  for mRow in TAtlasBuildCompareLines.Rows(AView) do
  begin
    if (mRow.FileName <> '') and (mRow.Line > 0) then
    begin
      AMessages.AddToolMessage(mRow.FileName, mRow.Text, TAtlasCompilerMessages.SeverityText(mRow.Severity),
        mRow.Line, mRow.Column, nil, mRef, AGroup);
    end
    else
    begin
      AMessages.AddTitleMessage('  ' + mRow.Text, AGroup);
    end;
  end;
end;

/// <summary>Zeilen des Ablaufs; eingeklappt als Kinder unter einer Kopfzeile („Ablauf: 6 Schritte, 47,8 s“).
/// </summary>
procedure AddSteps(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup;
  const AView: TAtlasStepView);
var
  mRow: TAtlasStepRow;
  mParent: Pointer;
begin
  mParent := nil;
  if not AView.Open then
  begin
    AMessages.AddToolMessage('', TAtlasBuildPipelineSteps.RunHeadline(AView.Count, AView.TotalMs),
      TAtlasIdeBuildSummary.cMessageGroup, 0, 0, nil, mParent, AGroup);
  end;
  for mRow in AView.Rows do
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
  const AView: TAtlasStepView; const ACompare: TAtlasCompareView);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
  mLineRef: Pointer;
  mTarget: TAtlasCompilerMessage;
  mText: string;
begin
  if not (ASummary or AView.Rejected or AView.Shown) then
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
  AddCompare(mMessages, mGroup, ACompare);
  if AView.Shown then
  begin
    AddSteps(mMessages, mGroup, AView);
  end;
  // Nur ein Build, den Atlas anders bewertet als der Compiler, holt die Gruppe nach vorn.
  if AView.Rejected then
  begin
    mMessages.ShowMessageView(mGroup);
  end;
end;

class procedure TAtlasIdeBuildSummary.ReportCancelled(const AView: TAtlasStepView);
var
  mMessages: IOTAMessageServices;
begin
  if not AView.Shown or not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  AddSteps(mMessages, AtlasGroup(mMessages), AView);
end;

{ TAtlasIdeBuildStepsWatcher }

constructor TAtlasIdeBuildStepsWatcher.Create(const AViewOf: TAtlasStepViewOfFunc);
begin
  inherited Create;
  FViewOf := AViewOf;
end;

procedure TAtlasIdeBuildStepsWatcher.CompileCancelled(const AProject: TAtlasCompileProject;
  const AReason: string);
var
  mView: TAtlasStepView;
begin
  mView := FViewOf(AProject);
  if not mView.Shown then
  begin
    Exit;
  end;
  // Base schreibt seine Meldung nach dem Ereignis; der Ablauf gehört darunter.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      TAtlasIdeBuildSummary.ReportCancelled(mView);
    end);
end;

end.

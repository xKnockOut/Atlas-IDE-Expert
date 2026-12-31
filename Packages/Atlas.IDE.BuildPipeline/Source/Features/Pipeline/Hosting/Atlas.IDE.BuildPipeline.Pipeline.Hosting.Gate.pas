/// <summary>Prüfung vor dem Kompilieren in der IDE: Units, Prüfung und Meldungen; entschieden wird in der
/// Logik.</summary>
/// <remarks>
/// Prüfung vor dem Kompilieren in der IDE (#529); Entscheidungen in Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate.
/// - Units: die Pascal-Dateien des Projekts (.pas, .dpr, .dpk) aus der IDE. Stand eines ungespeicherten Puffers ist
///   eine Prüfsumme seines Texts, sonst der Zeitstempel der Datei; Vergleichszeit ist die Ausgabedatei des Projekts
///   (TargetName).
/// - Prüfung je Unit über den laufenden Server: zuerst bekommt er den Text des Puffers (#395, auch ungespeichert), dann
///   textDocument/diagnostic mit der verbleibenden Zeit. Ohne laufende Sitzung prüft Atlas nicht und startet den Server
///   dafür auch nicht.
/// - Meldungen: Atlas-Gruppe des Meldungsfensters, eine Kopfzeile, je Treffer eine Zeile mit Datei und Position
///   (Doppelklick springt hin), dazu Abbruch, bewusstes Übergehen bzw. das Zeitlimit (einmal je Sitzung). Fehlende
///   Begleitänderungen (#3921) stehen in derselben Gruppe, ohne das Fenster nach vorn zu holen. Den Teilnehmer an den
///   Compile-Ereignissen setzt die Shell aus diesen Teilen und der Logik zusammen
///   (Atlas.IDE.BuildPipeline.Shell.Gate). Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Gate;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate;

type
  /// <summary>Was die Meldung außer Projekt und Befunden wissen muss.</summary>
  TAtlasIdeGateReport = record
    Outcome: TAtlasGateOutcome;
    /// <summary>Zahl der geprüften Units.</summary>
    CheckedUnits: Integer;
    /// <summary>> 0: dazu der Hinweis auf das Zeitlimit (ms), 0 ohne Hinweis.</summary>
    TimeoutNoticeMs: Integer;
    /// <summary>Stufe und Branch, wenn sie aus build.gateByBranch kommt (#2634).</summary>
    Level: TAtlasGateLevel;
    /// <summary>Atlas fragt nach dem Abbruch (#2639); die Meldung nennt dann nicht das Übergehen binnen 10 s.
    /// </summary>
    Asking: Boolean;
  end;

  /// <summary>Was der Teilnehmer der Prüfung (Logik) von der IDE braucht; die Shell setzt ihn damit zusammen.
  /// </summary>
  TAtlasIdeBuildGate = class
  public const
    cMessageGroup = 'Atlas';
  public
    /// <summary>Quelltexte von AProject: die Pascal-Units unter den Modulen (AIsPascal sagt, welche zählen) und der
    /// Projektquelltext (.dpr/.dpk); leer, wenn AProject nil ist.</summary>
    class function SourceFiles(const AProject: IOTAProject; const AIsPascal: TFunc<string, Boolean>):
      TArray<string>; static;
    /// <summary>Pascal-Units von AProject mit ihrem Stand und die Änderungszeit von AOutputFile (0 ohne); AIsPascal
    /// sagt, welche Moduldateien zählen. False, wenn AProject nil ist.</summary>
    class function ReadUnits(const AProject: IOTAProject; const AOutputFile: string;
      const AIsPascal: TFunc<string, Boolean>; out AUnits: TAtlasGateUnits; out AOutputTime: TDateTime): Boolean;
      static;
    /// <summary>Befunde einer Unit über ASession (Puffer der IDE zuerst); False ohne Sitzung, bei Zeitlimit oder
    /// Fehler des Servers.</summary>
    class function CheckUnit(const ASession: TLspSession; const AFileName: string; ATimeoutMs: Integer;
      out AProblems: TArray<TAtlasProblem>): Boolean; static;
    /// <summary>Ergebnis im Meldungsfenster; liefert bei Blocked den Grund für den Abbruch.</summary>
    class function Report(const AProject: TAtlasCompileProject; const AFindings: TAtlasGateFindings;
      const AReport: TAtlasIdeGateReport): string; static;
    /// <summary>Fehlende Begleitänderungen aus AAnswer im Meldungsfenster bzw. warum sie nicht geprüft wurden (#3921);
    /// das Fenster kommt dafür nicht nach vorn.</summary>
    class procedure ReportCoChange(const AProject: TAtlasCompileProject;
      const AAnswer: TAtlasGateCoChangeAnswer); static;
    /// <summary>Eine Zeile in der Atlas-Gruppe des Meldungsfensters; das Fenster wird gezeigt, wenn AShow (#2639).
    /// </summary>
    class procedure Note(const AText: string; AShow: Boolean); static;
    /// <summary>Atlas-Gruppe des Meldungsfensters zeigen (die Befunde stehen schon darin).</summary>
    class procedure ShowMessages; static;
  end;

implementation

uses
  System.Hash,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

function MessageServices(out AMessages: IOTAMessageServices; out AGroup: IOTAMessageGroup): Boolean;
begin
  AGroup := nil;
  Result := Supports(BorlandIDEServices, IOTAMessageServices, AMessages);
  if not Result then
  begin
    Exit;
  end;
  // Gruppe nicht dauerhaft halten (Hinweis in ToolsAPI); bei Bedarf neu anlegen.
  AGroup := AMessages.GetGroup(TAtlasIdeBuildGate.cMessageGroup);
  if AGroup = nil then
  begin
    AGroup := AMessages.AddMessageGroup(TAtlasIdeBuildGate.cMessageGroup);
  end;
end;

/// <summary>Stand einer Unit: ungespeicherter Puffer = Prüfsumme, sonst Zeitstempel der Datei. False ohne Datei
/// und Puffer.</summary>
function UnitState(const AFileName: string; out AUnit: TAtlasGateUnit): Boolean;
var
  mBuffer: IOTAEditBuffer;
  mText: string;
  mAge: TDateTime;
begin
  AUnit := Default(TAtlasGateUnit);
  AUnit.FileName := AFileName;
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if (mBuffer <> nil) and mBuffer.IsModified then
  begin
    mText := TAtlasEditorBuffer.Text(mBuffer);
    AUnit.Stamp := Format('b:%d:%x', [Length(mText), THashBobJenkins.GetHashValue(mText)]);
    AUnit.ModifiedAt := Now;
    Exit(True);
  end;
  Result := FileAge(AFileName, mAge);
  if Result then
  begin
    AUnit.Stamp := 'd:' + FloatToStr(mAge, TFormatSettings.Invariant);
    AUnit.ModifiedAt := mAge;
  end;
end;

class function TAtlasIdeBuildGate.SourceFiles(const AProject: IOTAProject;
  const AIsPascal: TFunc<string, Boolean>): TArray<string>;
var
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  if AProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AProject.GetModuleCount - 1 do
  begin
    mName := AProject.GetModule(mIndex).FileName;
    if (mName <> '') and AIsPascal(mName) then
    begin
      Result := Result + [mName];
    end;
  end;
  // Projektquelltext (.dpr/.dpk) steht nicht unter den Modulen des Projekts.
  for mIndex := 0 to AProject.ModuleFileCount - 1 do
  begin
    mName := AProject.ModuleFileEditors[mIndex].FileName;
    if TAtlasIdeFiles.IsProjectSource(mName) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

class function TAtlasIdeBuildGate.ReadUnits(const AProject: IOTAProject; const AOutputFile: string;
  const AIsPascal: TFunc<string, Boolean>; out AUnits: TAtlasGateUnits; out AOutputTime: TDateTime): Boolean;
var
  mName: string;
  mItem: TAtlasGateUnit;
begin
  AUnits := nil;
  AOutputTime := 0;
  Result := AProject <> nil;
  if not Result then
  begin
    Exit;
  end;
  for mName in SourceFiles(AProject, AIsPascal) do
  begin
    if UnitState(mName, mItem) then
    begin
      AUnits := AUnits + [mItem];
    end;
  end;
  if (AOutputFile = '') or not FileAge(AOutputFile, AOutputTime) then
  begin
    AOutputTime := 0;
  end;
end;

class function TAtlasIdeBuildGate.CheckUnit(const ASession: TLspSession; const AFileName: string;
  ATimeoutMs: Integer; out AProblems: TArray<TAtlasProblem>): Boolean;
var
  mBuffer: IOTAEditBuffer;
  mAnswer: TLspDiagnosticReport;
begin
  AProblems := nil;
  Result := False;
  if ASession = nil then
  begin
    Exit;
  end;
  try
    // Puffer der IDE zuerst (#395): Geprüft wird, was gleich kompiliert wird, auch ungespeichert.
    mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
    if mBuffer <> nil then
    begin
      ASession.Sync(AFileName, TAtlasEditorBuffer.Text(mBuffer));
    end;
    mAnswer := ASession.DocumentDiagnostics(AFileName, '', Cardinal(ATimeoutMs));
    AProblems := mAnswer.Problems;
    Result := True;
  except
    // Zeitlimit oder Server weg: Unit nicht geprüft, der Compile läuft (#493).
    on ELspClientError do
      Result := False;
  end;
end;

/// <summary>Kopfzeile ATitle und je Treffer eine Zeile „[Regel] Meldung“ mit Datei und Position.</summary>
procedure AddFindings(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup; const ATitle: string;
  const AFindings: TAtlasGateFindings);
var
  mLineRef: Pointer;
  mFinding: TAtlasGateFinding;
  mText: string;
begin
  AMessages.AddTitleMessage(ATitle, AGroup);
  for mFinding in AFindings do
  begin
    mText := mFinding.Problem.Message;
    if mFinding.Problem.Code <> '' then
    begin
      mText := '[' + mFinding.Problem.Code + '] ' + mText;
    end;
    AMessages.AddToolMessage(mFinding.FileName, mText, 'Atlas', mFinding.Problem.StartLine + 1,
      mFinding.Problem.StartCharacter + 1, nil, mLineRef, AGroup);
  end;
end;

class procedure TAtlasIdeBuildGate.ReportCoChange(const AProject: TAtlasCompileProject;
  const AAnswer: TAtlasGateCoChangeAnswer);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if AAnswer.Unanswered then
  begin
    Note(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.GateCoChangeUnanswered), False);
  end
  else if AAnswer.Note <> '' then
  begin
    Note(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.GateCoChangeSkipped, [AAnswer.Note]), False);
  end;
  if (Length(AAnswer.Findings) > 0) and MessageServices(mMessages, mGroup) then
  begin
    AddFindings(mMessages, mGroup, TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.GateCoChangeFindings,
      [Length(AAnswer.Findings), ExtractFileName(AProject.FileName)]), AAnswer.Findings);
  end;
end;

class function TAtlasIdeBuildGate.Report(const AProject: TAtlasCompileProject; const AFindings: TAtlasGateFindings;
  const AReport: TAtlasIdeGateReport): string;
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  Result := '';
  if AReport.Outcome = TAtlasGateOutcome.Blocked then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.GateBlockReason, [Length(AFindings)]);
  end;
  if not MessageServices(mMessages, mGroup) then
  begin
    Exit;
  end;
  if Length(AFindings) > 0 then
  begin
    AddFindings(mMessages, mGroup, TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.GateFindings,
      [Length(AFindings), ExtractFileName(AProject.FileName), AReport.CheckedUnits]) +
      TAtlasBuildPipelineTexts.Origin(AReport.Level), AFindings);
  end;
  case AReport.Outcome of
    TAtlasGateOutcome.Blocked:
      mMessages.AddTitleMessage(TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Gate, AReport.Level,
        AReport.Asking), mGroup);
    TAtlasGateOutcome.Overridden:
      mMessages.AddTitleMessage(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.GateOverridden), mGroup);
    TAtlasGateOutcome.Passed, TAtlasGateOutcome.Reported, TAtlasGateOutcome.TimedOut: ;
  end;
  if AReport.TimeoutNoticeMs > 0 then
  begin
    mMessages.AddTitleMessage(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.GateTimedOut,
      [AReport.TimeoutNoticeMs]), mGroup);
  end;
  mMessages.ShowMessageView(mGroup);
end;

class procedure TAtlasIdeBuildGate.Note(const AText: string; AShow: Boolean);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if not MessageServices(mMessages, mGroup) then
  begin
    Exit;
  end;
  mMessages.AddTitleMessage(AText, mGroup);
  if AShow then
  begin
    mMessages.ShowMessageView(mGroup);
  end;
end;

class procedure TAtlasIdeBuildGate.ShowMessages;
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if MessageServices(mMessages, mGroup) then
  begin
    mMessages.ShowMessageView(mGroup);
  end;
end;

end.

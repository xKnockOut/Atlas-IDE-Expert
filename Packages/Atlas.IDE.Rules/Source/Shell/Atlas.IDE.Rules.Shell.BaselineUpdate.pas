/// <summary>Baseline des Projekts im Modul Prüfregeln: aktualisieren und Compilermeldungen aufnehmen.</summary>
/// <remarks>
/// Baseline des Projekts im Modul Prüfregeln (#97, #1455):
/// - „Baseline des Projekts aktualisieren“ (Atlas.UpdateBaseline): nennt vorher
///   die Einträge ohne Datei und fragt nach, dann lässt der Server
///   (atlas.updateBaseline) alle Dateien des aktiven Projekts prüfen und die
///   Baseline schreiben. Die Zähler stehen danach in der Meldungsansicht, den
///   neuen Stand schreibt das Modul in die Projekt-Zusammenfassung von Base
///   (TAtlasIdeProjectSummaries, Projektverlauf #758).
///   StartUpdate ist zugleich IAtlasBaselineSource für die Einrichtung (#759).
/// - „Aktuelle Compilermeldungen in die Basislinie“ (#530): Warnungen und
///   Hinweise des letzten Builds des aktiven Projekts
///   (TAtlasIdeLastBuildMessages.Current) über atlas.baselineCompilerMessages.
/// Beide sind mit BaselineUpdate (baseline.update) abschaltbar. Befehle an den
/// Server gehen über TAtlasIdeHost: Antworten kommen im Hauptthread und nur,
/// solange das Modul angemeldet ist (Regel 3). Den Stand der Datei danach liest
/// das Modul deshalb im Hauptthread; das geschieht einmal je Aktualisieren,
/// das der Benutzer anstößt (vorher liest es ihn für die Rückfrage ebenso).
/// Install setzt den Scope des Moduls, Uninstall nimmt ihn zurück. Die Unit
/// steht in der Shell, weil sie nur Dienste von Base zusammensetzt: Auswertung
/// der Baseline, Projekt-Zusammenfassung, letzte Compilermeldungen und Server.</remarks>
unit Atlas.IDE.Rules.Shell.BaselineUpdate;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Rules;

type
  TAtlasIdeRulesBaseline = class
  private class var
    FScope: IAtlasModuleScope;
  public
    /// <summary>Scope des Moduls merken; Befehle an den Server laufen über ihn.</summary>
    class procedure Install(const AScope: IAtlasModuleScope); static;
    /// <summary>Scope vergessen; danach erreicht nichts mehr das Modul.</summary>
    class procedure Uninstall; static;
    /// <summary>baseline.update an.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Baseline von AProject über den Server aktualisieren; ADone darf nil sein. '' = gestartet, sonst
    /// der Grund.</summary>
    class function StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string; static;
    /// <summary>Befehl „Baseline des Projekts aktualisieren“ für das aktive Projekt.</summary>
    class procedure UpdateActiveProject; static;
    /// <summary>Befehl „Aktuelle Compilermeldungen in die Basislinie“ für das aktive Projekt.</summary>
    class procedure AddCompilerMessages; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Verdict,
  Atlas.Plugin.Projects.Baseline,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.Plugin.Build.LastMessages,
  Atlas.IDE.Rules.Shell.BaselineTexts,
  Atlas.IDE.Rules.Shell.Settings,
  Atlas.ToolsApi.Files.Service;

const
  /// <summary>Höchstens so viele Pfade in Rückfrage und Meldung; der Rest als „… und n weitere“.</summary>
  cOrphanLines = 15;

/// <summary>Einträge ohne Datei als Zeilen „Pfad (n Treffer)“, höchstens OrphanLines.</summary>
function OrphanText(const AOrphans: TArray<TAtlasBaselineOrphan>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AOrphans) do
  begin
    if mIndex = cOrphanLines then
    begin
      Result := Result + [TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateOrphansMore,
        [Length(AOrphans) - mIndex])];
      Break;
    end;
    Result := Result + [TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateOrphanLine,
      [AOrphans[mIndex].Path,
      AOrphans[mIndex].Count])];
  end;
end;

/// <summary>Ergebnis von atlas.updateBaseline in der Meldungsansicht: zuerst die entfernten Einträge ohne Datei mit
/// Pfaden, dann die Zähler. Nur dort, nicht im Plugin-Protokoll: Es enthält Pfade.</summary>
procedure ReportUpdate(const AUpdate: TAtlasBaselineUpdate);
var
  mLine: string;
begin
  if AUpdate.OrphanCount > 0 then
  begin
    TAtlasIdeHost.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateOrphans,
      [AUpdate.OrphanCount]));
    for mLine in OrphanText(AUpdate.Orphans) do
    begin
      TAtlasIdeHost.Message(mLine);
    end;
  end;
  TAtlasIdeHost.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateDone, [AUpdate.FileName,
    AUpdate.Total,
    AUpdate.Files, AUpdate.Added, AUpdate.Removed, AUpdate.Unchanged]));
  if AUpdate.Completed > 0 then
  begin
    TAtlasIdeHost.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateCompleted,
      [AUpdate.Completed]));
  end;
  // Die unbrauchbare bisherige Datei wurde nicht still ersetzt.
  if AUpdate.SetAside <> '' then
  begin
    TAtlasIdeHost.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateSetAside,
      [AUpdate.SetAside]));
  end;
end;

/// <summary>Neuer Stand der Baseline in die Projekt-Zusammenfassung (Projektverlauf #758).</summary>
procedure NotifyUpdated(const AProject: string; const AUpdate: TAtlasBaselineUpdate;
  const AState: TAtlasBaselineState);
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Palette,
      procedure
      begin
        TAtlasIdeProjectSummaries.Current.RecordBaseline(AProject, AState, AUpdate,
          TAtlasIdeProjectSummaries.StampUtc);
      end);
  end;
end;

/// <summary>Der Server schrieb außerhalb des Projektordners: nur der Stand im Projektordner.</summary>
procedure NotifyMeasured(const AProject: string; const AState: TAtlasBaselineState);
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Palette,
      procedure
      begin
        TAtlasIdeProjectSummaries.Current.RecordBaseline(AProject, AState, TAtlasIdeProjectSummaries.StampUtc);
      end);
  end;
end;

/// <summary>Antwort von atlas.updateBaseline auswerten (Hauptthread).</summary>
procedure UpdateAnswered(const AProject, AAnswer: string; const ADone: TAtlasBaselineUpdateDone);
var
  mUpdate: TAtlasBaselineUpdate;
  mState: TAtlasBaselineState;
begin
  if not TAtlasProjectBaselines.FromServer(AAnswer, mUpdate) then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
    if Assigned(ADone) then
    begin
      ADone(False, 0, 0, TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
    end;
    Exit;
  end;
  ReportUpdate(mUpdate);
  // Nicht im Projektordner geschrieben (#758): Verlauf und Einrichtung lesen weiter dort.
  if TAtlasProjectBaselines.WrittenElsewhere(AProject, mUpdate.FileName) then
  begin
    TAtlasIdeHost.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateElsewhere,
      [ExtractFileDir(mUpdate.FileName),
      ExtractFileDir(AProject)]));
    // Zähler des Servers gehören zur anderen Datei: nur den Stand im Projektordner melden.
    mState := TAtlasProjectBaselines.StateOnDisk(ExtractFileDir(AProject));
    NotifyMeasured(AProject, mState);
    if Assigned(ADone) then
    begin
      ADone(False, 0, 0, TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.WelcomeSetupBaselineElsewhere));
    end;
    Exit;
  end;
  mState := TAtlasProjectBaselines.StateOnDisk(ExtractFileDir(mUpdate.FileName));
  NotifyUpdated(AProject, mUpdate, mState);
  if Assigned(ADone) then
  begin
    ADone(True, mUpdate.Total, mUpdate.Files, '');
  end;
end;

/// <summary>Rückruf für die Antwort; eigene Routine, damit der Rahmen nur Projekt und ADone hält.</summary>
function UpdateAnswer(const AProject: string; const ADone: TAtlasBaselineUpdateDone): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mAnswer: string;
    begin
      mAnswer := AAnswer;
      TAtlasGuard.Run(TAtlasFeature.Palette,
        procedure
        begin
          UpdateAnswered(AProject, mAnswer, ADone);
        end);
    end;
end;

{ TAtlasIdeRulesBaseline }

class procedure TAtlasIdeRulesBaseline.Install(const AScope: IAtlasModuleScope);
begin
  FScope := AScope;
end;

class procedure TAtlasIdeRulesBaseline.Uninstall;
begin
  FScope := nil;
end;

class function TAtlasIdeRulesBaseline.Enabled: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.BaselineUpdate;
end;

class function TAtlasIdeRulesBaseline.StartUpdate(const AProject: string;
  const ADone: TAtlasBaselineUpdateDone): string;
begin
  Result := '';
  // Startet den Server bei Bedarf; der Befehl selbst läuft im Hintergrund.
  if (FScope = nil) or (TAtlasIdeHost.ActiveSession = nil) then
  begin
    Exit(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
  end;
  if not TAtlasIdeHost.RunCommandAsync(FScope, TAtlasFeature.Menu, TAtlasProjectBaselines.cCommand,
    TAtlasProjectBaselines.Arguments(TLspSession.PathToUri(AProject)), TAtlasProjectBaselines.cTimeoutMs,
    UpdateAnswer(AProject, ADone)) then
  begin
    // Ein Befehl im Hintergrund läuft schon (etwa die Werte nach einem Build): später noch einmal.
    Result := TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateBusy);
  end;
end;

class procedure TAtlasIdeRulesBaseline.UpdateActiveProject;
var
  mFileName, mReason: string;
  mState: TAtlasBaselineState;
begin
  // Abgeschaltet: auch über Tastenkürzel oder „Ausprobieren“ nichts tun.
  if not Enabled then
  begin
    Exit;
  end;
  mFileName := TAtlasIdeFiles.ActiveProjectFile;
  if mFileName = '' then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateNoProject));
    Exit;
  end;
  if TAtlasIdeHost.ActiveSession = nil then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
    Exit;
  end;
  // Einträge ohne Datei nennen, bevor das Aktualisieren sie entfernt (umbenannte oder verschobene Dateien).
  mState := TAtlasProjectBaselines.StateOnDisk(ExtractFileDir(mFileName));
  if (mState.OrphanCount > 0) and (MessageDlg(TAtlasRulesBaselineStrings.Fmt(
    TAtlasRulesBaselineTextId.BaselineUpdateConfirm, [mState.OrphanCount, sLineBreak +
    string.Join(sLineBreak, OrphanText(mState.Orphans)) + sLineBreak + sLineBreak]), mtConfirmation, [mbYes, mbNo],
    0) <> mrYes) then
  begin
    Exit;
  end;
  mReason := StartUpdate(mFileName, nil);
  if mReason = '' then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateRunning));
  end
  else
  begin
    TAtlasIdeHost.Warning(mReason);
  end;
end;

/// <summary>Antwort von atlas.baselineCompilerMessages (#530) in der Meldungsansicht.</summary>
procedure ReportCompilerBaseline(AAnswer: string);
var
  mValue: TJSONValue;
  mAdded: TAtlasCompilerBaselineAdd;
  mValid: Boolean;
begin
  mValue := nil;
  if AAnswer <> '' then
  begin
    mValue := TJSONValue.ParseJSONValue(AAnswer);
  end;
  try
    mValid := TAtlasCompilerBaselineAdd.FromServer(mValue, mAdded);
  finally
    mValue.Free;
  end;
  if not mValid then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineFailed));
    Exit;
  end;
  TAtlasIdeHost.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineDone,
    [mAdded.FileName, mAdded.Total,
    mAdded.Added, mAdded.Removed, mAdded.Unchanged]));
  if mAdded.Skipped > 0 then
  begin
    TAtlasIdeHost.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineSkipped,
      [mAdded.Skipped]));
  end;
end;

class procedure TAtlasIdeRulesBaseline.AddCompilerMessages;
var
  mFileName: string;
  mSummary: TAtlasIdeLastBuildMessages;
  mMessages: TArray<TAtlasCompilerMessage>;
begin
  mSummary := TAtlasIdeLastBuildMessages.Current;
  if (FScope = nil) or (mSummary = nil) or not Enabled then
  begin
    Exit;
  end;
  mFileName := TAtlasIdeFiles.ActiveProjectFile;
  if mFileName = '' then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineNoProject));
    Exit;
  end;
  mMessages := mSummary.Baselinable(mFileName);
  if Length(mMessages) = 0 then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineNone,
      [ExtractFileName(mFileName)]));
    Exit;
  end;
  // Startet den Server bei Bedarf; der Befehl selbst läuft nebenläufig im Hintergrund.
  if (TAtlasIdeHost.ActiveSession = nil) or not TAtlasIdeHost.RunServerCommandAsync(FScope, TAtlasFeature.Menu,
    TAtlasBuildVerdicts.cAddCommand, TAtlasBuildVerdicts.Arguments(TLspSession.PathToUri(mFileName), mMessages),
    TAtlasBuildVerdicts.cAddTimeoutMs, ReportCompilerBaseline) then
  begin
    TAtlasIdeHost.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineFailed));
  end;
end;

end.

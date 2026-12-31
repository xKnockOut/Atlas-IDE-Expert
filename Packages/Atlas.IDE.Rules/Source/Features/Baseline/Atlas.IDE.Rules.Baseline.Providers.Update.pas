/// <summary>Baseline des Projekts im Modul Prüfregeln: aktualisieren und Compilermeldungen aufnehmen.</summary>
/// <remarks>
/// Baseline des Projekts im Modul Prüfregeln (#97, #1455):
/// - „Baseline des Projekts aktualisieren“ (Atlas.UpdateBaseline): nennt vorher die Einträge ohne Datei und fragt
///   nach, dann lässt der Server (atlas.updateBaseline) alle Dateien des aktiven Projekts prüfen und die Baseline
///   schreiben. Die Zähler stehen danach in der Meldungsansicht, der neue Stand geht an den Projektverlauf (#758).
///   Für die Einrichtung (#759) stellt Atlas.IDE.Rules.Baseline.Adapters.Source StartUpdate bereit.
/// - „Aktuelle Compilermeldungen in die Basislinie“ (#530): Warnungen und Hinweise des letzten Builds des aktiven
///   Projekts über atlas.baselineCompilerMessages.
/// Beide sind mit BaselineUpdate (baseline.update) abschaltbar. Server, Projekt, Rückfrage, Meldungen und
/// Projektverlauf reicht die Shell des Moduls als TAtlasBaselineUpdateServices herein; Antworten kommen im
/// Hauptthread und nur, solange das Modul angemeldet ist (Regel 3). Den Stand der Datei danach liest das Modul
/// deshalb im Hauptthread; das geschieht einmal je Aktualisieren, das der Benutzer anstößt (vorher liest es ihn für
/// die Rückfrage ebenso).</remarks>
unit Atlas.IDE.Rules.Baseline.Providers.Update;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Projects.Baseline,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.Baseline.Contract;

type
  /// <summary>Befehl an den Server im Hintergrund; ADone läuft im Hauptthread und nur, solange das Modul angemeldet
  /// ist. False = nicht gestartet.</summary>
  TAtlasBaselineAsk = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>Warnungen und Hinweise des letzten Builds von AProject, die in die Baseline können; False, solange es
  /// keine Zusammenfassung des letzten Builds gibt.</summary>
  TAtlasBaselineMessages = reference to function(const AProject: string;
    out AMessages: TArray<TAtlasCompilerMessage>): Boolean;
  /// <summary>Stand der Baseline von AProject nach dem Aktualisieren an den Projektverlauf.</summary>
  TAtlasBaselineRecorded = reference to procedure(const AProject: string; const AState: TAtlasBaselineState;
    const AUpdate: TAtlasBaselineUpdate);
  /// <summary>Nur der Stand der Datei im Projektordner von AProject an den Projektverlauf.</summary>
  TAtlasBaselineMeasured = reference to procedure(const AProject: string; const AState: TAtlasBaselineState);

  /// <summary>Was das Aktualisieren von Base braucht; die Shell des Moduls setzt es.</summary>
  TAtlasBaselineUpdateServices = record
    /// <summary>baseline.update an.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Startet den Server bei Bedarf; False ohne Server.</summary>
    ServerReady: TFunc<Boolean>;
    /// <summary>Der eine Hintergrundbefehl, den sich alle teilen; False auch, wenn schon einer läuft.</summary>
    Ask: TAtlasBaselineAsk;
    /// <summary>Befehl nebenläufig zu anderen.</summary>
    AskParallel: TAtlasBaselineAsk;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Hinweis an den Benutzer.</summary>
    Warning: TProc<string>;
    /// <summary>Rückfrage; True mit „Ja“.</summary>
    Confirm: TFunc<string, Boolean>;
    Messages: TAtlasBaselineMessages;
    Recorded: TAtlasBaselineRecorded;
    Measured: TAtlasBaselineMeasured;
  end;

  TAtlasRulesBaselineUpdate = class(TInterfacedObject, IAtlasBaselineCommands)
  private
    FServices: TAtlasBaselineUpdateServices;
  public
    /// <summary>Baseline-Befehle mit den Diensten AServices der IDE.</summary>
    constructor Create(const AServices: TAtlasBaselineUpdateServices);
    /// <inheritdoc/>
    function StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure UpdateActiveProject;
    /// <inheritdoc/>
    procedure AddCompilerMessages;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Build.Verdict,
  Atlas.IDE.Rules.Baseline.Internals.UpdateTexts;

const
  /// <summary>Höchstens so viele Pfade in Rückfrage und Meldung; der Rest als „… und n weitere“.</summary>
  cOrphanLines = 15;

/// <summary>Einträge ohne Datei als Zeilen „Pfad (n Treffer)“, höchstens cOrphanLines.</summary>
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
procedure ReportUpdate(const AServices: TAtlasBaselineUpdateServices; const AUpdate: TAtlasBaselineUpdate);
var
  mLine: string;
begin
  if AUpdate.OrphanCount > 0 then
  begin
    AServices.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateOrphans,
      [AUpdate.OrphanCount]));
    for mLine in OrphanText(AUpdate.Orphans) do
    begin
      AServices.Message(mLine);
    end;
  end;
  AServices.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateDone, [AUpdate.FileName,
    AUpdate.Total,
    AUpdate.Files, AUpdate.Added, AUpdate.Removed, AUpdate.Unchanged]));
  if AUpdate.Completed > 0 then
  begin
    AServices.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateCompleted,
      [AUpdate.Completed]));
  end;
  // Die unbrauchbare bisherige Datei wurde nicht still ersetzt.
  if AUpdate.SetAside <> '' then
  begin
    AServices.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateSetAside,
      [AUpdate.SetAside]));
  end;
end;

/// <summary>Antwort von atlas.updateBaseline auswerten (Hauptthread).</summary>
procedure UpdateAnswered(const AServices: TAtlasBaselineUpdateServices; const AProject, AAnswer: string;
  const ADone: TAtlasBaselineUpdateDone);
var
  mUpdate: TAtlasBaselineUpdate;
  mState: TAtlasBaselineState;
begin
  if not TAtlasProjectBaselines.FromServer(AAnswer, mUpdate) then
  begin
    AServices.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
    if Assigned(ADone) then
    begin
      ADone(False, 0, 0, TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
    end;
    Exit;
  end;
  ReportUpdate(AServices, mUpdate);
  // Nicht im Projektordner geschrieben (#758): Verlauf und Einrichtung lesen weiter dort.
  if TAtlasProjectBaselines.WrittenElsewhere(AProject, mUpdate.FileName) then
  begin
    AServices.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.BaselineUpdateElsewhere,
      [ExtractFileDir(mUpdate.FileName),
      ExtractFileDir(AProject)]));
    // Zähler des Servers gehören zur anderen Datei: nur den Stand im Projektordner melden.
    mState := TAtlasProjectBaselines.StateOnDisk(ExtractFileDir(AProject));
    AServices.Measured(AProject, mState);
    if Assigned(ADone) then
    begin
      ADone(False, 0, 0, TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.WelcomeSetupBaselineElsewhere));
    end;
    Exit;
  end;
  mState := TAtlasProjectBaselines.StateOnDisk(ExtractFileDir(mUpdate.FileName));
  AServices.Recorded(AProject, mState, mUpdate);
  if Assigned(ADone) then
  begin
    ADone(True, mUpdate.Total, mUpdate.Files, '');
  end;
end;

/// <summary>Rückruf für die Antwort; eigene Routine, damit der Rahmen nur Dienste, Projekt und ADone
/// hält.</summary>
function UpdateAnswer(const AServices: TAtlasBaselineUpdateServices; const AProject: string;
  const ADone: TAtlasBaselineUpdateDone): TProc<string>;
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
          UpdateAnswered(AServices, AProject, mAnswer, ADone);
        end);
    end;
end;

/// <summary>Antwort von atlas.baselineCompilerMessages (#530) in der Meldungsansicht.</summary>
procedure ReportCompilerBaseline(const AServices: TAtlasBaselineUpdateServices; const AAnswer: string);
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
    AServices.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineFailed));
    Exit;
  end;
  AServices.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineDone,
    [mAdded.FileName, mAdded.Total,
    mAdded.Added, mAdded.Removed, mAdded.Unchanged]));
  if mAdded.Skipped > 0 then
  begin
    AServices.Message(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineSkipped,
      [mAdded.Skipped]));
  end;
end;

/// <summary>Rückruf für die Antwort auf die Compilermeldungen.</summary>
function CompilerAnswer(const AServices: TAtlasBaselineUpdateServices): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      ReportCompilerBaseline(AServices, AAnswer);
    end;
end;

{ TAtlasRulesBaselineUpdate }

constructor TAtlasRulesBaselineUpdate.Create(const AServices: TAtlasBaselineUpdateServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasRulesBaselineUpdate.Enabled: Boolean;
begin
  Result := FServices.Enabled();
end;

function TAtlasRulesBaselineUpdate.StartUpdate(const AProject: string;
  const ADone: TAtlasBaselineUpdateDone): string;
begin
  Result := '';
  if not FServices.ServerReady() then
  begin
    Exit(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
  end;
  if not FServices.Ask(TAtlasProjectBaselines.cCommand,
    TAtlasProjectBaselines.Arguments(TLspSession.PathToUri(AProject)), TAtlasProjectBaselines.cTimeoutMs,
    UpdateAnswer(FServices, AProject, ADone)) then
  begin
    // Ein Befehl im Hintergrund läuft schon (etwa die Werte nach einem Build): später noch einmal.
    Result := TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateBusy);
  end;
end;

procedure TAtlasRulesBaselineUpdate.UpdateActiveProject;
var
  mFileName, mReason: string;
  mState: TAtlasBaselineState;
begin
  // Abgeschaltet: auch über Tastenkürzel oder „Ausprobieren“ nichts tun.
  if not Enabled then
  begin
    Exit;
  end;
  mFileName := FServices.ActiveProject();
  if mFileName = '' then
  begin
    FServices.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateNoProject));
    Exit;
  end;
  if not FServices.ServerReady() then
  begin
    FServices.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateFailed));
    Exit;
  end;
  // Einträge ohne Datei nennen, bevor das Aktualisieren sie entfernt (umbenannte oder verschobene Dateien).
  mState := TAtlasProjectBaselines.StateOnDisk(ExtractFileDir(mFileName));
  if (mState.OrphanCount > 0) and not FServices.Confirm(TAtlasRulesBaselineStrings.Fmt(
    TAtlasRulesBaselineTextId.BaselineUpdateConfirm, [mState.OrphanCount, sLineBreak +
    string.Join(sLineBreak, OrphanText(mState.Orphans)) + sLineBreak + sLineBreak])) then
  begin
    Exit;
  end;
  mReason := StartUpdate(mFileName, nil);
  if mReason = '' then
  begin
    FServices.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.BaselineUpdateRunning));
  end
  else
  begin
    FServices.Warning(mReason);
  end;
end;

procedure TAtlasRulesBaselineUpdate.AddCompilerMessages;
var
  mFileName: string;
  mMessages: TArray<TAtlasCompilerMessage>;
begin
  if not Enabled then
  begin
    Exit;
  end;
  mFileName := FServices.ActiveProject();
  if not FServices.Messages(mFileName, mMessages) then
  begin
    Exit;
  end;
  if mFileName = '' then
  begin
    FServices.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineNoProject));
    Exit;
  end;
  if Length(mMessages) = 0 then
  begin
    FServices.Warning(TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.CompilerBaselineNone,
      [ExtractFileName(mFileName)]));
    Exit;
  end;
  if not FServices.ServerReady() or not FServices.AskParallel(TAtlasBuildVerdicts.cAddCommand,
    TAtlasBuildVerdicts.Arguments(TLspSession.PathToUri(mFileName), mMessages),
    TAtlasBuildVerdicts.cAddTimeoutMs, CompilerAnswer(FServices)) then
  begin
    FServices.Warning(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.CompilerBaselineFailed));
  end;
end;

end.

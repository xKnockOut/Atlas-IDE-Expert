/// <summary>Setzt die Befehle prepare und apply von AtlasUpdate um.</summary>
/// <remarks>
/// Hosted-Feature Update (#1519). Beide Befehle startet das Plugin:
/// - prepare: unsichtbar aus der laufenden IDE; Stand in state.json.
/// - apply: sichtbare Konsole nach dem Schließen der IDE; Ergebnis in result.json. Ist der Atlas-Ordner nicht
///   beschreibbar, wird nicht erhöht neu gestartet: Ein anderes Administratorkonto hätte ein anderes
///   HKEY_CURRENT_USER und träfe die Known Packages des Benutzers nicht. Das Ergebnis ist dann elevation, und das
///   Plugin rät zur Installation unter %LOCALAPPDATA%\Programs\Atlas.</remarks>
unit Update.Providers.Runs;

interface

uses
  Atlas.Text.UpdateRun,
  Atlas.Common.Updates.Contract,
  Update.Contract;

type
  /// <summary>Vorbereiten und Einspielen eines Updates im Ordner Args.Staging.</summary>
  TUpdateRuns = class(TInterfacedObject, IUpdateRuns)
  private
    FArgs: TUpdateArguments;
    FHost: TUpdateHostAccess;
    /// <summary>Update-System, das zusätzlich in das Protokoll im Ordner des Updates schreibt.</summary>
    function NewSystem: TUpdateSystem;
    /// <summary>Hält das Scheitern mit dem Grund AReason in result.json fest; immer 1.</summary>
    function Refuse(const ASystem: TUpdateSystem; const AStage: TUpdateStage; const AReason, ADetail: string):
      Integer;
    /// <summary>Tauscht die Dateien des vorbereiteten Stands AStage.</summary>
    function Install(const ASystem: TUpdateSystem; const AStage: TUpdateStage): Integer;
  public
    /// <summary>AArgs: Kommandozeile von AtlasUpdate; AHost: Zugriff auf Dateien, Prozesse und Konsole.</summary>
    constructor Create(const AArgs: TUpdateArguments; const AHost: TUpdateHostAccess);
    /// <inheritdoc/>
    function Prepare: Integer;
    /// <inheritdoc/>
    function Apply: Integer;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Update.Internals.Apply,
  Update.Internals.Prepare;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Befehle in beiden Sprachen.</summary>
  TUpdateRunsText = (NotReady, NotWritable, PressEnter);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TUpdateRunsText] of TAtlasText = (
    (De: 'Das Update ist nicht vorbereitet.'; En: 'The update has not been prepared.'),
    (De: 'In %s darf AtlasUpdate nicht schreiben.'; En: 'AtlasUpdate may not write to %s.'),
    (De: 'Eingabetaste schließt das Fenster.'; En: 'Press Enter to close this window.'));

{ TUpdateRuns }

constructor TUpdateRuns.Create(const AArgs: TUpdateArguments; const AHost: TUpdateHostAccess);
begin
  inherited Create;
  FArgs := AArgs;
  FHost := AHost;
end;

function TUpdateRuns.NewSystem: TUpdateSystem;
begin
  Result := FHost.NewSystem(TUpdateLayout.Join(FArgs.Staging, TUpdateLayout.cLogFile));
end;

function TUpdateRuns.Prepare: Integer;
var
  mPreparation: TUpdatePreparation;
begin
  mPreparation := TUpdatePreparation.Create(NewSystem, FArgs, FHost.ProgramFile);
  try
    Result := mPreparation.Run;
  finally
    mPreparation.Free;
  end;
end;

function TUpdateRuns.Refuse(const ASystem: TUpdateSystem; const AStage: TUpdateStage; const AReason,
  ADetail: string): Integer;
var
  mOutcome: TUpdateOutcome;
begin
  mOutcome := Default(TUpdateOutcome);
  mOutcome.Kind := TUpdateOutcomeKind.Failed;
  mOutcome.Version := AStage.Version;
  mOutcome.Reason := AReason;
  mOutcome.Detail := ADetail;
  ASystem.Files.WriteText(TUpdateLayout.Join(TUpdateFolders.RootOf(FArgs.Staging), TUpdateLayout.cResultFile),
    mOutcome.ToJson);
  Result := 1;
end;

function TUpdateRuns.Install(const ASystem: TUpdateSystem; const AStage: TUpdateStage): Integer;
var
  mInput: TUpdateApplyInput;
  mInstallation: TUpdateInstallation;
begin
  mInput := Default(TUpdateApplyInput);
  mInput.FilesDir := TUpdateFolders.FilesDir(FArgs.Staging);
  mInput.WorkDir := FArgs.Staging;
  mInput.RootDir := TUpdateFolders.RootOf(FArgs.Staging);
  mInput.Version := AStage.Version;
  mInput.Previous := AStage.Previous;
  mInput.Candidates := AStage.Candidates;
  mInstallation := TUpdateInstallation.Create(ASystem, FArgs, mInput);
  try
    Result := mInstallation.Run;
  finally
    mInstallation.Free;
  end;
end;

function TUpdateRuns.Apply: Integer;
var
  mSystem: TUpdateSystem;
  mStage: TUpdateStage;
begin
  mSystem := NewSystem;
  mStage := TUpdateStage.FromJson(mSystem.Files.ReadText(TUpdateLayout.Join(FArgs.Staging,
    TUpdateLayout.cStateFile)));
  if mStage.Phase <> TUpdatePhase.Ready then
  begin
    mSystem.Log(cTexts[TUpdateRunsText.NotReady].Text);
    Result := Refuse(mSystem, mStage, TUpdateErrors.cUnexpected, TUpdateLayout.cStateFile);
  end
  else if not mSystem.Files.CanWrite(FArgs.Target) then
  begin
    mSystem.Log(cTexts[TUpdateRunsText.NotWritable].Fmt([FArgs.Target]));
    Result := Refuse(mSystem, mStage, TUpdateErrors.cElevation, FArgs.Target);
  end
  else
  begin
    Result := Install(mSystem, mStage);
  end;
  if Result <> 0 then
  begin
    // Die Konsole schließt sonst sofort, und niemand liest den Grund.
    FHost.Console.Ask(cTexts[TUpdateRunsText.PressEnter].Text);
  end;
end;

initialization
  TAtlasTextTables.Add('Update.Runs', cTexts);

end.

/// <summary>Anfrage atlas/changedLines: geänderte Zeilen gegenüber einer Basis.</summary>
/// <remarks>
/// Host-Adapter der Anfrage atlas/changedLines (IJsonRpcFeature, #2405): Arbeitskopie der Datei der Anfrage
/// (textDocument.uri), ohne eine die ihres Arbeitsbereichs, Basis, Tage und Nicht-Übertragenes aus den Feldern base,
/// days und includeUncommitted; die geänderten Zeilen ermittelt Core.ChangedLines über git bzw. svn und
/// TChangedLinesReport schreibt die Antwort. Mit openDocuments gelten für offene Dokumente ihre Texte statt der
/// Dateien auf der Platte; onlyTexts sagt dazu, dass sich seit der letzten Anfrage nur Text geändert hat, dann gilt
/// der geladene Stand der Versionsverwaltung weiter. Die Ausnahme der Anfrage (kein Arbeitsbereich, keine
/// Arbeitskopie, Fehler von git) kommt als Fehler des Protokolls. Ist die Anfrage abgebrochen, startet git bzw. svn
/// nicht mehr.</remarks>
unit Adapters.JsonRpc.ChangedLines;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Core.ChangedLines,
  Adapters.JsonRpc.AffectedTests;

type
  /// <summary>Beantwortet atlas/changedLines; braucht von den Diensten der betroffenen Tests nur die Arbeitsbereiche
  /// und die Einstellungen, dazu die offenen Dokumente und den Zugriff auf git bzw. svn.</summary>
  TChangedLinesRequest = class(TInterfacedObject, IJsonRpcFeature)
  private
    FServices: TAffectedTestsServices;
  public
    /// <summary>Anfrage mit den Diensten AServices.</summary>
    constructor Create(const AServices: TAffectedTestsServices);
    /// <summary>Meldet die Anfrage nebenläufig an; der Handler hält die Dienste, nicht dieses Objekt.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Beantwortet atlas/changedLines mit den Parametern AParams; ACancellation bricht ab, AMemory behält den
    /// geladenen Stand für Anfragen mit onlyTexts (nil = nie).</summary>
    class function Handle(const AServices: TAffectedTestsServices; const AParams: TJSONValue;
      const ACancellation: IJsonRpcCancellationToken; const AMemory: ICoreChangedMemory): TJSONValue; static;
    /// <summary>Basis, Tage, Nicht-Übertragenes und offene Dokumente aus AParams; ohne Angabe der Abzweig, 30 Tage, mit
    /// Nicht-Übertragenem und nur die gespeicherten Dateien.</summary>
    class function QueryOf(AParams: TJSONObject; const AWorkingDir: string): TCoreChangedQuery; static;
  end;

implementation

uses
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Documents.Uris,
  Core.Workspace,
  Atlas.Common.History.ChangedLinesReport,
  Core.VersionControlChanges,
  Core.ChangesCheck,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  TChangedLinesRequestText = (UriMissing, NoWorkspace);
{$SCOPEDENUMS OFF}

const
  cDefaultDays = 30;
  cTexts: array[TChangedLinesRequestText] of TAtlasText = (
    (De: 'Feld "textDocument.uri" fehlt in %s'; En: 'Field "textDocument.uri" is missing in %s'),
    (De: 'Kein Arbeitsbereich zu %s'; En: 'No workspace for %s'));

/// <summary>Arbeitsordner des Arbeitsbereichs zu AUri; ohne Arbeitsbereich ein Fehler der Anfrage.</summary>
function WorkingDirOf(const AServices: TAffectedTestsServices; const AUri: string): string;
var
  mWorkspace: TCoreWorkspace;
begin
  System.TMonitor.Enter(AServices.Workspaces.Lock);
  try
    mWorkspace := AServices.Workspaces.Pick(TDocumentUris.ToPath(AUri));
    if mWorkspace = nil then
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
        cTexts[TChangedLinesRequestText.NoWorkspace].Fmt([AUri]));
    end;
    Result := mWorkspace.Root;
  finally
    System.TMonitor.Exit(AServices.Workspaces.Lock);
  end;
end;

{ TChangedLinesRequest }

constructor TChangedLinesRequest.Create(const AServices: TAffectedTestsServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TChangedLinesRequest.Attach(const ARegistrar: IJsonRpcRegistrar);
var
  mServices: TAffectedTestsServices;
  mMemory: ICoreChangedMemory;
begin
  mServices := FServices;
  mMemory := TCoreChangedMemory.Create;
  ARegistrar.RegisterConcurrentRequest(TChangedLinesReport.cMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := Handle(mServices, AParams, ACancellation, mMemory);
    end);
end;

class function TChangedLinesRequest.QueryOf(AParams: TJSONObject; const AWorkingDir: string): TCoreChangedQuery;
var
  mBase: string;
begin
  Result := Default(TCoreChangedQuery);
  Result.WorkingDir := AWorkingDir;
  if not AParams.TryGetValue<string>('base', mBase) then
  begin
    mBase := '';
  end;
  Result.Base := TChangedLinesReport.BaseOf(mBase);
  if not AParams.TryGetValue<string>('ref', Result.Ref) then
  begin
    Result.Ref := '';
  end;
  if not AParams.TryGetValue<Integer>('days', Result.Days) then
  begin
    Result.Days := cDefaultDays;
  end;
  if not AParams.TryGetValue<Boolean>('includeUncommitted', Result.IncludeUncommitted) then
  begin
    Result.IncludeUncommitted := True;
  end;
  Result.OpenDocuments := TJsonRead.Flag(AParams, 'openDocuments');
  Result.OnlyTexts := TJsonRead.Flag(AParams, 'onlyTexts');
end;

/// <summary>Ist die Anfrage zu ACancellation abgebrochen? Ohne Token nie.</summary>
function CancelledBy(const ACancellation: IJsonRpcCancellationToken): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := (ACancellation <> nil) and ACancellation.IsCancellationRequested;
    end;
end;

class function TChangedLinesRequest.Handle(const AServices: TAffectedTestsServices;
  const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken;
  const AMemory: ICoreChangedMemory): TJSONValue;
var
  mUri: string;
  mAccess: TCoreVcsAccess;
  mQuery: TCoreChangedQuery;
  mAnswer: TChangedLinesAnswer;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TChangedLinesRequestText.UriMissing].Fmt([TChangedLinesReport.cMethod]));
  end;
  mAccess := AServices.VcsAccess();
  mAccess.Cancelled := CancelledBy(ACancellation);
  mQuery := QueryOf(TJSONObject(AParams), WorkingDirOf(AServices, mUri));
  mQuery.FileName := TDocumentUris.ToPath(mUri);
  try
    if mQuery.OpenDocuments then
    begin
      mAnswer := TCoreChangedLines.RunWithEditor(mAccess, AServices.Settings.SettingsFor(mUri), mQuery,
        TCoreChangesCheck.TextsOf(AServices.Documents), AMemory, Now);
    end
    else
    begin
      mAnswer := TCoreChangedLines.Run(mAccess, AServices.Settings.SettingsFor(mUri), mQuery, Now);
    end;
  except
    on ECompilerCancelled do
      Exception.RaiseOuterException(EJsonRpcRequestCancelled.Create);
    on E: EVcsChanges do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, E.Message));
  end;
  Result := TChangedLinesReport.ToJson(mAnswer);
end;

initialization
  TAtlasTextTables.Add('Adapters.JsonRpc.ChangedLines', cTexts);

end.

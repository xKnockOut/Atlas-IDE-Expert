/// <summary>Prüfung der Änderungen vor dem Commit in der Komposition: Befehl atlas.server.checkChanges
/// (#2585).</summary>
/// <remarks>
/// Verbindet den Ablauf (Core.ChangesCheck) mit den Regeln und dem Zugriff auf git und svn von --check, den offenen
/// Dokumenten und dem Prüfkontext des Servers (Index und Projekt je Datei) und meldet den Befehl an (Lsp.ChangesCheck).
/// Er läuft in der Reihenfolge der Nachrichten: Zwischen zwei Scheiben kommen Tippen und Anfragen des Editors dran, und
/// ein Lauf braucht keine Sperre; auf git und svn wartet eine Scheibe höchstens bis zu ihrer Zeitgrenze. Ins Log
/// kommen nur Zahlen, keine Pfade.</remarks>
unit Shell.Composition.ChangesCheck;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Contract,
  Rules.Contract.CheckContext,
  Core.ChangesCheck,
  Core.ChangesCheck.Run,
  Lsp.ChangesCheck,
  Lsp.Adapters.Commands;

type
  /// <summary>Was die Prüfung der Änderungen von der Komposition braucht.</summary>
  TShellChangesCheckServices = record
    Logger: ILogger;
    /// <summary>Offene Dokumente; ihr Text gilt vor der Platte.</summary>
    Documents: IDocumentStore;
    /// <summary>Prüfkontext des Servers; die Prüfung nimmt daraus Index und Projekt.</summary>
    RuleContextFor: TRuleContextProvider;
    /// <summary>Laden Projekte oder Index noch?</summary>
    IndexPending: TFunc<Boolean>;
  end;

  /// <summary>Hält die Läufe und den Befehl.</summary>
  TShellChangesCheck = class
  private
    FServices: TShellChangesCheckServices;
    FCheck: TCoreChangesCheck;
    FCommand: TLspChangesCheck;
    /// <summary>Dienste für den Ablauf.</summary>
    function CheckServices: TChangesCheckServices;
    /// <summary>Befehl atlas.server.checkChanges mit einer Zeile im Log.</summary>
    function Run(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    /// <summary>Prüfung mit den Diensten AServices, ohne Läufe.</summary>
    constructor Create(const AServices: TShellChangesCheckServices);
    destructor Destroy; override;
    /// <summary>Texte der offenen Dokumente ADocuments.</summary>
    class function TextsOf(const ADocuments: IDocumentStore): TArray<TChangesCheckText>; static;
    /// <summary>Meldet den Befehl an.</summary>
    procedure RegisterCommand(ACommands: TLspCommands);
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.Diagnostics,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Text.Json,
  Core.VersionControlChanges,
  Shell.Composition.LinterRules,
  Shell.Composition.Platform;

/// <summary>Zeile fürs Log zur Antwort AAnswer nach AElapsedMs.</summary>
function LogLineOf(AAnswer: TJSONObject; AElapsedMs: Int64): string;
var
  mError: string;
  mFile: TJSONObject;
  mFiles: TArray<TJSONObject>;
  mFindings: Integer;
begin
  mError := TJsonRead.Text(AAnswer, 'error');
  if mError <> '' then
  begin
    Exit(Format('Änderungen nicht geprüft: %s, %d ms', [mError, AElapsedMs])); // german-ok: Diagnoseprotokoll
  end;
  mFindings := 0;
  mFiles := TJsonRead.Objects(AAnswer, 'files');
  for mFile in mFiles do
  begin
    Inc(mFindings, Length(TJsonRead.Objects(mFile, 'findings')));
  end;
  // Dateien dieser Scheibe; 0 von 0, solange der Lauf sie noch ermittelt.
  Result := Format('Änderungen geprüft: %d von %d Dateien, %d Befunde, %d ms', // german-ok: Diagnoseprotokoll
    [Length(mFiles), TJsonRead.Int(AAnswer, 'total'), mFindings, AElapsedMs]);
end;

{ TShellChangesCheck }

constructor TShellChangesCheck.Create(const AServices: TShellChangesCheckServices);
begin
  inherited Create;
  FServices := AServices;
  FCheck := TCoreChangesCheck.Create(CheckServices);
  FCommand := TLspChangesCheck.Create(
    function(const ARequest: TChangesCheckRequest; const ACancellation: IJsonRpcCancellationToken):
      TChangesCheckAnswer
    begin
      Result := FCheck.Check(ARequest, ACancellation);
    end);
end;

destructor TShellChangesCheck.Destroy;
begin
  FreeAndNil(FCommand);
  FreeAndNil(FCheck);
  inherited Destroy;
end;

class function TShellChangesCheck.TextsOf(const ADocuments: IDocumentStore): TArray<TChangesCheckText>;
var
  mDocuments: TArray<ITextDocument>;
  mIndex: Integer;
begin
  mDocuments := ADocuments.Documents;
  Result := nil;
  SetLength(Result, Length(mDocuments));
  for mIndex := 0 to High(mDocuments) do
  begin
    Result[mIndex].FileName := TDocumentUris.ToPath(mDocuments[mIndex].Uri);
    Result[mIndex].Text := mDocuments[mIndex].Text;
  end;
end;

function TShellChangesCheck.CheckServices: TChangesCheckServices;
begin
  Result := Default(TChangesCheckServices);
  Result.Vcs :=
    function(const ACancelled: TFunc<Boolean>): TCoreVcsAccess
    begin
      Result := TShellPlatformAdapters.CancellableVcsAccess(ACancelled);
    end;
  Result.Rules := TShellLinterRules.Create.CheckAll;
  Result.InstalledVersions :=
    function: TArray<string>
    begin
      Result := TDelphiInstallation.Versions;
    end;
  Result.Projects :=
    function(const AFileName: string): TCheckProject
    var
      mContext: TRuleCheckContext;
    begin
      Result := Default(TCheckProject);
      if FServices.RuleContextFor(TDocumentUris.FromPath(AFileName), mContext) then
      begin
        Result := mContext.Project(AFileName);
      end;
    end;
  Result.OpenTexts :=
    function: TArray<TChangesCheckText>
    begin
      Result := TextsOf(FServices.Documents);
    end;
  Result.IndexPending := FServices.IndexPending;
end;

function TShellChangesCheck.Run(const AArguments: TJSONArray;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Result := FCommand.Execute(AArguments, ACancellation);
  FServices.Logger.Info(LogLineOf(TJsonRead.AsObject(Result), mWatch.ElapsedMilliseconds));
end;

procedure TShellChangesCheck.RegisterCommand(ACommands: TLspCommands);
begin
  ACommands.RegisterCancellable(TLspChangesCheck.cCommand, Run);
end;

end.

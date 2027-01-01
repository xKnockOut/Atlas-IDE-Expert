unit Shell.Composition.ChangesCheck.Tests;

// Befehl atlas.server.checkChanges in der Komposition (#2585): Anmeldung mit Abbruchsignal, Text aus offenen
// Dokumenten und Projekt aus dem Prüfkontext, nur Zahlen im Log. Das git-Repository ist echt; fehlt git, enden die
// Tests damit ohne Prüfung.

interface

uses
  System.Classes,
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Tests.ChangesCheckBench,
  Lsp.Adapters.Commands,
  Shell.Composition.ChangesCheck;

type
  [TestFixture]
  TShellChangesCheckTests = class
  private
    FBench: TChangesCheckBench;
    FServices: TShellChangesCheckServices;
    FCheck: TShellChangesCheck;
    FCommands: TLspCommands;
    FLog: TStringStream;
    FPending: Boolean;
    /// <summary>Eine Scheibe des Laufs ARun (leer = neuer Lauf) ab AFrom; die Antwort gehört dem Aufrufer.</summary>
    function AskFrom(const ARun: string; AFrom: Integer; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Letzte Antwort des Befehls auf die Arbeitskopie des Tests als JSON-Text; solange git arbeitet, wird
    /// weitergefragt wie im Plugin.</summary>
    function Ask(const ACancellation: IJsonRpcCancellationToken = nil): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Befehl läuft in der Reihenfolge der Nachrichten; seine Läufe sind nicht threadsicher.</summary>
    [Test]
    procedure RunsInMessageOrder;
    /// <summary>Text aus dem offenen Dokument, Projekt aus dem Prüfkontext; ins Log nur Zahlen.</summary>
    [Test]
    procedure ChecksOpenDocumentsInTheirProject;
    /// <summary>Ohne Arbeitskopie und während der Index lädt steht der Grund in Antwort und Log.</summary>
    [Test]
    procedure FailuresNameTheReason;
    [Test]
    procedure PassesTheCancellation;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Logging.Providers.StreamSink,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Tests.CancelAfter,
  Atlas.Text.Json,
  Lsp.Adapters.ChangesCheck,
  Rules.Contract.CheckContext,
  Atlas.Common.Documents.FileEncoding;

const
  cHead = 'unit A;'#10'interface'#10'implementation'#10'uses Vcl.Dialogs;'#10'procedure P;'#10'begin'#10;
  cTail = 'end;'#10'end.'#10;

{ TShellChangesCheckTests }

procedure TShellChangesCheckTests.SetUp;
var
  mLogger: TLogger;
begin
  FBench := TChangesCheckBench.Create;
  FLog := TStringStream.Create('', TEncoding.UTF8);
  mLogger := TLogger.Create;
  FServices := Default(TShellChangesCheckServices);
  FServices.Encodings := TFileEncodingDefaults.Create;
  FServices.Logger := mLogger;
  mLogger.AddSink(TStreamLogSink.Create(FLog, False), TLogLevel.Debug);
  FServices.Documents := TDocumentStore.Create;
  FServices.RuleContextFor :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      // Jede Datei gehört zu einem Konsolenprogramm.
      AContext := Default(TRuleCheckContext);
      AContext.Application := TApplicationKind.Console;
      Result := AUri <> '';
    end;
  FServices.IndexPending :=
    function: Boolean
    begin
      Result := FPending;
    end;
  FPending := False;
  FCheck := TShellChangesCheck.Create(FServices);
  FCommands := TLspCommands.Create;
  FCheck.RegisterCommand(FCommands);
end;

procedure TShellChangesCheckTests.TearDown;
begin
  FreeAndNil(FCommands);
  FreeAndNil(FCheck);
  FServices := Default(TShellChangesCheckServices);
  FreeAndNil(FLog);
  FreeAndNil(FBench);
end;

function TShellChangesCheckTests.AskFrom(const ARun: string; AFrom: Integer;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mOptions: TJSONObject;
  mArguments: TJSONArray;
begin
  mOptions := TJSONObject.Create;
  mArguments := TJSONArray.Create(mOptions);
  try
    mOptions.AddPair('folder', FBench.Folder);
    mOptions.AddPair('run', ARun);
    mOptions.AddPair('from', TJSONNumber.Create(AFrom));
    mOptions.AddPair('budgetMs', TJSONNumber.Create(TLspChangesCheck.cMaxBudgetMs));
    Result := FCommands.Execute(TLspChangesCheck.cCommand, mArguments, ACancellation);
  finally
    mArguments.Free;
  end;
end;

function TShellChangesCheckTests.Ask(const ACancellation: IJsonRpcCancellationToken): string;
var
  mAnswer: TJSONValue;
  mObject: TJSONObject;
  mRun: string;
  mFrom: Integer;
  mWaiting: Boolean;
begin
  mRun := '';
  mFrom := 0;
  repeat
    mAnswer := AskFrom(mRun, mFrom, ACancellation);
    try
      mObject := TJsonRead.AsObject(mAnswer);
      mRun := TJsonRead.TrimmedText(mObject, 'run');
      mFrom := TJsonRead.IntOr(mObject, 'next', 0);
      // Ohne Lauf nennt die Antwort einen Fehler.
      mWaiting := (mRun <> '') and not TJsonRead.Flag(mObject, 'done');
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  until not mWaiting;
end;

procedure TShellChangesCheckTests.RunsInMessageOrder;
begin
  Assert.IsFalse(FCommands.IsConcurrentCommand(TLspChangesCheck.cCommand));
end;

procedure TShellChangesCheckTests.ChecksOpenDocumentsInTheirProject;
var
  mAnswer: string;
begin
  FBench.WriteFile('A.pas', cHead + cTail);
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  FServices.Documents.Open(TDocumentUris.FromPath(FBench.Path('A.pas')), 'delphi', 1,
    cHead + '  ShowMessage(''x'');'#10 + cTail);
  mAnswer := Ask;
  Assert.Contains(mAnswer, '"total":1');
  Assert.Contains(mAnswer, '"rule":"ui-call-in-console-or-service","severity":"warning","line":6,');
  Assert.Contains(FLog.DataString, Format('1 von 1 Dateien, %d Befunde', [High(mAnswer.Split(['"rule":']))]));
  Assert.DoesNotContain(FLog.DataString, 'A.pas');
end;

procedure TShellChangesCheckTests.FailuresNameTheReason;
begin
  Assert.Contains(Ask, '"error":"noWorkingCopy"');
  Assert.Contains(FLog.DataString, 'noWorkingCopy');
  FPending := True;
  Assert.Contains(Ask, '"error":"indexLoading"');
end;

procedure TShellChangesCheckTests.PassesTheCancellation;
var
  mToken: IJsonRpcCancellationToken;
begin
  FBench.WriteFile('A.pas', cHead + cTail);
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  mToken := TCancelAfter.Create(0);
  Assert.WillRaise(
    procedure
    begin
      Ask(mToken);
    end, EJsonRpcRequestCancelled);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellChangesCheckTests);

end.

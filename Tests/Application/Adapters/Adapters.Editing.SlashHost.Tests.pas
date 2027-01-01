unit Adapters.Editing.SlashHost.Tests;

// Schnellbefehle laden nur in der Nachrichtenschleife neu; WriteFiles ohne Editor
// schreibt auf die Platte (#297). Mit dem Plugin als Client geht jede Änderung als
// workspace/applyEdit an den Editor (#397), der Rest folgt erst nach seiner Antwort.

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Dispatcher,
  Editing.Contract,
  Adapters.Editing.SlashHost;

type
  [TestFixture]
  TSlashHostAdapterTests = class
  public
    [Test]
    procedure SelectBuildRunsThroughLoopRunner;
    [Test]
    procedure WithoutLoopRunnerRunsImmediately;
    [Test]
    procedure WriteFilesOnDisk;
    [Test]
    procedure NewFileFollowsCommandFile;
  end;

  [TestFixture]
  TSlashHostClientTests = class
  private
    FHost: TSlashHostAdapter;
    /// <summary>Hält FHost am Leben.</summary>
    FHostRef: ISlashHost;
    /// <summary>Hält den Host mit eigenen Quellen am Leben (ConflictedFileIsNotWritten).</summary>
    FHostSecond: ISlashHost;
    FDispatcher: TJsonRpcDispatcher;
    /// <summary>Nachrichten an den Editor; gehört dem Transport des Hosts.</summary>
    FOutput: TBytesStream;
    FWorkspaceCalls: Integer;
    /// <summary>Alles, was der Host bisher an den Editor geschickt hat.</summary>
    function Sent: string;
    /// <summary>Antwort des Editors auf die erste Änderung; AResult ist das Feld result als JSON.</summary>
    procedure AnswerEdit(const AResult: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Datei entsteht im Editor, nicht auf der Platte; geöffnet wird sie nach seiner Antwort.</summary>
    [Test]
    procedure FilesGoThroughEditor;
    [Test]
    procedure RejectedEditTellsReason;
    [Test]
    procedure SourceEditDoesNotReload;
    /// <summary>Vorhandene Dateien mit Merge-Konflikt ändert der Host nicht und nennt den Grund; neue entstehen
    /// dann auch nicht.</summary>
    [Test]
    procedure ConflictedFileIsNotWritten;
    [Test]
    procedure MessagesWaitForLoop;
    [Test]
    procedure ProjectNeedsWorkspace;
    /// <summary>/config und andere lesende Befehle laufen im Anfrage-Thread: Das Projekt kommt als Kopie, der
    /// Ordner selbst nur in der Nachrichtenschleife (#4514).</summary>
    [Test]
    procedure ProjectComesAsCopy;
    [Test]
    procedure MissingSourcesGiveNothing;
    [Test]
    procedure SourcesAnswerForFile;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Providers.StreamTransport,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Semantics.Contract,
  Core.Workspace;

const
  cUnitUri = 'file:///C:/P/A.pas';

/// <summary>Quellen ohne Ordner und Dateien; ACalls zählt die Aufrufe von WorkspaceOf.</summary>
function EmptySources(const ACalls: PInteger): TSlashHostSources;
var
  mCalls: PInteger;
begin
  mCalls := ACalls;
  Result := TSlashHostSources.New(
    function(const AUri: string): TCoreWorkspace
    begin
      Inc(mCalls^);
      Result := nil;
    end,
    function(const AUri: string; out AProject: TProjectInfo): Boolean
    begin
      AProject := Default(TProjectInfo);
      Result := False;
    end,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end,
    function(const AUri: string): string
    begin
      Result := '';
    end);
end;

/// <summary>Host ohne Ordner; ACalls zählt die Aufrufe von WorkspaceOf.</summary>
function CreateHost(const ACalls: PInteger): TSlashHostAdapter;
begin
  Result := TSlashHostAdapter.Create(EmptySources(ACalls),
    TJsonRpcStreamTransport.Create(nil, TBytesStream.Create, True), TLogger.Create);
end;

{ TSlashHostAdapterTests }

procedure TSlashHostAdapterTests.SelectBuildRunsThroughLoopRunner;
var
  mHost: TSlashHostAdapter;
  mRef: ISlashHost;
  mCalls: Integer;
  mQueued: TList<TProc>;
begin
  mCalls := 0;
  mQueued := TList<TProc>.Create;
  try
    mHost := CreateHost(@mCalls);
    mRef := mHost;
    mHost.RunInLoop :=
      procedure(const AWork: TProc)
      begin
        mQueued.Add(AWork);
      end;
    mHost.SelectBuild('file:///C:/P/A.pas', 'Release', 'Win64');
    // Noch nichts im Worker: Erst die Schleife sucht den Ordner und lädt neu.
    Assert.AreEqual(0, mCalls);
    Assert.AreEqual(1, Integer(mQueued.Count));
    mQueued[0]();
    Assert.AreEqual(1, mCalls);
  finally
    mRef := nil;
    mQueued.Free;
  end;
end;

procedure TSlashHostAdapterTests.WithoutLoopRunnerRunsImmediately;
var
  mHost: TSlashHostAdapter;
  mRef: ISlashHost;
  mCalls: Integer;
begin
  mCalls := 0;
  mHost := CreateHost(@mCalls);
  mRef := mHost;
  mHost.SelectBuild('file:///C:/P/A.pas', 'Release', 'Win64');
  Assert.AreEqual(1, mCalls);
end;

procedure TSlashHostAdapterTests.WriteFilesOnDisk;
var
  mHost: TSlashHostAdapter;
  mRef: ISlashHost;
  mCalls: Integer;
  mFolder, mNewFile, mOldFile, mText: string;
  mFileFormat: TFileFormat;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSlashHost' + IntToStr(Random(1000000)));
  mNewFile := TPath.Combine(TPath.Combine(mFolder, 'Sub'), 'Neu.pas');
  mOldFile := TPath.Combine(mFolder, 'App.dpr');
  ForceDirectories(mFolder);
  try
    TFileEncoding.SaveToFile(mOldFile, 'program App;'#10'end.'#10, TFileFormat.Create(TFileEncodingKind.Utf8,
      TLineBreakStyle.LF));
    mCalls := 0;
    mHost := CreateHost(@mCalls);
    mRef := mHost;
    mHost.WriteFiles('file:///x', [TSlashFile.Create(mNewFile, 'unit Neu;'#13#10'end.'#13#10, True),
      TSlashFile.Create(mOldFile, 'program App;'#10'uses Neu;'#10'end.'#10, False)], '');
    // Neue Datei: Ordner angelegt, UTF-8 mit BOM und CRLF; vorhandene behält ihr Format.
    mText := TFileEncoding.LoadFromFile(mNewFile, nil, mFileFormat);
    Assert.AreEqual('unit Neu;'#13#10'end.'#13#10, mText);
    Assert.AreEqual<TFileEncodingKind>(TFileEncodingKind.Utf8Bom, mFileFormat.Encoding);
    mText := TFileEncoding.LoadFromFile(mOldFile, nil, mFileFormat);
    Assert.AreEqual('program App;'#10'uses Neu;'#10'end.'#10, mText);
    Assert.AreEqual<TFileEncodingKind>(TFileEncodingKind.Utf8, mFileFormat.Encoding);
    // Danach neu geladen (ohne Schleife sofort).
    Assert.AreEqual(1, mCalls);
  finally
    mRef := nil;
    TDirectory.Delete(mFolder, True);
  end;
end;

procedure TSlashHostAdapterTests.NewFileFollowsCommandFile;
var
  mHost: TSlashHostAdapter;
  mRef: ISlashHost;
  mCalls: Integer;
  mFolder, mNewFile, mMainFile, mText: string;
  mFileFormat: TFileFormat;
begin
  // #299 (#121): Die neue Unit übernimmt die Kodierung der Datei, in der der Befehl stand.
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSlashHost' + IntToStr(Random(1000000)));
  mNewFile := TPath.Combine(mFolder, 'Zaehler.pas');
  mMainFile := TPath.Combine(mFolder, 'Main.pas');
  ForceDirectories(mFolder);
  try
    TFileEncoding.SaveToFile(mMainFile, 'unit Main;'#10'end.'#10, TFileFormat.Create(TFileEncodingKind.Utf8,
      TLineBreakStyle.LF));
    mCalls := 0;
    mHost := CreateHost(@mCalls);
    mRef := mHost;
    mHost.WriteFiles(TDocumentUris.FromPath(mMainFile), [TSlashFile.Create(mNewFile, 'unit Zaehler;'#10'end.'#10,
      True)], '');
    mText := TFileEncoding.LoadFromFile(mNewFile, nil, mFileFormat);
    Assert.AreEqual('unit Zaehler;'#10'end.'#10, mText);
    Assert.AreEqual<TFileEncodingKind>(TFileEncodingKind.Utf8, mFileFormat.Encoding);
    Assert.AreEqual<TLineBreakStyle>(TLineBreakStyle.LF, mFileFormat.LineBreak);
  finally
    mRef := nil;
    TDirectory.Delete(mFolder, True);
  end;
end;

{ TSlashHostClientTests }

procedure TSlashHostClientTests.Setup;
begin
  FWorkspaceCalls := 0;
  FOutput := TBytesStream.Create;
  FDispatcher := TJsonRpcDispatcher.Create;
  FHost := TSlashHostAdapter.Create(EmptySources(@FWorkspaceCalls),
    TJsonRpcStreamTransport.Create(nil, FOutput, True), TLogger.Create, FDispatcher,
    function: Boolean
    begin
      Result := True;
    end);
  FHostRef := FHost;
end;

procedure TSlashHostClientTests.TearDown;
begin
  FHost := nil;
  FHostSecond := nil;
  FHostRef := nil;
  FreeAndNil(FDispatcher);
  FOutput := nil;
end;

function TSlashHostClientTests.Sent: string;
begin
  Result := TEncoding.UTF8.GetString(FOutput.Bytes, 0, Integer(FOutput.Size));
end;

procedure TSlashHostClientTests.AnswerEdit(const AResult: string);
var
  mResponse: TJSONObject;
begin
  mResponse := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":"atlas/applyEdit/1","result":' + AResult + '}')
    as TJSONObject;
  try
    FDispatcher.DispatchMessage(mResponse).Free;
  finally
    mResponse.Free;
  end;
end;

procedure TSlashHostClientTests.FilesGoThroughEditor;
var
  mNewFile: string;
begin
  mNewFile := TPath.Combine(TPath.GetTempPath, 'AtlasSlashHostNeu.pas');
  FHost.WriteFiles(cUnitUri, [TSlashFile.Create(mNewFile, 'unit Neu;', True)], mNewFile);
  Assert.Contains(Sent, 'workspace/applyEdit');
  Assert.Contains(Sent, '"kind":"create"');
  Assert.IsFalse(FileExists(mNewFile), 'nicht auf der Platte');
  Assert.IsFalse(Sent.Contains('window/showDocument'), 'erst nach der Antwort');
  AnswerEdit('{"applied":true}');
  Assert.Contains(Sent, 'window/showDocument');
  Assert.AreEqual(1, FWorkspaceCalls, 'Ordner neu geladen');
end;

procedure TSlashHostClientTests.RejectedEditTellsReason;
begin
  FHost.WriteFiles(cUnitUri, [TSlashFile.Create('C:\P\Neu.pas', 'unit Neu;', True)], 'C:\P\Neu.pas');
  AnswerEdit('{"applied":false,"failureReason":"nur lesbar"}');
  Assert.Contains(Sent, 'window/showMessage');
  Assert.Contains(Sent, 'Neu.pas');
  Assert.Contains(Sent, 'nur lesbar');
  Assert.IsFalse(Sent.Contains('window/showDocument'), 'nichts zu zeigen');
  Assert.AreEqual(0, FWorkspaceCalls, 'nichts neu zu laden');
end;

procedure TSlashHostClientTests.SourceEditDoesNotReload;
begin
  FHost.EditFile(cUnitUri, 'C:\P\Texte.pas', 'unit Texte;', TTextEdit.Create(TTextRange.Create(1, 0, 1, 0), 'cNeu'));
  Assert.Contains(Sent, '"newText":"cNeu"');
  AnswerEdit('{"applied":true}');
  Assert.AreEqual(0, FWorkspaceCalls);
end;

procedure TSlashHostClientTests.ConflictedFileIsNotWritten;
var
  mSources: TSlashHostSources;
begin
  mSources := EmptySources(@FWorkspaceCalls);
  mSources.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := 'program App;'#10'<<<<<<< HEAD'#10'======='#10'>>>>>>> x'#10'end.';
      Result := AFileName = 'C:\P\App.dpr';
    end;
  FHost := TSlashHostAdapter.Create(mSources, TJsonRpcStreamTransport.Create(nil, FOutput, False), TLogger.Create,
    FDispatcher,
    function: Boolean
    begin
      Result := True;
    end);
  FHostSecond := FHost;
  FHost.WriteFiles(cUnitUri, [TSlashFile.Create('C:\P\Neu.pas', 'unit Neu;', True),
    TSlashFile.Create('C:\P\App.dpr', 'program App;', False)], 'C:\P\Neu.pas');
  FHost.EditFile(cUnitUri, 'C:\P\App.dpr', 'program App;', TTextEdit.Create(TTextRange.Create(0, 0, 0, 0), 'x'));
  Assert.IsFalse(Sent.Contains('workspace/applyEdit'), Sent);
  Assert.Contains(Sent, 'window/showMessage');
  Assert.Contains(Sent, 'Merge-Konflikte in App.dpr');
end;

procedure TSlashHostClientTests.MessagesWaitForLoop;
var
  mQueued: TList<TProc>;
begin
  mQueued := TList<TProc>.Create;
  try
    FHost.RunInLoop :=
      procedure(const AWork: TProc)
      begin
        mQueued.Add(AWork);
      end;
    FHost.Notify(cUnitUri, 'fertig');
    FHost.MoveCursor(cUnitUri, TTextPosition.Create(4, 2));
    Assert.AreEqual(2, Integer(mQueued.Count));
    Assert.AreEqual('', Sent, 'noch nichts geschickt');
    mQueued[0]();
    Assert.Contains(Sent, 'Atlas: fertig');
    mQueued[1]();
    Assert.Contains(Sent, '"start":{"line":4,"character":2}');
  finally
    FHost.RunInLoop := nil;
    mQueued.Free;
  end;
end;

procedure TSlashHostClientTests.ProjectNeedsWorkspace;
var
  mProject: TProjectInfo;
begin
  Assert.IsFalse(FHost.Project(cUnitUri, mProject));
  FHost.WriteProject(cUnitUri, '<Project/>');
  Assert.AreEqual('', Sent, 'ohne Projekt keine Änderung');
end;

procedure TSlashHostClientTests.ProjectComesAsCopy;
var
  mSources: TSlashHostSources;
  mProject: TProjectInfo;
begin
  mSources := EmptySources(@FWorkspaceCalls);
  mSources.ProjectOf :=
    function(const AUri: string; out AProject: TProjectInfo): Boolean
    begin
      AProject := Default(TProjectInfo);
      AProject.FileName := 'P.dproj';
      Result := AUri = cUnitUri;
    end;
  FHost := TSlashHostAdapter.Create(mSources, TJsonRpcStreamTransport.Create(nil, FOutput, False), TLogger.Create,
    FDispatcher);
  FHostSecond := FHost;
  Assert.IsTrue(FHost.Project(cUnitUri, mProject));
  Assert.AreEqual('P.dproj', mProject.FileName);
  Assert.AreEqual(0, FWorkspaceCalls);
end;

procedure TSlashHostClientTests.MissingSourcesGiveNothing;
var
  mTarget: TSlashTestUnit;
  mIds: TArray<string>;
  mContext: TUsesContext;
  mFindings: TArray<TSlashFinding>;
begin
  Assert.AreEqual('', FHost.Setting(cUnitUri, 'author'));
  Assert.IsFalse(FHost.TestUnit(cUnitUri, 'unit A;', mTarget));
  Assert.IsNotEmpty(mTarget.Reason, 'Grund für den Benutzer');
  Assert.IsFalse(FHost.RuleIdsAt(cUnitUri, 'unit A;', 0, mIds));
  Assert.IsFalse(FHost.UsesContext(cUnitUri, mContext));
  Assert.IsFalse(FHost.FindingsAt(cUnitUri, 'unit A;', 0, mFindings));
end;

procedure TSlashHostClientTests.SourcesAnswerForFile;
var
  mTarget: TSlashTestUnit;
  mIds: TArray<string>;
begin
  FHost.SettingOf :=
    function(const AUri, AName: string): string
    begin
      Result := AName + ' für ' + AUri;
    end;
  FHost.TestUnitOf :=
    function(const AUri, AText: string; out ATarget: TSlashTestUnit): Boolean
    begin
      ATarget := Default(TSlashTestUnit);
      ATarget.UnitName := 'A.Tests';
      Result := True;
    end;
  Assert.AreEqual('author für ' + cUnitUri, FHost.Setting(cUnitUri, 'author'));
  Assert.IsTrue(FHost.TestUnit(cUnitUri, 'unit A;', mTarget));
  Assert.AreEqual('A.Tests', mTarget.UnitName);
  Assert.IsFalse(FHost.RuleIdsAt(cUnitUri, 'unit A;', 3, mIds), 'ohne UseRules keine Prüfregeln');
  Assert.AreEqual(0, Integer(Length(mIds)));
end;

initialization
  TDUnitX.RegisterTestFixture(TSlashHostAdapterTests);
  TDUnitX.RegisterTestFixture(TSlashHostClientTests);

end.

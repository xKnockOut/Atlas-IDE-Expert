unit Lsp.Adapters.BuildSnapshots.Tests;

// Befehl atlas.server.buildSnapshots (#555): speichern, vergleichen, Inhalt einer Datei, Aufräumen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspBuildSnapshotsTests = class
  private
    FRoot: string;
    FSource: string;
    FPending: Boolean;
    FReadable: Boolean;
    function PathOf(const AName: string): string;
    procedure Write(const AName, AText: string);
    function Run(const AMode: string; AKeep: Integer = 5; const AFile: string = ''): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NothingStoredMeansNotKnown;
    [Test]
    procedure UnchangedStateHasNoChange;
    [Test]
    procedure ChangedFileIsReportedAfterTheSnapshot;
    [Test]
    procedure StoreAnswersWhatChangedSinceThePreviousState;
    [Test]
    procedure OnlyNewContentIsStored;
    [Test]
    procedure ContentOfTheSnapshotComesBack;
    [Test]
    procedure OldSnapshotsAndTheirContentsAreRemoved;
    [Test]
    procedure PendingGraphDoesNothing;
    [Test]
    procedure UnreadableProjectIsInvalidParams;
    [Test]
    procedure NoProjectIsInvalidParams;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Winapi.Windows,
{$ENDIF}
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.BuildSnapshots,
  Lsp.Adapters.BuildSnapshots;

function HashOf(const AText: string): string;
var
  mHash: Cardinal;
  mChar: Char;
begin
  mHash := 5381;
  for mChar in AText do
  begin
    mHash := ((mHash and $FFFFFF) * 33) xor Cardinal(Ord(mChar));
  end;
  Result := IntToHex(mHash, 8);
end;

procedure TLspBuildSnapshotsTests.SetUp;
begin
  FSource := TPath.Combine(TPath.GetTempPath, 'AtlasSnapSrc' + IntToStr(GetTickCount64));
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasSnapRoot' + IntToStr(GetTickCount64));
  TDirectory.CreateDirectory(FSource);
  FPending := False;
  FReadable := True;
  Write('A.pas', 'unit A;');
  Write('B.pas', 'unit B;');
end;

procedure TLspBuildSnapshotsTests.TearDown;
begin
  if TDirectory.Exists(FSource) then
  begin
    TDirectory.Delete(FSource, True);
  end;
  if TDirectory.Exists(FRoot) then
  begin
    TDirectory.Delete(FRoot, True);
  end;
  FRoot := '';
  FSource := '';
end;

function TLspBuildSnapshotsTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FSource, AName);
end;

procedure TLspBuildSnapshotsTests.Write(const AName, AText: string);
begin
  TFile.WriteAllText(PathOf(AName), AText, TEncoding.UTF8);
end;

function TLspBuildSnapshotsTests.Run(const AMode: string; AKeep: Integer; const AFile: string): string;
var
  mCommand: TLspBuildSnapshots;
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
  mPaths: TArray<string>;
begin
  mPaths := [PathOf('A.pas'), PathOf('B.pas')];
  mCommand := TLspBuildSnapshots.Create(
    function(const AProject, AConfig, APlatform: string; out AFiles: TArray<TSnapshotFile>;
      out APending: Boolean): Boolean
    var
      mPath: string;
      mFile: TSnapshotFile;
    begin
      Result := FReadable;
      AFiles := nil;
      APending := FPending;
      if Result and not FPending then
      begin
        for mPath in mPaths do
        begin
          mFile.Path := mPath;
          mFile.Hash := HashOf(TFile.ReadAllText(mPath));
          SetLength(AFiles, Length(AFiles) + 1);
          AFiles[High(AFiles)] := mFile;
        end;
      end;
    end, FRoot);
  mArgs := TJSONObject.ParseJSONValue('[{"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","mode":"' +
    AMode + '","keep":' + IntToStr(AKeep) + ',"file":' + TJsonText.Quote(AFile) + '}]') as TJSONArray;
  try
    mAnswer := mCommand.Execute(mArgs) as TJSONObject;
    try
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
    mCommand.Free;
  end;
end;

function Obj(const AJson: string): TJSONObject;
begin
  Result := TJsonRead.ParseObject(AJson);
end;

procedure TLspBuildSnapshotsTests.NothingStoredMeansNotKnown;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Obj(Run('changes'));
  try
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'known'));
    Assert.AreEqual(0, Integer(TJsonRead.Items(mAnswer, 'changes').Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildSnapshotsTests.UnchangedStateHasNoChange;
var
  mAnswer: TJSONObject;
begin
  Run('store');
  mAnswer := Obj(Run('changes'));
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'known'));
    Assert.AreEqual(0, Integer(TJsonRead.Items(mAnswer, 'changes').Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildSnapshotsTests.ChangedFileIsReportedAfterTheSnapshot;
var
  mAnswer: TJSONObject;
  mChange: TJSONObject;
begin
  Run('store');
  Write('B.pas', 'unit B; // kaputt');
  mAnswer := Obj(Run('changes'));
  try
    Assert.AreEqual(1, Integer(TJsonRead.Items(mAnswer, 'changes').Count));
    mChange := TJsonRead.Objects(mAnswer, 'changes')[0];
    Assert.AreEqual('changed', TJsonRead.Text(mChange, 'kind'));
    Assert.AreEqual(PathOf('B.pas'), TJsonRead.Text(mChange, 'file'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildSnapshotsTests.StoreAnswersWhatChangedSinceThePreviousState;
var
  mFirst, mSecond: TJSONObject;
begin
  mFirst := Obj(Run('store'));
  Write('B.pas', 'unit B; // langsamer');
  mSecond := Obj(Run('store'));
  try
    Assert.IsFalse(TJsonRead.Flag(mFirst, 'known'));
    Assert.IsTrue(TJsonRead.Flag(mSecond, 'known'));
    Assert.AreEqual(1, Integer(TJsonRead.Items(mSecond, 'changes').Count));
    Assert.AreEqual(PathOf('B.pas'), TJsonRead.Text(TJsonRead.Objects(mSecond, 'changes')[0], 'file'));
  finally
    mFirst.Free;
    mSecond.Free;
  end;
end;

procedure TLspBuildSnapshotsTests.OnlyNewContentIsStored;
var
  mFirst, mSecond, mThird: TJSONObject;
begin
  mFirst := Obj(Run('store'));
  mSecond := Obj(Run('store'));
  Write('A.pas', 'unit A; // neu');
  mThird := Obj(Run('store'));
  try
    Assert.AreEqual(2, TJsonRead.Int(mFirst, 'stored'));
    Assert.AreEqual(0, TJsonRead.Int(mSecond, 'stored'));
    Assert.AreEqual(1, TJsonRead.Int(mThird, 'stored'));
    Assert.AreEqual(3, TJsonRead.Int(mThird, 'number'));
  finally
    mFirst.Free;
    mSecond.Free;
    mThird.Free;
  end;
end;

procedure TLspBuildSnapshotsTests.ContentOfTheSnapshotComesBack;
var
  mAnswer: TJSONObject;
begin
  Run('store');
  Write('A.pas', 'unit A; // verändert');
  mAnswer := Obj(Run('file', 5, PathOf('A.pas')));
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'found'));
    Assert.AreEqual('unit A;', TJsonRead.Text(mAnswer, 'text'));
  finally
    mAnswer.Free;
  end;
  mAnswer := Obj(Run('file', 5, PathOf('Fremd.pas')));
  try
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'found'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildSnapshotsTests.OldSnapshotsAndTheirContentsAreRemoved;
var
  mAnswer: TJSONObject;
  mFolder: string;
begin
  Run('store', 2);
  Write('A.pas', 'unit A; // 2');
  Run('store', 2);
  Write('A.pas', 'unit A; // 3');
  mAnswer := Obj(Run('store', 2));
  try
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'kept'));
  finally
    mAnswer.Free;
  end;
  // Der erste Inhalt von A.pas gehört keinem bleibenden Schnappschuss mehr.
  for mFolder in TDirectory.GetDirectories(TPath.Combine(FRoot, 'Snapshots')) do
  begin
    Assert.AreEqual(2, Integer(Length(TDirectory.GetFiles(mFolder, 'm-*.json'))));
    Assert.AreEqual(3, Integer(Length(TDirectory.GetFiles(mFolder, '*.txt'))));
  end;
end;

procedure TLspBuildSnapshotsTests.PendingGraphDoesNothing;
var
  mAnswer: TJSONObject;
begin
  FPending := True;
  mAnswer := Obj(Run('store'));
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'pending'));
    Assert.IsFalse(TDirectory.Exists(TPath.Combine(FRoot, 'Snapshots')));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBuildSnapshotsTests.UnreadableProjectIsInvalidParams;
begin
  FReadable := False;
  Assert.WillRaise(
    procedure
    begin
      Run('changes');
    end, EJsonRpcError);
end;

procedure TLspBuildSnapshotsTests.NoProjectIsInvalidParams;
var
  mCommand: TLspBuildSnapshots;
  mArgs: TJSONArray;
begin
  mCommand := TLspBuildSnapshots.Create(nil, FRoot);
  mArgs := TJSONObject.ParseJSONValue('[{}]') as TJSONArray;
  try
    Assert.WillRaise(
      procedure
      begin
        mCommand.Execute(mArgs).Free;
      end, EJsonRpcError);
  finally
    mArgs.Free;
    mCommand.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspBuildSnapshotsTests);

end.

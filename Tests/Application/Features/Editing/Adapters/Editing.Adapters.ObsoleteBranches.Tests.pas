unit Editing.Adapters.ObsoleteBranches.Tests;

// Befehl atlas.server.obsoleteBranches (#574): Antwort mit Dateien und WorkspaceEdit, Einstellung des Projekts, aktives
// Projekt und Fehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TObsoleteBranchesProtocolTests = class
  public
    [Test]
    procedure AnswersWithFilesAndEdit;
    [Test]
    procedure EditReplacesEveryOuterBranch;
    [Test]
    procedure MinimumOfTheProjectIsUsed;
    [Test]
    procedure WithoutBranchesThereIsNoEdit;
    [Test]
    procedure WithoutArgumentsTheActiveProjectIsTaken;
    [Test]
    procedure WithoutProjectTheCommandFails;
    [Test]
    procedure UnreadableProjectFails;
    [Test]
    procedure CommandIsNamed;
    /// <summary>Die Quellen fragt der Befehl erst beim Aufruf ab.</summary>
    [Test]
    procedure CommandAsksForItsSources;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Tests.ObsoleteProject,
  Editing.Adapters.ObsoleteBranches,
  Lsp.Adapters.Commands;

function Sources(const ADefault: string = ''; const AMinimum: string = ''; const AHidden: TArray<string> = nil):
  TObsoleteBranchesSources;
begin
  Result := Default(TObsoleteBranchesSources);
  Result.DefaultProject := ADefault;
  Result.Minimum :=
    function(const AProject: string): string
    begin
      Result := AMinimum;
    end;
  Result.FileExists := TObsoleteProject.Exists(AHidden);
  Result.ReadText := TObsoleteProject.Reader(AHidden);
end;

/// <summary>Antwort auf die Argumente AArguments (JSON-Array; '' = keine).</summary>
function Ask(const AArguments: string; const ASources: TObsoleteBranchesSources): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := nil;
  if AArguments <> '' then
  begin
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  end;
  try
    Result := TObsoleteBranchesProtocol.Run(mArguments, ASources);
  finally
    mArguments.Free;
  end;
end;

/// <summary>Die Änderungen zu der Datei mit dem Namen AName (ohne Ordner) im WorkspaceEdit.</summary>
function EditsOf(const AAnswer: TJSONObject; const AName: string): TJSONArray;
var
  mChanges: TJSONArray;
  mIndex: Integer;
  mChange: TJSONObject;
begin
  Result := nil;
  mChanges := AAnswer.GetValue<TJSONObject>('edit').GetValue<TJSONArray>('documentChanges');
  for mIndex := 0 to mChanges.Count - 1 do
  begin
    mChange := mChanges.Items[mIndex] as TJSONObject;
    if mChange.GetValue<TJSONObject>('textDocument').GetValue<string>('uri').EndsWith('/' + AName) then
    begin
      Result := mChange.GetValue<TJSONArray>('edits');
    end;
  end;
end;

{ TObsoleteBranchesProtocolTests }

procedure TObsoleteBranchesProtocolTests.AnswersWithFilesAndEdit;
var
  mAnswer: TJSONObject;
  mFiles: TJSONArray;
begin
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj"}]', Sources);
  try
    Assert.AreEqual(cProjectFile, mAnswer.GetValue<string>('project'));
    Assert.AreEqual('Delphi 12', mAnswer.GetValue<string>('minimum'));
    Assert.AreEqual(3, mAnswer.GetValue<Integer>('branches'));
    mFiles := mAnswer.GetValue<TJSONArray>('files');
    Assert.AreEqual(2, Integer(mFiles.Count));
    Assert.AreEqual(cMainFile, (mFiles.Items[0] as TJSONObject).GetValue<string>('file'));
    Assert.AreEqual(2, (mFiles.Items[0] as TJSONObject).GetValue<Integer>('branches'));
    Assert.AreEqual(1, (mFiles.Items[1] as TJSONObject).GetValue<Integer>('branches'));
    Assert.IsNotNull(mAnswer.GetValue('edit'));
  finally
    mAnswer.Free;
  end;
end;

procedure TObsoleteBranchesProtocolTests.EditReplacesEveryOuterBranch;
var
  mAnswer: TJSONObject;
  mEdits: TJSONArray;
begin
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj"}]', Sources);
  try
    mEdits := EditsOf(mAnswer, 'Main.pas');
    Assert.AreEqual(2, Integer(mEdits.Count));
    Assert.AreEqual('', (mEdits.Items[0] as TJSONObject).GetValue<string>('newText'), 'nie wahr, kein {$ELSE}');
    Assert.AreEqual('procedure Modern;'#13#10'begin'#13#10'end;'#13#10,
      (mEdits.Items[1] as TJSONObject).GetValue<string>('newText'), 'der Zweig darin ist mit aufgelöst');
    mEdits := EditsOf(mAnswer, 'Alt.pas');
    Assert.AreEqual(1, Integer(mEdits.Count));
    Assert.AreEqual('string', (mEdits.Items[0] as TJSONObject).GetValue<string>('newText'));
  finally
    mAnswer.Free;
  end;
end;

procedure TObsoleteBranchesProtocolTests.MinimumOfTheProjectIsUsed;
var
  mAnswer: TJSONObject;
  mAsked, mText: string;
  mSources: TObsoleteBranchesSources;
begin
  mAsked := '';
  mSources := Sources('', '11');
  mSources.Minimum :=
    function(const AProject: string): string
    begin
      mAsked := AProject;
      Result := '11';
    end;
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj"}]', mSources);
  try
    Assert.AreEqual(cProjectFile, mAsked, 'die Einstellung gehört zum Projekt');
    Assert.AreEqual('Delphi 11', mAnswer.GetValue<string>('minimum'));
    mText := (EditsOf(mAnswer, 'Main.pas').Items[1] as TJSONObject).GetValue<string>('newText');
    Assert.IsTrue(Pos('CompilerVersion >= 36', mText) > 0, 'ab Delphi 11 bleibt der Zweig für 36 stehen');
  finally
    mAnswer.Free;
  end;
end;

procedure TObsoleteBranchesProtocolTests.WithoutBranchesThereIsNoEdit;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('[{"project":"C:\\P\\App.dproj"}]', Sources('', '', ['Main.pas', 'Alt.pas']));
  try
    Assert.AreEqual(0, mAnswer.GetValue<Integer>('branches'));
    Assert.AreEqual(0, mAnswer.GetValue<TJSONArray>('files').Count);
    Assert.IsNull(mAnswer.GetValue('edit'));
  finally
    mAnswer.Free;
  end;
end;

procedure TObsoleteBranchesProtocolTests.WithoutArgumentsTheActiveProjectIsTaken;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('', Sources(cProjectFile));
  try
    Assert.AreEqual(cProjectFile, mAnswer.GetValue<string>('project'));
    Assert.AreEqual(3, mAnswer.GetValue<Integer>('branches'));
  finally
    mAnswer.Free;
  end;
end;

procedure TObsoleteBranchesProtocolTests.WithoutProjectTheCommandFails;
begin
  Assert.WillRaise(
    procedure
    begin
      Ask('[]', Sources).Free;
    end, EJsonRpcError);
end;

procedure TObsoleteBranchesProtocolTests.UnreadableProjectFails;
begin
  Assert.WillRaise(
    procedure
    begin
      Ask('[{"project":"C:\\P\\Missing.dproj"}]', Sources).Free;
    end, EJsonRpcError);
end;

procedure TObsoleteBranchesProtocolTests.CommandIsNamed;
begin
  Assert.AreEqual('atlas.server.obsoleteBranches', TObsoleteBranchesProtocol.cCommand);
end;

procedure TObsoleteBranchesProtocolTests.CommandAsksForItsSources;
var
  mFeature: IServerCommandFeature;
  mCommands: TLspCommands;
  mAnswer: TJSONValue;
  mAsked: Integer;
begin
  mAsked := 0;
  mFeature := TObsoleteBranchesProtocol.Create(
    function: TObsoleteBranchesSources
    begin
      Inc(mAsked);
      Result := Sources(cProjectFile);
    end);
  mCommands := TLspCommands.Create;
  try
    mFeature.RegisterCommands(mCommands);
    Assert.IsTrue(mCommands.IsConcurrentCommand(TObsoleteBranchesProtocol.cCommand));
    Assert.AreEqual(0, mAsked);
    mAnswer := mCommands.Execute(TObsoleteBranchesProtocol.cCommand, nil);
    try
      Assert.AreEqual(3, mAnswer.GetValue<Integer>('branches'));
    finally
      mAnswer.Free;
    end;
    Assert.AreEqual(1, mAsked);
  finally
    mCommands.Free;
  end;
end;

end.

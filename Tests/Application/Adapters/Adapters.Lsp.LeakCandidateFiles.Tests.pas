unit Adapters.Lsp.LeakCandidateFiles.Tests;

// Dateien für die Lecksuche (#1875, #1880): Pfad aus der URI, Grund ohne Projekt, Texte über den Rückruf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLeakCandidateFilesAdapterTests = class
  public
    [Test]
    procedure ProjectOfPassesPathAndFiles;
    [Test]
    procedure NoProjectGivesReason;
    /// <summary>Beide Adapter lesen über den Rückruf, nicht von der Platte.</summary>
    [Test]
    procedure ReadTextUsesCallback;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Leaks.Contract,
  Lsp.Contract,
  Adapters.Lsp.LeakSetupFiles,
  Adapters.Lsp.LeakCandidateFiles;

const
  cProject = 'App.dproj';

function ProjectPath: string;
begin
  Result := ExpandFileName(cProject);
end;

function ReadName(const AFileName: string; out AText: string): Boolean;
begin
  AText := 'Text von ' + AFileName;
  Result := AFileName <> '';
end;

function FilesOf(const AFileName: string; out AMainSource: string; out AFiles: TArray<string>): Boolean;
begin
  AMainSource := AFileName + '.dpr';
  AFiles := TArray<string>.Create('A.pas', 'B.pas');
  Result := True;
end;

function NoFiles(const AFileName: string; out AMainSource: string; out AFiles: TArray<string>): Boolean;
begin
  AMainSource := '';
  AFiles := nil;
  Result := False;
end;

{ TLeakCandidateFilesAdapterTests }

procedure TLeakCandidateFilesAdapterTests.ProjectOfPassesPathAndFiles;
var
  mFiles: ILeakCandidateFiles;
  mMain, mReason: string;
  mNames: TArray<string>;
begin
  mFiles := TLeakCandidateFilesAdapter.Create(FilesOf, ReadName);
  Assert.IsTrue(mFiles.ProjectOf(TDocumentUris.FromPath(ProjectPath), mMain, mNames, mReason));
  // Der Weg über die URI schreibt den Laufwerksbuchstaben unter Windows klein.
  Assert.AreEqual(TDocumentUris.ToPath(TDocumentUris.FromPath(ProjectPath)) + '.dpr', mMain);
  Assert.AreEqual('A.pas,B.pas', string.Join(',', mNames));
  Assert.AreEqual('', mReason);
end;

procedure TLeakCandidateFilesAdapterTests.NoProjectGivesReason;
var
  mFiles: ILeakCandidateFiles;
  mMain, mReason: string;
  mNames: TArray<string>;
begin
  mFiles := TLeakCandidateFilesAdapter.Create(NoFiles, ReadName);
  Assert.IsFalse(mFiles.ProjectOf(TDocumentUris.FromPath(ProjectPath), mMain, mNames, mReason));
  Assert.Contains(mReason, cProject);
end;

procedure TLeakCandidateFilesAdapterTests.ReadTextUsesCallback;
var
  mCandidates: ILeakCandidateFiles;
  mSetup: ILeakSetupFiles;
  mText: string;
begin
  mCandidates := TLeakCandidateFilesAdapter.Create(NoFiles, ReadName);
  Assert.IsTrue(mCandidates.ReadText('X.pas', mText));
  Assert.AreEqual('Text von X.pas', mText);
  mSetup := TLeakSetupFilesAdapter.Create(ReadName);
  Assert.IsTrue(mSetup.ReadText('Y.pas', mText));
  Assert.AreEqual('Text von Y.pas', mText);
  Assert.IsFalse(mSetup.ReadText('', mText));
  Assert.IsFalse(mSetup.FileExists('gibt-es-nicht.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TLeakCandidateFilesAdapterTests);

end.

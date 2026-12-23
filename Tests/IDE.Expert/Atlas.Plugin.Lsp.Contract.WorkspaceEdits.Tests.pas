unit Atlas.Plugin.Lsp.Contract.WorkspaceEdits.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspWorkspaceEditContractTests = class
  public
    [Test]
    procedure CountsEditsAndFindsProject;
    [Test]
    procedure WithoutProjectDropsProjectFiles;
    /// <summary>Kodierung für eine Datei (#4005), ohne Groß- und Kleinschreibung.</summary>
    [Test]
    procedure FindsTheEncodingOfAFile;
  end;

implementation

uses
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

function FileEdits(const AFileName: string; ACount: Integer): TLspFileEdits;
begin
  Result := Default(TLspFileEdits);
  Result.FileName := AFileName;
  SetLength(Result.Edits, ACount);
end;

function Sample: TLspWorkspaceEdit;
begin
  Result := Default(TLspWorkspaceEdit);
  Result.Files := TArray<TLspFileEdits>.Create(FileEdits('C:\P\A.pas', 2), FileEdits('C:\P\App.dproj', 1),
    FileEdits('C:\P\App.dpr', 1));
end;

{ TLspWorkspaceEditContractTests }

procedure TLspWorkspaceEditContractTests.CountsEditsAndFindsProject;
var
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Sample;
  Assert.AreEqual<Integer>(4, mEdit.EditCount);
  Assert.IsFalse(mEdit.IsEmpty);
  Assert.AreEqual('C:\P\App.dproj', mEdit.ProjectFile);
  Assert.IsTrue(Default(TLspWorkspaceEdit).IsEmpty);
end;

procedure TLspWorkspaceEditContractTests.WithoutProjectDropsProjectFiles;
var
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Sample.WithoutProject('C:\P\App.dproj');
  Assert.AreEqual<Integer>(1, Length(mEdit.Files));
  Assert.AreEqual('C:\P\A.pas', mEdit.Files[0].FileName);
end;

procedure TLspWorkspaceEditContractTests.FindsTheEncodingOfAFile;
var
  mEdit: TLspWorkspaceEdit;
  mEncoding: TAtlasTextFileContent;
begin
  mEdit := Sample;
  Assert.IsFalse(mEdit.TryEncodingOf('C:\P\A.pas', mEncoding));
  SetLength(mEdit.Encodings, 1);
  mEdit.Encodings[0].FileName := 'C:\P\A.pas';
  mEdit.Encodings[0].Encoding.Encoding := TAtlasTextEncoding.Utf16LE;
  Assert.IsTrue(mEdit.TryEncodingOf('c:\p\a.PAS', mEncoding));
  Assert.AreEqual<TAtlasTextEncoding>(TAtlasTextEncoding.Utf16LE, mEncoding.Encoding);
  Assert.IsFalse(mEdit.TryEncodingOf('C:\P\App.dpr', mEncoding));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspWorkspaceEditContractTests);

end.

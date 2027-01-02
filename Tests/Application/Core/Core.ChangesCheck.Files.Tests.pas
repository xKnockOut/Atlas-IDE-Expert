unit Core.ChangesCheck.Files.Tests;

// Dateien eines Laufs der Prüfung der Änderungen (#2585): alle Änderungen mit ihrer Art, dazu die Units geänderter
// Formulare und Include-Dateien, ungespeicherte Texte als Änderung und die geänderten Zeilen dazu. Ohne git und svn
// (TVcsChangesFake), aber mit Dateien auf der Platte.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Tests.VcsChangesFake,
  Core.ChangesCheck.Files;

type
  [TestFixture]
  TChangesFilesTests = class
  private
    FFolder: string;
    FVcs: TVcsChangesFake;
    /// <summary>Quelltexte der Arbeitskopie (WriteFile).</summary>
    FCandidates: TArray<string>;
    /// <summary>Mitgeschickte Texte.</summary>
    FSent: TArray<TChangesCheckText>;
    /// <summary>Voller Pfad zu AName (mit "/") unter dem Ordner des Tests.</summary>
    function Path(const AName: string): string;
    /// <summary>Legt AName mit AText an; Quelltexte zählen als Kandidaten.</summary>
    procedure WriteFile(const AName, AText: string);
    /// <summary>Ungespeicherter Text zu AName.</summary>
    procedure Send(const AName, AText: string);
    /// <summary>Dateien des Laufs; AWithLines mit den geänderten Zeilen.</summary>
    function Take(AWithLines: Boolean = False): TArray<TChangesRunFile>;
    /// <summary>"Art Pfad" je Datei, geprüfte mit "*".</summary>
    function TextOf(const AFiles: TArray<TChangesRunFile>): string;
    /// <summary>Liegt die Zeile ALine (ab 0) von AName in den geänderten Zeilen?</summary>
    function IsChanged(const AFiles: TArray<TChangesRunFile>; const AName: string; ALine: Integer): Boolean;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Alle Änderungen stehen in der Liste, nach Pfad sortiert; geprüft werden nur Delphi-Dateien, die es
    /// gibt.</summary>
    [Test]
    procedure ListsEveryChangeByPath;
    [Test]
    procedure FormAlsoChecksItsUnit;
    /// <summary>Welche Units die Include-Datei einbinden, steht im Text des Editors.</summary>
    [Test]
    procedure IncludeAlsoChecksUnitsThatUseIt;
    /// <summary>Anders als bei --check wählt eine geänderte .dproj, .dpk oder atlas.json nicht alle Units; die
    /// geänderte .dpk wird geprüft.</summary>
    [Test]
    procedure ProjectFilesDoNotSelectEverything;
    [Test]
    procedure UnsavedTextIsAChange;
    /// <summary>Ignorierte Dateien und solche außerhalb der Arbeitskopie hat der Editor auch offen.</summary>
    [Test]
    procedure UnsavedTextOutsideOfVersionControlDoesNotCount;
    /// <summary>Scheitert git oder svn, gilt die Datei nicht als neu oder unverändert (#4346).</summary>
    [Test]
    procedure UnreadableBaseFails;
    /// <summary>Aus dem Index genommen und wieder unversioniert: git nennt die Datei zweimal.</summary>
    [Test]
    procedure DeletedAndNewAgainIsModified;
    /// <summary>svn nennt neue Ordner, git geänderte Submodule.</summary>
    [Test]
    procedure FoldersAreNotListed;
    [Test]
    procedure LinesComeFromVersionControlForSavedFiles;
    /// <summary>Mit ungespeichertem Text gelten die Zeilen gegenüber dem Basistext, sonst passten Nummern und Treffer
    /// nicht zusammen.</summary>
    [Test]
    procedure LinesOfUnsavedTextComeFromTheBase;
    [Test]
    procedure RenamedFileComparesWithItsOldName;
    /// <summary>svn copy meldet eine neue Datei, die einen Basistext hat.</summary>
    [Test]
    procedure CopiedFileComparesWithItsBase;
    /// <summary>Nach einer geänderten Include-Datei liest die Suche jeden Quelltext; in einer großen Arbeitskopie geht
    /// das nicht in einem Zug.</summary>
    [Test]
    procedure IncludeSearchGoesInSteps;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Hotspots.Contract,
  Atlas.Tests.TempFolder,
  Core.ChangesCheck.Buffers,
  Core.Linter.Files,
  Core.VersionControlChanges;

const
  cUnit = 'unit A;'#10'interface'#10'implementation'#10'end.'#10;

{ TChangesFilesTests }

function TChangesFilesTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

procedure TChangesFilesTests.WriteFile(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText, TEncoding.UTF8);
  if TLinterFiles.IsSourceFile(AName) then
  begin
    FCandidates := FCandidates + [Path(AName)];
  end;
end;

procedure TChangesFilesTests.Send(const AName, AText: string);
var
  mText: TChangesCheckText;
begin
  mText.FileName := Path(AName);
  mText.Text := AText;
  FSent := FSent + [mText];
end;

function TChangesFilesTests.Take(AWithLines: Boolean): TArray<TChangesRunFile>;
var
  mBuffers: TChangesBuffers;
  mFiles: TChangesFiles;
begin
  mBuffers := TChangesBuffers.Create(FSent, nil, nil);
  mFiles := TChangesFiles.Create(FVcs, mBuffers, AWithLines);
  try
    mFiles.Start(FCandidates);
    repeat
    until not mFiles.Step;
    Result := mFiles.Files;
  finally
    mFiles.Free;
    mBuffers.Free;
  end;
end;

function TChangesFilesTests.TextOf(const AFiles: TArray<TChangesRunFile>): string;
const
  cKinds: array[THotspotChangeKind] of string = ('geändert', 'neu', 'gelöscht', 'umbenannt');
var
  mFile: TChangesRunFile;
begin
  Result := '';
  for mFile in AFiles do
  begin
    Result := Result + Format('%s %s%s'#10, [cKinds[mFile.Kind],
      StringReplace(ExtractRelativePath(IncludeTrailingPathDelimiter(FFolder), mFile.FileName), PathDelim, '/',
        [rfReplaceAll]), StringOfChar('*', Ord(mFile.Checked))]);
  end;
end;

function TChangesFilesTests.IsChanged(const AFiles: TArray<TChangesRunFile>; const AName: string;
  ALine: Integer): Boolean;
var
  mFile: TChangesRunFile;
begin
  for mFile in AFiles do
  begin
    if mFile.FileName = Path(AName) then
    begin
      Exit(mFile.Lines.Contains(ALine));
    end;
  end;
  Assert.Fail(AName + ' fehlt');
  Result := False;
end;

procedure TChangesFilesTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-changes-files-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FVcs := TVcsChangesFake.Create(False);
  FVcs.SetChanges(FFolder, nil, nil);
end;

procedure TChangesFilesTests.TearDown;
begin
  FreeAndNil(FVcs);
  FCandidates := nil;
  FSent := nil;
  TTestTempFolder.Remove(FFolder);
end;

procedure TChangesFilesTests.ListsEveryChangeByPath;
begin
  WriteFile('Src/Z.pas', cUnit);
  WriteFile('Src/Gleich.pas', cUnit);
  WriteFile('Src/Neuer Name.pas', cUnit);
  WriteFile('B.dpr', 'program B;'#10'begin'#10'end.');
  WriteFile('Liesmich.md', '# Kasse');
  FVcs.AddFile(TChangedFileKind.Changed, Path('Src/Z.pas'));
  FVcs.AddFile(TChangedFileKind.Moved, Path('Src/Neuer Name.pas'), Path('Alt.pas'));
  FVcs.AddFile(TChangedFileKind.Removed, Path('Weg.pas'));
  FVcs.AddFile(TChangedFileKind.Changed, Path('Liesmich.md'));
  FVcs.AddFile(TChangedFileKind.Added, Path('B.dpr'));
  Assert.AreEqual('neu B.dpr*'#10'geändert Liesmich.md'#10'umbenannt Src/Neuer Name.pas*'#10'geändert Src/Z.pas*'#10 +
    'gelöscht Weg.pas'#10, TextOf(Take));
end;

procedure TChangesFilesTests.FormAlsoChecksItsUnit;
begin
  WriteFile('Haupt.pas', cUnit);
  WriteFile('Haupt.dfm', 'object Form1: TForm1'#10'end'#10);
  WriteFile('Andere.pas', cUnit);
  FVcs.AddFile(TChangedFileKind.Changed, Path('Haupt.dfm'));
  Assert.AreEqual('geändert Haupt.dfm*'#10'geändert Haupt.pas*'#10, TextOf(Take));
end;

procedure TChangesFilesTests.IncludeAlsoChecksUnitsThatUseIt;
begin
  WriteFile('Teil.inc', '// Teil'#10);
  WriteFile('A.pas', 'unit A;'#10'{$I Teil.inc}'#10'end.');
  WriteFile('B.pas', cUnit);
  WriteFile('C.pas', cUnit);
  FVcs.AddFile(TChangedFileKind.Changed, Path('Teil.inc'));
  Assert.AreEqual('geändert A.pas*'#10'geändert Teil.inc*'#10, TextOf(Take));
  // Im Editor bindet auch C die Datei ein.
  Send('C.pas', 'unit C;'#10'{$I Teil.inc}'#10'end.');
  FVcs.AddBase(Path('C.pas'), cUnit);
  Assert.AreEqual('geändert A.pas*'#10'geändert C.pas*'#10'geändert Teil.inc*'#10, TextOf(Take));
end;

procedure TChangesFilesTests.ProjectFilesDoNotSelectEverything;
begin
  WriteFile('A.pas', cUnit);
  WriteFile('Kern.dpk', 'package Kern;'#10'end.');
  WriteFile('Kasse.dproj', '<Project/>');
  WriteFile('atlas.json', '{}');
  FVcs.AddFile(TChangedFileKind.Changed, Path('Kern.dpk'));
  FVcs.AddFile(TChangedFileKind.Changed, Path('Kasse.dproj'));
  FVcs.AddFile(TChangedFileKind.Changed, Path('atlas.json'));
  // Projektdateien prüft --check auf Konfliktmarken.
  Assert.AreEqual('geändert atlas.json'#10'geändert Kasse.dproj*'#10'geändert Kern.dpk*'#10, TextOf(Take));
end;

procedure TChangesFilesTests.UnsavedTextIsAChange;
var
  mFiles: TArray<TChangesRunFile>;
begin
  WriteFile('A.pas', cUnit);
  FVcs.AddBase(Path('A.pas'), cUnit);
  Send('A.pas', cUnit + '// neu');
  mFiles := Take;
  Assert.AreEqual('geändert A.pas*'#10, TextOf(mFiles));
  Assert.AreEqual(cUnit + '// neu', mFiles[0].Text);
end;

procedure TChangesFilesTests.UnsavedTextOutsideOfVersionControlDoesNotCount;
var
  mOutside: string;
begin
  WriteFile('Ignoriert.pas', cUnit);
  Send('Ignoriert.pas', cUnit + '// neu');
  mOutside := FFolder + '-daneben.pas';
  TFile.WriteAllText(mOutside, cUnit);
  try
    Send(mOutside, cUnit + '// neu');
    FVcs.AddBase(mOutside, cUnit);
    Assert.AreEqual('', TextOf(Take));
  finally
    TFile.Delete(mOutside);
  end;
end;

procedure TChangesFilesTests.UnreadableBaseFails;
begin
  WriteFile('A.pas', cUnit);
  Send('A.pas', cUnit + '// neu');
  FVcs.Unreadable := True;
  Assert.WillRaise(
    procedure
    begin
      Take;
    end, EVcsChanges);
end;

procedure TChangesFilesTests.DeletedAndNewAgainIsModified;
begin
  WriteFile('A.pas', cUnit);
  FVcs.AddFile(TChangedFileKind.Removed, Path('A.pas'));
  FVcs.AddFile(TChangedFileKind.Added, Path('A.pas'));
  Assert.AreEqual('geändert A.pas*'#10, TextOf(Take));
end;

procedure TChangesFilesTests.FoldersAreNotListed;
begin
  ForceDirectories(Path('Neuer Ordner'));
  FVcs.AddFile(TChangedFileKind.Added, Path('Neuer Ordner'));
  Assert.AreEqual('', TextOf(Take));
end;

procedure TChangesFilesTests.LinesComeFromVersionControlForSavedFiles;
var
  mFiles: TArray<TChangesRunFile>;
begin
  WriteFile('A.pas', cUnit);
  WriteFile('Haupt.pas', cUnit);
  WriteFile('Haupt.dfm', 'object Form1: TForm1'#10'end'#10);
  FVcs.SetChanges(FFolder, nil, [TChangedFiles.LinesBetween('A.pas', 'unit A;'#10'interface', 'unit A;'#10'neu')]);
  FVcs.AddFile(TChangedFileKind.Changed, Path('A.pas'));
  FVcs.AddFile(TChangedFileKind.Changed, Path('Haupt.dfm'));
  mFiles := Take(True);
  Assert.IsFalse(IsChanged(mFiles, 'A.pas', 0));
  Assert.IsTrue(IsChanged(mFiles, 'A.pas', 1));
  // Die Unit zum geänderten Formular hat selbst keine geänderte Zeile.
  Assert.IsFalse(IsChanged(mFiles, 'Haupt.pas', 0));
end;

procedure TChangesFilesTests.LinesOfUnsavedTextComeFromTheBase;
var
  mFiles: TArray<TChangesRunFile>;
begin
  WriteFile('A.pas', cUnit);
  WriteFile('Neu.pas', cUnit);
  // Laut git ist Zeile 1 geändert; im Editor stehen davor zwei neue Zeilen.
  FVcs.SetChanges(FFolder, nil, [TChangedFiles.LinesBetween('A.pas', 'unit A;'#10'alt', 'unit A;'#10'interface')]);
  FVcs.AddFile(TChangedFileKind.Changed, Path('A.pas'));
  FVcs.AddFile(TChangedFileKind.Added, Path('Neu.pas'));
  FVcs.AddBase(Path('A.pas'), StringReplace(cUnit, 'interface', 'alt', []));
  Send('A.pas', '// eins'#10'// zwei'#10 + cUnit);
  Send('Neu.pas', '// eins'#10 + cUnit);
  mFiles := Take(True);
  Assert.IsTrue(IsChanged(mFiles, 'A.pas', 0));
  Assert.IsTrue(IsChanged(mFiles, 'A.pas', 1));
  Assert.IsFalse(IsChanged(mFiles, 'A.pas', 2));
  Assert.IsTrue(IsChanged(mFiles, 'A.pas', 3));
  Assert.IsFalse(IsChanged(mFiles, 'A.pas', 4));
  // Neue Dateien sind ganz geändert.
  Assert.IsTrue(IsChanged(mFiles, 'Neu.pas', 3));
end;

procedure TChangesFilesTests.RenamedFileComparesWithItsOldName;
var
  mFiles: TArray<TChangesRunFile>;
begin
  WriteFile('Neu.pas', cUnit);
  FVcs.AddFile(TChangedFileKind.Moved, Path('Neu.pas'), Path('Alt.pas'));
  FVcs.AddBase(Path('Alt.pas'), cUnit);
  Send('Neu.pas', cUnit + '// neu');
  mFiles := Take(True);
  Assert.IsFalse(IsChanged(mFiles, 'Neu.pas', 0));
  Assert.IsTrue(IsChanged(mFiles, 'Neu.pas', 4));
end;

procedure TChangesFilesTests.CopiedFileComparesWithItsBase;
var
  mFiles: TArray<TChangesRunFile>;
begin
  WriteFile('Kopie.pas', cUnit);
  FVcs.AddFile(TChangedFileKind.Added, Path('Kopie.pas'));
  FVcs.AddBase(Path('Kopie.pas'), cUnit);
  Send('Kopie.pas', cUnit + '// neu');
  mFiles := Take(True);
  Assert.IsFalse(IsChanged(mFiles, 'Kopie.pas', 0));
  Assert.IsTrue(IsChanged(mFiles, 'Kopie.pas', 4));
end;

procedure TChangesFilesTests.IncludeSearchGoesInSteps;
var
  mBuffers: TChangesBuffers;
  mFiles: TChangesFiles;
  mIndex, mSteps: Integer;
begin
  WriteFile('Teil.inc', '// Teil'#10);
  for mIndex := 1 to 2 * TChangesFiles.cSearchCount do
  begin
    WriteFile(Format('U%d.pas', [mIndex]), cUnit);
  end;
  WriteFile('Z.pas', 'unit Z;'#10'{$I Teil.inc}'#10'end.');
  FVcs.AddFile(TChangedFileKind.Changed, Path('Teil.inc'));
  mBuffers := TChangesBuffers.Create(nil, nil, nil);
  mFiles := TChangesFiles.Create(FVcs, mBuffers, False);
  try
    mFiles.Start(FCandidates);
    mSteps := 1;
    while mFiles.Step do
    begin
      Inc(mSteps);
    end;
    // Drei Teile der Suche, dann Teil.inc und Z.pas.
    Assert.AreEqual(5, mSteps);
    Assert.AreEqual('geändert Teil.inc*'#10'geändert Z.pas*'#10, TextOf(mFiles.Files));
    Assert.IsFalse(mFiles.Step, 'nichts mehr zu tun');
  finally
    mFiles.Free;
    mBuffers.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TChangesFilesTests);

end.

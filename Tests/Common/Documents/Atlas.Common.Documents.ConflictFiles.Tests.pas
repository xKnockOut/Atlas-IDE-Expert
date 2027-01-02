unit Atlas.Common.Documents.ConflictFiles.Tests;

// Tests für Dateien ohne Unit, in denen ein Merge Konfliktmarken hinterlässt (#1892).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConflictFilesTests = class
  private
    FFolder: string;
    /// <summary>Voller Pfad von AName im Testordner; "/" trennt Ordner.</summary>
    function Path(const AName: string): string;
    /// <summary>Legt AName an, mit AMarked samt Konfliktblock.</summary>
    procedure Put(const AName: string; AMarked: Boolean);
    /// <summary>AFiles relativ zum Testordner mit "/", mit Komma getrennt.</summary>
    function Names(const AFiles: TArray<string>): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Formulare, Includes und Projektdateien, nicht Units und fremde Endungen.</summary>
    [Test]
    procedure KnowsCompanions;
    /// <summary>Under findet Dateien mit Marken auch in Unterordnern, sortiert.</summary>
    [Test]
    procedure FindsMarkedFilesUnderFolder;
    /// <summary>Beside nimmt nur Formulare der genannten Units, dazu Includes und Projektdateien ihrer Ordner.
    /// </summary>
    [Test]
    procedure FindsMarkedFilesBesideUnits;
    /// <summary>Ein Ordner, den es nicht gibt, ergibt keine Dateien.</summary>
    [Test]
    procedure MissingFolderGivesNothing;
    /// <summary>Derselbe Ordner in anderer Schreibweise ergibt jede Datei nur einmal.</summary>
    [Test]
    procedure SameFolderInOtherSpellingCountsOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.ConflictFiles,
  Atlas.Tests.Files;

{ TConflictFilesTests }

function TConflictFilesTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

procedure TConflictFilesTests.Put(const AName: string; AMarked: Boolean);
var
  mText: string;
begin
  mText := 'A'#13#10;
  if AMarked then
  begin
    mText := mText + '<<<<<<< HEAD'#13#10'B'#13#10'======='#13#10'C'#13#10'>>>>>>> x'#13#10;
  end;
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), mText);
end;

function TConflictFilesTests.Names(const AFiles: TArray<string>): string;
var
  mFile: string;
begin
  Result := '';
  for mFile in AFiles do
  begin
    Result := Result + StringReplace(Copy(mFile, Length(FFolder) + 2, MaxInt), PathDelim, '/', [rfReplaceAll]) + ',';
  end;
end;

procedure TConflictFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-ConflictFiles-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  Put('App.dproj', True);
  Put('Src/Main.dfm', True);
  Put('Src/Main.pas', True);
  Put('Src/Clean.dfm', False);
  Put('Src/Other.fmx', True);
  Put('Src/Shared.inc', True);
end;

procedure TConflictFilesTests.TearDown;
begin
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
end;

procedure TConflictFilesTests.KnowsCompanions;
var
  mName: string;
begin
  for mName in TArray<string>.Create('A.dfm', 'A.FMX', 'A.inc', 'A.dproj', 'A.groupproj') do
  begin
    Assert.IsTrue(TConflictFiles.IsCompanion(mName), mName);
  end;
  for mName in TArray<string>.Create('A.pas', 'A.dpr', 'A.dpk', 'A.md', 'dfm', '') do
  begin
    Assert.IsFalse(TConflictFiles.IsCompanion(mName), mName);
  end;
end;

procedure TConflictFilesTests.FindsMarkedFilesUnderFolder;
begin
  Assert.AreEqual('App.dproj,Src/Main.dfm,Src/Other.fmx,Src/Shared.inc,', Names(TConflictFiles.Under(FFolder, nil)));
end;

procedure TConflictFilesTests.FindsMarkedFilesBesideUnits;
begin
  Assert.AreEqual('Src/Main.dfm,Src/Shared.inc,', Names(TConflictFiles.Beside([Path('Src/Main.pas')], nil)));
  Assert.AreEqual('App.dproj,Src/Shared.inc,', Names(TConflictFiles.Beside([Path('App.dpr'), Path('Src/Clean.pas'),
    Path('Src/Clean.pas')], nil)));
end;

procedure TConflictFilesTests.MissingFolderGivesNothing;
begin
  Assert.AreEqual('', Names(TConflictFiles.Under(Path('Fehlt'), nil)));
  Assert.AreEqual('', Names(TConflictFiles.Beside([Path('Fehlt/A.pas')], nil)));
end;

procedure TConflictFilesTests.SameFolderInOtherSpellingCountsOnce;
var
  mFiles: TArray<string>;
begin
  mFiles := TConflictFiles.Beside([Path('Src/Main.pas'), FFolder + PathDelim + 'Src' + PathDelim + PathDelim +
    'Main.pas', AnsiUpperCase(Path('Src/Main.pas'))], nil);
  Assert.AreEqual(2, Integer(Length(mFiles)), string.Join('|', mFiles));
end;

end.

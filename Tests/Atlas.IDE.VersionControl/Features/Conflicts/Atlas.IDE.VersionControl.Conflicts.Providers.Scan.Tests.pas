/// <summary>Tests für die Suche nach Merge-Konflikten in Dateien (#1892): Platte, offener Puffer, unveränderte
/// Dateien, fehlende und binäre.</summary>
unit Atlas.IDE.VersionControl.Conflicts.Providers.Scan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Tests von TAtlasConflictScan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasConflictScanTests = class
  private
    /// <summary>Ordner des Tests.</summary>
    FFolder: string;
    /// <summary>Prüfling.</summary>
    FScan: IAtlasConflictScan;
    /// <summary>Schreibt AText als AName in den Testordner; Ergebnis: voller Pfad.</summary>
    function Write(const AName, AText: string): string;
  public
    /// <summary>Legt Ordner und Prüfling an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nur Dateien mit vollständigen Blöcken, mit deren Anfangszeilen.</summary>
    [Test]
    procedure FindsBlocksOnDisk;
    /// <summary>Der Puffer einer offenen Datei gilt statt der Platte.</summary>
    [Test]
    procedure PrefersTheOpenText;
    /// <summary>Eine geänderte Datei wird neu gelesen, auch wenn sie vorher ohne Konflikt war.</summary>
    [Test]
    procedure SeesChangedFiles;
    /// <summary>Fehlende und binäre Dateien zählen nicht und stören nicht.</summary>
    [Test]
    procedure SkipsUnreadableFiles;
    /// <summary>Vor dem Vormerken zählt die Platte: Blöcke und einzelne Marken sind nicht gelöst; gelöst, gelöscht und
    /// binär schon.</summary>
    [Test]
    procedure CleanMeansNoMarkerOnDisk;
    /// <summary>UTF-8 mit BOM auf der einen, ANSI auf der anderen Seite: Die Datei enthält ungültige Folgen, ihre
    /// Marken zählen trotzdem.</summary>
    [Test]
    procedure FindsBlocksInBomFileWithAnsiBytes;
    /// <summary>Gelöst bei gleicher Größe: Die neue Änderungszeit genügt, um neu zu lesen.</summary>
    [Test]
    procedure SeesResolvedFileOfSameSize;
    /// <summary>Unverändert nach Zeit und Größe: Das Gemerkte gilt, gelesen wird nicht noch einmal.</summary>
    [Test]
    procedure KeepsResultOfUnchangedFile;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  Atlas.IDE.VersionControl.Conflicts.Providers.Scan;

const
  /// <summary>Block ohne Basis.</summary>
  cBlock = '<<<<<<< m'#10'a'#10'======='#10'b'#10'>>>>>>> t'#10;

{ TAtlasConflictScanTests }

procedure TAtlasConflictScanTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-konflikte-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FScan := TAtlasConflictScan.Create;
end;

procedure TAtlasConflictScanTests.TearDown;
begin
  FScan := nil;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TAtlasConflictScanTests.Write(const AName, AText: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
  TFile.WriteAllBytes(Result, TEncoding.UTF8.GetBytes(AText));
end;

procedure TAtlasConflictScanTests.FindsBlocksOnDisk;
var
  mFound: TArray<TAtlasConflictFile>;
  mWith: string;
begin
  mWith := Write('Mit.pas', 'unit Mit;'#10 + cBlock + cBlock);
  mFound := FScan.Find([Write('Ohne.pas', 'unit Ohne;'#10'======='#10), mWith], nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(mWith, mFound[0].FileName);
  Assert.AreEqual(2, Integer(Length(mFound[0].Lines)));
  Assert.AreEqual(1, mFound[0].Lines[0]);
  Assert.AreEqual(6, mFound[0].Lines[1]);
end;

procedure TAtlasConflictScanTests.PrefersTheOpenText;
var
  mSolved, mOpened: string;
  mFound: TArray<TAtlasConflictFile>;
begin
  mSolved := Write('Geloest.pas', cBlock);
  mOpened := Write('Offen.pas', 'unit Offen;');
  mFound := FScan.Find([mSolved, mOpened],
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := 'unit X;';
      if SameText(AFileName, mOpened) then
      begin
        AText := cBlock;
      end;
      Result := True;
    end);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(mOpened, mFound[0].FileName);
end;

procedure TAtlasConflictScanTests.SeesChangedFiles;
var
  mFile: string;
begin
  mFile := Write('A.pas', 'unit A;');
  Assert.AreEqual(0, Integer(Length(FScan.Find([mFile], nil))));
  Write('A.pas', 'unit A;'#10 + cBlock);
  Assert.AreEqual(1, Integer(Length(FScan.Find([mFile], nil))));
  Assert.AreEqual(1, Integer(Length(FScan.Find([mFile], nil))), 'aus dem Gemerkten');
  Write('A.pas', 'unit A;'#10);
  Assert.AreEqual(0, Integer(Length(FScan.Find([mFile], nil))));
end;

procedure TAtlasConflictScanTests.SkipsUnreadableFiles;
begin
  Assert.AreEqual(0, Integer(Length(FScan.Find([TPath.Combine(FFolder, 'Fehlt.pas'),
    Write('Binaer.dfm', 'TPF0'#10 + cBlock)], nil))));
end;

procedure TAtlasConflictScanTests.CleanMeansNoMarkerOnDisk;
begin
  Assert.IsFalse(FScan.IsClean(Write('Block.pas', 'unit Block;'#10 + cBlock)));
  Assert.IsFalse(FScan.IsClean(Write('Einzeln.pas', 'unit Einzeln;'#10'>>>>>>> t'#10)));
  Assert.IsTrue(FScan.IsClean(Write('Geloest.pas', 'unit Geloest;'#10'======='#10)));
  Assert.IsTrue(FScan.IsClean(TPath.Combine(FFolder, 'Fehlt.pas')));
  Assert.IsTrue(FScan.IsClean(Write('Binaer.dfm', 'TPF0'#10 + cBlock)));
end;

procedure TAtlasConflictScanTests.FindsBlocksInBomFileWithAnsiBytes;
var
  mFound: TArray<TAtlasConflictFile>;
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, 'Gemischt.pas');
  TFile.WriteAllBytes(mFile, TBytes.Create($EF, $BB, $BF) +
    TEncoding.ASCII.GetBytes('unit A;'#13#10'<<<<<<< HEAD'#13#10'x'#13#10'======='#13#10) + TBytes.Create($F6) +
    TEncoding.ASCII.GetBytes(#13#10'>>>>>>> f'#13#10));
  mFound := FScan.Find([mFile], nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, mFound[0].Lines[0]);
  Assert.IsFalse(FScan.IsClean(mFile));
end;

procedure TAtlasConflictScanTests.SeesResolvedFileOfSameSize;
var
  mFile: string;
  mWritten: TDateTime;
begin
  mFile := Write('A.pas', cBlock);
  mWritten := TFile.GetLastWriteTime(mFile);
  Assert.AreEqual(1, Integer(Length(FScan.Find([mFile], nil))));
  Write('A.pas', StringOfChar('x', Length(cBlock)));
  TFile.SetLastWriteTime(mFile, IncSecond(mWritten, 2));
  Assert.AreEqual(0, Integer(Length(FScan.Find([mFile], nil))));
end;

procedure TAtlasConflictScanTests.KeepsResultOfUnchangedFile;
var
  mFile: string;
  mWritten: TDateTime;
begin
  mFile := Write('A.pas', cBlock);
  mWritten := RecodeMilliSecond(TFile.GetLastWriteTime(mFile), 0);
  TFile.SetLastWriteTime(mFile, mWritten);
  Assert.AreEqual(1, Integer(Length(FScan.Find([mFile], nil))));
  Write('A.pas', StringOfChar('x', Length(cBlock)));
  TFile.SetLastWriteTime(mFile, mWritten);
  Assert.AreEqual(1, Integer(Length(FScan.Find([mFile], nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConflictScanTests);

end.

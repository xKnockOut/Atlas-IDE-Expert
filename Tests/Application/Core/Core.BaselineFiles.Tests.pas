unit Core.BaselineFiles.Tests;

// Dateizugriffe der Baselines: UTF-8 ohne BOM schreiben, fehlende Dateien, Schreibfehler und Beiseitelegen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreBaselineFilesTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WritesWithoutBom;
    [Test]
    procedure MissingFileGivesNoText;
    /// <summary>Ohne Ordner scheitert das Schreiben mit EInOutError.</summary>
    [Test]
    procedure FailedWriteRaises;
    /// <summary>Eine ältere beiseitegelegte Datei wird ersetzt.</summary>
    [Test]
    procedure SetAsideReplacesOlder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Atlas.Tests.TempFolder,
  Core.BaselineFiles;

procedure WriteText(const AFileName, AText: string);
var
  mDisk: IIndexFileSystem;
begin
  mDisk := TDiskIndexFileSystem.Create(nil);
  TCoreBaselineFiles.Write(mDisk, AFileName, AText);
end;

{ TCoreBaselineFilesTests }

procedure TCoreBaselineFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-baseline-files-' + IntToStr(Random(MaxInt)));
  ForceDirectories(FFolder);
end;

procedure TCoreBaselineFilesTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TCoreBaselineFilesTests.WritesWithoutBom;
var
  mFileName, mText: string;
begin
  mFileName := TPath.Combine(FFolder, 'atlas-baseline.json');
  WriteText(mFileName, '{"ä": true}');
  Assert.AreEqual(Integer(Ord('{')), Integer(TFile.ReadAllBytes(mFileName)[0]));
  Assert.IsTrue(TCoreBaselineFiles.Exists(mFileName));
  Assert.IsTrue(TCoreBaselineFiles.Read(mFileName, mText));
  Assert.AreEqual('{"ä": true}', mText);
end;

procedure TCoreBaselineFilesTests.MissingFileGivesNoText;
var
  mFileName, mText: string;
begin
  mFileName := TPath.Combine(FFolder, 'fehlt.json');
  mText := 'alt';
  Assert.IsFalse(TCoreBaselineFiles.Exists(mFileName));
  Assert.IsFalse(TCoreBaselineFiles.Read(mFileName, mText));
  Assert.AreEqual('', mText);
end;

procedure TCoreBaselineFilesTests.FailedWriteRaises;
var
  mTarget: string;
begin
  // Ein Ordner an der Stelle der Datei lässt sich nicht ersetzen.
  mTarget := TPath.Combine(FFolder, 'ordner.json');
  ForceDirectories(TPath.Combine(mTarget, 'x'));
  Assert.WillRaise(
    procedure
    begin
      WriteText(mTarget, '{}');
    end, EInOutError);
end;

procedure TCoreBaselineFilesTests.SetAsideReplacesOlder;
var
  mFileName, mTarget: string;
begin
  mFileName := TPath.Combine(FFolder, 'atlas-baseline.json');
  WriteText(mFileName + '.defekt', 'alt');
  WriteText(mFileName, 'neu');
  Assert.IsTrue(TCoreBaselineFiles.SetAside(mFileName, mTarget));
  Assert.AreEqual(mFileName + '.defekt', mTarget);
  Assert.IsFalse(TFile.Exists(mFileName));
  Assert.AreEqual('neu', TFile.ReadAllText(mTarget));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreBaselineFilesTests);

end.

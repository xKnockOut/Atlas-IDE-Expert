unit Atlas.IDE.Designer.Forms.Hosting.ExceptionFile.Tests;

// Tests der Ausnahmedatei neben den Formularen:
// lesen und schreiben, gesperrte Datei bleibt stehen, unbrauchbarer Inhalt geht nicht verloren.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Hosting.ExceptionFile;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasExceptionFileTests = class
  private
    FFolder: string;
    /// <summary>Datei der Tests im Testordner.</summary>
    function FileName: string;
    /// <summary>Öffnet die Datei der Tests.</summary>
    function Opened: TAtlasExceptionFile;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ChangedItemsAreWritten;
    [Test]
    procedure UnchangedFileIsNotTouched;
    [Test]
    procedure LockedFileKeepsItsEntries;
    [Test]
    procedure BrokenFileIsSetAside;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Designer.Forms.Internals.NearAlign;

const
  cForm = 'Form1.dfm';
  cStored = '{"version":1,"forms":{"form1.dfm":["lblAlt"]}}';

function TAtlasExceptionFileTests.FileName: string;
begin
  Result := TPath.Combine(FFolder, '.atlas-labelpairs.json');
end;

function TAtlasExceptionFileTests.Opened: TAtlasExceptionFile;
begin
  Result := TAtlasExceptionFile.Open(FileName, 'Ausnahmen', TAtlasNearExceptions.Create);
end;

procedure TAtlasExceptionFileTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasExceptionFile' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasExceptionFileTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TAtlasExceptionFileTests.ChangedItemsAreWritten;
var
  mFile: TAtlasExceptionFile;
  mReason: string;
begin
  TFile.WriteAllText(FileName, cStored);
  mFile := Opened;
  mFile.Items.Add(cForm, ['lblNeu']);
  Assert.IsTrue(mFile.Save(mReason));
  Assert.AreEqual('', mReason);
  Assert.IsFalse(mFile.Items.Changed);
  Assert.AreEqual('lblAlt,lblNeu', string.Join(',', Opened.Items.Keys(cForm)));
end;

procedure TAtlasExceptionFileTests.UnchangedFileIsNotTouched;
var
  mReason: string;
begin
  Assert.IsTrue(Opened.Save(mReason));
  Assert.IsFalse(TFile.Exists(FileName));
end;

procedure TAtlasExceptionFileTests.LockedFileKeepsItsEntries;
var
  mLock: TFileStream;
  mFile: TAtlasExceptionFile;
  mReason: string;
begin
  TFile.WriteAllText(FileName, cStored);
  mLock := TFileStream.Create(FileName, fmOpenReadWrite or fmShareExclusive);
  try
    mFile := Opened;
  finally
    mLock.Free;
  end;
  mFile.Items.Add(cForm, ['lblNeu']);
  // Beim Schreiben ist die Datei wieder frei: Ihre Einträge kennt die Liste trotzdem nicht.
  Assert.IsFalse(mFile.Save(mReason));
  Assert.AreNotEqual('', mReason);
  Assert.AreEqual(cStored, TFile.ReadAllText(FileName));
end;

procedure TAtlasExceptionFileTests.BrokenFileIsSetAside;
var
  mFile: TAtlasExceptionFile;
  mReason: string;
begin
  TFile.WriteAllText(FileName, '<<<<<<< HEAD' + cStored);
  mFile := Opened;
  mFile.Items.Add(cForm, ['lblNeu']);
  Assert.IsTrue(mFile.Save(mReason));
  Assert.Contains(TFile.ReadAllText(FileName + TAtlasDataFile.cDefectExtension), 'lblAlt');
  Assert.AreEqual('lblNeu', string.Join(',', Opened.Items.Keys(cForm)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExceptionFileTests);

end.

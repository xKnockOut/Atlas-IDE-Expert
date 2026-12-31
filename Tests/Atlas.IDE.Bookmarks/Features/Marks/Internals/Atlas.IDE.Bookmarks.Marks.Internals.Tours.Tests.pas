unit Atlas.IDE.Bookmarks.Marks.Internals.Tours.Tests;

// Code-Rundgänge (#2551), Ablage: Dateiname aus dem Namen, Hin und zurück über atlas-tours/<Name>.json neben dem
// Projekt, sortiertes Laden, Löschen, unbekannte Felder bleiben erhalten, Schritt im Bereich.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasToursTests = class
  private
    FFolder: string;
    function Project: string;
    function UnitFile: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SafeNameReplacesForbiddenCharacters;
    [Test]
    procedure FileLiesBesideProject;
    [Test]
    procedure SavedTourLoadsAgain;
    [Test]
    procedure LoadSortsByName;
    [Test]
    procedure DeleteRemovesFile;
    [Test]
    procedure KeepsUnknownFields;
    [Test]
    procedure ClampKeepsStepInRange;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Bookmarks.Marks.Internals.Tours;

const
  cText = 'unit Kunde;'#13#10'interface'#13#10'implementation'#13#10'procedure Laden;'#13#10'begin'#13#10 +
    '  Pruefen;'#13#10'end;'#13#10'end.';

function FileText(const AFileName: string): string;
begin
  Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
end;

{ TAtlasToursTests }

function TAtlasToursTests.Project: string;
begin
  Result := TPath.Combine(FFolder, 'Demo.dproj');
end;

function TAtlasToursTests.UnitFile: string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, 'Source'), 'Kunde.pas');
end;

procedure TAtlasToursTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasTours' + IntToStr(Random(1000000)));
  ForceDirectories(TPath.Combine(FFolder, 'Source'));
end;

procedure TAtlasToursTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TAtlasToursTests.SafeNameReplacesForbiddenCharacters;
begin
  Assert.AreEqual('Kunde_ Laden', TAtlasTours.SafeName('  Kunde: Laden  '));
  Assert.AreEqual('a_b_c', TAtlasTours.SafeName('a/b\c'));
  Assert.AreEqual('Ende', TAtlasTours.SafeName('Ende...'), 'Windows lehnt Punkte am Ende ab');
  Assert.AreEqual('', TAtlasTours.SafeName('   '));
  Assert.AreEqual(TAtlasTours.cMaxName, Integer(Length(TAtlasTours.SafeName(StringOfChar('x', 200)))));
end;

procedure TAtlasToursTests.FileLiesBesideProject;
begin
  Assert.AreEqual(TPath.Combine(TPath.Combine(FFolder, 'atlas-tours'), 'Einstieg.json'),
    TAtlasTours.FileFor(Project, 'Einstieg'));
  Assert.AreEqual('', TAtlasTours.FileFor('', 'Einstieg'), 'ohne Projekt');
  Assert.AreEqual('', TAtlasTours.FileFor(Project, ' '), 'ohne Namen');
end;

procedure TAtlasToursTests.SavedTourLoadsAgain;
var
  mTour, mBack: TAtlasTour;
begin
  mTour := TAtlasTours.New(Project, 'Einstieg');
  mTour.Steps.Add(UnitFile, cText, 5, 'Hier wird geprüft', 0);
  mTour.Steps.Add(UnitFile, cText, 3, 'Die Methode', 0);
  Assert.IsTrue(TAtlasTours.Save(mTour));
  Assert.IsTrue(FileExists(mTour.FileName));
  Assert.IsTrue(TAtlasTours.LoadTour(Project, mTour.FileName, mBack));
  Assert.AreEqual('Einstieg', mBack.Name);
  Assert.AreEqual(2, Integer(mBack.Count));
  Assert.AreEqual('Hier wird geprüft', mBack.Steps.Bookmarks[0].Name, 'Reihenfolge bleibt');
  Assert.AreEqual(UnitFile, mBack.Steps.Bookmarks[0].FileName);
  Assert.AreEqual(5, mBack.Steps.Bookmarks[0].Line);
  Assert.AreEqual('Die Methode', mBack.Steps.Bookmarks[1].Name);
  // Relativ und mit „/“: eingecheckt passt der Rundgang auch in einem anderen Ordner.
  Assert.IsTrue(FileText(mTour.FileName).Contains('../Source/Kunde.pas'), FileText(mTour.FileName));
end;

procedure TAtlasToursTests.LoadSortsByName;
var
  mTour: TAtlasTour;
  mTours: TArray<TAtlasTour>;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTours.Load(Project))), 'ohne Ordner');
  mTour := TAtlasTours.New(Project, 'Zahlung');
  mTour.Steps.Add(UnitFile, cText, 5, 'Z', 0);
  TAtlasTours.Save(mTour);
  mTour := TAtlasTours.New(Project, 'anmeldung');
  mTour.Steps.Add(UnitFile, cText, 5, 'A', 0);
  TAtlasTours.Save(mTour);
  mTours := TAtlasTours.Load(Project);
  Assert.AreEqual(2, Integer(Length(mTours)));
  Assert.AreEqual('anmeldung', mTours[0].Name);
  Assert.AreEqual('Zahlung', mTours[1].Name);
end;

procedure TAtlasToursTests.DeleteRemovesFile;
var
  mTour: TAtlasTour;
begin
  mTour := TAtlasTours.New(Project, 'Weg');
  mTour.Steps.Add(UnitFile, cText, 5, 'Schritt', 0);
  TAtlasTours.Save(mTour);
  Assert.IsTrue(TAtlasTours.Delete(mTour));
  Assert.IsFalse(FileExists(mTour.FileName));
  Assert.IsTrue(TAtlasTours.Delete(mTour), 'fehlt schon');
end;

procedure TAtlasToursTests.KeepsUnknownFields;
var
  mTour, mBack: TAtlasTour;
begin
  mTour := TAtlasTours.New(Project, 'Fremd');
  mTour.Steps.Add(UnitFile, cText, 5, 'Schritt', 0);
  TAtlasTours.Save(mTour);
  TFile.WriteAllText(mTour.FileName, FileText(mTour.FileName).Replace('{', '{"zukunft": 7, ', []),
    TEncoding.UTF8);
  Assert.IsTrue(TAtlasTours.LoadTour(Project, mTour.FileName, mBack));
  mBack.Steps.Add(UnitFile, cText, 3, 'Noch einer', 0);
  Assert.IsTrue(TAtlasTours.Save(mBack));
  Assert.IsTrue(FileText(mTour.FileName).Contains('"zukunft"'), FileText(mTour.FileName));
end;

procedure TAtlasToursTests.ClampKeepsStepInRange;
begin
  Assert.AreEqual(-1, TAtlasTours.Clamp(0, 0));
  Assert.AreEqual(0, TAtlasTours.Clamp(-3, 4));
  Assert.AreEqual(3, TAtlasTours.Clamp(9, 4));
  Assert.AreEqual(2, TAtlasTours.Clamp(2, 4));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasToursTests);

end.

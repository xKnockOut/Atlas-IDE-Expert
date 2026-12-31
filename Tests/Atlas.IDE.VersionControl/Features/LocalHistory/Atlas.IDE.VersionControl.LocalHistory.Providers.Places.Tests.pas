unit Atlas.IDE.VersionControl.LocalHistory.Providers.Places.Tests;

// Ort des lokalen Verlaufs (#4005): welcher Ordner aufgezeichnet wird, was als Ausgabeordner draußen bleibt und welche
// Projektdateien an den Marken hängen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Places;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryPlacesTests = class
  private
    FPlaces: IAtlasLocalHistoryPlaces;
    /// <summary>APath mit den Trennern des Systems, wie die IDE ihn nennt.</summary>
    function Native(const APath: string): string;
    /// <summary>Ordner des Verlaufs, die Pfade mit „/“.</summary>
    function Root(const AProject, AGroup, AWorkingCopy: string): string;
    /// <summary>Projekt Kasse.dproj in /Quelle/Kasse mit den Ausgabeordnern AOutputs für Win64 Debug.</summary>
    function Project(const AOutputs: TArray<string>): TAtlasLocalHistoryProject;
    /// <summary>Ausgabeordner eines Projekts mit dem Wert AOutput; mit „/“ und durch „;“ getrennt.</summary>
    function Outputs(const AOutput: string): string;
  public
    /// <summary>Neue Rechnung je Test.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Gibt die Rechnung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>In einer Arbeitskopie gilt ihre Wurzel.</summary>
    [Test]
    procedure WorkingCopyWins;
    /// <summary>Ohne Arbeitskopie gilt der Ordner der Projektgruppe, in dem das Projekt liegt.</summary>
    [Test]
    procedure GroupFolderHoldsTheProject;
    /// <summary>Liegt das Projekt neben der Gruppe, gilt sein eigener Ordner.</summary>
    [Test]
    procedure ProjectOutsideTheGroupKeepsItsFolder;
    /// <summary>Eine Gruppe im Nachbarordner mit gleichem Anfang umfasst das Projekt nicht.</summary>
    [Test]
    procedure SimilarFolderNameIsNotTheGroup;
    /// <summary>Ohne Projekt gibt es keinen Ort, auch nicht mit einer Arbeitskopie.</summary>
    [Test]
    procedure NoProjectNoPlace;
    /// <summary>Plattform, Konfiguration und Projektordner stehen im Ausgabeordner.</summary>
    [Test]
    [TestCase('Relativ', '.\$(Platform)\$(Config);/Quelle/Kasse/Win64/Debug', ';')]
    [TestCase('Projektordner', '$(ProjectDir)\Dcu;/Quelle/Kasse/Dcu', ';')]
    [TestCase('Daneben', '..\Bin;/Quelle/Bin', ';')]
    procedure OutputFolderIsResolved(const AValue, AExpected: string);
    /// <summary>Unbekannte Variablen, leere Werte und der Ordner mit den Quelltexten selbst zählen nicht.</summary>
    [Test]
    [TestCase('Unbekannt', '$(Gibtsnicht)\Dcu')]
    [TestCase('Leer', '')]
    [TestCase('Projektordner', '.\')]
    [TestCase('Darüber', '..\')]
    procedure FolderWithSourcesIsNoOutput(const AValue: string);
    /// <summary>Der Ausgabeordner eines Projekts bleibt drin, wenn darin die Quelltexte eines anderen liegen.</summary>
    [Test]
    procedure OutputAroundAnotherProjectDoesNotCount;
    /// <summary>Zu jedem Projekt gehören .dproj, .dpr und .dpk, dazu die Gruppe.</summary>
    [Test]
    procedure ProjectFilesNameSourcesAndGroup;
    /// <summary>Masken stehen durch Semikolon getrennt; Leerzeichen und leere Teile zählen nicht.</summary>
    [Test]
    procedure MasksAreSplit;
    /// <summary>Unter dem Ordner liegt, was darin oder tiefer steht; Schreibweise und Trenner zählen nicht.</summary>
    [Test]
    procedure ContainsFollowsTheFolder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Places;

{ TAtlasLocalHistoryPlacesTests }

procedure TAtlasLocalHistoryPlacesTests.SetUp;
begin
  FPlaces := TAtlasLocalHistoryPlaces.Create;
end;

procedure TAtlasLocalHistoryPlacesTests.TearDown;
begin
  FPlaces := nil;
end;

function TAtlasLocalHistoryPlacesTests.Native(const APath: string): string;
begin
  Result := APath.Replace('/', PathDelim);
end;

function TAtlasLocalHistoryPlacesTests.Root(const AProject, AGroup, AWorkingCopy: string): string;
begin
  Result := FPlaces.RootOf(Native(AProject), Native(AGroup), Native(AWorkingCopy)).Replace('\', '/');
end;

function TAtlasLocalHistoryPlacesTests.Project(const AOutputs: TArray<string>): TAtlasLocalHistoryProject;
begin
  Result := Default(TAtlasLocalHistoryProject);
  Result.FileName := Native('/Quelle/Kasse/Kasse.dproj');
  Result.Platform := 'Win64';
  Result.Configuration := 'Debug';
  Result.Outputs := AOutputs;
end;

function TAtlasLocalHistoryPlacesTests.Outputs(const AOutput: string): string;
begin
  Result := string.Join(';', FPlaces.OutputFolders(TArray<TAtlasLocalHistoryProject>.Create(
    Project(TArray<string>.Create(AOutput))))).Replace('\', '/');
end;

procedure TAtlasLocalHistoryPlacesTests.WorkingCopyWins;
begin
  Assert.AreEqual('/Quelle', Root('/Quelle/Kasse/Kasse.dproj', '/Quelle/Kasse/Alles.groupproj', '/Quelle'));
end;

procedure TAtlasLocalHistoryPlacesTests.GroupFolderHoldsTheProject;
begin
  Assert.AreEqual('/Quelle', Root('/Quelle/Kasse/Kasse.dproj', '/Quelle/Alles.groupproj', ''));
end;

procedure TAtlasLocalHistoryPlacesTests.ProjectOutsideTheGroupKeepsItsFolder;
begin
  Assert.AreEqual('/Quelle/Kasse', Root('/Quelle/Kasse/Kasse.dproj', '/Gruppen/Alles.groupproj', ''));
  Assert.AreEqual('/Quelle/Kasse', Root('/Quelle/Kasse/Kasse.dproj', '', ''), 'ohne Gruppe');
end;

procedure TAtlasLocalHistoryPlacesTests.SimilarFolderNameIsNotTheGroup;
begin
  Assert.AreEqual('/Quelle/KasseNeu', Root('/Quelle/KasseNeu/Kasse.dproj', '/Quelle/Kasse/Alles.groupproj', ''));
end;

procedure TAtlasLocalHistoryPlacesTests.NoProjectNoPlace;
begin
  Assert.AreEqual('', Root('', '/Quelle/Alles.groupproj', '/Quelle'));
end;

procedure TAtlasLocalHistoryPlacesTests.OutputFolderIsResolved(const AValue, AExpected: string);
begin
  Assert.AreEqual(AExpected, Outputs(AValue));
end;

procedure TAtlasLocalHistoryPlacesTests.FolderWithSourcesIsNoOutput(const AValue: string);
begin
  Assert.AreEqual('', Outputs(AValue));
end;

procedure TAtlasLocalHistoryPlacesTests.OutputAroundAnotherProjectDoesNotCount;
var
  mTool: TAtlasLocalHistoryProject;
  mFolders: TArray<string>;
begin
  mTool := Default(TAtlasLocalHistoryProject);
  mTool.FileName := Native('/Quelle/Werkzeug/Werkzeug.dproj');
  mTool.Outputs := TArray<string>.Create('..\Ausgabe', '..\Kasse');
  mFolders := FPlaces.OutputFolders(TArray<TAtlasLocalHistoryProject>.Create(mTool, Project(nil)));
  Assert.AreEqual(1, Integer(Length(mFolders)));
  Assert.AreEqual('/Quelle/Ausgabe', mFolders[0].Replace('\', '/'));
end;

procedure TAtlasLocalHistoryPlacesTests.ProjectFilesNameSourcesAndGroup;
begin
  Assert.AreEqual('/Q/Alles.groupproj|/Q/A.dproj|/Q/A.dpr|/Q/A.dpk|/Q/B.dproj|/Q/B.dpr|/Q/B.dpk', string.Join('|',
    FPlaces.ProjectFiles('/Q/Alles.groupproj', TArray<string>.Create('/Q/A.dproj', '/Q/B.dproj'))));
  Assert.AreEqual('/Q/A.dproj|/Q/A.dpr|/Q/A.dpk', string.Join('|',
    FPlaces.ProjectFiles('', TArray<string>.Create('/Q/A.dproj'))), 'ohne Gruppe');
end;

procedure TAtlasLocalHistoryPlacesTests.MasksAreSplit;
begin
  Assert.AreEqual('*.rc|Generated', string.Join('|', FPlaces.Masks(' *.rc ;; Generated;')));
  Assert.AreEqual(0, Integer(Length(FPlaces.Masks(''))));
end;

procedure TAtlasLocalHistoryPlacesTests.ContainsFollowsTheFolder;
begin
  Assert.IsTrue(FPlaces.Contains('C:\Quelle\', 'c:/quelle/Kasse/Kasse.pas'));
  Assert.IsFalse(FPlaces.Contains('C:\Quelle', 'C:\QuelleNeu\Kasse.pas'));
  Assert.IsFalse(FPlaces.Contains('', 'C:\Quelle\Kasse.pas'), 'ohne Ordner');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryPlacesTests);

end.

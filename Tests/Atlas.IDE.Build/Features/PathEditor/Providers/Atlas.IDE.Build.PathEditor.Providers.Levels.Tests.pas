unit Atlas.IDE.Build.PathEditor.Providers.Levels.Tests;

// Ebenen des Pfad-Editors (#781): Beschriftung, Gegenstücke, aktive Plattform und die Werte für $(…) je Ebene.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.PathEditor.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPathLevelLogicTests = class
  private
    FLogic: IAtlasPathLevelLogic;
    FBase: string;
    /// <summary>Eine Pfadliste der IDE.</summary>
    function Value(AIsBase: Boolean; const AConfig, APlatform, AValue: string): TAtlasPathLevelValue;
  public
    /// <summary>Legt die Logik an; die Basis heißt „Basis“.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt sie frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Beschriftet mit Basis oder Konfiguration, dahinter die Plattform; der Name der Basis folgt der
    /// Sprache.</summary>
    [Test]
    procedure CaptionNamesConfigAndPlatform;
    /// <summary>Konfigurationen derselben Plattform haben dieselbe Gruppe, die Basis hat keine.</summary>
    [Test]
    procedure ConfigsOfOnePlatformArePeers;
    /// <summary>Der Wert wird an „;“ zerlegt.</summary>
    [Test]
    procedure ValueBecomesEntries;
    /// <summary>Bibliothekspfad: je Plattform eine Ebene, alle Gegenstücke, die aktive zuerst offen.</summary>
    [Test]
    procedure LibraryLevelsArePeersAndActiveIsFound;
    /// <summary>Unbekannte aktive Plattform: die erste Ebene ist offen.</summary>
    [Test]
    procedure UnknownActivePlatformOpensTheFirst;
    /// <summary>Plattform und Konfiguration der Ebene gehen vor, sonst gelten die des Projekts.</summary>
    [Test]
    procedure MacroScopePrefersTheLevel;
  end;

implementation

uses
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.PathEditor.Providers.Levels;

{ TAtlasPathLevelLogicTests }

procedure TAtlasPathLevelLogicTests.Setup;
begin
  FBase := 'Basis';
  FLogic := TAtlasPathLevelLogic.Create(
    function: string
    begin
      Result := FBase;
    end);
end;

procedure TAtlasPathLevelLogicTests.TearDown;
begin
  FLogic := nil;
  FBase := '';
end;

function TAtlasPathLevelLogicTests.Value(AIsBase: Boolean; const AConfig, APlatform,
  AValue: string): TAtlasPathLevelValue;
begin
  Result.IsBase := AIsBase;
  Result.Config := AConfig;
  Result.Platform := APlatform;
  Result.Value := AValue;
end;

procedure TAtlasPathLevelLogicTests.CaptionNamesConfigAndPlatform;
var
  mLevels: TAtlasPathLevels;
begin
  mLevels := FLogic.SearchLevels([Value(True, 'Base', '', ''), Value(True, 'Base', 'Win64', ''),
    Value(False, 'Debug', '', ''), Value(False, 'Debug', 'Win32', '')]);
  Assert.AreEqual(4, Integer(Length(mLevels)));
  Assert.AreEqual('Basis', mLevels[0].Caption);
  Assert.AreEqual('Basis · Win64', mLevels[1].Caption);
  Assert.AreEqual('Debug', mLevels[2].Caption);
  Assert.AreEqual('Debug · Win32', mLevels[3].Caption);
  FBase := 'Base';
  Assert.AreEqual('Base', FLogic.SearchLevels([Value(True, '', '', '')])[0].Caption);
end;

procedure TAtlasPathLevelLogicTests.ConfigsOfOnePlatformArePeers;
var
  mLevels: TAtlasPathLevels;
begin
  mLevels := FLogic.SearchLevels([Value(True, 'Base', 'Win32', ''), Value(False, 'Debug', 'Win32', ''),
    Value(False, 'Release', 'Win32', ''), Value(False, 'Release', 'Win64', '')]);
  Assert.IsTrue(mLevels[0].IsBase);
  Assert.AreEqual('', mLevels[0].Group);
  Assert.AreNotEqual('', mLevels[1].Group);
  Assert.AreEqual(mLevels[1].Group, mLevels[2].Group);
  Assert.AreNotEqual(mLevels[2].Group, mLevels[3].Group);
  Assert.AreEqual('Release', mLevels[3].Config);
  Assert.AreEqual('Win64', mLevels[3].Platform);
end;

procedure TAtlasPathLevelLogicTests.ValueBecomesEntries;
var
  mLevels: TAtlasPathLevels;
begin
  mLevels := FLogic.SearchLevels([Value(False, 'Debug', '', 'C:\A;$(BDS)\lib')]);
  Assert.AreEqual(2, Integer(Length(mLevels[0].Entries)));
  Assert.AreEqual('C:\A', mLevels[0].Entries[0]);
  Assert.AreEqual('$(BDS)\lib', mLevels[0].Entries[1]);
end;

procedure TAtlasPathLevelLogicTests.LibraryLevelsArePeersAndActiveIsFound;
var
  mLevels: TAtlasPathLevels;
  mActive: Integer;
begin
  mLevels := FLogic.LibraryLevels([Value(False, '', 'Win32', 'C:\A'), Value(False, '', 'Win64', 'C:\B')], 'win64',
    mActive);
  Assert.AreEqual(1, mActive);
  Assert.AreEqual('Win32', mLevels[0].Caption);
  Assert.AreEqual('Win64', mLevels[1].Platform);
  Assert.AreNotEqual('', mLevels[0].Group);
  Assert.AreEqual(mLevels[0].Group, mLevels[1].Group);
  Assert.AreEqual('C:\B', mLevels[1].Entries[0]);
end;

procedure TAtlasPathLevelLogicTests.UnknownActivePlatformOpensTheFirst;
var
  mActive: Integer;
begin
  mActive := 7;
  FLogic.LibraryLevels([Value(False, '', 'Win32', ''), Value(False, '', 'Win64', '')], 'Linux64', mActive);
  Assert.AreEqual(0, mActive);
end;

procedure TAtlasPathLevelLogicTests.MacroScopePrefersTheLevel;
var
  mProject, mScope: TAtlasPathMacroScope;
  mLevel: TAtlasPathLevel;
begin
  mProject.Platform := 'Win32';
  mProject.Config := 'Debug';
  mLevel := Default(TAtlasPathLevel);
  mScope := FLogic.MacroScope(mLevel, mProject);
  Assert.AreEqual('Win32|Debug', mScope.Platform + '|' + mScope.Config);
  mLevel.Platform := 'Win64';
  mScope := FLogic.MacroScope(mLevel, mProject);
  Assert.AreEqual('Win64|Debug', mScope.Platform + '|' + mScope.Config);
  mLevel.Config := 'Release';
  mScope := FLogic.MacroScope(mLevel, mProject);
  Assert.AreEqual('Win64|Release', mScope.Platform + '|' + mScope.Config);
end;

end.

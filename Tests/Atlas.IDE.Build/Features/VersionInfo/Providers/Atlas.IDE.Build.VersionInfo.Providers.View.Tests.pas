unit Atlas.IDE.Build.VersionInfo.Providers.View.Tests;

// Fenster „Versionsinfo“ (#790), Kern: Tabelle aus dem Stand der Projektoptionen mit Vererbung, Pläne für Bearbeiten,
// „Für alle setzen“ und „Abweichung entfernen“ (auch für die Schlüsselliste VerInfo_Keys) und die Buildnummer nach
// einem Build, jeweils ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasVersionInfoViewTests = class
  public
    /// <summary>Spalten sind die Basis und je Konfiguration ihre Plattformen; ohne Plattformen sie selbst.</summary>
    [Test]
    procedure ColumnsAreTheBaseAndTheDeepestLevelOfEachConfiguration;
    [Test]
    procedure ChainRunsFromBaseToPlatformLevel;
    [Test]
    procedure EffectiveValueComesFromTheLastLevel;
    [Test]
    procedure InheritedCellsAreNotOwnAndNotMarked;
    [Test]
    procedure DeviatingCellIsMarkedExactly;
    [Test]
    procedure TableListsStandardKeysFirstAndExtrasAfter;
    [Test]
    procedure KeyCellIsOwnOnlyWhereItDiffersFromTheInherited;
    [Test]
    procedure CheckNormalizesFlagsAndNumbers;
    [Test]
    procedure CheckRejectsWrongInput;
    [Test]
    procedure EditSetsTheOwnValueOfTheColumn;
    [Test]
    procedure EditWithTheEffectiveValueChangesNothing;
    [Test]
    procedure EditWithWrongInputChangesNothing;
    [Test]
    procedure EditWithEmptyValueInheritsAgain;
    [Test]
    procedure EditKeyOnInheritingColumnWritesTheWholeList;
    [Test]
    procedure EditKeyBackToTheInheritedListRemovesTheOwnList;
    [Test]
    procedure SetForAllWritesTheBaseAndRemovesDeviations;
    [Test]
    procedure SetForAllKeyLeavesOnlyTheBaseValue;
    [Test]
    procedure SetForAllKeyKeepsListsWithOtherDeviations;
    [Test]
    procedure RemoveDeviationOfOptionInheritsAgain;
    [Test]
    procedure RemoveDeviationOfKeyRestoresTheInheritedValue;
    [Test]
    procedure RemoveDeviationOfKeyDropsEntryTheParentLacks;
    [Test]
    procedure RemoveDeviationOnBaseDoesNothing;
    [Test]
    procedure ApplyCreatesMissingLevelsAndRemovesValues;
    [Test]
    procedure ApplyKeepsTheOriginalSnapshot;
    [Test]
    procedure AutoModeIsReadFromTheName;
    [Test]
    procedure AutoModeNamesMatchTheSettings;
    [Test]
    procedure IncrementInReleaseModeCountsReleaseBuildsOnly;
    [Test]
    procedure IncrementWritesWhereTheValueComesFrom;
    [Test]
    procedure IncrementInAlwaysModeCountsDebugToo;
    [Test]
    procedure IncrementLeavesCountingToTheIde;
    [Test]
    procedure IncrementNeedsSuccessAndIncludedVersionInfo;
    [Test]
    procedure IncrementStartsAtOneWithoutBuildNumber;
    [Test]
    procedure OffModeNeverIncrements;
    [Test]
    procedure LogicPlansThroughTheReferences;
    [Test]
    procedure TableAnswersCellRowAndSiteQueries;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.VersionInfo.Contract,
  Atlas.IDE.Build.VersionInfo.Providers.View;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasVersionInfoLogic;
begin
  Result := TAtlasVersionInfoView.Create;
end;

const
  cBaseKeys = 'CompanyName=ACME;FileDescription=Main app;FileVersion=1.0.0.5;ProductName=App';

function Site(AIsBase: Boolean; const AConfig, APlatform: string): TAtlasVersionSite;
begin
  Result := TAtlasVersionSite.Make(AIsBase, AConfig, APlatform);
end;

function Column(AIsBase: Boolean; const AConfig, APlatform: string): TAtlasVersionColumn;
begin
  Result := Default(TAtlasVersionColumn);
  Result.Site := Site(AIsBase, AConfig, APlatform);
end;

function Level(const ASite: TAtlasVersionSite; const AValues: array of string): TAtlasVersionLevel;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasVersionLevel);
  Result.Site := ASite;
  mIndex := 0;
  while mIndex < High(AValues) do
  begin
    Result := Result.WithValue(AValues[mIndex], AValues[mIndex + 1]);
    Inc(mIndex, 2);
  end;
end;

/// <summary>Projekt mit Basis, Debug und Release je für Win32 und Win64; die Basis trägt alle Werte.</summary>
function Project(const ALevels: array of TAtlasVersionLevel): TAtlasVersionSnapshot;
var
  mLevel: TAtlasVersionLevel;
begin
  Result := Default(TAtlasVersionSnapshot);
  Result.Project := 'C:\P\App.dproj';
  Result.Columns := [Column(True, '', ''), Column(False, 'Debug', 'Win32'), Column(False, 'Debug', 'Win64'),
    Column(False, 'Release', 'Win32'), Column(False, 'Release', 'Win64')];
  for mLevel in ALevels do
  begin
    Result.Levels := Result.Levels + [mLevel];
  end;
end;

function BaseLevel: TAtlasVersionLevel;
begin
  Result := Level(Site(True, '', ''), ['VerInfo_MajorVer', '1', 'VerInfo_MinorVer', '0', 'VerInfo_Release', '0',
    'VerInfo_Build', '5', 'VerInfo_IncludeVerInfo', 'true', 'VerInfo_Locale', '1031', 'VerInfo_Keys', cBaseKeys]);
end;

function RowRef(AKind: TAtlasVersionRowKind; const AName: string): TAtlasVersionRowRef;
begin
  Result := TAtlasVersionRowRef.Make(AKind, AName);
end;

function Build: TAtlasVersionRowRef;
begin
  Result := RowRef(TAtlasVersionRowKind.Number, TAtlasVersionInfoView.cBuild);
end;

function Company: TAtlasVersionRowRef;
begin
  Result := RowRef(TAtlasVersionRowKind.Key, 'CompanyName');
end;

function Release32: TAtlasVersionSite;
begin
  Result := Site(False, 'Release', 'Win32');
end;

function ValueOf(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite;
  const AOption: string): string;
var
  mOrigin: TAtlasVersionSite;
begin
  TAtlasVersionInfoView.Effective(ASnapshot, ASite, AOption, Result, mOrigin);
end;

{ TAtlasVersionInfoViewTests }

procedure TAtlasVersionInfoViewTests.ColumnsAreTheBaseAndTheDeepestLevelOfEachConfiguration;
var
  mColumns: TArray<TAtlasVersionColumn>;
begin
  mColumns := Logic.ColumnsOf([TAtlasVersionSite.Make(True, '', ''), TAtlasVersionSite.Make(True, '', 'Win32'),
    TAtlasVersionSite.Make(False, 'Debug', ''), TAtlasVersionSite.Make(False, 'Release', ''),
    TAtlasVersionSite.Make(False, 'release', 'Win32'), TAtlasVersionSite.Make(False, 'Release', 'Win64')]);
  Assert.AreEqual(4, Integer(Length(mColumns)));
  Assert.AreEqual('B|', mColumns[0].Site.Key, 'die Basis, nicht ihre Plattformebene');
  Assert.AreEqual('debug|', mColumns[1].Site.Key, 'ohne Plattformen die Konfiguration selbst');
  Assert.AreEqual('release|win32', mColumns[2].Site.Key);
  Assert.AreEqual('release|win64', mColumns[3].Site.Key);
  Assert.AreEqual(0, Integer(Length(Logic.ColumnsOf(nil))));
end;

procedure TAtlasVersionInfoViewTests.ChainRunsFromBaseToPlatformLevel;
var
  mChain: TArray<TAtlasVersionSite>;
begin
  mChain := TAtlasVersionInfoView.Chain(Release32);
  Assert.AreEqual(4, Integer(Length(mChain)));
  Assert.AreEqual('B|', mChain[0].Key);
  Assert.AreEqual('B|win32', mChain[1].Key);
  Assert.AreEqual('release|', mChain[2].Key);
  Assert.AreEqual('release|win32', mChain[3].Key);
  Assert.AreEqual(1, Integer(Length(TAtlasVersionInfoView.Chain(Site(True, '', '')))));
  Assert.AreEqual(2, Integer(Length(TAtlasVersionInfoView.Chain(Site(False, 'Debug', '')))));
end;

procedure TAtlasVersionInfoViewTests.EffectiveValueComesFromTheLastLevel;
var
  mSnapshot: TAtlasVersionSnapshot;
  mValue: string;
  mOrigin: TAtlasVersionSite;
begin
  mSnapshot := Project([BaseLevel, Level(Site(False, 'Release', ''), ['VerInfo_Build', '6']),
    Level(Release32, ['VerInfo_Build', '7'])]);
  Assert.IsTrue(TAtlasVersionInfoView.Effective(mSnapshot, Release32, 'VerInfo_Build', mValue, mOrigin));
  Assert.AreEqual('7', mValue);
  Assert.AreEqual('release|win32', mOrigin.Key);
  Assert.IsTrue(TAtlasVersionInfoView.Effective(mSnapshot, Site(False, 'Release', 'Win64'), 'VerInfo_Build', mValue,
    mOrigin));
  Assert.AreEqual('6', mValue, 'Win64 erbt von der Konfiguration');
  Assert.IsTrue(TAtlasVersionInfoView.Effective(mSnapshot, Site(False, 'Debug', 'Win32'), 'VerInfo_Build', mValue,
    mOrigin));
  Assert.AreEqual('5', mValue);
  Assert.AreEqual('B|', mOrigin.Key);
  Assert.IsFalse(TAtlasVersionInfoView.Effective(mSnapshot, Release32, 'VerInfo_AutoGenVersion', mValue, mOrigin));
  Assert.AreEqual('', mValue);
end;

procedure TAtlasVersionInfoViewTests.InheritedCellsAreNotOwnAndNotMarked;
var
  mTable: TAtlasVersionTable;
  mRow: TAtlasVersionRow;
begin
  mTable := Logic.Table(Project([BaseLevel]));
  mRow := mTable.Rows[mTable.RowIndex(TAtlasVersionRowKind.Number, 'VerInfo_Build')];
  Assert.AreEqual(5, Integer(Length(mRow.Cells)));
  Assert.AreEqual('5', mRow.Cells[3].Value);
  Assert.IsTrue(mRow.Cells[3].Present);
  Assert.IsFalse(mRow.Cells[3].Own, 'geerbt');
  Assert.IsTrue(mRow.Cells[0].Own, 'die Basis trägt ihn');
  Assert.IsFalse(mRow.Differs);
end;

procedure TAtlasVersionInfoViewTests.DeviatingCellIsMarkedExactly;
var
  mTable: TAtlasVersionTable;
  mRow: TAtlasVersionRow;
  mIndex: Integer;
begin
  mTable := Logic.Table(Project([BaseLevel, Level(Release32, ['VerInfo_Build', '7'])]));
  mRow := mTable.Rows[mTable.RowIndex(TAtlasVersionRowKind.Number, 'VerInfo_Build')];
  Assert.IsTrue(mRow.Differs);
  for mIndex := 0 to High(mRow.Cells) do
  begin
    Assert.AreEqual(mIndex = 3, mRow.Cells[mIndex].Differs, 'Spalte ' + IntToStr(mIndex));
  end;
  Assert.AreEqual('7', mRow.Cells[3].Value);
  Assert.IsTrue(mRow.Cells[3].Own);
  Assert.IsFalse(mTable.Rows[mTable.RowIndex(TAtlasVersionRowKind.Number, 'VerInfo_MajorVer')].Differs);
end;

procedure TAtlasVersionInfoViewTests.TableListsStandardKeysFirstAndExtrasAfter;
var
  mTable: TAtlasVersionTable;
  mFirstKey: Integer;
begin
  mTable := Logic.Table(Project([BaseLevel, Level(Site(False, 'Debug', 'Win32'),
    ['VerInfo_Keys', cBaseKeys + ';CustomKey=1'])]));
  mFirstKey := mTable.RowIndex(TAtlasVersionRowKind.Key, 'CompanyName');
  Assert.IsTrue(mFirstKey > mTable.RowIndex(TAtlasVersionRowKind.Locale, 'VerInfo_Locale'));
  Assert.AreEqual(mFirstKey + 1, mTable.RowIndex(TAtlasVersionRowKind.Key, 'FileDescription'));
  Assert.AreEqual(mFirstKey + 10, mTable.RowIndex(TAtlasVersionRowKind.Key, 'CustomKey'),
    'Eintrag außerhalb der üblichen zuletzt');
  Assert.IsTrue(mTable.RowIndex(TAtlasVersionRowKind.Key, 'LegalCopyright') >= 0, 'üblicher Eintrag auch ohne Wert');
  Assert.AreEqual(-1, mTable.RowIndex(TAtlasVersionRowKind.Key, 'Unknown'));
end;

procedure TAtlasVersionInfoViewTests.KeyCellIsOwnOnlyWhereItDiffersFromTheInherited;
var
  mTable: TAtlasVersionTable;
  mCompany, mDescription: TAtlasVersionRow;
begin
  mTable := Logic.Table(Project([BaseLevel, Level(Release32, ['VerInfo_Keys',
    'CompanyName=Beta;FileDescription=Main app;FileVersion=1.0.0.5;ProductName=App'])]));
  mCompany := mTable.Rows[mTable.RowIndex(TAtlasVersionRowKind.Key, 'CompanyName')];
  mDescription := mTable.Rows[mTable.RowIndex(TAtlasVersionRowKind.Key, 'FileDescription')];
  Assert.AreEqual('Beta', mCompany.Cells[3].Value);
  Assert.IsTrue(mCompany.Cells[3].Own);
  Assert.IsTrue(mCompany.Cells[3].Differs);
  Assert.AreEqual('ACME', mCompany.Cells[4].Value, 'Win64 erbt die Basisliste');
  Assert.IsFalse(mCompany.Cells[4].Own);
  Assert.IsFalse(mDescription.Cells[3].Own, 'gleich dem Geerbten, obwohl die Liste eigen ist');
  Assert.IsFalse(mDescription.Cells[3].Differs);
  Assert.IsTrue(mCompany.Differs);
  Assert.IsFalse(mDescription.Differs);
end;

procedure TAtlasVersionInfoViewTests.CheckNormalizesFlagsAndNumbers;
var
  mValue: string;
begin
  mValue := ' TRUE ';
  Assert.IsTrue(Logic.Check(RowRef(TAtlasVersionRowKind.Flag, 'VerInfo_IncludeVerInfo'), mValue) =
    TAtlasVersionProblem.None);
  Assert.AreEqual('true', mValue);
  mValue := '0';
  Logic.Check(RowRef(TAtlasVersionRowKind.Flag, 'VerInfo_IncludeVerInfo'), mValue);
  Assert.AreEqual('false', mValue);
  mValue := ' 42 ';
  Assert.IsTrue(Logic.Check(Build, mValue) = TAtlasVersionProblem.None);
  Assert.AreEqual('42', mValue);
  mValue := '  ';
  Assert.IsTrue(Logic.Check(Build, mValue) = TAtlasVersionProblem.None);
  Assert.AreEqual('', mValue);
  mValue := ' Acme ';
  Assert.IsTrue(Logic.Check(Company, mValue) = TAtlasVersionProblem.None);
  Assert.AreEqual(' Acme ', mValue, 'Schlüsselwerte bleiben, wie sie sind');
end;

procedure TAtlasVersionInfoViewTests.CheckRejectsWrongInput;
var
  mValue: string;
begin
  mValue := 'abc';
  Assert.IsTrue(Logic.Check(Build, mValue) = TAtlasVersionProblem.NotNumber);
  mValue := '-1';
  Assert.IsTrue(Logic.Check(Build, mValue) = TAtlasVersionProblem.NotNumber);
  mValue := '1234567890';
  Assert.IsTrue(Logic.Check(Build, mValue) = TAtlasVersionProblem.NotNumber, 'zu lang');
  mValue := 'vielleicht';
  Assert.IsTrue(Logic.Check(RowRef(TAtlasVersionRowKind.Flag, 'VerInfo_AutoGenVersion'), mValue) =
    TAtlasVersionProblem.NotFlag);
end;

procedure TAtlasVersionInfoViewTests.EditSetsTheOwnValueOfTheColumn;
var
  mWrites: TArray<TAtlasVersionWrite>;
begin
  mWrites := Logic.PlanEdit(Project([BaseLevel]), Release32, Build, '9');
  Assert.AreEqual(1, Integer(Length(mWrites)));
  Assert.AreEqual('release|win32', mWrites[0].Site.Key);
  Assert.AreEqual('VerInfo_Build', mWrites[0].Option);
  Assert.AreEqual('9', mWrites[0].Value);
  Assert.IsFalse(mWrites[0].Remove);
end;

procedure TAtlasVersionInfoViewTests.EditWithTheEffectiveValueChangesNothing;
begin
  Assert.AreEqual(0, Integer(Length(Logic.PlanEdit(Project([BaseLevel]), Release32, Build, '5'))));
end;

procedure TAtlasVersionInfoViewTests.EditWithWrongInputChangesNothing;
begin
  Assert.AreEqual(0, Integer(Length(Logic.PlanEdit(Project([BaseLevel]), Release32, Build, 'x'))));
end;

procedure TAtlasVersionInfoViewTests.EditWithEmptyValueInheritsAgain;
var
  mWrites: TArray<TAtlasVersionWrite>;
  mSnapshot: TAtlasVersionSnapshot;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Build', '7'])]);
  mWrites := Logic.PlanEdit(mSnapshot, Release32, Build, '');
  Assert.AreEqual(1, Integer(Length(mWrites)));
  Assert.IsTrue(mWrites[0].Remove);
  Assert.AreEqual(0, Integer(Length(Logic.PlanEdit(Project([BaseLevel]), Release32, Build, ''))),
    'ohne eigenen Wert nichts zu entfernen');
end;

procedure TAtlasVersionInfoViewTests.EditKeyOnInheritingColumnWritesTheWholeList;
var
  mWrites: TArray<TAtlasVersionWrite>;
begin
  mWrites := Logic.PlanEdit(Project([BaseLevel]), Release32, Company, 'Beta');
  Assert.AreEqual(1, Integer(Length(mWrites)));
  Assert.AreEqual('VerInfo_Keys', mWrites[0].Option);
  Assert.AreEqual('CompanyName=Beta;FileDescription=Main app;FileVersion=1.0.0.5;ProductName=App', mWrites[0].Value);
end;

procedure TAtlasVersionInfoViewTests.EditKeyBackToTheInheritedListRemovesTheOwnList;
var
  mWrites: TArray<TAtlasVersionWrite>;
  mSnapshot: TAtlasVersionSnapshot;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Keys',
    'CompanyName=Beta;FileDescription=Main app;FileVersion=1.0.0.5;ProductName=App'])]);
  mWrites := Logic.PlanEdit(mSnapshot, Release32, Company, 'ACME');
  Assert.AreEqual(1, Integer(Length(mWrites)));
  Assert.IsTrue(mWrites[0].Remove);
  Assert.AreEqual('VerInfo_Keys', mWrites[0].Option);
end;

procedure TAtlasVersionInfoViewTests.SetForAllWritesTheBaseAndRemovesDeviations;
var
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Build', '7']),
    Level(Site(False, 'Debug', ''), ['VerInfo_Build', '3'])]);
  mWrites := Logic.PlanSetForAll(mSnapshot, Build, '9');
  Assert.AreEqual(3, Integer(Length(mWrites)));
  Assert.AreEqual('B|', mWrites[0].Site.Key);
  Assert.AreEqual('9', mWrites[0].Value);
  mAfter := Logic.Apply(mSnapshot, mWrites);
  Assert.AreEqual('9', ValueOf(mAfter, Release32, 'VerInfo_Build'));
  Assert.AreEqual('9', ValueOf(mAfter, Site(False, 'Debug', 'Win64'), 'VerInfo_Build'));
  Assert.IsFalse(Logic.Table(mAfter).Rows[Logic.Table(mAfter).RowIndex(
    TAtlasVersionRowKind.Number, 'VerInfo_Build')].Differs);
end;

procedure TAtlasVersionInfoViewTests.SetForAllKeyLeavesOnlyTheBaseValue;
var
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
  mIndex: Integer;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Keys',
    'CompanyName=Beta;FileDescription=Main app;FileVersion=1.0.0.5;ProductName=App'])]);
  mWrites := Logic.PlanSetForAll(mSnapshot, Company, 'Gamma');
  Assert.AreEqual(2, Integer(Length(mWrites)));
  Assert.AreEqual('CompanyName=Gamma;FileDescription=Main app;FileVersion=1.0.0.5;ProductName=App',
    mWrites[0].Value);
  Assert.IsTrue(mWrites[1].Remove, 'die eigene Liste der Spalte entfällt');
  mAfter := Logic.Apply(mSnapshot, mWrites);
  mIndex := mAfter.LevelIndex(Release32);
  Assert.AreEqual(0, Integer(Length(mAfter.Levels[mIndex].Names)), 'in der Ebene bleibt nichts stehen');
  Assert.AreEqual('Gamma', Logic.Table(mAfter).Rows[Logic.Table(mAfter).RowIndex(
    TAtlasVersionRowKind.Key, 'CompanyName')].Cells[3].Value);
end;

procedure TAtlasVersionInfoViewTests.SetForAllKeyKeepsListsWithOtherDeviations;
var
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
  mValue: string;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Keys',
    'CompanyName=Beta;FileDescription=Special;FileVersion=1.0.0.5;ProductName=App'])]);
  mWrites := Logic.PlanSetForAll(mSnapshot, Company, 'Gamma');
  mAfter := Logic.Apply(mSnapshot, mWrites);
  Assert.AreEqual('CompanyName=Gamma;FileDescription=Special;FileVersion=1.0.0.5;ProductName=App',
    ValueOf(mAfter, Release32, 'VerInfo_Keys'));
  mValue := ValueOf(mAfter, Site(False, 'Release', 'Win64'), 'CompanyName');
  Assert.AreEqual('', mValue, 'ein Schlüssel ist keine Option');
  Assert.AreEqual('Gamma', Logic.Table(mAfter).Rows[Logic.Table(mAfter).RowIndex(
    TAtlasVersionRowKind.Key, 'CompanyName')].Cells[4].Value);
end;

procedure TAtlasVersionInfoViewTests.RemoveDeviationOfOptionInheritsAgain;
var
  mSnapshot: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Build', '7'])]);
  mWrites := Logic.PlanRemove(mSnapshot, Release32, Build);
  Assert.AreEqual(1, Integer(Length(mWrites)));
  Assert.IsTrue(mWrites[0].Remove);
  Assert.AreEqual('5', ValueOf(Logic.Apply(mSnapshot, mWrites), Release32, 'VerInfo_Build'));
end;

procedure TAtlasVersionInfoViewTests.RemoveDeviationOfKeyRestoresTheInheritedValue;
var
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Keys',
    'CompanyName=Beta;FileDescription=Special;FileVersion=1.0.0.5;ProductName=App'])]);
  mWrites := Logic.PlanRemove(mSnapshot, Release32, Company);
  Assert.AreEqual(1, Integer(Length(mWrites)));
  Assert.IsFalse(mWrites[0].Remove, 'FileDescription weicht noch ab: die Liste bleibt');
  mAfter := Logic.Apply(mSnapshot, mWrites);
  Assert.AreEqual('CompanyName=ACME;FileDescription=Special;FileVersion=1.0.0.5;ProductName=App',
    ValueOf(mAfter, Release32, 'VerInfo_Keys'));
  // Weicht nur dieser Eintrag ab, entfällt die ganze eigene Liste.
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Keys',
    'CompanyName=Beta;FileDescription=Main app;FileVersion=1.0.0.5;ProductName=App'])]);
  mWrites := Logic.PlanRemove(mSnapshot, Release32, Company);
  Assert.AreEqual(1, Integer(Length(mWrites)));
  Assert.IsTrue(mWrites[0].Remove);
end;

procedure TAtlasVersionInfoViewTests.RemoveDeviationOfKeyDropsEntryTheParentLacks;
var
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
begin
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_Keys',
    cBaseKeys + ';CustomKey=1;Comments=x'])]);
  mWrites := Logic.PlanRemove(mSnapshot, Release32, RowRef(TAtlasVersionRowKind.Key, 'CustomKey'));
  mAfter := Logic.Apply(mSnapshot, mWrites);
  Assert.AreEqual(cBaseKeys + ';Comments=x', ValueOf(mAfter, Release32, 'VerInfo_Keys'));
end;

procedure TAtlasVersionInfoViewTests.RemoveDeviationOnBaseDoesNothing;
begin
  Assert.AreEqual(0, Integer(Length(Logic.PlanRemove(Project([BaseLevel]), Site(True, '', ''),
    Build))));
end;

procedure TAtlasVersionInfoViewTests.ApplyCreatesMissingLevelsAndRemovesValues;
var
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrite: TAtlasVersionWrite;
begin
  mSnapshot := Project([BaseLevel]);
  mWrite := Default(TAtlasVersionWrite);
  mWrite.Site := Release32;
  mWrite.Option := 'VerInfo_Build';
  mWrite.Value := '8';
  mAfter := Logic.Apply(mSnapshot, [mWrite]);
  Assert.AreEqual(2, Integer(Length(mAfter.Levels)));
  Assert.AreEqual('8', ValueOf(mAfter, Release32, 'VerInfo_Build'));
  mWrite.Remove := True;
  mWrite.Value := '';
  mAfter := Logic.Apply(mAfter, [mWrite]);
  Assert.AreEqual('5', ValueOf(mAfter, Release32, 'VerInfo_Build'));
  // Entfernen auf einer Ebene, die es nicht gibt, legt nichts an.
  mWrite.Site := Site(False, 'Staging', 'Win64');
  Assert.AreEqual(2, Integer(Length(Logic.Apply(mAfter, [mWrite]).Levels)));
end;

procedure TAtlasVersionInfoViewTests.ApplyKeepsTheOriginalSnapshot;
var
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
begin
  mSnapshot := Project([BaseLevel]);
  mWrites := Logic.PlanEdit(mSnapshot, Site(True, '', ''), Build, '6');
  mAfter := Logic.Apply(mSnapshot, mWrites);
  Assert.AreEqual('6', ValueOf(mAfter, Release32, 'VerInfo_Build'));
  Assert.AreEqual('5', ValueOf(mSnapshot, Release32, 'VerInfo_Build'));
end;

procedure TAtlasVersionInfoViewTests.AutoModeIsReadFromTheName;
begin
  Assert.IsTrue(Logic.AutoModeOf('release') = TAtlasVersionAutoMode.Release);
  Assert.IsTrue(Logic.AutoModeOf(' Always ') = TAtlasVersionAutoMode.Always);
  Assert.IsTrue(Logic.AutoModeOf('off') = TAtlasVersionAutoMode.Off);
  Assert.IsTrue(Logic.AutoModeOf('whatever') = TAtlasVersionAutoMode.Off);
  Assert.IsTrue(Logic.AutoModeOf('') = TAtlasVersionAutoMode.Off);
end;

procedure TAtlasVersionInfoViewTests.AutoModeNamesMatchTheSettings;
var
  mMode: TAtlasVersionAutoMode;
begin
  // Die Auswahl der Einstellung (cVersionAutoIncrementNames) und die Modi der View haben dieselbe Reihenfolge.
  for mMode := Low(TAtlasVersionAutoMode) to High(TAtlasVersionAutoMode) do
  begin
    Assert.IsTrue(Logic.AutoModeOf(cVersionAutoIncrementNames[Ord(mMode)]) = mMode);
  end;
  Assert.AreEqual(Integer(High(TAtlasVersionAutoMode)), High(cVersionAutoIncrementNames));
end;

procedure TAtlasVersionInfoViewTests.IncrementInReleaseModeCountsReleaseBuildsOnly;
var
  mPlan: TAtlasVersionIncrement;
begin
  mPlan := Logic.PlanIncrement(Project([BaseLevel]), 'Release', 'Win32',
    TAtlasVersionAutoMode.Release, True);
  Assert.AreEqual(6, mPlan.NewBuild);
  Assert.AreEqual(1, Integer(Length(mPlan.Writes)));
  Assert.AreEqual('6', mPlan.Writes[0].Value);
  mPlan := Logic.PlanIncrement(Project([BaseLevel]), 'Debug', 'Win32',
    TAtlasVersionAutoMode.Release, True);
  Assert.AreEqual(0, mPlan.NewBuild);
  Assert.AreEqual(0, Integer(Length(mPlan.Writes)));
end;

procedure TAtlasVersionInfoViewTests.IncrementWritesWhereTheValueComesFrom;
var
  mPlan: TAtlasVersionIncrement;
begin
  mPlan := Logic.PlanIncrement(Project([BaseLevel, Level(Release32, ['VerInfo_Build', '7'])]),
    'Release', 'Win32', TAtlasVersionAutoMode.Release, True);
  Assert.AreEqual(8, mPlan.NewBuild);
  Assert.AreEqual('release|win32', mPlan.Writes[0].Site.Key);
  mPlan := Logic.PlanIncrement(Project([BaseLevel, Level(Release32, ['VerInfo_Build', '7'])]),
    'Release', 'Win64', TAtlasVersionAutoMode.Release, True);
  Assert.AreEqual('B|', mPlan.Writes[0].Site.Key, 'Win64 erbt die Nummer der Basis');
end;

procedure TAtlasVersionInfoViewTests.IncrementInAlwaysModeCountsDebugToo;
var
  mPlan: TAtlasVersionIncrement;
begin
  mPlan := Logic.PlanIncrement(Project([BaseLevel]), 'Debug', 'Win32',
    TAtlasVersionAutoMode.Always, True);
  Assert.AreEqual(6, mPlan.NewBuild);
end;

procedure TAtlasVersionInfoViewTests.IncrementLeavesCountingToTheIde;
var
  mPlan: TAtlasVersionIncrement;
begin
  mPlan := Logic.PlanIncrement(Project([BaseLevel.WithValue('VerInfo_AutoGenVersion', 'true')]),
    'Release', 'Win32', TAtlasVersionAutoMode.Always, True);
  Assert.IsTrue(mPlan.IdeCounts);
  Assert.AreEqual(0, mPlan.NewBuild);
  Assert.AreEqual(0, Integer(Length(mPlan.Writes)));
end;

procedure TAtlasVersionInfoViewTests.IncrementNeedsSuccessAndIncludedVersionInfo;
var
  mSnapshot: TAtlasVersionSnapshot;
begin
  Assert.AreEqual(0, Logic.PlanIncrement(Project([BaseLevel]), 'Release', 'Win32',
    TAtlasVersionAutoMode.Always, False).NewBuild, 'gescheitert');
  mSnapshot := Project([BaseLevel, Level(Release32, ['VerInfo_IncludeVerInfo', 'false'])]);
  Assert.AreEqual(0, Logic.PlanIncrement(mSnapshot, 'Release', 'Win32',
    TAtlasVersionAutoMode.Always, True).NewBuild, 'ohne Versionsinfo');
  Assert.AreEqual(6, Logic.PlanIncrement(mSnapshot, 'Release', 'Win64',
    TAtlasVersionAutoMode.Always, True).NewBuild);
end;

procedure TAtlasVersionInfoViewTests.IncrementStartsAtOneWithoutBuildNumber;
var
  mPlan: TAtlasVersionIncrement;
begin
  mPlan := Logic.PlanIncrement(Project([Level(Site(True, '', ''), ['VerInfo_IncludeVerInfo',
    'true'])]), 'Release', 'Win32', TAtlasVersionAutoMode.Always, True);
  Assert.AreEqual(1, mPlan.NewBuild);
  Assert.AreEqual('B|', mPlan.Writes[0].Site.Key);
end;

procedure TAtlasVersionInfoViewTests.LogicPlansThroughTheReferences;
var
  mLogic: IAtlasVersionInfoLogic;
  mSnapshot, mAfter: TAtlasVersionSnapshot;
  mWrites: TArray<TAtlasVersionWrite>;
  mValue: string;
begin
  mLogic := TAtlasVersionInfoView.Create;
  mSnapshot := Project([BaseLevel]);
  Assert.AreEqual(5, Integer(Length(mLogic.Table(mSnapshot).Columns)));
  mValue := ' 12 ';
  Assert.IsTrue(mLogic.Check(Build, mValue) = TAtlasVersionProblem.None);
  Assert.AreEqual('12', mValue);
  mWrites := mLogic.PlanEdit(mSnapshot, Release32, Build, '12');
  Assert.AreEqual(1, Integer(Length(mWrites)));
  mAfter := mLogic.Apply(mSnapshot, mWrites);
  Assert.AreEqual('12', ValueOf(mAfter, Release32, 'VerInfo_Build'));
  Assert.AreEqual(1, Integer(Length(mLogic.PlanRemove(mAfter, Release32, Build))));
  Assert.AreEqual(2, Integer(Length(mLogic.PlanSetForAll(mAfter, Build, '20'))));
  Assert.AreEqual(0, mLogic.PlanIncrement(mSnapshot, 'Debug', 'Win32', TAtlasVersionAutoMode.Off, True).NewBuild);
end;

procedure TAtlasVersionInfoViewTests.TableAnswersCellRowAndSiteQueries;
var
  mTable: TAtlasVersionTable;
  mRow: Integer;
begin
  mTable := Logic.Table(Project([BaseLevel, Level(Release32, ['VerInfo_Build', '7'])]));
  mRow := mTable.RowIndex(TAtlasVersionRowKind.Number, 'VerInfo_Build');
  Assert.AreEqual('7', mTable.CellText(mRow, 3), 'Release Win32 trägt den eigenen Wert');
  Assert.AreEqual('5', mTable.CellText(mRow, 0), 'die Basis trägt 5');
  Assert.AreEqual('0', mTable.CellText(mTable.RowIndex(TAtlasVersionRowKind.Number, 'VerInfo_Release'), 0));
  Assert.AreEqual('', mTable.CellText(mTable.RowIndex(TAtlasVersionRowKind.Flag, 'VerInfo_AutoGenVersion'), 0),
    'ohne Wert bleibt die Zelle leer');
  Assert.AreEqual('', mTable.CellText(-1, 0));
  Assert.AreEqual('', mTable.CellText(mRow, 99));
  Assert.AreEqual('VerInfo_Build', mTable.RowRefAt(mRow).Name);
  Assert.IsTrue(mTable.RowRefAt(mRow).Kind = TAtlasVersionRowKind.Number);
  Assert.AreEqual('', mTable.RowRefAt(-1).Name);
  Assert.AreEqual('release|win32', mTable.SiteAt(3).Key);
  Assert.AreEqual('|', mTable.SiteAt(99).Key, 'ohne Spalte eine leere Ebene');
end;

procedure TAtlasVersionInfoViewTests.OffModeNeverIncrements;
begin
  Assert.AreEqual(0, Logic.PlanIncrement(Project([BaseLevel]), 'Release', 'Win32',
    TAtlasVersionAutoMode.Off, True).NewBuild);
end;

end.

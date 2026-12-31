unit Atlas.Common.Projects.Changes.Tests;

// Tests der lesbaren Änderungen an einer Projektdatei (#561): zwei Stände einer .dproj, je Option eine Zeile mit
// Geltungsbereich, Units und Konfigurationen, und was nicht erscheint (Umsortieren, Zuweisungen ohne Wirkung).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TProjectChangesTests = class
  private
    FLanguage: TTextLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IdenticalTextHasNoChanges;
    /// <summary>Ein Suchpfad nur für Debug und Win64: genau eine Zeile mit Konfiguration und Plattform.</summary>
    [Test]
    procedure AddedSearchPathIsOneLineWithConfigAndPlatform;
    /// <summary>Ein entferntes Symbol in Release gilt für beide Plattformen und steht in einer Zeile.</summary>
    [Test]
    procedure RemovedDefineSharesOneLineAcrossPlatforms;
    [Test]
    procedure ChangeInBaseIsOneLineForAllColumns;
    [Test]
    procedure ChangeInAllConfigurationsOfOnePlatform;
    [Test]
    procedure ValueSetAndRemovedAreWorded;
    [Test]
    procedure VersionBuildShowsOneLineAndKeepsDerivedKeysOut;
    [Test]
    procedure OtherVersionKeyIsShownByItsName;
    [Test]
    procedure UnitsAddedAndRemoved;
    [Test]
    procedure PackageAdded;
    /// <summary>Was die IDE nur umsortiert, erscheint nicht und wird gezählt.</summary>
    [Test]
    procedure ReorderedUnitsAreHiddenAndCounted;
    [Test]
    procedure ReorderedListEntriesAreHidden;
    /// <summary>Eine Zuweisung im Projekt, die jede Konfiguration überschreibt, ändert nichts.</summary>
    [Test]
    procedure OverriddenAssignmentIsHidden;
    [Test]
    procedure NewConfigurationIsOneLine;
    [Test]
    procedure NewPlatformNamesItsConfigurations;
    [Test]
    procedure RemovedConfigurationAndPlatform;
    [Test]
    procedure HiddenTextCountsInBothLanguages;
    [Test]
    procedure TextsAreEnglishWhenSet;
    [Test]
    procedure UndoOnlyForOptions;
    [Test]
    procedure LabelsOfKnownOptions;
    [Test]
    procedure RejectsInvalidXml;
    [Test]
    procedure UnitsInFoldersWithUmlautsAreUnchanged;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Changes;

const
  cFile = 'C:\Work\App\App.dproj';
  cConfigs: array[0..2] of string = ('Debug', 'Release', 'Staging');
  cPlatforms: array[0..1] of string = ('Win32', 'Win64');

/// <summary>Eine PropertyGroup; "~" steht für das Hochkomma der Bedingung.</summary>
function Group(const ACondition, ABody: string): string;
begin
  Result := '  <PropertyGroup Condition="' + StringReplace(ACondition, '~', '''', [rfReplaceAll]) + '">'#13#10 +
    ABody + '  </PropertyGroup>'#13#10;
end;

/// <summary>Optionen der Ebene AKey (Base, Cfg_1, Cfg_1_Win64); ATags sind die Eigenschaften ohne Einrückung.</summary>
function Opt(const AKey: string; const ATags: array of string): string;
var
  mBody, mTag: string;
begin
  mBody := '';
  for mTag in ATags do
  begin
    mBody := mBody + '    ' + mTag + #13#10;
  end;
  Result := Group('~$(' + AKey + ')~!=~~', mBody);
end;

/// <summary>Die Gruppen, mit denen RAD Studio die Ebenen aufbaut: Base, Plattformen, Konfigurationen.</summary>
function Levels(AConfigCount, APlatformCount: Integer): string;
var
  mConfig, mPlatform: Integer;
  mKey: string;
begin
  Result := Group('~$(Config)~==~Base~ or ~$(Base)~!=~~', '    <Base>true</Base>'#13#10);
  for mPlatform := 0 to APlatformCount - 1 do
  begin
    Result := Result + Group('(~$(Platform)~==~' + cPlatforms[mPlatform] + '~ and ~$(Base)~==~true~) or ~$(Base_' +
      cPlatforms[mPlatform] + ')~!=~~', '    <Base_' + cPlatforms[mPlatform] + '>true</Base_' + cPlatforms[mPlatform] +
      '>'#13#10'    <CfgParent>Base</CfgParent>'#13#10'    <Base>true</Base>'#13#10);
  end;
  for mConfig := 1 to AConfigCount do
  begin
    mKey := 'Cfg_' + IntToStr(mConfig);
    Result := Result + Group('~$(Config)~==~' + cConfigs[mConfig - 1] + '~ or ~$(' + mKey + ')~!=~~',
      '    <' + mKey + '>true</' + mKey + '>'#13#10'    <CfgParent>Base</CfgParent>'#13#10'    <Base>true</Base>'#13#10);
    for mPlatform := 0 to APlatformCount - 1 do
    begin
      Result := Result + Group('(~$(Platform)~==~' + cPlatforms[mPlatform] + '~ and ~$(' + mKey + ')~==~true~) or ~$(' +
        mKey + '_' + cPlatforms[mPlatform] + ')~!=~~', '    <' + mKey + '_' + cPlatforms[mPlatform] + '>true</' + mKey +
        '_' + cPlatforms[mPlatform] + '>'#13#10'    <CfgParent>' + mKey + '</CfgParent>'#13#10'    <' + mKey +
        '>true</' + mKey + '>'#13#10'    <Base>true</Base>'#13#10);
    end;
  end;
end;

/// <summary>Eine .dproj mit AConfigCount Konfigurationen (Debug, Release, Staging) und APlatformCount Plattformen
/// (Win32, Win64); AOptions sind die Gruppen der Optionen, AItems die Einträge der ItemGroup.</summary>
function Dproj(const AOptions, AItems: string; AConfigCount: Integer = 2; APlatformCount: Integer = 2): string;
var
  mIndex: Integer;
begin
  Result := '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '    <MainSource>App.dpr</MainSource>'#13#10 +
    '    <Config Condition="~$(Config)~==~~">Debug</Config>'#13#10 +
    '    <Platform Condition="~$(Platform)~==~~">Win32</Platform>'#13#10 +
    '  </PropertyGroup>'#13#10 + Levels(AConfigCount, APlatformCount) + AOptions +
    '  <ItemGroup>'#13#10 +
    '    <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10;
  for mIndex := 1 to AConfigCount do
  begin
    Result := Result + '    <BuildConfiguration Include="' + cConfigs[mIndex - 1] + '"><Key>Cfg_' + IntToStr(mIndex) +
      '</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10;
  end;
  Result := Result + AItems + '  </ItemGroup>'#13#10 + '  <ProjectExtensions><BorlandProject><Platforms>'#13#10;
  for mIndex := 0 to APlatformCount - 1 do
  begin
    Result := Result + '    <Platform value="' + cPlatforms[mIndex] + '">True</Platform>'#13#10;
  end;
  Result := StringReplace(Result + '  </Platforms></BorlandProject></ProjectExtensions>'#13#10 + '</Project>', '~', '''',
    [rfReplaceAll]);
end;

function Compare(const AOld, ANew: string): TProjectChangeSet;
begin
  Result := TProjectChanges.Compare(cFile, AOld, ANew);
end;

function Refs(const ANames: array of string): string;
var
  mName: string;
begin
  Result := '';
  for mName in ANames do
  begin
    Result := Result + '    <DCCReference Include="' + mName + '"/>'#13#10;
  end;
end;

function TextAt(const ASet: TProjectChangeSet; AIndex: Integer): string;
begin
  Result := '';
  if AIndex < Length(ASet.Changes) then
  begin
    Result := ASet.Changes[AIndex].Text;
  end;
end;

{ TProjectChangesTests }

procedure TProjectChangesTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TProjectChangesTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

procedure TProjectChangesTests.IdenticalTextHasNoChanges;
var
  mSet: TProjectChangeSet;
  mText: string;
begin
  mText := Dproj(Opt('Base', ['<DCC_Define>APP;$(DCC_Define)</DCC_Define>']), Refs(['A.pas', 'B.pas']));
  mSet := Compare(mText, mText);
  Assert.AreEqual(0, Integer(Length(mSet.Changes)));
  Assert.AreEqual(0, mSet.Hidden);
  Assert.AreEqual('', mSet.HiddenText);
end;

procedure TProjectChangesTests.AddedSearchPathIsOneLineWithConfigAndPlatform;
var
  mSet: TProjectChangeSet;
  mOld, mNew: string;
begin
  mOld := Dproj(Opt('Base', ['<DCC_UnitSearchPath>Source;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>']), '');
  mNew := Dproj(Opt('Base', ['<DCC_UnitSearchPath>Source;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>']) +
    Opt('Cfg_1_Win64', ['<DCC_UnitSearchPath>..\Common;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>']), '');
  mSet := Compare(mOld, mNew);
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual(Ord(TProjectChangeKind.EntryAdded), Ord(mSet.Changes[0].Kind));
  Assert.AreEqual('DCC_UnitSearchPath', mSet.Changes[0].Option);
  Assert.AreEqual('..\Common', mSet.Changes[0].Item);
  Assert.AreEqual('Debug, Win64', mSet.Changes[0].Scope);
  Assert.AreEqual(1, Integer(Length(mSet.Changes[0].Columns)));
  Assert.AreEqual('Debug', mSet.Changes[0].Columns[0].Config);
  Assert.AreEqual('Win64', mSet.Changes[0].Columns[0].Platform);
  Assert.AreEqual('Suchpfad `..\Common` ergänzt (Debug, Win64)', mSet.Changes[0].Text);
  // Gesetzt wird der Eintrag auf der Plattformebene der Konfiguration.
  Assert.IsTrue(mSet.Changes[0].Columns[0].Site.Known);
  Assert.IsFalse(mSet.Changes[0].Columns[0].Site.IsBase);
  Assert.AreEqual('Debug', mSet.Changes[0].Columns[0].Site.Config);
  Assert.AreEqual('Win64', mSet.Changes[0].Columns[0].Site.Platform);
end;

procedure TProjectChangesTests.RemovedDefineSharesOneLineAcrossPlatforms;
var
  mSet: TProjectChangeSet;
  mOld, mNew: string;
begin
  mOld := Dproj(Opt('Cfg_2', ['<DCC_Define>RELEASE;TRACE;$(DCC_Define)</DCC_Define>']), '');
  mNew := Dproj(Opt('Cfg_2', ['<DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>']), '');
  mSet := Compare(mOld, mNew);
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual(2, Integer(Length(mSet.Changes[0].Columns)));
  Assert.AreEqual('Release, alle Plattformen', mSet.Changes[0].Scope);
  Assert.AreEqual('Bedingtes Symbol `TRACE` entfernt (Release, alle Plattformen)', mSet.Changes[0].Text);
  Assert.IsTrue(mSet.Changes[0].IsListChange);
  // Die Liste steht auf der Ebene der Konfiguration, in beiden Spalten gleich.
  Assert.IsTrue(mSet.Changes[0].Columns[1].Site.Known);
  Assert.AreEqual('Release', mSet.Changes[0].Columns[1].Site.Config);
  Assert.AreEqual('', mSet.Changes[0].Columns[1].Site.Platform);
end;

procedure TProjectChangesTests.ChangeInBaseIsOneLineForAllColumns;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj(Opt('Base', ['<DCC_ExeOutput>.\bin</DCC_ExeOutput>']), ''),
    Dproj(Opt('Base', ['<DCC_ExeOutput>.\out</DCC_ExeOutput>']), ''));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual(4, Integer(Length(mSet.Changes[0].Columns)));
  Assert.AreEqual(Ord(TProjectChangeKind.ValueChanged), Ord(mSet.Changes[0].Kind));
  Assert.AreEqual('DCC_ExeOutput: `.\bin` → `.\out` (alle Konfigurationen und Plattformen)', mSet.Changes[0].Text);
  Assert.IsTrue(mSet.Changes[0].Columns[3].Site.IsBase);
  Assert.AreEqual('', mSet.Changes[0].Columns[3].Site.Config);
end;

procedure TProjectChangesTests.ChangeInAllConfigurationsOfOnePlatform;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj(Opt('Base_Win64', ['<DCC_Optimize>false</DCC_Optimize>']), ''),
    Dproj(Opt('Base_Win64', ['<DCC_Optimize>true</DCC_Optimize>']), ''));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual('alle Konfigurationen, Win64', mSet.Changes[0].Scope);
  Assert.AreEqual('DCC_Optimize: `false` → `true` (alle Konfigurationen, Win64)', mSet.Changes[0].Text);
  Assert.IsTrue(mSet.Changes[0].Columns[0].Site.IsBase);
  Assert.AreEqual('Win64', mSet.Changes[0].Columns[0].Site.Platform);
end;

procedure TProjectChangesTests.ValueSetAndRemovedAreWorded;
var
  mSet: TProjectChangeSet;
  mWith, mWithout: string;
begin
  mWith := Dproj(Opt('Cfg_1', ['<DCC_RangeChecking>true</DCC_RangeChecking>']), '');
  mWithout := Dproj('', '');
  mSet := Compare(mWithout, mWith);
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual(Ord(TProjectChangeKind.ValueSet), Ord(mSet.Changes[0].Kind));
  Assert.AreEqual('DCC_RangeChecking gesetzt auf `true` (Debug, alle Plattformen)', mSet.Changes[0].Text);
  mSet := Compare(mWith, mWithout);
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual(Ord(TProjectChangeKind.ValueRemoved), Ord(mSet.Changes[0].Kind));
  Assert.AreEqual('DCC_RangeChecking entfernt, war `true` (Debug, alle Plattformen)', mSet.Changes[0].Text);
end;

procedure TProjectChangesTests.VersionBuildShowsOneLineAndKeepsDerivedKeysOut;
var
  mSet: TProjectChangeSet;
  mOld, mNew: string;
begin
  mOld := Dproj(Opt('Base', ['<VerInfo_Build>12</VerInfo_Build>',
    '<VerInfo_Keys>CompanyName=ACME;FileVersion=1.0.0.12;ProductVersion=1.0.0.12</VerInfo_Keys>']), '');
  mNew := Dproj(Opt('Base', ['<VerInfo_Build>13</VerInfo_Build>',
    '<VerInfo_Keys>CompanyName=ACME;FileVersion=1.0.0.13;ProductVersion=1.0.0.13</VerInfo_Keys>']), '');
  mSet := Compare(mOld, mNew);
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual('Versionsinfo Build: `12` → `13` (alle Konfigurationen und Plattformen)', mSet.Changes[0].Text);
  Assert.AreEqual(0, mSet.Hidden);
end;

procedure TProjectChangesTests.OtherVersionKeyIsShownByItsName;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj(Opt('Base', ['<VerInfo_Keys>CompanyName=ACME;FileVersion=1.0.0.1</VerInfo_Keys>']), ''),
    Dproj(Opt('Base', ['<VerInfo_Keys>CompanyName=Beta;FileVersion=1.0.0.1</VerInfo_Keys>']), ''));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual('Versionsinfo CompanyName: `ACME` → `Beta` (alle Konfigurationen und Plattformen)',
    mSet.Changes[0].Text);
  Assert.IsFalse(mSet.Changes[0].CanUndo);
end;

procedure TProjectChangesTests.UnitsAddedAndRemoved;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj('', Refs(['Source\Old.pas', 'Source\Keep.pas'])),
    Dproj('', Refs(['Source\Keep.pas', 'Source\New.pas'])));
  Assert.AreEqual(2, Integer(Length(mSet.Changes)));
  Assert.AreEqual('Unit `New.pas` ins Projekt aufgenommen', TextAt(mSet, 0));
  Assert.AreEqual('Unit `Old.pas` aus dem Projekt entfernt', TextAt(mSet, 1));
  Assert.AreEqual(0, Integer(Length(mSet.Changes[0].Columns)));
end;

procedure TProjectChangesTests.PackageAdded;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj('', Refs(['rtl.dcp'])), Dproj('', Refs(['rtl.dcp', 'vcl.dcp'])));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual('Package `vcl` ins Projekt aufgenommen', mSet.Changes[0].Text);
end;

procedure TProjectChangesTests.ReorderedUnitsAreHiddenAndCounted;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj('', Refs(['A.pas', 'B.pas', 'C.pas'])), Dproj('', Refs(['C.pas', 'A.pas', 'B.pas'])));
  Assert.AreEqual(0, Integer(Length(mSet.Changes)));
  Assert.AreEqual(1, mSet.Hidden);
  Assert.AreEqual('1 Änderung ohne Wirkung ausgeblendet', mSet.HiddenText);
  mSet := Compare(Dproj('', Refs(['A.pas', 'B.pas', 'C.pas'])), Dproj('', Refs(['C.pas', 'B.pas', 'A.pas'])));
  Assert.AreEqual(0, Integer(Length(mSet.Changes)));
  Assert.AreEqual(2, mSet.Hidden);
end;

procedure TProjectChangesTests.ReorderedListEntriesAreHidden;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj(Opt('Cfg_1', ['<DCC_Define>DEBUG;TRACE;$(DCC_Define)</DCC_Define>']), ''),
    Dproj(Opt('Cfg_1', ['<DCC_Define>TRACE;DEBUG;$(DCC_Define)</DCC_Define>']), ''));
  Assert.AreEqual(0, Integer(Length(mSet.Changes)));
  Assert.AreEqual(1, mSet.Hidden);
end;

procedure TProjectChangesTests.OverriddenAssignmentIsHidden;
var
  mSet: TProjectChangeSet;
  mOverrides: string;
begin
  mOverrides := Opt('Cfg_1', ['<DCC_Optimize>true</DCC_Optimize>']) + Opt('Cfg_2', ['<DCC_Optimize>true</DCC_Optimize>']);
  mSet := Compare(Dproj(Opt('Base', ['<DCC_Optimize>false</DCC_Optimize>']) + mOverrides, ''),
    Dproj(Opt('Base', ['<DCC_Optimize>true</DCC_Optimize>']) + mOverrides, ''));
  Assert.AreEqual(0, Integer(Length(mSet.Changes)));
  Assert.AreEqual(1, mSet.Hidden);
end;

procedure TProjectChangesTests.NewConfigurationIsOneLine;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj('', ''), Dproj(Opt('Cfg_3', ['<DCC_Define>STAGING;$(DCC_Define)</DCC_Define>']), '', 3));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual(Ord(TProjectChangeKind.ConfigAdded), Ord(mSet.Changes[0].Kind));
  Assert.AreEqual('Konfiguration `Staging` angelegt', mSet.Changes[0].Text);
  Assert.AreEqual(0, mSet.Hidden);
end;

procedure TProjectChangesTests.NewPlatformNamesItsConfigurations;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj('', '', 2, 1), Dproj('', '', 2, 2));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual(Ord(TProjectChangeKind.PlatformAdded), Ord(mSet.Changes[0].Kind));
  Assert.AreEqual('Plattform `Win64` ergänzt (Debug, Release)', mSet.Changes[0].Text);
end;

procedure TProjectChangesTests.RemovedConfigurationAndPlatform;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj('', '', 3, 2), Dproj('', '', 2, 2));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual('Konfiguration `Staging` entfernt', mSet.Changes[0].Text);
  mSet := Compare(Dproj('', '', 2, 2), Dproj('', '', 2, 1));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual('Plattform `Win64` entfernt (Debug, Release)', mSet.Changes[0].Text);
end;

procedure TProjectChangesTests.HiddenTextCountsInBothLanguages;
var
  mSet: TProjectChangeSet;
begin
  mSet := Default(TProjectChangeSet);
  mSet.Hidden := 3;
  Assert.AreEqual('3 Änderungen ohne Wirkung ausgeblendet', mSet.HiddenText);
  TAtlasLocale.Use(TTextLanguage.English);
  Assert.AreEqual('3 changes without effect hidden', mSet.HiddenText);
  mSet.Hidden := 1;
  Assert.AreEqual('1 change without effect hidden', mSet.HiddenText);
end;

procedure TProjectChangesTests.TextsAreEnglishWhenSet;
var
  mSet: TProjectChangeSet;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  mSet := Compare(Dproj(Opt('Cfg_2', ['<DCC_Define>RELEASE;TRACE;$(DCC_Define)</DCC_Define>']), ''),
    Dproj(Opt('Cfg_2', ['<DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>']), ''));
  Assert.AreEqual('Conditional symbol `TRACE` removed (Release, all platforms)', TextAt(mSet, 0));
end;

procedure TProjectChangesTests.UndoOnlyForOptions;
var
  mChange: TProjectChange;
begin
  mChange := Default(TProjectChange);
  mChange.Kind := TProjectChangeKind.EntryAdded;
  mChange.Option := 'DCC_Define';
  Assert.IsTrue(mChange.CanUndo);
  mChange.Kind := TProjectChangeKind.ValueChanged;
  mChange.Option := 'DCC_Optimize';
  Assert.IsTrue(mChange.CanUndo);
  mChange.Kind := TProjectChangeKind.UnitAdded;
  mChange.Option := '';
  Assert.IsFalse(mChange.CanUndo);
  mChange.Kind := TProjectChangeKind.ConfigAdded;
  Assert.IsFalse(mChange.CanUndo);
end;

procedure TProjectChangesTests.LabelsOfKnownOptions;
begin
  Assert.AreEqual('Bedingtes Symbol', TProjectChanges.LabelOf('DCC_Define'));
  Assert.AreEqual('Suchpfad', TProjectChanges.LabelOf('dcc_unitsearchpath'));
  Assert.AreEqual('DCC_Optimize', TProjectChanges.LabelOf('DCC_Optimize'));
end;

procedure TProjectChangesTests.RejectsInvalidXml;
begin
  Assert.WillRaise(
    procedure
    begin
      Compare('<Project><PropertyGroup></Project>', Dproj('', ''));
    end, EProjectError);
end;

procedure TProjectChangesTests.UnitsInFoldersWithUmlautsAreUnchanged;
var
  mSet: TProjectChangeSet;
begin
  mSet := Compare(Dproj('', Refs(['Mäß\Größe.pas', 'Alt.pas'])), Dproj('', Refs(['Mäß\Größe.pas'])));
  Assert.AreEqual(1, Integer(Length(mSet.Changes)));
  Assert.AreEqual('Unit `Alt.pas` aus dem Projekt entfernt', TextAt(mSet, 0));
end;

end.

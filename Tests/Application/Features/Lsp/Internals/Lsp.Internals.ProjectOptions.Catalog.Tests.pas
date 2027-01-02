unit Lsp.Internals.ProjectOptions.Catalog.Tests;

// Tests des Katalogs der Projektoptionen (#792): Wächter, dass jeder Eintrag Name, Anzeigenamen, Seite und Typ hat und
// kein Name doppelt vorkommt, Suche nach Name und Versionsgrenzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectOptionCatalogTests = class
  public
    /// <summary>Wächter: Name, beide Anzeigenamen, Seite und Typ sind gesetzt; Namen nur einmal.</summary>
    [Test]
    procedure EveryEntryHasNamePageAndKind;
    /// <summary>Wächter: Ein Schalter hat einen Kurznamen, ein langer Name nur zusammen mit ihm.</summary>
    [Test]
    procedure SwitchesAreConsistent;
    /// <summary>Wächter: Jede Seite hat Pfad, Gruppe und Beschriftung in beiden Sprachen.</summary>
    [Test]
    procedure EveryPageHasCaptionsInBothLanguages;
    [Test]
    procedure FindsByNameIgnoringCase;
    [Test]
    procedure UnknownNameIsNotFound;
    /// <summary>Die Warnungen der Seite „Compilermeldungen“ kommen aus der Liste der Direktiven.</summary>
    [Test]
    procedure WarningsComeFromTheDirectiveNames;
    [Test]
    procedure DisplayNamesStayWithTheirOptions;
    [Test]
    procedure VersionBoundsLimitTheEntry;
    [Test]
    procedure PageNamesFollowTheLanguage;
    [Test]
    procedure BdsMajorReadsTheLeadingNumber;
    /// <summary>#4619: Die IDE speichert die Mindestgröße von Aufzählungen als DCC_MinimumEnumSize.</summary>
    [Test]
    procedure MinimumEnumSizeHasTheNameOfTheIde;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.DirectiveNames,
  Lsp.Internals.ProjectOptions.Catalog;

{ TProjectOptionCatalogTests }

procedure TProjectOptionCatalogTests.EveryEntryHasNamePageAndKind;
var
  mInfo: TProjectOptionInfo;
  mNames: TDictionary<string, Boolean>;
begin
  mNames := TDictionary<string, Boolean>.Create;
  try
    for mInfo in TProjectOptionCatalog.Entries do
    begin
      Assert.IsTrue(mInfo.Name <> '', 'Name');
      Assert.IsTrue(mInfo.Display.De <> '', 'deutscher Anzeigename von ' + mInfo.Name);
      Assert.IsTrue(mInfo.Display.En <> '', 'englischer Anzeigename von ' + mInfo.Name);
      Assert.IsTrue(TProjectOptionCatalog.PagePath(mInfo.Page, TTextLanguage.German) <> '', 'Seite von ' + mInfo.Name);
      Assert.IsTrue(TProjectOptionCatalog.KindName(mInfo.Kind) <> '', 'Typ von ' + mInfo.Name);
      Assert.IsFalse(mNames.ContainsKey(UpperCase(mInfo.Name)), 'doppelt: ' + mInfo.Name);
      mNames.Add(UpperCase(mInfo.Name), True);
    end;
  finally
    mNames.Free;
  end;
end;

procedure TProjectOptionCatalogTests.SwitchesAreConsistent;
var
  mInfo: TProjectOptionInfo;
begin
  for mInfo in TProjectOptionCatalog.Entries do
  begin
    Assert.IsTrue((mInfo.LongSwitch = '') or (mInfo.Switch <> ''), 'langer Name ohne Schalter: ' + mInfo.Name);
    Assert.IsTrue((mInfo.FromBds = 0) or (mInfo.ToBds = 0) or (mInfo.FromBds <= mInfo.ToBds),
      'Versionsgrenzen: ' + mInfo.Name);
  end;
end;

procedure TProjectOptionCatalogTests.EveryPageHasCaptionsInBothLanguages;
var
  mPage: TProjectOptionPage;
  mLanguage: TTextLanguage;
begin
  for mPage := Low(TProjectOptionPage) to High(TProjectOptionPage) do
  begin
    for mLanguage := Low(TTextLanguage) to High(TTextLanguage) do
    begin
      Assert.IsTrue(TProjectOptionCatalog.PagePath(mPage, mLanguage) <> '', 'Pfad');
      Assert.IsTrue(TProjectOptionCatalog.PageGroup(mPage, mLanguage) <> '', 'Gruppe');
      Assert.IsTrue(TProjectOptionCatalog.PageLeaf(mPage, mLanguage) <> '', 'Beschriftung');
    end;
  end;
end;

procedure TProjectOptionCatalogTests.FindsByNameIgnoringCase;
var
  mInfo: TProjectOptionInfo;
begin
  Assert.IsTrue(TProjectOptionCatalog.TryFind('dcc_rangechecking', mInfo));
  Assert.AreEqual('DCC_RangeChecking', mInfo.Name);
  Assert.AreEqual('R', mInfo.Switch);
  Assert.AreEqual('RANGECHECKS', mInfo.LongSwitch);
  Assert.AreEqual('Kompilieren', TProjectOptionCatalog.PageLeaf(mInfo.Page, TTextLanguage.German));
  Assert.AreEqual('Compiling', TProjectOptionCatalog.PageLeaf(mInfo.Page, TTextLanguage.English));
  Assert.IsTrue(mInfo.Kind = TProjectOptionKind.Flag);
end;

procedure TProjectOptionCatalogTests.UnknownNameIsNotFound;
var
  mInfo: TProjectOptionInfo;
begin
  Assert.IsFalse(TProjectOptionCatalog.TryFind('DCC_GibtEsNicht', mInfo));
  Assert.AreEqual('', mInfo.Name);
end;

procedure TProjectOptionCatalogTests.WarningsComeFromTheDirectiveNames;
var
  mInfo: TProjectOptionInfo;
  mWarning: string;
begin
  for mWarning in TDirectiveNames.Warnings do
  begin
    Assert.IsTrue(TProjectOptionCatalog.TryFind('DCC_' + mWarning, mInfo), mWarning);
    Assert.IsTrue(mInfo.Page = TProjectOptionPage.CompilerMessages, mWarning);
  end;
  Assert.IsTrue(TProjectOptionCatalog.TryFind('DCC_SYMBOL_DEPRECATED', mInfo));
  Assert.AreEqual('Warning "Symbol deprecated"', mInfo.Display.En);
end;

procedure TProjectOptionCatalogTests.DisplayNamesStayWithTheirOptions;
  procedure Expect(const AName, AGerman, AEnglish: string);
  var
    mInfo: TProjectOptionInfo;
  begin
    Assert.IsTrue(TProjectOptionCatalog.TryFind(AName, mInfo), AName);
    Assert.AreEqual(AGerman, mInfo.Display.De, AName);
    Assert.AreEqual(AEnglish, mInfo.Display.En, AName);
  end;
begin
  // Namen und Anzeigenamen stehen in zwei Tabellen derselben Reihenfolge; Stichproben vorn, in der Mitte, hinten.
  Expect('DCC_Optimize', 'Optimierung', 'Optimization');
  Expect('DCC_RangeChecking', 'Bereichsprüfung', 'Range checking');
  Expect('DCC_DcpOutput', 'Ausgabeverzeichnis für DCP', 'DCP output directory');
  Expect('VerInfo_MajorVer', 'Hauptversion', 'Major version');
  Expect('Debugger_EnvVars', 'Umgebungsvariablen', 'Environment variables');
end;

procedure TProjectOptionCatalogTests.VersionBoundsLimitTheEntry;
var
  mInfo: TProjectOptionInfo;
begin
  Assert.IsTrue(TProjectOptionCatalog.TryFind('AppDPIAwarenessMode', mInfo));
  Assert.IsTrue(mInfo.AppliesTo(0), 'unbekannte Version');
  Assert.IsTrue(mInfo.AppliesTo(23), 'Delphi 12');
  Assert.IsTrue(mInfo.AppliesTo(37), 'Delphi 13');
  Assert.IsFalse(mInfo.AppliesTo(19), 'Delphi 10.2');
  Assert.IsTrue(TProjectOptionCatalog.TryFind('DCC_RangeChecking', mInfo));
  Assert.IsTrue(mInfo.AppliesTo(19), 'ohne Grenze');
end;

procedure TProjectOptionCatalogTests.PageNamesFollowTheLanguage;
begin
  Assert.AreEqual('Erstellen › Delphi-Compiler › Kompilieren',
    TProjectOptionCatalog.PagePath(TProjectOptionPage.Compiling, TTextLanguage.German));
  Assert.AreEqual('Building › Delphi Compiler › Compiling',
    TProjectOptionCatalog.PagePath(TProjectOptionPage.Compiling, TTextLanguage.English));
  Assert.AreEqual('Delphi Compiler',
    TProjectOptionCatalog.PageGroup(TProjectOptionPage.Compiling, TTextLanguage.English));
end;

procedure TProjectOptionCatalogTests.BdsMajorReadsTheLeadingNumber;
begin
  Assert.AreEqual(23, TProjectOptionCatalog.BdsMajor('23.0'));
  Assert.AreEqual(37, TProjectOptionCatalog.BdsMajor('37'));
  Assert.AreEqual(0, TProjectOptionCatalog.BdsMajor(''));
  Assert.AreEqual(0, TProjectOptionCatalog.BdsMajor('x.1'));
end;

procedure TProjectOptionCatalogTests.MinimumEnumSizeHasTheNameOfTheIde;
var
  mInfo: TProjectOptionInfo;
begin
  Assert.IsTrue(TProjectOptionCatalog.TryFind('DCC_MinimumEnumSize', mInfo));
  Assert.IsFalse(TProjectOptionCatalog.TryFind('DCC_MinEnumSize', mInfo));
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectOptionCatalogTests);

end.

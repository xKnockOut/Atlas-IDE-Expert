unit Atlas.Common.Projects.ConditionalOverview.Tests;

// Sammler der Übersicht über die bedingten Symbole (#572): Dateien des Projekts, Include-Dateien, Symbole von außen
// und unlesbare Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConditionalCollectorTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsProgramUnitsAndIncludes;
    [Test]
    procedure FindsTypoAndUnusedSymbols;
    [Test]
    procedure KnowsWhereASymbolComesFrom;
    [Test]
    procedure QueriesInIncludeFilesBelongToTheirFile;
    [Test]
    procedure ExternalSymbolsAreNotUnused;
    [Test]
    procedure UnreadableIncludeMakesTheOverviewUncertain;
    [Test]
    procedure UnreadableProjectRaises;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.ConditionalOverview,
  Atlas.Common.Projects.ConditionalSymbols,
  Atlas.Common.Projects.Contract,
  Atlas.Tests.ConditionalProject;

function Collect(const AExternal: TArray<string> = nil; const AHidden: string = ''): TConditionalOverview;
begin
  Result := TConditionalCollector.Collect(cProjectFile, AExternal, TConditionalProject.Exists(AHidden),
    TConditionalProject.Reader(AHidden));
end;

{ TConditionalCollectorTests }

procedure TConditionalCollectorTests.Setup;
begin
  TProjectConditionals.Forget;
end;

procedure TConditionalCollectorTests.TearDown;
begin
  TProjectConditionals.Forget;
end;

procedure TConditionalCollectorTests.ReadsProgramUnitsAndIncludes;
var
  mOverview: TConditionalOverview;
begin
  mOverview := Collect;
  Assert.AreEqual(cProjectFile, mOverview.Project);
  Assert.AreEqual(2, mOverview.Files, 'App.dpr und Main.pas, die Include-Datei zählt nicht');
  Assert.AreEqual(3, Integer(Length(mOverview.Columns)), 'Basis, Debug, Release');
  Assert.IsFalse(mOverview.Uncertain);
end;

procedure TConditionalCollectorTests.FindsTypoAndUnusedSymbols;
var
  mOverview: TConditionalOverview;
begin
  mOverview := Collect;
  Assert.AreEqual(Ord(TConditionalStatus.Unknown), Ord(TConditionalProject.Entry(mOverview, 'DEBGU').Status));
  Assert.AreEqual(Ord(TConditionalStatus.Unknown), Ord(TConditionalProject.Entry(mOverview, 'FLAG_B').Status));
  Assert.AreEqual(Ord(TConditionalStatus.Unused), Ord(TConditionalProject.Entry(mOverview, 'APP').Status),
    'in den Optionen, nie abgefragt');
  Assert.AreEqual(Ord(TConditionalStatus.Unused), Ord(TConditionalProject.Entry(mOverview, 'NIE_GEFRAGT').Status),
    '{$DEFINE}, nie abgefragt');
  Assert.AreEqual(Ord(TConditionalStatus.Ok), Ord(TConditionalProject.Entry(mOverview, 'DEBUG').Status));
  Assert.AreEqual(Ord(TConditionalStatus.Ok), Ord(TConditionalProject.Entry(mOverview, 'PRODUKTION').Status));
  Assert.AreEqual(Ord(TConditionalStatus.Ok), Ord(TConditionalProject.Entry(mOverview, 'FLAG_A').Status), 'aus der Include-Datei');
  Assert.AreEqual(Ord(TConditionalStatus.Ok), Ord(TConditionalProject.Entry(mOverview, 'MSWINDOWS').Status));
end;

procedure TConditionalCollectorTests.KnowsWhereASymbolComesFrom;
var
  mOverview: TConditionalOverview;
begin
  mOverview := Collect;
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'PRODUKTION').Columns)), 'nur Release');
  Assert.AreEqual('Release, Win32', TConditionalProject.Entry(mOverview, 'PRODUKTION').Columns[0]);
  Assert.AreEqual(3, Integer(Length(TConditionalProject.Entry(mOverview, 'APP').Columns)), 'in der Basis und damit überall');
  Assert.IsTrue(TConditionalProject.Entry(mOverview, 'MSWINDOWS').Compiler);
  Assert.IsFalse(TConditionalProject.Entry(mOverview, 'DEBUG').Compiler);
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'FLAG_A').Definitions)));
  Assert.AreEqual(1, Integer(Length(TConditionalProject.Entry(mOverview, 'NIE_GEFRAGT').Definitions)));
end;

procedure TConditionalCollectorTests.QueriesInIncludeFilesBelongToTheirFile;
var
  mFlag: TConditionalEntry;
begin
  mFlag := TConditionalProject.Entry(Collect, 'FLAG_B');
  Assert.AreEqual(1, Integer(Length(mFlag.Queries)));
  Assert.AreEqual('Flags.inc', ExtractFileName(StringReplace(StringReplace(mFlag.Queries[0].FileName, '\', PathDelim, [rfReplaceAll]), '/',
    PathDelim, [rfReplaceAll])));
  Assert.AreEqual(1, mFlag.Queries[0].Range.StartPos.Line, 'zweite Zeile der Include-Datei');
  Assert.AreEqual(Ord(TConditionalStatus.Ok), Ord(TConditionalProject.Entry(Collect, 'FLAG_A').Status));
end;

procedure TConditionalCollectorTests.ExternalSymbolsAreNotUnused;
var
  mEntry: TConditionalEntry;
begin
  mEntry := TConditionalProject.Entry(Collect(['ci_build']), 'CI_BUILD');
  Assert.IsTrue(mEntry.External);
  Assert.AreEqual(Ord(TConditionalStatus.Ok), Ord(mEntry.Status), 'von außen gesetzt: nicht „nie abgefragt“');
end;

procedure TConditionalCollectorTests.UnreadableIncludeMakesTheOverviewUncertain;
var
  mOverview: TConditionalOverview;
begin
  mOverview := Collect(nil, 'Flags.inc');
  Assert.IsTrue(mOverview.Uncertain);
  Assert.AreEqual(Ord(TConditionalStatus.Ok), Ord(TConditionalProject.Entry(mOverview, 'DEBGU').Status),
    'was Flags.inc setzt, ist unbekannt: Main.pas gilt nicht als fehlerhaft');
end;

procedure TConditionalCollectorTests.UnreadableProjectRaises;
begin
  Assert.WillRaise(
    procedure
    begin
      TConditionalCollector.Collect('C:\P\Fehlt.dproj', nil, TConditionalProject.Exists(), TConditionalProject.Reader());
    end, EProjectError);
end;

end.

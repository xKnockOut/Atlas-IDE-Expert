unit Atlas.Text.HangReport.Analysis.Tests;

// Tests für Atlas.Text.HangReport.Analysis (#3636): Hänger nach Ursache gruppieren (längste Gesamtzeit zuerst) und
// jede Gruppe beurteilen: neu, bekannt, behoben in Version x (nach dem Update weg), nicht Atlas.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Text')]
  THangAnalysisTests = class
  public
    [Test]
    procedure GroupsSameCauseAndSumsTimes;
    [Test]
    procedure SortsGroupsByTotalTimeDescending;
    [Test]
    procedure DifferentFramesGiveDifferentGroups;
    [Test]
    procedure AtlasHangWithoutKnownCauseIsNew;
    [Test]
    procedure KnownByActivity;
    [Test]
    procedure ActivityPrefixWithStar;
    [Test]
    procedure FixedInNewerVersionIsGoneAfterUpdate;
    [Test]
    procedure PrereleaseOlderThanFixIsGoneAfterUpdate;
    [Test]
    procedure PackageFromFixVersionStillHasHangs;
    [Test]
    procedure UnknownPackageVersionStillGivesFixedVerdict;
    [Test]
    procedure NotAtlasByModuleOfForeignFrame;
    [Test]
    procedure HangWithoutAtlasAndWithoutEntryIsNotAtlas;
    [Test]
    procedure NoAtlasCallerIsFlagged;
    [Test]
    procedure NothingToGroupOnIsUnclear;
    [Test]
    procedure RoutinesNeedSymbols;
    [Test]
    procedure RoutinesMatchInOrder;
    [Test]
    procedure RoutinesGroupByName;
    [Test]
    procedure BrokenKnownFileGivesNoVerdicts;
    [Test]
    procedure VersionComesFromLogUnlessGiven;
    [Test]
    procedure CountsSessionsAndTotals;
    [Test]
    procedure EmptyLogGivesNoGroups;
    [Test]
    procedure FirstMatchingEntryWins;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.HangReport.Contract,
  Atlas.Text.HangReport.Log,
  Atlas.Text.HangReport.Known,
  Atlas.Text.HangReport.Analysis;

const
  cRelations = '2026-12-07 08:15:40.100 Hänger 29600 ms um 08:15:40; Atlas: Unit-Beziehungen, 29600 ms';
  cFilter = '2026-12-07 08:30:00.250 Hänger 800 ms um 08:30:00; Atlas: Vervollständigung filtern, 800 ms';
  cMenu = '2026-12-07 08:20:03.500 Hänger 1200 ms um 08:20:03; Fenster: Editorfenster';
  cRelationsEntry =
    '{"id":"unit-relations","activity":"Unit-Beziehungen","issue":3603,"fixedIn":"2.4.0","title":"T","titleEn":"T",' +
    '"explanation":"E","explanationEn":"E"}';
  cMenuEntry =
    '{"id":"ide-menu","origin":"ide","module":"vclactnband","title":"T","titleEn":"T","explanation":"E",' +
    '"explanationEn":"E"}';
  cRoutineEntry =
    '{"id":"expand","routines":["TRelations.Expand","TRelations.Build"],"issue":3603,"title":"T","titleEn":"T",' +
    '"explanation":"E","explanationEn":"E"}';

function Lines(const AItems: array of string): string;
var
  mItem: string;
begin
  Result := '';
  for mItem in AItems do
  begin
    Result := Result + mItem + #10;
  end;
end;

function Known(const AEntries: string): TKnownHangs;
begin
  Result := TKnownHangsFile.Parse('{"format":1,"hangs":[' + AEntries + ']}');
end;

function NoKnown: TKnownHangs;
begin
  Result := Default(TKnownHangs);
end;

function Symbols(const AFrame: string): string;
begin
  Result := '';
  if AFrame = 'Atlas.IDE.Base370.bpl+10' then
  begin
    Result := 'TRelations.Expand (Relations.pas:12)';
  end
  else if AFrame = 'Atlas.IDE.Base370.bpl+20' then
  begin
    Result := 'TRelations.Build (Relations.pas:40)';
  end
  else if AFrame = 'Atlas.IDE.Base370.bpl+30' then
  begin
    Result := 'TOther.Run (Other.pas:3)';
  end;
end;

function Analyze(const ALines: array of string; const AKnown: TKnownHangs; const AVersion: string = ''): THangAnalysis;
begin
  Result := THangAnalyzer.Run(THangLogReader.Parse(Lines(ALines)), AKnown, AVersion, nil);
end;

procedure THangAnalysisTests.GroupsSameCauseAndSumsTimes;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10', cRelations, '    Atlas.IDE.Base370.bpl+10',
    '2026-12-07 09:00:00.000 Hänger 400 ms um 09:00:00; Atlas: Unit-Beziehungen, 400 ms',
    '    Atlas.IDE.Base370.bpl+10'], NoKnown);
  Assert.AreEqual(1, Integer(Length(mResult.Groups)));
  Assert.AreEqual(3, mResult.Groups[0].Count);
  Assert.AreEqual<Int64>(59600, mResult.Groups[0].TotalMs);
  Assert.AreEqual(29600, mResult.Groups[0].MaxMs);
  Assert.AreEqual('Unit-Beziehungen', mResult.Groups[0].Activity);
  Assert.AreEqual(3, Integer(Length(mResult.Groups[0].Times)));
  Assert.AreEqual(1, Integer(Length(mResult.Groups[0].Frames)));
end;

procedure THangAnalysisTests.SortsGroupsByTotalTimeDescending;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cFilter, '    Atlas.IDE.Editor370.bpl+1', cRelations, '    Atlas.IDE.Base370.bpl+10', cMenu,
    '    user32.dll+1'], NoKnown);
  Assert.AreEqual(3, Integer(Length(mResult.Groups)));
  Assert.AreEqual('Unit-Beziehungen', mResult.Groups[0].Activity);
  Assert.AreEqual<Int64>(1200, mResult.Groups[1].TotalMs);
  Assert.AreEqual<Int64>(800, mResult.Groups[2].TotalMs);
end;

procedure THangAnalysisTests.DifferentFramesGiveDifferentGroups;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cFilter, '    Atlas.IDE.Editor370.bpl+1', cFilter, '    Atlas.IDE.Editor370.bpl+2'], NoKnown);
  Assert.AreEqual(2, Integer(Length(mResult.Groups)));
end;

procedure THangAnalysisTests.AtlasHangWithoutKnownCauseIsNew;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cFilter, '    Atlas.IDE.Editor370.bpl+1'], Known(cRelationsEntry));
  Assert.IsTrue(mResult.KnownUsed);
  Assert.AreEqual<THangVerdict>(THangVerdict.New, mResult.Groups[0].Verdict);
  Assert.IsFalse(mResult.Groups[0].HasKnown);
  Assert.IsFalse(mResult.Groups[0].NoAtlasCaller);
end;

procedure THangAnalysisTests.KnownByActivity;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'],
    Known(StringReplace(cRelationsEntry, ',"fixedIn":"2.4.0"', '', [])));
  Assert.AreEqual<THangVerdict>(THangVerdict.Known, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].HasKnown);
  Assert.AreEqual(3603, mResult.Groups[0].Known.Issue);
  Assert.AreEqual('unit-relations', mResult.Groups[0].Known.Id);
end;

procedure THangAnalysisTests.ActivityPrefixWithStar;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cFilter, '    Atlas.IDE.Editor370.bpl+1'],
    Known(StringReplace(cRelationsEntry, 'Unit-Beziehungen', 'vervollständigung*', [])));
  Assert.AreEqual<THangVerdict>(THangVerdict.Fixed, mResult.Groups[0].Verdict);
end;

procedure THangAnalysisTests.FixedInNewerVersionIsGoneAfterUpdate;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'], Known(cRelationsEntry), '2.3.4');
  Assert.AreEqual<THangVerdict>(THangVerdict.Fixed, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].GoneAfterUpdate);
  Assert.IsFalse(mResult.Groups[0].StillAfterFix);
  Assert.AreEqual('2.4.0', mResult.Groups[0].Known.FixedIn);
end;

procedure THangAnalysisTests.PrereleaseOlderThanFixIsGoneAfterUpdate;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'], Known(cRelationsEntry), '2.4.0-rc.2');
  Assert.AreEqual<THangVerdict>(THangVerdict.Fixed, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].GoneAfterUpdate);
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'],
    Known(StringReplace(cRelationsEntry, '"2.4.0"', '"2.4.0-rc.3"', [])), '2.4.0-rc.2');
  Assert.IsTrue(mResult.Groups[0].GoneAfterUpdate);
end;

procedure THangAnalysisTests.PackageFromFixVersionStillHasHangs;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'], Known(cRelationsEntry), '2.4.0');
  Assert.AreEqual<THangVerdict>(THangVerdict.Known, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].StillAfterFix);
  Assert.IsFalse(mResult.Groups[0].GoneAfterUpdate);
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'], Known(cRelationsEntry), '2.5.1');
  Assert.IsTrue(mResult.Groups[0].StillAfterFix);
end;

procedure THangAnalysisTests.UnknownPackageVersionStillGivesFixedVerdict;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'], Known(cRelationsEntry));
  Assert.AreEqual('', mResult.Version);
  Assert.AreEqual<THangVerdict>(THangVerdict.Fixed, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].GoneAfterUpdate);
end;

procedure THangAnalysisTests.NotAtlasByModuleOfForeignFrame;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cMenu, '    user32.dll+9A10', '    vclactnband290.bpl+2638C'], Known(cMenuEntry));
  Assert.AreEqual<THangVerdict>(THangVerdict.NotAtlas, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].HasKnown);
  Assert.AreEqual('ide-menu', mResult.Groups[0].Known.Id);
end;

procedure THangAnalysisTests.HangWithoutAtlasAndWithoutEntryIsNotAtlas;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cMenu, '    user32.dll+9A10', '    rtl290.bpl+10', cMenu, '    user32.dll+1'], NoKnown);
  Assert.AreEqual(1, Integer(Length(mResult.Groups)));
  Assert.AreEqual<THangVerdict>(THangVerdict.NotAtlas, mResult.Groups[0].Verdict);
  Assert.IsFalse(mResult.Groups[0].HasKnown);
  Assert.AreEqual('user32', mResult.Groups[0].TopModule);
  Assert.AreEqual(2, mResult.Groups[0].Count);
end;

procedure THangAnalysisTests.NoAtlasCallerIsFlagged;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cFilter, '    coreide290.bpl+1'], NoKnown);
  Assert.AreEqual<THangVerdict>(THangVerdict.New, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].NoAtlasCaller);
  Assert.AreEqual('Vervollständigung filtern', mResult.Groups[0].Activity);
end;

procedure THangAnalysisTests.NothingToGroupOnIsUnclear;
var
  mResult: THangAnalysis;
begin
  mResult := THangAnalyzer.Run(THangLogReader.Parse(Lines([
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '- 10:15:00.123: 730 ms, –, Atlas beteiligt: True'])), NoKnown, '', nil);
  Assert.AreEqual<THangVerdict>(THangVerdict.Unclear, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.Groups[0].NoAtlasCaller);
end;

procedure THangAnalysisTests.RoutinesNeedSymbols;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cFilter, '    Atlas.IDE.Base370.bpl+10', '    Atlas.IDE.Base370.bpl+20'], Known(cRoutineEntry));
  Assert.AreEqual<THangVerdict>(THangVerdict.New, mResult.Groups[0].Verdict);
  Assert.IsTrue(mResult.NeedsSymbols);
end;

procedure THangAnalysisTests.RoutinesMatchInOrder;
var
  mLog: THangLog;
  mResult: THangAnalysis;
begin
  mLog := THangLogReader.Parse(Lines([cFilter, '    Atlas.IDE.Base370.bpl+10', '    Atlas.IDE.Base370.bpl+30',
    '    Atlas.IDE.Base370.bpl+20']));
  mResult := THangAnalyzer.Run(mLog, Known(cRoutineEntry), '', Symbols);
  Assert.AreEqual<THangVerdict>(THangVerdict.Known, mResult.Groups[0].Verdict);
  Assert.IsFalse(mResult.NeedsSymbols);
  mLog := THangLogReader.Parse(Lines([cFilter, '    Atlas.IDE.Base370.bpl+20', '    Atlas.IDE.Base370.bpl+10']));
  mResult := THangAnalyzer.Run(mLog, Known(cRoutineEntry), '', Symbols);
  Assert.AreEqual<THangVerdict>(THangVerdict.New, mResult.Groups[0].Verdict);
end;

procedure THangAnalysisTests.RoutinesGroupByName;
var
  mLog: THangLog;
  mResult: THangAnalysis;
begin
  // Zwei Offsets derselben Routine sind eine Ursache, sobald Symbole da sind.
  mLog := THangLogReader.Parse(Lines([cFilter, '    Atlas.IDE.Base370.bpl+10', cFilter,
    '    Atlas.IDE.Base370.bpl+10']));
  mResult := THangAnalyzer.Run(mLog, NoKnown, '', Symbols);
  Assert.AreEqual(1, Integer(Length(mResult.Groups)));
  Assert.AreEqual('TRelations.Expand (Relations.pas:12)', mResult.Groups[0].Frames[0]);
end;

procedure THangAnalysisTests.BrokenKnownFileGivesNoVerdicts;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10', cMenu, '    vclactnband290.bpl+1'],
    TKnownHangsFile.Parse('{kaputt'));
  Assert.IsFalse(mResult.KnownUsed);
  Assert.AreNotEqual('', mResult.KnownProblem);
  Assert.AreEqual(2, Integer(Length(mResult.Groups)));
  Assert.AreEqual<THangVerdict>(THangVerdict.New, mResult.Groups[0].Verdict);
  Assert.AreEqual<THangVerdict>(THangVerdict.NotAtlas, mResult.Groups[1].Verdict);
  Assert.IsFalse(mResult.Groups[1].HasKnown);
end;

procedure THangAnalysisTests.VersionComesFromLogUnlessGiven;
var
  mLog: THangLog;
begin
  mLog := THangLogReader.Parse(Lines(['2026-12-07 08:01:12.345 Atlas gestartet (2.4.0-rc.2), Stufe Normal, Grund None',
    cRelations, '    Atlas.IDE.Base370.bpl+10']));
  Assert.AreEqual('2.4.0-rc.2', THangAnalyzer.Run(mLog, NoKnown, '', nil).Version);
  Assert.AreEqual('2.3.4', THangAnalyzer.Run(mLog, NoKnown, '2.3.4', nil).Version);
  Assert.AreEqual<THangVerdict>(THangVerdict.Fixed,
    THangAnalyzer.Run(mLog, Known(cRelationsEntry), '', nil).Groups[0].Verdict);
end;

procedure THangAnalysisTests.CountsSessionsAndTotals;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze(['2026-12-07 08:01:12.345 Atlas gestartet (2.4.0), Stufe Normal, Grund None', cMenu,
    '2026-12-08 08:01:12.345 Atlas gestartet (2.4.0), Stufe Normal, Grund None', cMenu], NoKnown);
  Assert.AreEqual(2, mResult.SessionCount);
  Assert.AreEqual(2, mResult.HangCount);
  Assert.AreEqual<Int64>(2400, mResult.TotalMs);
end;

procedure THangAnalysisTests.EmptyLogGivesNoGroups;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([], NoKnown);
  Assert.AreEqual(0, Integer(Length(mResult.Groups)));
  Assert.AreEqual(0, mResult.HangCount);
end;

procedure THangAnalysisTests.FirstMatchingEntryWins;
var
  mResult: THangAnalysis;
begin
  mResult := Analyze([cRelations, '    Atlas.IDE.Base370.bpl+10'],
    Known(StringReplace(cRelationsEntry, ',"fixedIn":"2.4.0"', '', []) + ',' +
    StringReplace(cRelationsEntry, 'unit-relations', 'zweiter', [])));
  Assert.AreEqual('unit-relations', mResult.Groups[0].Known.Id);
end;

initialization
  TDUnitX.RegisterTestFixture(THangAnalysisTests);

end.

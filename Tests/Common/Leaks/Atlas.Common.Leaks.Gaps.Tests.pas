unit Atlas.Common.Leaks.Gaps.Tests;

// Tests für das Leck-Rückspiel (#3840): Leckbericht lesen, Stellen im Quelltext finden, mit Befunden abgleichen und
// ausgeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLeakGapsTests = class
  public
    [Test]
    procedure ReadsStacksWithGroupsAndCounts;
    [Test]
    procedure ReadsGrownStackAndSkipsOtherLines;
    [Test]
    procedure ResolvesRawFramesThroughMap;
    [Test]
    procedure SiteIsFirstProjectFrameOfMatchingUnit;
    [Test]
    procedure RoutineOfOtherUnitIsNoSite;
    [Test]
    procedure StacksWithoutSiteAreCounted;
    [Test]
    procedure SameSiteAddsUp;
    [Test]
    procedure FindingInWindowCoversSite;
    [Test]
    procedure FindingOutsideWindowOrOtherFileLeavesGap;
    [Test]
    procedure GapsComeFirst;
    [Test]
    procedure TextNamesGapsAndCounts;
    [Test]
    procedure JsonHasFormatAndSites;
    [Test]
    procedure EmptyReportSaysSo;
    [Test]
    procedure MapResolvesOnlyFramesOfItsModule;
    [Test]
    procedure RoutineOfUnitWithLongerNameIsNoSite;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.MapFile,
  Atlas.Common.Leaks.Contract,
  Atlas.Common.Leaks.Gaps,
  Atlas.Common.Leaks.ReportReader;

const
  cReport =
    ' (Setup 0, Test 144, TearDown 0 Byte; Threads am Anfang 1, am Ende 1; 0 ms auf andere Threads gewartet)'#13#10 +
    '96 Bytes in 2 Blöcken angelegt bei:'#13#10 +
    'Atlas.Tests.exe+$1000 System.@GetMem'#13#10 +
    'Atlas.Tests.exe+$2000 System.Classes.TList.Create'#13#10 +
    'Atlas.Tests.exe+$3000 Atlas.Core.Tracker.Export.TExport.Run (Atlas.Core.Tracker.Export.pas:212)'#13#10 +
    'Atlas.Tests.exe+$4000 DUnitX.Test.Run (DUnitX.Test.pas:1)'#13#10 +
    '48 Bytes in 1 Blöcken vergrößert bei (vor dem Test angelegt, alte Größe unbekannt):'#13#10 +
    'Atlas.Tests.exe+$3100 Atlas.Core.Search.Cache.TCache.Add (Atlas.Core.Search.Cache.pas:88)'#13#10 +
    '… und 3 weitere Stapel mit 100 Bytes (ohne Atlas-Rahmen oder über der Grenze)'#13#10 +
    'Aufzeichnung: 5 Belegungen, 1 Freigaben (0 von älteren Blöcken), 0 Größenänderungen; Haken aktiv: ja'#13#10;

  // Ausschnitt einer detaillierten Map wie in Atlas.Text.MapFile.Tests.
  cMap =
    ' Start         Length     Name                   Class'#13#10 +
    ' 0001:00401000 0000A000H .text                   CODE'#13#10 +
    ''#13#10 +
    'Detailed map of segments'#13#10 +
    ' 0001:00000100 00000200 C=CODE     S=.text    G=(none)   M=Shell.Composition ACBP=A9'#13#10 +
    ''#13#10 +
    '  Address             Publics by Value'#13#10 +
    ''#13#10 +
    ' 0001:00000100       Shell.Composition.TComposition.Run'#13#10 +
    ''#13#10 +
    'Line numbers for Shell.Composition(Shell.Composition.pas) segment .text'#13#10 +
    ''#13#10 +
    '   500 0001:00000100   501 0001:00000108   503 0001:00000120'#13#10 +
    ''#13#10 +
    'Program entry point at 0001:00000100';

function Frame(const ARoutine, AFile: string; ALine: Integer): TLeakFrame;
begin
  Result := Default(TLeakFrame);
  Result.Routine := ARoutine;
  Result.FileName := AFile;
  Result.Line := ALine;
end;

function Stack(ABytes: Int64; const AFrames: array of TLeakFrame): TLeakStack;
var
  mIndex: Integer;
begin
  Result := Default(TLeakStack);
  Result.Bytes := ABytes;
  Result.Blocks := 1;
  SetLength(Result.Frames, Length(AFrames));
  for mIndex := 0 to High(AFrames) do
  begin
    Result.Frames[mIndex] := AFrames[mIndex];
  end;
end;

function Finding(const AFile: string; ALine: Integer; const ARule: string): TLeakGapFinding;
begin
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.RuleId := ARule;
end;

/// <summary>Bericht mit einem Stapel, dessen oberster Atlas-Rahmen Export.pas:212 ist.</summary>
function ExportReport: TLeakReport;
begin
  Result := Default(TLeakReport);
  SetLength(Result.Stacks, 1);
  Result.Stacks[0] := Stack(96, [Frame('System.Classes.TList.Create', 'System.Classes.pas', 7),
    Frame('Atlas.Core.Tracker.Export.TExport.Run', 'Atlas.Core.Tracker.Export.pas', 212)]);
end;

function ExportFiles: TArray<string>;
begin
  Result := TArray<string>.Create('C:\Src\Atlas.Core.Tracker.Export.pas', 'C:\Src\Atlas.Core.Search.Cache.pas');
end;

{ TLeakGapsTests }

procedure TLeakGapsTests.ReadsStacksWithGroupsAndCounts;
var
  mReport: TLeakReport;
begin
  mReport := TLeakReportReader.Parse(cReport);
  Assert.AreEqual(2, Integer(Length(mReport.Stacks)));
  Assert.AreEqual<Int64>(96, mReport.Stacks[0].Bytes);
  Assert.AreEqual(2, mReport.Stacks[0].Blocks);
  Assert.AreEqual(4, Integer(Length(mReport.Stacks[0].Frames)));
  Assert.AreEqual('Atlas.Tests.exe', mReport.Stacks[0].Frames[2].Module);
  Assert.AreEqual<UInt64>($3000, mReport.Stacks[0].Frames[2].Offset);
  Assert.AreEqual('Atlas.Core.Tracker.Export.TExport.Run', mReport.Stacks[0].Frames[2].Routine);
  Assert.AreEqual('Atlas.Core.Tracker.Export.pas', mReport.Stacks[0].Frames[2].FileName);
  Assert.AreEqual(212, mReport.Stacks[0].Frames[2].Line);
  Assert.AreEqual('System.@GetMem', mReport.Stacks[0].Frames[0].Routine);
  Assert.AreEqual('', mReport.Stacks[0].Frames[0].FileName);
  Assert.AreEqual(3, mReport.OmittedStacks);
  Assert.AreEqual<Int64>(100, mReport.OmittedBytes);
end;

procedure TLeakGapsTests.ReadsGrownStackAndSkipsOtherLines;
var
  mReport: TLeakReport;
begin
  mReport := TLeakReportReader.Parse(cReport);
  Assert.IsFalse(mReport.Stacks[0].Grown);
  Assert.IsTrue(mReport.Stacks[1].Grown);
  Assert.AreEqual(1, Integer(Length(mReport.Stacks[1].Frames)));
  Assert.AreEqual(88, mReport.Stacks[1].Frames[0].Line);
end;

procedure TLeakGapsTests.ResolvesRawFramesThroughMap;
var
  mMap: TMapFile;
  mReport: TLeakReport;
begin
  mMap := TMapFile.Create(cMap);
  try
    mReport := TLeakReportReader.Parse('16 Bytes in 1 Blöcken angelegt bei:'#13#10 + 'Atlas.Tests.exe+$1108'#13#10,
      mMap, 'Atlas.Tests');
  finally
    mMap.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mReport.Stacks)));
  Assert.AreEqual('Shell.Composition.TComposition.Run', mReport.Stacks[0].Frames[0].Routine);
  Assert.AreEqual(501, mReport.Stacks[0].Frames[0].Line);
end;

procedure TLeakGapsTests.SiteIsFirstProjectFrameOfMatchingUnit;
var
  mResult: TLeakGapResult;
begin
  mResult := TLeakGaps.Analyze(ExportReport, ExportFiles, nil);
  Assert.AreEqual(1, Integer(Length(mResult.Entries)));
  Assert.AreEqual('C:\Src\Atlas.Core.Tracker.Export.pas', mResult.Entries[0].FileName);
  Assert.AreEqual(212, mResult.Entries[0].Line);
  Assert.AreEqual('Atlas.Core.Tracker.Export.TExport.Run', mResult.Entries[0].Routine);
end;

procedure TLeakGapsTests.RoutineOfOtherUnitIsNoSite;
var
  mReport: TLeakReport;
  mResult: TLeakGapResult;
begin
  // Generika der RTL tragen die Zeile einer fremden Unit: Datei im Projekt, Routine aus der RTL.
  mReport := Default(TLeakReport);
  SetLength(mReport.Stacks, 1);
  mReport.Stacks[0] := Stack(32, [Frame('System.Generics.Collections.TList<T>.Grow',
    'Atlas.Core.Search.Cache.pas', 88)]);
  mResult := TLeakGaps.Analyze(mReport, ExportFiles, nil);
  Assert.AreEqual(0, Integer(Length(mResult.Entries)));
  Assert.AreEqual(1, mResult.UnmatchedStacks);
end;

procedure TLeakGapsTests.StacksWithoutSiteAreCounted;
var
  mReport: TLeakReport;
  mResult: TLeakGapResult;
begin
  mReport := TLeakReportReader.Parse(cReport);
  mResult := TLeakGaps.Analyze(mReport, TArray<string>.Create('C:\Src\Atlas.Core.Search.Cache.pas'), nil);
  Assert.AreEqual(2, mResult.Stacks);
  Assert.AreEqual(1, mResult.UnmatchedStacks);
  Assert.AreEqual<Int64>(96, mResult.UnmatchedBytes);
  Assert.AreEqual(3, mResult.OmittedStacks);
  Assert.AreEqual<Int64>(100, mResult.OmittedBytes);
end;

procedure TLeakGapsTests.SameSiteAddsUp;
var
  mReport: TLeakReport;
  mResult: TLeakGapResult;
begin
  mReport := ExportReport;
  SetLength(mReport.Stacks, 2);
  mReport.Stacks[1] := mReport.Stacks[0];
  mResult := TLeakGaps.Analyze(mReport, ExportFiles, nil);
  Assert.AreEqual(1, Integer(Length(mResult.Entries)));
  Assert.AreEqual<Int64>(192, mResult.Entries[0].Bytes);
  Assert.AreEqual(2, mResult.Entries[0].Blocks);
end;

procedure TLeakGapsTests.FindingInWindowCoversSite;
var
  mResult: TLeakGapResult;
begin
  mResult := TLeakGaps.Analyze(ExportReport, ExportFiles,
    TArray<TLeakGapFinding>.Create(Finding('Atlas.Core.Tracker.Export.pas', 210, 'local-object-not-freed'),
    Finding('Atlas.Core.Tracker.Export.pas', 214, 'field-not-freed'),
    Finding('Atlas.Core.Tracker.Export.pas', 212, 'field-not-freed')));
  Assert.AreEqual(0, mResult.GapCount);
  Assert.AreEqual(Ord(TLeakGapState.Covered), Ord(mResult.Entries[0].State));
  Assert.AreEqual(2, Integer(Length(mResult.Entries[0].Rules)));
  Assert.AreEqual('field-not-freed', mResult.Entries[0].Rules[0]);
  Assert.AreEqual('local-object-not-freed', mResult.Entries[0].Rules[1]);
end;

procedure TLeakGapsTests.FindingOutsideWindowOrOtherFileLeavesGap;
var
  mResult: TLeakGapResult;
begin
  mResult := TLeakGaps.Analyze(ExportReport, ExportFiles,
    TArray<TLeakGapFinding>.Create(Finding('Atlas.Core.Tracker.Export.pas', 215, 'field-not-freed'),
    Finding('Atlas.Core.Search.Cache.pas', 212, 'field-not-freed')));
  Assert.AreEqual(1, mResult.GapCount);
  Assert.AreEqual(Ord(TLeakGapState.Gap), Ord(mResult.Entries[0].State));
end;

procedure TLeakGapsTests.GapsComeFirst;
var
  mReport: TLeakReport;
  mResult: TLeakGapResult;
begin
  mReport := ExportReport;
  SetLength(mReport.Stacks, 2);
  mReport.Stacks[1] := Stack(8, [Frame('Atlas.Core.Search.Cache.TCache.Add', 'Atlas.Core.Search.Cache.pas', 88)]);
  mResult := TLeakGaps.Analyze(mReport, ExportFiles,
    TArray<TLeakGapFinding>.Create(Finding('Atlas.Core.Tracker.Export.pas', 212, 'field-not-freed')));
  Assert.AreEqual(2, Integer(Length(mResult.Entries)));
  Assert.AreEqual(Ord(TLeakGapState.Gap), Ord(mResult.Entries[0].State));
  Assert.AreEqual(88, mResult.Entries[0].Line);
  Assert.AreEqual(Ord(TLeakGapState.Covered), Ord(mResult.Entries[1].State));
end;

procedure TLeakGapsTests.TextNamesGapsAndCounts;
var
  mText: string;
begin
  mText := TLeakGaps.Text(TLeakGaps.Analyze(TLeakReportReader.Parse(cReport), ExportFiles,
    TArray<TLeakGapFinding>.Create(Finding('Atlas.Core.Search.Cache.pas', 88, 'field-not-freed'))));
  Assert.IsTrue(mText.Contains('2'), 'Zahl der Stellen');
  Assert.IsTrue(mText.Contains('Atlas.Core.Tracker.Export.pas:212'), 'Stelle der Lücke');
  Assert.IsTrue(mText.Contains('Atlas.Core.Search.Cache.pas:88'), 'gedeckte Stelle');
  Assert.IsTrue(mText.Contains('field-not-freed'), 'Regel');
  Assert.IsTrue(mText.Contains('3'), 'gezählte Stapel');
end;

procedure TLeakGapsTests.JsonHasFormatAndSites;
var
  mRoot: TJSONObject;
  mSites: TJSONArray;
begin
  mRoot := TJSONObject.ParseJSONValue(TLeakGaps.Json(TLeakGaps.Analyze(ExportReport, ExportFiles, nil))) as
    TJSONObject;
  try
    Assert.AreEqual(1, mRoot.GetValue<Integer>('format'));
    Assert.AreEqual(1, mRoot.GetValue<Integer>('gapCount'));
    mSites := mRoot.GetValue<TJSONArray>('sites');
    Assert.AreEqual(1, mSites.Count);
    Assert.AreEqual('gap', mSites.Items[0].GetValue<string>('state'));
    Assert.AreEqual(212, mSites.Items[0].GetValue<Integer>('line'));
    Assert.AreEqual(96, mSites.Items[0].GetValue<Integer>('bytes'));
  finally
    mRoot.Free;
  end;
end;

procedure TLeakGapsTests.EmptyReportSaysSo;
begin
  Assert.IsTrue(TLeakGaps.Text(TLeakGaps.Analyze(Default(TLeakReport), nil, nil)).Length > 0);
end;

procedure TLeakGapsTests.MapResolvesOnlyFramesOfItsModule;
var
  mMap: TMapFile;
  mReport: TLeakReport;
begin
  mMap := TMapFile.Create(cMap);
  try
    mReport := TLeakReportReader.Parse('16 Bytes in 1 Blöcken angelegt bei:'#13#10 + 'ntdll.dll+$1108'#13#10 +
      'atlas.tests.EXE+$1108'#13#10'Atlas.Tests370.bpl+$1108'#13#10, mMap, 'Atlas.Tests');
  finally
    mMap.Free;
  end;
  Assert.AreEqual('', mReport.Stacks[0].Frames[0].Routine, 'fremdes Modul');
  Assert.AreEqual(0, mReport.Stacks[0].Frames[0].Line);
  Assert.AreEqual(501, mReport.Stacks[0].Frames[1].Line);
  Assert.AreEqual(501, mReport.Stacks[0].Frames[2].Line, 'Package mit Versionsendung');
end;

procedure TLeakGapsTests.RoutineOfUnitWithLongerNameIsNoSite;
var
  mReport: TLeakReport;
  mGaps: TLeakGapResult;
begin
  // Main.pas ist nicht die Unit von MainForm.TMain.Create: Der Rahmen steckt in einer eingebundenen Datei.
  mReport := Default(TLeakReport);
  SetLength(mReport.Stacks, 1);
  mReport.Stacks[0] := Stack(96, [Frame('MainForm.TMain.Create', 'Main.pas', 7)]);
  mGaps := TLeakGaps.Analyze(mReport, TArray<string>.Create('C:\Src\Main.pas'), nil);
  Assert.AreEqual(0, Integer(Length(mGaps.Entries)));
  Assert.AreEqual(1, mGaps.UnmatchedStacks);
end;

initialization
  TDUnitX.RegisterTestFixture(TLeakGapsTests);

end.

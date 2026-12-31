unit Atlas.IDE.Tests.Testing.Internals.BisectTexts.Tests;

// Tests der Zeilen und des Fensters zur Suche nach dem Verursacher (#2400) ohne IDE: Beginn, Schritt je Lauf, Zeit und
// das Ergebnis je Ausgang (Verursacher, Gruppe, allein rot, nicht reproduzierbar, nichts davor, nicht stabil,
// abgebrochen) mit Zeile für die Meldungsansicht und, wo es ein Ergebnis gibt, den Angaben für das Fenster.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBisectTextsTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TimeTextIsMinutesAndSeconds;
    [Test]
    procedure StartedNamesTargetAndCounts;
    [Test]
    procedure StepLineNamesTheKindOfRun;
    [Test]
    procedure CulpritReportHasWindowAndLine;
    [Test]
    procedure GroupReportListsAllNames;
    [Test]
    procedure OutcomesWithoutResultHaveNoWindow;
    [Test]
    procedure UnstableLineNamesTheGroup;
    [Test]
    procedure LongGroupsAreShortenedInTheLineOnly;
    [Test]
    procedure WidenedTextNamesTheTarget;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Tests.Lists,
  Atlas.IDE.Tests.Testing.Internals.Bisect,
  Atlas.IDE.Tests.Testing.Internals.BisectGroup,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.IDE.Tests.Testing.Internals.BisectTexts;

const
  cTarget = 'Unit.Z.Target';

function Predecessors(ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to ACount do
  begin
    Result := Result + [Format('Unit.A.T%.2d', [mIndex])];
  end;
end;

/// <summary>Spielt die Suche ab: Der Zieltest ist rot, wenn alle ACulprits unter den Namen sind.</summary>
procedure Play(ABisect: TAtlasTestBisect; const ACulprits: TArray<string>);
var
  mNames: TArray<string>;
  mCulprit: string;
  mRed: Boolean;
begin
  while ABisect.NextNames(mNames) do
  begin
    mRed := True;
    for mCulprit in ACulprits do
    begin
      mRed := mRed and TTestLists.Contains(mNames, mCulprit);
    end;
    ABisect.Report(mRed);
  end;
end;

procedure TAtlasBisectTextsTests.SetUp;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBisectTextsTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasBisectTextsTests.TimeTextIsMinutesAndSeconds;
begin
  Assert.AreEqual('3:40 min', TAtlasBisectTexts.TimeText(220));
  Assert.AreEqual('0:05 min', TAtlasBisectTexts.TimeText(5));
  Assert.AreEqual('62:00 min', TAtlasBisectTexts.TimeText(3720));
  Assert.AreEqual('0:00 min', TAtlasBisectTexts.TimeText(-3));
end;

procedure TAtlasBisectTextsTests.StartedNamesTargetAndCounts;
var
  mBisect: TAtlasTestBisect;
  mLine: string;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(40), nil, 1);
  try
    mLine := TAtlasBisectTexts.Started(mBisect);
    Assert.Contains(mLine, cTarget);
    Assert.Contains(mLine, '40 Tests');
    Assert.Contains(mLine, IntToStr(mBisect.Planned));
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasBisectTextsTests.StepLineNamesTheKindOfRun;
var
  mBisect: TAtlasTestBisect;
  mAlone, mSet: string;
begin
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(8), nil, 1);
  try
    mAlone := TAtlasBisectTexts.StepLine(mBisect);
    mBisect.Report(False);
    mSet := TAtlasBisectTexts.StepLine(mBisect);
    Assert.Contains(mAlone, 'Lauf 1 von etwa ' + IntToStr(mBisect.Planned));
    Assert.Contains(mAlone, 'allein');
    Assert.Contains(mSet, 'Lauf 2 von etwa ');
    Assert.Contains(mSet, '8 Tests davor');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasBisectTextsTests.CulpritReportHasWindowAndLine;
var
  mBisect: TAtlasTestBisect;
  mReport: TAtlasBisectReport;
  mPredecessors: TArray<string>;
begin
  mPredecessors := Predecessors(8);
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    Play(mBisect, TArray<string>.Create(mPredecessors[5]));
    mReport := TAtlasBisectTexts.Report(mBisect, 220);
    Assert.IsTrue(mReport.HasWindow);
    Assert.Contains(mReport.Line, 'Verursacher gefunden');
    Assert.Contains(mReport.Line, cTarget);
    Assert.Contains(mReport.Line, mPredecessors[5]);
    Assert.Contains(mReport.Line, '3:40 min');
    Assert.AreEqual(1, Integer(Length(mReport.Info.Culprits)));
    Assert.AreEqual(mPredecessors[5], mReport.Info.Culprits[0]);
    Assert.AreEqual(cTarget + ' wird rot, wenn ' + mPredecessors[5] + ' vorher läuft.', mReport.Info.Summary);
    Assert.AreEqual(IntToStr(mBisect.Runs) + ' Läufe in 3:40 min.', mReport.Info.Stats);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasBisectTextsTests.GroupReportListsAllNames;
var
  mBisect: TAtlasTestBisect;
  mReport: TAtlasBisectReport;
  mPredecessors: TArray<string>;
begin
  mPredecessors := Predecessors(8);
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    Play(mBisect, TArray<string>.Create(mPredecessors[1], mPredecessors[6]));
    mReport := TAtlasBisectTexts.Report(mBisect, 60);
    Assert.IsTrue(mReport.HasWindow);
    Assert.Contains(mReport.Line, 'diese 2 Tests');
    Assert.Contains(mReport.Line, mPredecessors[1]);
    Assert.Contains(mReport.Line, mPredecessors[6]);
    Assert.AreEqual(2, Integer(Length(mReport.Info.Culprits)));
    Assert.AreEqual(cTarget + ' wird rot, wenn diese 2 Tests vorher laufen:', mReport.Info.Summary);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasBisectTextsTests.OutcomesWithoutResultHaveNoWindow;
var
  mBisect: TAtlasTestBisect;
  mReport: TAtlasBisectReport;
  mNames: TArray<string>;
begin
  // Der Zieltest ist auch allein rot.
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(4), nil, 1);
  try
    Assert.IsTrue(mBisect.NextNames(mNames));
    mBisect.Report(True);
    mReport := TAtlasBisectTexts.Report(mBisect, 10);
    Assert.IsFalse(mReport.HasWindow, 'allein rot');
    Assert.Contains(mReport.Line, 'auch allein rot');
    Assert.Contains(mReport.Line, cTarget);
  finally
    mBisect.Free;
  end;
  // Mit allen Vorgängern grün.
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(4), nil, 1);
  try
    Play(mBisect, TArray<string>.Create('Unit.Nirgends.Test'));
    mReport := TAtlasBisectTexts.Report(mBisect, 10);
    Assert.IsFalse(mReport.HasWindow, 'nicht reproduzierbar');
    Assert.Contains(mReport.Line, 'bleibt grün');
    Assert.Contains(mReport.Line, '4 Tests');
  finally
    mBisect.Free;
  end;
  // Nichts davor.
  mBisect := TAtlasTestBisect.Create(cTarget, nil, nil, 1);
  try
    mReport := TAtlasBisectTexts.Report(mBisect, 0);
    Assert.IsFalse(mReport.HasWindow, 'nichts davor');
    Assert.Contains(mReport.Line, 'nichts zu suchen');
  finally
    mBisect.Free;
  end;
  // Abgebrochen.
  mBisect := TAtlasTestBisect.Create(cTarget, Predecessors(4), nil, 1);
  try
    Assert.IsTrue(mBisect.NextNames(mNames));
    mBisect.Report(False);
    mBisect.Cancel;
    mReport := TAtlasBisectTexts.Report(mBisect, 10);
    Assert.IsFalse(mReport.HasWindow, 'abgebrochen');
    Assert.Contains(mReport.Line, 'abgebrochen');
    Assert.Contains(mReport.Line, '1 Läufen');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasBisectTextsTests.UnstableLineNamesTheGroup;
var
  mBisect: TAtlasTestBisect;
  mReport: TAtlasBisectReport;
  mPredecessors: TArray<string>;
  mNames: TArray<string>;
  mSeen: string;
  mKey: string;
begin
  mPredecessors := Predecessors(8);
  mSeen := '';
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    // Jede Menge ist nur beim ersten Mal rot: Die Gegenprobe der gefundenen Gruppe fällt grün aus.
    while mBisect.NextNames(mNames) do
    begin
      mKey := '<' + string.Join('|', mNames) + '>';
      mBisect.Report(TTestLists.Contains(mNames, mPredecessors[1]) and TTestLists.Contains(mNames, mPredecessors[6]) and
        (Pos(mKey, mSeen) = 0));
      mSeen := mSeen + mKey;
    end;
    mReport := TAtlasBisectTexts.Report(mBisect, 30);
    Assert.IsFalse(mReport.HasWindow);
    Assert.Contains(mReport.Line, 'nicht stabil');
    Assert.Contains(mReport.Line, mPredecessors[1]);
    Assert.Contains(mReport.Line, cTarget);
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasBisectTextsTests.LongGroupsAreShortenedInTheLineOnly;
var
  mBisect: TAtlasTestBisect;
  mReport: TAtlasBisectReport;
  mPredecessors, mGroup: TArray<string>;
  mIndex: Integer;
begin
  mPredecessors := Predecessors(24);
  mGroup := nil;
  for mIndex := 0 to 11 do
  begin
    mGroup := mGroup + [mPredecessors[mIndex * 2]];
  end;
  mBisect := TAtlasTestBisect.Create(cTarget, mPredecessors, nil, 1);
  try
    Play(mBisect, mGroup);
    mReport := TAtlasBisectTexts.Report(mBisect, 90);
    Assert.IsTrue(mReport.HasWindow);
    Assert.AreEqual(12, Integer(Length(mReport.Info.Culprits)), 'das Fenster nennt jeden');
    Assert.Contains(mReport.Line, '…');
    Assert.IsFalse(mReport.Line.Contains(mGroup[11]), 'die Zeile kürzt die Liste');
  finally
    mBisect.Free;
  end;
end;

procedure TAtlasBisectTextsTests.WidenedTextNamesTheTarget;
begin
  Assert.Contains(TAtlasBisectTexts.WidenedLine(cTarget), cTarget);
  Assert.Contains(TAtlasBisectTexts.WidenedLine(cTarget), 'nach ihm');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBisectTextsTests);

end.

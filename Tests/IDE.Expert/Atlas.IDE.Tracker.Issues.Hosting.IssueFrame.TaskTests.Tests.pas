unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TaskTests.Tests;

// Klick und Menü der Tests einer Checkliste im Fenster „Atlas-Issue“ (#2644): „kein Test“ wählt, zweiter Klick
// führt aus, Einträge des Menüs mit ihren Wünschen, kein Menü ohne Modul Tests oder ohne den Punkt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TaskTests;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueTaskTestsTests = class
  private
    FLanguage: TAtlasLanguage;
    FTaskTests: TAtlasIssueTaskTests;
    /// <summary>Gezeigter Stand: Punkt „a“ mit einem Test, Punkt „b“ ohne.</summary>
    FShown: TAtlasChecklistTestsShown;
    /// <summary>Gemeldete Wünsche als Text, je „Wunsch Punkt Test;“.</summary>
    FLog: string;
    /// <summary>Marke am Punkt AItem für den Test ATest.</summary>
    function Mark(AItem: Integer; const ATest: string): TAtlasChecklistTestMark;
    /// <summary>Wunsch ARequest in FLog festhalten.</summary>
    procedure Log(const ARequest: TAtlasChecklistTestRequest);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Marke „kein Test“ öffnet sofort die Auswahl.</summary>
    [Test]
    procedure MarkWithoutTestPicks;
    /// <summary>Zwei Klicks innerhalb der Doppelklickzeit führen den Test aus, ohne vorher zu springen.</summary>
    [Test]
    procedure SecondClickRuns;
    /// <summary>Menü eines Punkts: Untermenü je Test, Verknüpfen und Test am Cursor.</summary>
    [Test]
    procedure MenuReportsWishes;
    /// <summary>Ohne Modul Tests und außerhalb der Punkte kein Menü.</summary>
    [Test]
    procedure NoMenuWithoutTests;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Vcl.Menus,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cTest = 'Lauf.Tests.TLauf.Grenze';

{ TAtlasIssueTaskTestsTests }

procedure TAtlasIssueTaskTestsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := '';
  FShown := Default(TAtlasChecklistTestsShown);
  FShown.Available := True;
  SetLength(FShown.Report.Items, 2);
  FShown.Report.Items[0].Item.Text := 'a';
  SetLength(FShown.Report.Items[0].Tests, 1);
  FShown.Report.Items[0].Tests[0].Name := cTest;
  FShown.Report.Items[1].Item.Text := 'b';
  FTaskTests := TAtlasIssueTaskTests.Create(nil, nil);
  FTaskTests.OnSend :=
    procedure(ARequest: TAtlasChecklistTestRequest)
    begin
      Log(ARequest);
    end;
  FTaskTests.ShowTests(FShown);
end;

procedure TAtlasIssueTaskTestsTests.TearDown;
begin
  FreeAndNil(FTaskTests);
  FShown := Default(TAtlasChecklistTestsShown);
  FLog := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIssueTaskTestsTests.Mark(AItem: Integer; const ATest: string): TAtlasChecklistTestMark;
begin
  Result.Item := AItem;
  Result.Test := ATest;
end;

procedure TAtlasIssueTaskTestsTests.Log(const ARequest: TAtlasChecklistTestRequest);
begin
  FLog := FLog + Trim(GetEnumName(TypeInfo(TAtlasChecklistTestWish), Ord(ARequest.Wish)) + ' ' +
    ARequest.Item.Text + ' ' + ARequest.Test) + ';';
end;

procedure TAtlasIssueTaskTestsTests.MarkWithoutTestPicks;
begin
  FTaskTests.ClickMark(Mark(1, ''));
  Assert.AreEqual('Pick b;', FLog);
end;

procedure TAtlasIssueTaskTestsTests.SecondClickRuns;
begin
  FTaskTests.ClickMark(Mark(0, cTest));
  Assert.AreEqual('', FLog, 'der Sprung wartet die Doppelklickzeit ab');
  FTaskTests.ClickMark(Mark(0, cTest));
  Assert.AreEqual('RunTest a ' + cTest + ';', FLog);
end;

procedure TAtlasIssueTaskTestsTests.MenuReportsWishes;
var
  mItems, mTest: TMenuItem;
begin
  Assert.IsTrue(FTaskTests.PrepareMenu(0));
  mItems := FTaskTests.Menu.Items;
  Assert.AreEqual(4, mItems.Count, 'Test, Strich, verknüpfen, am Cursor');
  mTest := mItems[0];
  Assert.AreEqual(3, mTest.Count);
  mTest[0].Click;
  mTest[1].Click;
  mTest[2].Click;
  mItems[2].Click;
  mItems[3].Click;
  Assert.AreEqual('GoToTest a ' + cTest + ';RunTest a ' + cTest + ';Unlink a ' + cTest + ';Pick a;AtCursor a;',
    FLog);
  Assert.IsTrue(FTaskTests.PrepareMenu(1));
  Assert.AreEqual(2, mItems.Count, 'ohne Test nur verknüpfen und am Cursor');
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsPick), StripHotkey(mItems[0].Caption));
end;

procedure TAtlasIssueTaskTestsTests.NoMenuWithoutTests;
begin
  Assert.IsFalse(FTaskTests.PrepareMenu(2), 'kein solcher Punkt');
  Assert.IsFalse(FTaskTests.PrepareMenu(-1), 'kein Punkt');
  FShown.Available := False;
  FTaskTests.ShowTests(FShown);
  Assert.IsFalse(FTaskTests.PrepareMenu(0), 'ohne Modul Tests bzw. abgeschaltet');
  FTaskTests.ClickMark(Mark(0, cTest));
  Assert.AreEqual('', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTaskTestsTests);

end.

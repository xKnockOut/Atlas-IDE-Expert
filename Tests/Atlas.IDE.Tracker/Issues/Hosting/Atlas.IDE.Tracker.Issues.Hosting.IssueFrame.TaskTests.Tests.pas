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
    /// <summary>Punkte und die Tests von „a“ in FShown kopieren: Der gezeigte Stand teilt sich sonst die Arrays.
    /// </summary>
    procedure DetachShown;
    /// <summary>FShown zweimal zeigen: Beim ersten Mal wird neu aufgebaut, beim zweiten nicht; AWhat benennt die
    /// Änderung.</summary>
    procedure RebuildsOnce(const AWhat: string);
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
    /// <summary>Eine Marke gilt nur, wenn der Punkt sie zeigt (A12-1): kein fremder Test, keine Auswahl an einem Punkt
    /// mit Test.</summary>
    [Test]
    procedure ForeignMarkDoesNothing;
    /// <summary>Menü eines Punkts: Untermenü je Test, Verknüpfen und Test am Cursor.</summary>
    [Test]
    procedure MenuReportsWishes;
    /// <summary>Ohne Modul Tests und außerhalb der Punkte kein Menü.</summary>
    [Test]
    procedure NoMenuWithoutTests;
    /// <summary>Ein Punkt ohne Text ist nicht wiederzuerkennen: kein Menü und keine Auswahl, die still verfiele.
    /// </summary>
    [Test]
    procedure ItemWithoutTextOffersNothing;
    /// <summary>Neu aufgebaut wird nur, wenn sich an Marken oder Zeilen etwas ändert (A12-8): Jeder Neuaufbau kostet
    /// Auswahl, Fokus und aufgeklappte Knoten.</summary>
    [Test]
    procedure RebuildsOnlyOnVisibleChange;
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

procedure TAtlasIssueTaskTestsTests.DetachShown;
begin
  FShown.Report.Items := Copy(FShown.Report.Items);
  FShown.Report.Items[0].Tests := Copy(FShown.Report.Items[0].Tests);
end;

procedure TAtlasIssueTaskTestsTests.RebuildsOnce(const AWhat: string);
begin
  FLog := '';
  FTaskTests.ShowTests(FShown);
  Assert.AreEqual('Aufbau;', FLog, AWhat);
  FTaskTests.ShowTests(FShown);
  Assert.AreEqual('Aufbau;', FLog, AWhat + ', unverändert noch einmal');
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

procedure TAtlasIssueTaskTestsTests.ForeignMarkDoesNothing;
begin
  FTaskTests.ClickMark(Mark(0, cTest + '2'));
  FTaskTests.ClickMark(Mark(0, cTest + '2'));
  Assert.AreEqual('', FLog, 'fremder Test');
  FTaskTests.ClickMark(Mark(1, cTest));
  FTaskTests.ClickMark(Mark(1, cTest));
  Assert.AreEqual('', FLog, 'Test eines anderen Punkts');
  FTaskTests.ClickMark(Mark(0, ''));
  Assert.AreEqual('', FLog, 'der Punkt hat einen Test');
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

procedure TAtlasIssueTaskTestsTests.ItemWithoutTextOffersNothing;
begin
  DetachShown;
  FShown.Report.Items[1].Item.Text := '';
  FTaskTests.ShowTests(FShown);
  FLog := '';
  Assert.IsFalse(FTaskTests.PrepareMenu(1), 'Menü');
  FTaskTests.ClickMark(Mark(1, ''));
  Assert.AreEqual('', FLog, 'Marke');
  Assert.IsTrue(FTaskTests.PrepareMenu(0), 'der Nachbar behält sein Menü');
end;

procedure TAtlasIssueTaskTestsTests.RebuildsOnlyOnVisibleChange;
var
  mOrphan: TAtlasChecklistTestLink;
begin
  FTaskTests.OnRebuild :=
    procedure
    begin
      FLog := FLog + 'Aufbau;';
    end;
  FTaskTests.ShowTests(FShown);
  Assert.AreEqual('', FLog, 'derselbe Bericht');
  DetachShown;
  FShown.Report.Items[0].Tests[0].Ran := True;
  FTaskTests.ShowTests(FShown);
  Assert.AreEqual('', FLog, 'nur gelaufen, Stand gleich');
  DetachShown;
  FShown.Report.Items[0].Tests[0].State := TAtlasLinkedTestState.Failed;
  RebuildsOnce('Stand');
  DetachShown;
  FShown.Report.Items[0].Tests[0].Name := cTest + '2';
  RebuildsOnce('Name');
  DetachShown;
  FShown.Report.Items[0].Action := TAtlasChecklistTestAction.OfferCheck;
  RebuildsOnce('Zeile zum Abhaken');
  mOrphan := Default(TAtlasChecklistTestLink);
  mOrphan.ItemText := 'früher';
  mOrphan.Tests := TArray<string>.Create(cTest);
  FShown.Report.Orphans := TArray<TAtlasChecklistTestLink>.Create(mOrphan);
  RebuildsOnce('verwaiste Verknüpfung');
  mOrphan.Tests := TArray<string>.Create(cTest + '2');
  FShown.Report.Orphans := TArray<TAtlasChecklistTestLink>.Create(mOrphan);
  RebuildsOnce('Test der verwaisten Verknüpfung');
  mOrphan.ItemText := 'noch früher';
  FShown.Report.Orphans := TArray<TAtlasChecklistTestLink>.Create(mOrphan);
  RebuildsOnce('Punkt der verwaisten Verknüpfung');
  SetLength(FShown.Report.Items, 1);
  RebuildsOnce('Punkte');
  FShown := Default(TAtlasChecklistTestsShown);
  RebuildsOnce('abgeschaltet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTaskTestsTests);

end.

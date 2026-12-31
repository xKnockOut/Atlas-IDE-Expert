unit Atlas.IDE.Build.RuleGaps.Hosting.Lists.Tests;

// Listen des Dialogs „Atlas-Regellücken“ (#3933) auf einem leeren Formular: Zeilen, Auswahl, Quellzeile, Tasten und
// die Aufteilung der Höhe.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Vcl.Forms,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Hosting.Lists;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapListsTests = class
  private
    FForm: TForm;
    FLists: TAtlasRuleGapLists;
    FChanges: Integer;
    FJumps: Integer;
    /// <summary>„Code“ oder „Stelle“ je Druck auf Entf.</summary>
    FRemoved: string;
    function Events: TAtlasRuleGapListEvents;
    /// <summary>Drückt AKey in den Gruppen bzw. in den Stellen; Ergebnis: Taste verbraucht?</summary>
    function PressInGroups(AKey: Word): Boolean;
    function PressInSites(AKey: Word): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsGroupsAndSites;
    [Test]
    procedure SitesFollowTheGroup;
    [Test]
    procedure SnippetMarksTheName;
    [Test]
    procedure SelectionSurvivesNewList;
    [Test]
    procedure EmptyListHasNoSelection;
    /// <summary>Nach Entf bleibt die Auswahl an ihrem Platz: die nächste Zeile, am Ende die davor.</summary>
    [Test]
    procedure RemovedRowSelectsItsNeighbour;
    /// <summary>Klick neben die Zeilen: Ohne Auswahl bleibt weder Quellzeile noch Knopf stehen.</summary>
    [Test]
    procedure DeselectingIsReported;
    [Test]
    procedure KeysReportJumpAndRemove;
    /// <summary>Unter der Mindesthöhe rollt der Inhalt, statt Flächen abzuschneiden.</summary>
    [Test]
    procedure ContentScrollsWhenLow;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Controls,
  Atlas.IDE.Build.RuleGaps.Providers.View,
  Atlas.IDE.Build.RuleGaps.Hosting.Layout;

function SiteOf(const AFileName: string; ALine: Integer; const AMessage, ASnippet: string): TAtlasRuleGapSite;
begin
  Result := Default(TAtlasRuleGapSite);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Message := AMessage;
  Result.Snippet := ASnippet;
end;

function GroupOf(const ACode: string; const ASites: TArray<TAtlasRuleGapSite>): TAtlasRuleGapGroup;
begin
  Result := Default(TAtlasRuleGapGroup);
  Result.Code := ACode;
  Result.Sites := ASites;
  Result.Count := Length(ASites);
  Result.Last := EncodeDate(2026, 12, 20) + EncodeTime(10, 15, 0, 0);
end;

/// <summary>W1036 mit zwei Stellen und E2003 mit einer; mit AReversed in umgekehrter Reihenfolge.</summary>
function Sample(AReversed: Boolean): TAtlasRuleGapList;
var
  mWarning, mError: TAtlasRuleGapGroup;
begin
  Result := Default(TAtlasRuleGapList);
  mWarning := GroupOf('W1036', TArray<TAtlasRuleGapSite>.Create(
    SiteOf('C:\P\A.pas', 12, 'Variable ''X''', '  X := Y;'),
    SiteOf('C:\P\B.pas', 7, 'Variable ''Z''', '  Z := Y;')));
  mError := GroupOf('E2003', TArray<TAtlasRuleGapSite>.Create(
    SiteOf('C:\P\C.pas', 0, 'Undeklarierter Bezeichner', '')));
  SetLength(Result.Groups, 2);
  Result.Groups[Ord(AReversed)] := mWarning;
  Result.Groups[1 - Ord(AReversed)] := mError;
end;

/// <summary>Drei Codes mit je einer Stelle; ohne den Code AWithout.</summary>
function ThreeCodes(const AWithout: string): TAtlasRuleGapList;
var
  mCode: string;
begin
  Result := Default(TAtlasRuleGapList);
  for mCode in TArray<string>.Create('E2003', 'H2077', 'W1036') do
  begin
    if mCode <> AWithout then
    begin
      Result.Groups := Result.Groups + [GroupOf(mCode, TArray<TAtlasRuleGapSite>.Create(
        SiteOf('C:\P\A.pas', 1, 'M', 'X;')))];
    end;
  end;
end;

/// <summary>Ein Code mit drei Stellen in den Zeilen 1 bis 3; ohne die Zeile AWithout.</summary>
function ThreeSites(AWithout: Integer): TAtlasRuleGapList;
var
  mSites: TArray<TAtlasRuleGapSite>;
  mLine: Integer;
begin
  mSites := nil;
  for mLine := 1 to 3 do
  begin
    if mLine <> AWithout then
    begin
      mSites := mSites + [SiteOf('C:\P\A.pas', mLine, 'M', 'X;')];
    end;
  end;
  Result := Default(TAtlasRuleGapList);
  Result.Groups := TArray<TAtlasRuleGapGroup>.Create(GroupOf('W1036', mSites));
end;

{ TAtlasRuleGapListsTests }

procedure TAtlasRuleGapListsTests.Setup;
var
  mLogic: IAtlasRuleGapLogic;
begin
  FChanges := 0;
  FJumps := 0;
  FForm := TForm.CreateNew(nil);
  FForm.ClientWidth := FForm.ScaleValue(560);
  FForm.ClientHeight := FForm.ScaleValue(400);
  FForm.HandleNeeded;
  mLogic := TAtlasRuleGapView.Create;
  FLists := TAtlasRuleGapLists.CreateLists(FForm, FForm, mLogic, Events);
end;

procedure TAtlasRuleGapListsTests.TearDown;
begin
  FLists := nil;
  FreeAndNil(FForm);
  FRemoved := '';
end;

function TAtlasRuleGapListsTests.Events: TAtlasRuleGapListEvents;
begin
  Result.Changed :=
    procedure
    begin
      Inc(FChanges);
    end;
  Result.Jump :=
    procedure
    begin
      Inc(FJumps);
    end;
  Result.Remove :=
    procedure(AWholeGroup: Boolean)
    begin
      if AWholeGroup then
      begin
        FRemoved := FRemoved + 'Code ';
      end
      else
      begin
        FRemoved := FRemoved + 'Stelle ';
      end;
    end;
end;

function TAtlasRuleGapListsTests.PressInGroups(AKey: Word): Boolean;
begin
  FLists.View.Groups.OnKeyDown(FLists.View.Groups, AKey, []);
  Result := AKey = 0;
end;

function TAtlasRuleGapListsTests.PressInSites(AKey: Word): Boolean;
begin
  FLists.View.Sites.OnKeyDown(FLists.View.Sites, AKey, []);
  Result := AKey = 0;
end;

procedure TAtlasRuleGapListsTests.ShowsGroupsAndSites;
begin
  FLists.ShowList(Sample(False));
  Assert.AreEqual(2, Integer(FLists.View.Groups.Items.Count));
  Assert.AreEqual('W1036', FLists.View.Groups.Items[0].Caption);
  Assert.AreEqual('2', FLists.View.Groups.Items[0].SubItems[0]);
  Assert.AreEqual('2026-12-20 10:15', FLists.View.Groups.Items[0].SubItems[1]);
  Assert.AreEqual(2, Integer(FLists.View.Sites.Items.Count));
  Assert.IsTrue(FLists.View.Sites.Items[0].Caption.Contains('12'), FLists.View.Sites.Items[0].Caption);
  Assert.IsTrue(FChanges > 0, 'die Auswahl wird gemeldet');
end;

procedure TAtlasRuleGapListsTests.SitesFollowTheGroup;
var
  mSite: TAtlasRuleGapSite;
begin
  FLists.ShowList(Sample(False));
  FLists.SelectGroup(1);
  Assert.AreEqual(1, Integer(FLists.View.Sites.Items.Count));
  Assert.AreEqual('C.pas', FLists.View.Sites.Items[0].Caption, 'ohne Zeile nur die Datei');
  Assert.IsTrue(FLists.SelectedSite(mSite));
  Assert.AreEqual('C:\P\C.pas', mSite.FileName);
end;

procedure TAtlasRuleGapListsTests.SnippetMarksTheName;
begin
  FLists.ShowList(Sample(False));
  Assert.AreEqual('  X := Y;', FLists.View.Snippet.Text);
  Assert.AreEqual(2, Integer(FLists.View.Snippet.SelStart));
  Assert.AreEqual(1, Integer(FLists.View.Snippet.SelLength));
  FLists.SelectGroup(1);
  Assert.AreEqual('', FLists.View.Snippet.Text, 'Stelle ohne Quellzeile');
end;

procedure TAtlasRuleGapListsTests.SelectionSurvivesNewList;
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  FLists.ShowList(Sample(False));
  FLists.SelectSite(1);
  FLists.ShowList(Sample(True));
  Assert.IsTrue(FLists.SelectedGroup(mGroup));
  Assert.AreEqual('W1036', mGroup.Code, 'jetzt in der zweiten Zeile');
  Assert.IsTrue(FLists.SelectedSite(mSite));
  Assert.AreEqual(7, mSite.Line);
end;

procedure TAtlasRuleGapListsTests.EmptyListHasNoSelection;
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  FLists.ShowList(Sample(False));
  FLists.ShowList(Default(TAtlasRuleGapList));
  Assert.IsFalse(FLists.SelectedGroup(mGroup));
  Assert.IsFalse(FLists.SelectedSite(mSite));
  Assert.AreEqual(0, Integer(FLists.View.Sites.Items.Count));
  Assert.AreEqual('', FLists.View.Snippet.Text);
end;

procedure TAtlasRuleGapListsTests.RemovedRowSelectsItsNeighbour;
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  FLists.ShowList(ThreeCodes(''));
  FLists.SelectGroup(1);
  FLists.ShowList(ThreeCodes('H2077'));
  Assert.IsTrue(FLists.SelectedGroup(mGroup));
  Assert.AreEqual('W1036', mGroup.Code, 'der nächste Code');
  FLists.ShowList(ThreeCodes('W1036'));
  Assert.IsTrue(FLists.SelectedGroup(mGroup));
  Assert.AreEqual('E2003', mGroup.Code, 'am Ende der davor');
  FLists.ShowList(ThreeSites(0));
  FLists.SelectSite(1);
  FLists.ShowList(ThreeSites(2));
  Assert.IsTrue(FLists.SelectedSite(mSite));
  Assert.AreEqual(3, mSite.Line, 'die nächste Stelle');
  FLists.ShowList(ThreeSites(3));
  Assert.IsTrue(FLists.SelectedSite(mSite));
  Assert.AreEqual(1, mSite.Line, 'am Ende die davor');
end;

procedure TAtlasRuleGapListsTests.DeselectingIsReported;
var
  mSite: TAtlasRuleGapSite;
begin
  FLists.ShowList(Sample(False));
  FChanges := 0;
  FLists.View.Sites.Selected := nil;
  Assert.IsTrue(FChanges > 0, 'Stelle abgewählt');
  Assert.IsFalse(FLists.SelectedSite(mSite));
  Assert.AreEqual('', FLists.View.Snippet.Text);
  FLists.SelectSite(0);
  FChanges := 0;
  FLists.View.Groups.Selected := nil;
  Assert.IsTrue(FChanges > 0, 'Code abgewählt');
  Assert.AreEqual(0, Integer(FLists.View.Sites.Items.Count), 'ohne Code keine Stellen');
  Assert.AreEqual('', FLists.View.Snippet.Text);
end;

procedure TAtlasRuleGapListsTests.KeysReportJumpAndRemove;
begin
  FLists.ShowList(Sample(False));
  Assert.IsTrue(PressInSites(VK_RETURN));
  Assert.AreEqual(1, FJumps);
  Assert.IsTrue(PressInSites(VK_DELETE));
  Assert.IsTrue(PressInGroups(VK_DELETE));
  Assert.AreEqual('Stelle Code ', FRemoved);
  Assert.IsFalse(PressInGroups(VK_RETURN), 'Enter gehört in den Gruppen dem Vorgabeknopf');
end;

procedure TAtlasRuleGapListsTests.ContentScrollsWhenLow;
var
  mContent: TControl;
begin
  mContent := FLists.Controls[0];
  Assert.AreEqual(FLists.Height, mContent.Height, 'hoch genug: ohne Rollen');
  FForm.ClientHeight := FForm.ScaleValue(TAtlasRuleGapLayout.cMinSites);
  Assert.IsTrue(mContent.Height > FLists.Height, 'der Inhalt behält seine Mindesthöhe');
end;

end.

unit Atlas.IDE.Tracker.Issues.Hosting.DialogSmoke.Tests;

// Rauchtest der Dialoge von Atlas.IDE.Tracker: Jeder Dialog entsteht mit kleinster Eingabe, bekommt Fenster für
// sich und alle Steuerelemente, durchläuft DoShow wie beim Zeigen und wird freigegeben (TAtlasDialogSmoke).
// Dialoge mit eigenen Tests stehen dort; Tools/Check-DialogTests.ps1 prüft, dass jeder Dialog gebaut wird.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerDialogSmokeTests = class
  public
    [Test]
    procedure PathSuggestions;
    [Test]
    procedure OpenTimes;
    /// <summary>Dieselbe Liste mit dem Reiter „Diese Woche“ (#2441), der schon beim Zeigen gefüllt wird.</summary>
    [Test]
    procedure OpenTimesWithWeek;
    [Test]
    procedure IssueImage;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Internals.PathSuggestions,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.SuggestDialog,
  Atlas.IDE.Tracker.Issues.Hosting.TimeList,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.Contract.Paths;

{ TAtlasTrackerDialogSmokeTests }

procedure TAtlasTrackerDialogSmokeTests.PathSuggestions;
var
  mDialog: TAtlasTrackerSuggestDialog;
begin
  mDialog := TAtlasTrackerSuggestDialog.CreateDialog(nil, 'Projekt');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    mDialog.Fill(TArray<TAtlasTrackerPathSuggestion>.Create(TAtlasTrackerPathSuggestions.Suggestion('C:\Projekt', 'git',
      TAtlasTrackerPathReason.Project, 'Projekt.groupproj')));
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count));
    Assert.IsTrue(mDialog.ApplyButton.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerDialogSmokeTests.OpenTimes;
var
  mItem: TAtlasTimeOpen;
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mItem := Default(TAtlasTimeOpen);
  mItem.Issue := TAtlasTimeIssue.Create('github', 'https://github.com/a/b', '', '#12');
  mItem.Seconds := 1800;
  mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, TArray<TAtlasTimeOpen>.Create(mItem), nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count), 'Zeiten nach DoShow');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerDialogSmokeTests.OpenTimesWithWeek;
var
  mWeek: TAtlasTimeWeek;
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mWeek := Default(TAtlasTimeWeek);
  SetLength(mWeek.Rows, 1);
  mWeek.Rows[0].Key := 'ATL-9';
  mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, nil,
    procedure(const AView: IAtlasTimeWeekView)
    begin
      AView.ShowWeek(mWeek);
    end);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(mDialog.Pages.ActivePageIndex), 'ohne offene Zeit steht die Woche vorn');
    Assert.AreEqual(2, Integer(mDialog.WeekPanel.List.Items.Count), 'Zeile und Summe nach DoShow');
    Assert.IsFalse(mDialog.BookButton.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerDialogSmokeTests.IssueImage;
var
  mImage: TBitmap;
  mDialog: TAtlasIssueImageWindow;
begin
  mImage := TBitmap.Create;
  try
    mImage.SetSize(40, 30);
    mDialog := TAtlasIssueImageWindow.CreateFor(nil, mImage, 'Bildschirmfoto');
    try
      Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    finally
      mDialog.Free;
    end;
  finally
    mImage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerDialogSmokeTests);

end.

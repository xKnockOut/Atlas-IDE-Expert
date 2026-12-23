/// <summary>Reiter „Stabilität“ (#4016): Zustände lädt, leer, gefüllt und Fehler, Wahl des Tages, Filter, Kopieren,
/// Leeren mit Rückfrage, Hänger zeigen, Neulesen beim Wechsel auf den Reiter. Alles ohne Fenster.</summary>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityPage.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPage;

type
  [TestFixture]
  TAtlasStabilityPageTests = class
  private
    FPage: TAtlasStabilityPage;
    FCopied: string;
    FCalls: string;
    /// <summary>Fenster der Seite, sobald ShowPage es gebraucht hat.</summary>
    FForm: TForm;
    /// <summary>Text der Meldungszeile; '' ohne.</summary>
    function NoteText: string;
    /// <summary>Zeigt die Seite in einem Fenster: Ohne eines gibt es keinen Bildlauf.</summary>
    procedure ShowPage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LoadingLocksTheButtons;
    [Test]
    procedure EmptyBookCannotBeCopiedOrCleared;
    [Test]
    procedure FilledShowsNewestVersionAndLastBusyDay;
    [Test]
    procedure ReadErrorIsShownInTheNote;
    [Test]
    procedure RecordingOffIsShownInTheNote;
    [Test]
    procedure DayFillsItsEvents;
    [Test]
    procedure SelectedVersionSurvivesAReload;
    /// <summary>Beim Neuladen rückt ein neueres Ereignis nach oben; die Wahl bleibt am Ereignis, nicht an der
    /// Zeile.</summary>
    [Test]
    procedure SelectedEventSurvivesANewerOne;
    /// <summary>Springt der Zeitraum auf einen anderen Tag, ist dort nichts gewählt.</summary>
    [Test]
    procedure OtherDayByFilterClearsTheSelection;
    [Test]
    procedure OtherDayStartsAtTheTop;
    [Test]
    procedure NewestVersionIsScrolledIntoView;
    [Test]
    procedure CopiesReportRowAndDetails;
    [Test]
    procedure FailedCopyIsNotReported;
    [Test]
    procedure ClearAsksFirst;
    [Test]
    procedure DoubleClickShowsOnlyHangs;
    [Test]
    procedure ActivatingReadsAgain;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Text.Stability.Contract,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter,
  Atlas.IDE.Base.Platform.Diagnostics.StabilityPanes,
  Atlas.Tests.StabilitySample;

const
  // 15.12. unter den 30 Tagen bis zum 16.12.: Hänger und Abschaltung.
  cYesterday = 28;
  // 26.11.: ein Absturz.
  cCrashDay = 9;
  // 13.12.: ein Hänger.
  cHangDay = 26;

{ TAtlasStabilityPageTests }

procedure TAtlasStabilityPageTests.Setup;
var
  mActions: TAtlasStabilityActions;
begin
  FCopied := '';
  FCalls := '';
  FPage := TAtlasStabilityPage.Create(nil);
  mActions.Reload :=
    procedure
    begin
      FCalls := FCalls + 'R';
    end;
  mActions.Clear :=
    procedure
    begin
      FCalls := FCalls + 'C';
    end;
  mActions.CopyText :=
    function(AText: string): Boolean
    begin
      FCopied := AText;
      Result := True;
    end;
  mActions.ShowHang :=
    procedure(AEvent: TStabilityEvent)
    begin
      FCalls := FCalls + 'H';
    end;
  FPage.Actions := mActions;
end;

procedure TAtlasStabilityPageTests.TearDown;
begin
  FreeAndNil(FPage);
  FreeAndNil(FForm);
  FCopied := '';
  FCalls := '';
end;

function TAtlasStabilityPageTests.NoteText: string;
begin
  Result := TAtlasControls.ShownCaption(FPage.Panes.Parts.Note);
end;

procedure TAtlasStabilityPageTests.ShowPage;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := FForm.ScaleValue(640);
  FForm.Height := FForm.ScaleValue(560);
  FPage.Parent := FForm;
  FPage.Align := alClient;
  FForm.Show;
  Application.ProcessMessages;
end;

procedure TAtlasStabilityPageTests.LoadingLocksTheButtons;
var
  mParts: TAtlasStabilityParts;
begin
  mParts := FPage.Panes.Parts;
  Assert.IsTrue(mParts.Empty.Visible);
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityLoading), mParts.Empty.Caption);
  Assert.IsFalse(mParts.CopyReport.Enabled or mParts.ClearBook.Enabled);
  Assert.AreEqual('', NoteText);
end;

procedure TAtlasStabilityPageTests.EmptyBookCannotBeCopiedOrCleared;
var
  mParts: TAtlasStabilityParts;
begin
  FPage.SetContent(TStabilitySample.Content(nil));
  mParts := FPage.Panes.Parts;
  Assert.IsTrue(mParts.Empty.Visible);
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityEmpty), mParts.Empty.Caption);
  Assert.IsFalse(mParts.CopyReport.Enabled or mParts.ClearBook.Enabled);
end;

procedure TAtlasStabilityPageTests.FilledShowsNewestVersionAndLastBusyDay;
var
  mParts: TAtlasStabilityParts;
begin
  FPage.SetContent(TStabilitySample.Filled);
  mParts := FPage.Panes.Parts;
  Assert.IsFalse(mParts.Empty.Visible);
  Assert.IsTrue(mParts.CopyReport.Enabled and mParts.ClearBook.Enabled);
  Assert.AreEqual(2, Integer(Length(mParts.Versions.Rows)), '2.4.0 liegt vor den 30 Tagen');
  Assert.AreEqual(1, mParts.Versions.Selected, 'die neueste Version');
  Assert.AreEqual(30, Integer(Length(mParts.Bars.Days)));
  Assert.AreEqual(cYesterday, mParts.Bars.Selected);
  Assert.AreEqual(2, Integer(Length(mParts.Events.Rows)));
  Assert.IsTrue(string(mParts.EventsTitle.Caption).Contains(
    TAtlasStabilityView.DayText(FPage.Model.SelectedDay)));
  Assert.AreNotEqual('', mParts.Status.Caption);
end;

procedure TAtlasStabilityPageTests.ReadErrorIsShownInTheNote;
var
  mContent: TAtlasStabilityContent;
begin
  mContent := TStabilitySample.Content(nil);
  mContent.Error := 'EFOpenError';
  FPage.SetContent(mContent);
  Assert.IsTrue(NoteText.Contains('EFOpenError'));
  Assert.AreEqual('', FPage.Panes.Parts.Empty.Caption, 'nicht „Noch keine Ereignisse“');
end;

procedure TAtlasStabilityPageTests.RecordingOffIsShownInTheNote;
begin
  FPage.SetContent(TStabilitySample.Filled);
  FPage.SetRecording(False);
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityOff), NoteText);
  FPage.SetRecording(True);
  Assert.AreEqual('', NoteText);
end;

procedure TAtlasStabilityPageTests.DayFillsItsEvents;
var
  mParts: TAtlasStabilityParts;
begin
  FPage.SetContent(TStabilitySample.Filled);
  FPage.ShowNotice('kopiert');
  mParts := FPage.Panes.Parts;
  mParts.Events.SelectRow(1);
  mParts.Bars.OnSelectDay(cHangDay);
  Assert.AreEqual(cHangDay, mParts.Bars.Selected);
  Assert.AreEqual(1, Integer(Length(mParts.Events.Rows)));
  Assert.AreEqual(-1, mParts.Events.Selected, 'anderer Tag: keine Wahl');
  Assert.AreEqual('', NoteText, 'die Meldung zur letzten Aktion ist weg');
end;

procedure TAtlasStabilityPageTests.SelectedVersionSurvivesAReload;
var
  mParts: TAtlasStabilityParts;
begin
  FPage.SetContent(TStabilitySample.Filled);
  mParts := FPage.Panes.Parts;
  mParts.Versions.SelectRow(0);
  FPage.SetContent(TStabilitySample.Filled);
  Assert.AreEqual(0, mParts.Versions.Selected);
end;

procedure TAtlasStabilityPageTests.SelectedEventSurvivesANewerOne;
var
  mContent: TAtlasStabilityContent;
  mParts: TAtlasStabilityParts;
begin
  mContent := TStabilitySample.Filled;
  FPage.SetContent(mContent);
  mParts := FPage.Panes.Parts;
  mParts.Events.SelectRow(0);
  mContent.Read.Events := mContent.Read.Events + TArray<TStabilityEvent>.Create(
    TStabilitySample.Event(0.9, TStabilityKind.Crash, '2.6.0'));
  FPage.SetContent(mContent);
  Assert.AreEqual(3, Integer(Length(mParts.Events.Rows)));
  Assert.AreEqual(1, mParts.Events.Selected, 'das neue Ereignis steht darüber');
  mParts.Events.OnEnterKey(mParts.Events);
  Assert.AreEqual(TAtlasStabilityView.Details(TStabilitySample.Event(1, TStabilityKind.Trip, '2.6.0'),
    TStabilitySample.cOffset), FCopied);
end;

procedure TAtlasStabilityPageTests.OtherDayByFilterClearsTheSelection;
var
  mParts: TAtlasStabilityParts;
  mPeriod: TComboBox;
begin
  // Ohne Fenster hat die Auswahlliste keine Einträge.
  ShowPage;
  FPage.SetContent(TStabilitySample.Filled);
  mParts := FPage.Panes.Parts;
  mParts.Bars.OnSelectDay(cCrashDay);
  mParts.Events.SelectRow(0);
  mPeriod := mParts.Filter.Boxes[TAtlasStabilityChoice.Period];
  mPeriod.ItemIndex := 0;
  mPeriod.OnChange(mPeriod);
  Assert.AreEqual(5, mParts.Bars.Selected, '7 Tage: gestern, der letzte Tag mit Ereignissen');
  Assert.AreEqual(-1, mParts.Events.Selected);
end;

procedure TAtlasStabilityPageTests.OtherDayStartsAtTheTop;
var
  mEvents: TArray<TStabilityEvent>;
  mIndex: Integer;
  mParts: TAtlasStabilityParts;
begin
  SetLength(mEvents, 80);
  for mIndex := 0 to High(mEvents) do
  begin
    mEvents[mIndex] := TStabilitySample.Event(1 + mIndex div 40 + mIndex / 1440, TStabilityKind.Hang, '2.6.0');
  end;
  ShowPage;
  FPage.SetContent(TStabilitySample.Content(mEvents));
  mParts := FPage.Panes.Parts;
  mParts.Events.VertScrollBar.Position := 200;
  Assert.IsTrue(mParts.Events.VertScrollBar.Position > 0, 'gerollt');
  FPage.SetContent(TStabilitySample.Content(mEvents));
  Assert.IsTrue(mParts.Events.VertScrollBar.Position > 0, 'derselbe Tag bleibt, wo er war');
  mParts.Bars.OnSelectDay(cYesterday - 1);
  Assert.AreEqual(40, Integer(Length(mParts.Events.Rows)));
  Assert.AreEqual(0, mParts.Events.VertScrollBar.Position);
end;

procedure TAtlasStabilityPageTests.NewestVersionIsScrolledIntoView;
var
  mEvents: TArray<TStabilityEvent>;
  mIndex: Integer;
  mParts: TAtlasStabilityParts;
begin
  SetLength(mEvents, 20);
  for mIndex := 0 to High(mEvents) do
  begin
    mEvents[mIndex] := TStabilitySample.Event(1 + mIndex / 1440, TStabilityKind.Hang, Format('2.%d.0', [30 - mIndex]));
  end;
  ShowPage;
  FPage.SetContent(TStabilitySample.Content(mEvents));
  mParts := FPage.Panes.Parts;
  Assert.AreEqual(19, mParts.Versions.Selected);
  Assert.IsTrue(mParts.Versions.VertScrollBar.Position > 0);
end;

procedure TAtlasStabilityPageTests.CopiesReportRowAndDetails;
var
  mParts: TAtlasStabilityParts;
begin
  FPage.SetContent(TStabilitySample.Filled);
  mParts := FPage.Panes.Parts;
  mParts.CopyReport.Click;
  Assert.AreEqual(FPage.Model.Report, FCopied);
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticCopied), NoteText);
  mParts.Events.SelectRow(1);
  mParts.Events.OnCopyKey(mParts.Events);
  Assert.AreEqual(mParts.Events.RowText(1), FCopied);
  mParts.Events.OnEnterKey(mParts.Events);
  Assert.AreEqual(TAtlasStabilityView.Details(FPage.Model.DayEvents[1], TStabilitySample.cOffset), FCopied);
  mParts.Versions.OnCopyKey(mParts.Versions);
  Assert.AreEqual(mParts.Versions.RowText(mParts.Versions.Selected), FCopied);
end;

procedure TAtlasStabilityPageTests.FailedCopyIsNotReported;
var
  mActions: TAtlasStabilityActions;
begin
  mActions := FPage.Actions;
  mActions.CopyText :=
    function(AText: string): Boolean
    begin
      Result := False;
    end;
  FPage.Actions := mActions;
  FPage.SetContent(TStabilitySample.Filled);
  FPage.Panes.Parts.CopyReport.Click;
  Assert.AreEqual('', NoteText);
end;

procedure TAtlasStabilityPageTests.ClearAsksFirst;
var
  mAnswer: Boolean;
  mAsked: string;
begin
  mAnswer := False;
  FPage.SetContent(TStabilitySample.Filled);
  FPage.Confirm :=
    function(AQuestion: string): Boolean
    begin
      mAsked := AQuestion;
      Result := mAnswer;
    end;
  FPage.Panes.Parts.ClearBook.Click;
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityClearAsk), mAsked);
  Assert.AreEqual('', FCalls, 'abgelehnt');
  mAnswer := True;
  FPage.Panes.Parts.ClearBook.Click;
  Assert.AreEqual('C', FCalls);
end;

procedure TAtlasStabilityPageTests.DoubleClickShowsOnlyHangs;
var
  mIndex: Integer;
  mParts: TAtlasStabilityParts;
begin
  FPage.SetContent(TStabilitySample.Filled);
  mParts := FPage.Panes.Parts;
  for mIndex := 0 to High(FPage.Model.DayEvents) do
  begin
    FCalls := '';
    mParts.Events.SelectRow(mIndex);
    mParts.Events.OnOpen(mParts.Events);
    Assert.IsTrue((FPage.Model.DayEvents[mIndex].Kind = TStabilityKind.Hang) = (FCalls = 'H'));
  end;
end;

procedure TAtlasStabilityPageTests.ActivatingReadsAgain;
begin
  FPage.SetActive(True);
  FPage.SetActive(True);
  Assert.AreEqual('R', FCalls, 'einmal je Wechsel');
  FPage.SetActive(False);
  FPage.SetActive(True);
  Assert.AreEqual('RR', FCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStabilityPageTests);

end.

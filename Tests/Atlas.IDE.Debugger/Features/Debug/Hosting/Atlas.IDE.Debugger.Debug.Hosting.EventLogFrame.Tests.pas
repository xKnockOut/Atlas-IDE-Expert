unit Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame.Tests;

// Fenster „Ereignisprotokoll“ (#580), Oberfläche: Während laufend Zeilen dazukommen, bleiben das Filterfeld mit
// Schreibmarke und Auswahl, der gewählte Eintrag und die Rollposition der Liste, wie der Benutzer sie gelassen hat.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugEventLogFrameTests = class
  private
    FHost: TForm;
    FFrame: TAtlasDebugEventLogFrame;
    FFilter: TComboBox;
    FList: TAtlasListView;
    FLog: IAtlasEventLog;
    /// <summary>Hängt den Eintrag „Zeile ANumber“ an.</summary>
    procedure AddLine(ANumber: Integer);
    /// <summary>Neues Protokoll für höchstens ALimit Einträge mit ACount Zeilen, im Fenster gezeigt.</summary>
    procedure ShowLines(ALimit, ACount: Integer);
    /// <summary>Text des gewählten Eintrags; leer ohne Auswahl.</summary>
    function SelectedText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Leeres Fenster neu angelegt (Andocken, Stilwechsel): Einträge danach erscheinen (#4571).</summary>
    [Test]
    procedure RecreatedEmptyWindowShowsNewLines;
    [Test]
    procedure TypingKeepsCaretWhileLinesArrive;
    [Test]
    procedure ChangedFiltersKeepTextAndCaret;
    [Test]
    procedure SelectionStaysOnEntryAfterDropping;
    [Test]
    procedure DroppedEntryIsNoLongerSelected;
    [Test]
    procedure ScrolledAwayListStaysThere;
    [Test]
    procedure FilterChangeShowsSelectedEntry;
    [Test]
    procedure FilterThatHidesSelectedEntryRollsToTheEnd;
  end;

implementation

uses
  // Inline-Funktionen ListView_GetTopIndex und ListView_GetCountPerPage (H2443)
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Controls,
  System.SysUtils,
  Atlas.Tests.DebugLogic,
  Atlas.IDE.Debugger.Debug.Internals.EventLog;

const
  cSavedFilter = 'FEHLER';

/// <summary>Das Eingabefeld des Filters von AFrame: die Auswahlliste, in die man schreiben kann.</summary>
function FilterOf(AFrame: TAtlasDebugEventLogFrame): TComboBox;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AFrame.ComponentCount - 1 do
  begin
    if (AFrame.Components[mIndex] is TComboBox) and (TComboBox(AFrame.Components[mIndex]).Style = csDropDown) then
    begin
      Result := TComboBox(AFrame.Components[mIndex]);
    end;
  end;
end;

/// <summary>Die Liste der Einträge von AFrame.</summary>
function ListOf(AFrame: TAtlasDebugEventLogFrame): TAtlasListView;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AFrame.ComponentCount - 1 do
  begin
    if AFrame.Components[mIndex] is TAtlasListView then
    begin
      Result := TAtlasListView(AFrame.Components[mIndex]);
    end;
  end;
end;

{ TAtlasDebugEventLogFrameTests }

procedure TAtlasDebugEventLogFrameTests.Setup;
begin
  FHost := TForm.CreateNew(nil);
  FFrame := TAtlasDebugEventLogFrame.Create(FHost);
  FFrame.Debug := TestDebugLogic;
  FFrame.Parent := FHost;
  FFrame.HandleNeeded;
  FFilter := FilterOf(FFrame);
  FList := ListOf(FFrame);
  // Ohne gezeigtes Formular bekommt die Liste ihr Fenster erst auf Anforderung.
  FList.HandleNeeded;
end;

procedure TAtlasDebugEventLogFrameTests.TearDown;
begin
  FreeAndNil(FHost);
  FFrame := nil;
  FFilter := nil;
  FList := nil;
  FLog := nil;
end;

procedure TAtlasDebugEventLogFrameTests.AddLine(ANumber: Integer);
begin
  FLog.Add(TAtlasEventEntry.Create(ANumber, TAtlasEventKind.Log, '', Format('Zeile %d', [ANumber])));
end;

procedure TAtlasDebugEventLogFrameTests.ShowLines(ALimit, ACount: Integer);
var
  mNumber: Integer;
begin
  FLog := TAtlasEventLog.Create(ALimit);
  for mNumber := 0 to ACount - 1 do
  begin
    AddLine(mNumber);
  end;
  FFrame.SetLog(FLog, Default(TAtlasEventColors), TArray<string>.Create(cSavedFilter));
end;

function TAtlasDebugEventLogFrameTests.SelectedText: string;
var
  mEntry: TAtlasEventEntry;
begin
  Result := '';
  if FFrame.TrySelected(mEntry) then
  begin
    Result := mEntry.Text;
  end;
end;

procedure TAtlasDebugEventLogFrameTests.RecreatedEmptyWindowShowsNewLines;
begin
  ShowLines(100, 0);
  Assert.IsFalse(FList.Visible, 'leer: nur der Hinweis');
  FFrame.Perform(CM_RECREATEWND, 0, 0);
  FFrame.HandleNeeded;
  AddLine(0);
  AddLine(1);
  FFrame.Refill(False);
  Assert.IsTrue(FList.Visible, 'Liste statt „Noch keine Ereignisse“');
  Assert.AreEqual(2, Integer(FList.Items.Count));
end;

procedure TAtlasDebugEventLogFrameTests.TypingKeepsCaretWhileLinesArrive;
begin
  ShowLines(100, 1);
  FFilter.Text := 'Zeile';
  FFilter.SelStart := 3;
  FFilter.SelLength := 2;
  AddLine(1);
  FFrame.SetLog(FLog, Default(TAtlasEventColors), TArray<string>.Create(cSavedFilter));
  Assert.AreEqual('Zeile', FFilter.Text);
  Assert.AreEqual(3, FFilter.SelStart, 'Schreibmarke bleibt');
  Assert.AreEqual(2, FFilter.SelLength, 'markierter Text bleibt markiert');
  Assert.AreEqual(1, Integer(FFilter.Items.Count));
end;

procedure TAtlasDebugEventLogFrameTests.ChangedFiltersKeepTextAndCaret;
begin
  ShowLines(100, 1);
  FFilter.Text := 'Zeile';
  FFilter.SelStart := 3;
  FFilter.SelLength := 1;
  FFrame.SetLog(FLog, Default(TAtlasEventColors), TArray<string>.Create(cSavedFilter, 'Zeile'));
  Assert.AreEqual(2, Integer(FFilter.Items.Count), 'der neue Filter steht in der Auswahl');
  Assert.AreEqual('Zeile', FFilter.Text);
  Assert.AreEqual(3, FFilter.SelStart, 'Schreibmarke bleibt');
  Assert.AreEqual(1, FFilter.SelLength, 'markierter Text bleibt markiert');
end;

procedure TAtlasDebugEventLogFrameTests.SelectionStaysOnEntryAfterDropping;
begin
  ShowLines(10, 10);
  Assert.IsTrue(FFrame.SelectEntry(5, 'Zeile 5'));
  // Am Limit fällt vorn ein Zehntel weg.
  AddLine(10);
  Assert.AreEqual('Zeile 5', SelectedText, 'schon vor dem nächsten Füllen');
  FFrame.Refill(False);
  Assert.AreEqual('Zeile 5', SelectedText);
  Assert.AreEqual(4, FList.ItemIndex, 'eine Zeile weiter oben');
end;

procedure TAtlasDebugEventLogFrameTests.DroppedEntryIsNoLongerSelected;
begin
  ShowLines(10, 10);
  Assert.IsTrue(FFrame.SelectEntry(0, 'Zeile 0'));
  AddLine(10);
  Assert.AreEqual('', SelectedText, 'schon vor dem nächsten Füllen');
  FFrame.Refill(False);
  Assert.AreEqual('', SelectedText);
end;

procedure TAtlasDebugEventLogFrameTests.ScrolledAwayListStaysThere;
var
  mTop: Integer;
begin
  ShowLines(1000, 200);
  Assert.IsTrue(FFrame.SelectEntry(5, 'Zeile 5'));
  FList.Items[199].MakeVisible(False);
  mTop := ListView_GetTopIndex(FList.Handle);
  Assert.IsTrue(mTop > 5, 'die gewählte Zeile ist nicht mehr zu sehen');
  AddLine(200);
  FFrame.Refill(False);
  Assert.AreEqual(mTop, Integer(ListView_GetTopIndex(FList.Handle)), 'neue Zeilen rollen nicht zur Auswahl zurück');
  Assert.AreEqual('Zeile 5', SelectedText);
end;

procedure TAtlasDebugEventLogFrameTests.FilterChangeShowsSelectedEntry;
begin
  ShowLines(1000, 200);
  Assert.IsTrue(FFrame.SelectEntry(5, 'Zeile 5'));
  FList.Items[199].MakeVisible(False);
  FFilter.Text := 'Zeile';
  FFilter.OnChange(FFilter);
  Assert.IsTrue(ListView_GetTopIndex(FList.Handle) <= 5, 'die gewählte Zeile ist wieder zu sehen');
  Assert.AreEqual('Zeile 5', SelectedText);
end;

procedure TAtlasDebugEventLogFrameTests.FilterThatHidesSelectedEntryRollsToTheEnd;
var
  mLast: Integer;
begin
  ShowLines(1000, 200);
  Assert.IsTrue(FFrame.SelectEntry(5, 'Zeile 5'));
  FFilter.Text := '1';
  FFilter.OnChange(FFilter);
  Assert.AreEqual('', SelectedText);
  mLast := FList.Items.Count - 1;
  Assert.IsTrue(mLast > 5, 'gefiltert');
  Assert.IsTrue(ListView_GetTopIndex(FList.Handle) + ListView_GetCountPerPage(FList.Handle) > mLast,
    'ohne Auswahl ist gleich die letzte Zeile zu sehen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugEventLogFrameTests);

end.

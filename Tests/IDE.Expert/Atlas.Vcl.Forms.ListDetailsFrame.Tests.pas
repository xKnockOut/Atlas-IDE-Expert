unit Atlas.Vcl.Forms.ListDetailsFrame.Tests;

// Gemeinsamer Aufbau der Fenster mit Liste und Einzelheiten (#2583, #3954): Spalten und Zeilen, Auswahl über den
// Schlüssel, Gründe anstelle der Liste, Tasten der Befehle, die Höhe der Einzelheiten und die Lage der gewählten Zeile
// nach dem Neufüllen.

interface

uses
  System.Classes,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Forms.ListDetailsFrame;

type
  /// <summary>Frame mit den Zeilen aus Items; Schlüssel ist der Text, Einzelheiten sind Text und Stelle.</summary>
  TAtlasListDetailsProbe = class(TAtlasListDetailsFrame)
  private
    FItems: TArray<string>;
    FLastRun: Integer;
    FClicks: Integer;
    FNote: TAtlasWrapLabel;
    FShowsNote: Boolean;
    procedure CommandClick(Sender: TObject);
  protected
    procedure BuildHeader; override;
    procedure BuildNotes; override;
    procedure UpdateDisplay; override;
    function Columns: TArray<TAtlasListDetailsColumn>; override;
    function RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>; override;
    function DetailsText(AIndex: Integer): string; override;
    function EmptyText: string; override;
    procedure RunRow(AIndex: Integer); override;
  public
    /// <summary>Zeigt AItems als Zeilen.</summary>
    procedure ShowItems(const AItems: TArray<string>);
    /// <summary>Zeigt AText anstelle der Liste.</summary>
    procedure ShowReason(const AText: string);
    /// <summary>Zuletzt mit Enter ausgeführte Zeile; -1 ohne.</summary>
    property LastRun: Integer read FLastRun write FLastRun;
    /// <summary>Wie oft der Befehl (F5) lief.</summary>
    property Clicks: Integer read FClicks;
    /// <summary>Zeigt UpdateDisplay den Hinweis über der Liste (wie im Formularvergleich)?</summary>
    property ShowsNote: Boolean read FShowsNote write FShowsNote;
    /// <summary>Hinweis über der Liste.</summary>
    property Note: TAtlasWrapLabel read FNote;
  end;

  [TestFixture]
  TAtlasListDetailsFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasListDetailsProbe;
    /// <summary>Taste AKey in der Liste.</summary>
    procedure PressInList(AKey: Word);
    /// <summary>Macht das Fenster so hoch, dass Liste und Einzelheiten zusammen AHeight (96 dpi) haben.</summary>
    procedure LeaveForListAndDetails(AHeight: Integer);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RowsWaitForTheWindow;
    [Test]
    procedure FillsColumnsAndRows;
    [Test]
    procedure SelectionFollowsTheRow;
    [Test]
    procedure SearchReachesTheDescendant;
    [Test]
    procedure ReasonReplacesTheListAndClearsDetails;
    [Test]
    procedure EnterRunsTheSelectedRow;
    [Test]
    procedure KeyRunsTheCommandOnlyWhileEnabled;
    [Test]
    procedure DetailsGiveWayBeforeTheList;
    /// <summary>Ränder der Zeilen und ein später eingeblendeter Hinweis gehen von den Einzelheiten ab, nicht von
    /// der Liste.</summary>
    [Test]
    procedure ListKeepsItsMinimumHeight;
    /// <summary>Neufüllen lässt die gewählte Zeile an ihrem Platz im Fenster.</summary>
    [Test]
    procedure RefillKeepsTheSelectedRowInPlace;
    /// <summary>Ist die gewählte Zeile fort oder nicht zu sehen, bleibt die oberste Zeile stehen; eine neue Suche ohne
    /// Auswahl beginnt oben.</summary>
    [Test]
    procedure RefillKeepsTheTopRowOtherwise;
    [Test]
    procedure PartsStandInTheirOrder;
    [Test]
    procedure ListTakesTheFocusBackAfterAReason;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Controls;

type
  /// <summary>Zugriff auf die geschützten Tastenereignisse.</summary>
  TWinControlAccess = class(TWinControl);

{ TAtlasListDetailsProbe }

procedure TAtlasListDetailsProbe.CommandClick(Sender: TObject);
begin
  Inc(FClicks);
end;

procedure TAtlasListDetailsProbe.BuildHeader;
begin
  AddCommand('Neu', VK_F5, CommandClick).Name := 'btnNew';
end;

procedure TAtlasListDetailsProbe.BuildNotes;
begin
  FNote := AddNote('Hinweis');
  FNote.Visible := False;
end;

procedure TAtlasListDetailsProbe.UpdateDisplay;
begin
  inherited UpdateDisplay;
  FNote.Visible := FShowsNote;
end;

function TAtlasListDetailsProbe.Columns: TArray<TAtlasListDetailsColumn>;
begin
  Result := TArray<TAtlasListDetailsColumn>.Create(TAtlasListDetailsColumn.Make('Name', 100),
    TAtlasListDetailsColumn.Make('Länge', 60));
end;

function TAtlasListDetailsProbe.RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in FItems do
  begin
    if mItem.StartsWith(ASearch) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := TAtlasListDetailsRow.Make(mItem, TArray<string>.Create(mItem, mItem.Length.ToString));
    end;
  end;
end;

function TAtlasListDetailsProbe.DetailsText(AIndex: Integer): string;
begin
  Result := 'Zeile ' + AIndex.ToString;
end;

function TAtlasListDetailsProbe.EmptyText: string;
begin
  Result := 'Nichts gefunden.';
end;

procedure TAtlasListDetailsProbe.RunRow(AIndex: Integer);
begin
  FLastRun := AIndex;
end;

procedure TAtlasListDetailsProbe.ShowItems(const AItems: TArray<string>);
begin
  FItems := AItems;
  ShowRows;
end;

procedure TAtlasListDetailsProbe.ShowReason(const AText: string);
begin
  ShowMessage(AText);
end;

{ TAtlasListDetailsFrameTests }

procedure TAtlasListDetailsFrameTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 600;
  FForm.Height := 500;
  FFrame := TAtlasListDetailsProbe.Create(FForm);
  FFrame.LastRun := -1;
end;

procedure TAtlasListDetailsFrameTests.TearDown;
begin
  FreeAndNil(FForm);
  FFrame := nil;
end;

procedure TAtlasListDetailsFrameTests.PressInList(AKey: Word);
var
  mKey: Word;
begin
  mKey := AKey;
  TWinControlAccess(FFrame.List).KeyDown(mKey, []);
end;

procedure TAtlasListDetailsFrameTests.LeaveForListAndDetails(AHeight: Integer);
begin
  FForm.ClientHeight := FForm.ClientHeight - FFrame.List.Height - FFrame.Details.Height + FFrame.ScaleValue(AHeight);
end;

/// <summary>Gibt AFrame ein Fenster in AForm.</summary>
procedure Show(AForm: TForm; AFrame: TAtlasListDetailsProbe);
begin
  AFrame.Parent := AForm;
  AFrame.Align := alClient;
  AForm.HandleNeeded;
  AFrame.HandleNeeded;
end;

procedure TAtlasListDetailsFrameTests.RowsWaitForTheWindow;
begin
  FFrame.ShowItems(['Alt', 'Neu']);
  Assert.IsFalse(FFrame.List.HandleAllocated);
  Show(FForm, FFrame);
  Assert.AreEqual(2, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasListDetailsFrameTests.FillsColumnsAndRows;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt', 'Neuer']);
  FFrame.ShowItems(['Alt', 'Neuer']);
  Assert.AreEqual(2, Integer(FFrame.List.Columns.Count));
  Assert.AreEqual('Länge', FFrame.List.Columns[1].Caption);
  Assert.AreEqual('Neuer', FFrame.List.Items[1].Caption);
  Assert.AreEqual('5', FFrame.List.Items[1].SubItems[0]);
  Assert.IsFalse(FFrame.Empty.Visible);
end;

procedure TAtlasListDetailsFrameTests.SelectionFollowsTheRow;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt', 'Neu']);
  FFrame.List.SelectRow(1);
  Assert.AreEqual('Zeile 1', FFrame.Details.Text);
  FFrame.ShowItems(['Davor', 'Alt', 'Neu']);
  Assert.AreEqual(2, FFrame.SelectedIndex);
  Assert.AreEqual('Zeile 2', FFrame.Details.Text);
  FFrame.ShowItems(['Davor']);
  Assert.AreEqual(-1, FFrame.SelectedIndex);
  Assert.AreEqual('', FFrame.Details.Text);
end;

procedure TAtlasListDetailsFrameTests.SearchReachesTheDescendant;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt', 'Neu']);
  FFrame.Search.Edit.Text := 'Ne';
  FFrame.Search.FilterNow;
  Assert.AreEqual(1, Integer(FFrame.List.Items.Count));
  FFrame.Search.Edit.Text := 'x';
  FFrame.Search.FilterNow;
  Assert.IsTrue(FFrame.Empty.Visible);
  Assert.AreEqual('Nichts gefunden.', FFrame.Empty.Caption);
end;

procedure TAtlasListDetailsFrameTests.ReasonReplacesTheListAndClearsDetails;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt']);
  FFrame.List.SelectRow(0);
  FFrame.ShowReason('Lädt …');
  Assert.IsFalse(FFrame.List.Visible);
  Assert.AreEqual('Lädt …', FFrame.Empty.Caption);
  Assert.AreEqual(-1, FFrame.SelectedIndex);
  Assert.AreEqual('', FFrame.Details.Text);
  // Eine Suche während des Ladens holt die alten Zeilen nicht zurück.
  FFrame.Search.Edit.Text := 'A';
  FFrame.Search.FilterNow;
  Assert.IsFalse(FFrame.List.Visible);
  FFrame.ShowItems(['Alt']);
  Assert.IsTrue(FFrame.List.Visible);
end;

procedure TAtlasListDetailsFrameTests.EnterRunsTheSelectedRow;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt', 'Neu']);
  PressInList(VK_RETURN);
  Assert.AreEqual(-1, FFrame.LastRun);
  FFrame.List.SelectRow(1);
  PressInList(VK_RETURN);
  Assert.AreEqual(1, FFrame.LastRun);
end;

procedure TAtlasListDetailsFrameTests.KeyRunsTheCommandOnlyWhileEnabled;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt']);
  PressInList(VK_F5);
  Assert.AreEqual(1, FFrame.Clicks);
  (FFrame.FindComponent('btnNew') as TWinControl).Enabled := False;
  PressInList(VK_F5);
  PressInList(VK_F6);
  Assert.AreEqual(1, FFrame.Clicks);
end;

procedure TAtlasListDetailsFrameTests.DetailsGiveWayBeforeTheList;
begin
  Assert.AreEqual(120, TAtlasListDetailsFrame.DetailsHeight(500));
  Assert.AreEqual(80, TAtlasListDetailsFrame.DetailsHeight(180));
  Assert.AreEqual(60, TAtlasListDetailsFrame.DetailsHeight(90));
end;

procedure TAtlasListDetailsFrameTests.ListKeepsItsMinimumHeight;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt']);
  LeaveForListAndDetails(190);
  // Ein Pixel Spielraum fürs Runden bei anderer Auflösung.
  Assert.IsTrue(FFrame.List.Height >= FFrame.ScaleValue(TAtlasListDetailsFrame.cMinListHeight) - 1,
    Format('ohne Hinweis: %d', [FFrame.List.Height]));
  FFrame.ShowsNote := True;
  FFrame.ShowItems(['Alt']);
  Assert.IsTrue(FFrame.Note.Visible);
  Assert.IsTrue(FFrame.List.Height >= FFrame.ScaleValue(TAtlasListDetailsFrame.cMinListHeight) - 1,
    Format('mit Hinweis: %d', [FFrame.List.Height]));
end;

/// <summary>ACount Zeilen „Zeile 1“, „Zeile 2“ …</summary>
function ManyItems(ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := 'Zeile ' + (mIndex + 1).ToString;
  end;
end;

procedure TAtlasListDetailsFrameTests.RefillKeepsTheSelectedRowInPlace;
var
  mTop: Integer;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(ManyItems(200));
  FFrame.List.SelectRow(120);
  FFrame.List.Items[120].MakeVisible(False);
  mTop := FFrame.List.TopItem.Index;
  Assert.IsTrue((mTop > 0) and (mTop <= 120), 'Voraussetzung: gerollt');
  FFrame.ShowItems(ManyItems(200));
  Assert.AreEqual(120, FFrame.SelectedIndex);
  Assert.AreEqual(mTop, Integer(FFrame.List.TopItem.Index), 'gleiche Zeilen, gleiche Sicht');
  // Zeilen davor kommen dazu: Die gewählte Zeile bleibt im Fenster an derselben Stelle.
  FFrame.ShowItems(TArray<string>.Create('Davor') + ManyItems(200));
  Assert.AreEqual(121, FFrame.SelectedIndex);
  Assert.AreEqual(mTop + 1, Integer(FFrame.List.TopItem.Index), 'mit einer Zeile davor');
  // Eine Suche ohne Rollen und zurück: Die gewählte Zeile ist weiter zu sehen.
  FFrame.Search.Edit.Text := 'Zeile 121';
  FFrame.Search.FilterNow;
  Assert.AreEqual(0, FFrame.SelectedIndex);
  FFrame.Search.Edit.Text := '';
  FFrame.Search.FilterNow;
  Assert.AreEqual(121, FFrame.SelectedIndex);
  Assert.AreEqual(121, Integer(FFrame.List.TopItem.Index), 'nach der Suche');
end;

procedure TAtlasListDetailsFrameTests.RefillKeepsTheTopRowOtherwise;
var
  mItems: TArray<string>;
  mTop: Integer;
begin
  Show(FForm, FFrame);
  mItems := ManyItems(200);
  FFrame.ShowItems(mItems);
  FFrame.List.SelectRow(120);
  FFrame.List.Items[120].MakeVisible(False);
  mTop := FFrame.List.TopItem.Index;
  // Die gewählte Zeile ist fort, wie nach dem Verwerfen.
  Delete(mItems, 120, 1);
  FFrame.ShowItems(mItems);
  Assert.AreEqual(-1, FFrame.SelectedIndex);
  Assert.AreEqual(mTop, Integer(FFrame.List.TopItem.Index), 'gewählte Zeile fort');
  // Von der gewählten Zeile weggerollt.
  FFrame.List.SelectRow(0);
  FFrame.ShowItems(mItems);
  Assert.AreEqual(0, FFrame.SelectedIndex);
  Assert.AreEqual(mTop, Integer(FFrame.List.TopItem.Index), 'gewählte Zeile nicht zu sehen');
  // Weniger Zeilen als vorher: Die letzte ist zu sehen.
  FFrame.List.Selected := nil;
  FFrame.ShowItems(ManyItems(50));
  Assert.IsTrue((FFrame.List.TopItem.Index > 0) and (FFrame.List.TopItem.Index < 50), 'weniger Zeilen');
  FFrame.Search.Edit.Text := 'Zeile';
  FFrame.Search.FilterNow;
  Assert.AreEqual(0, Integer(FFrame.List.TopItem.Index), 'neue Suche ohne Auswahl');
end;

procedure TAtlasListDetailsFrameTests.PartsStandInTheirOrder;
begin
  Show(FForm, FFrame);
  FFrame.ShowItems(['Alt']);
  Assert.IsTrue(FFrame.Heading.Top < FFrame.Search.Top);
  Assert.IsTrue(FFrame.Search.Top < FFrame.List.Top);
  Assert.IsTrue(FFrame.List.Top < FFrame.Details.Top);
  Assert.IsTrue(FFrame.Details.Top < FFrame.Status.Top);
  Assert.IsTrue(FFrame.Status.Top < FFrame.Keys.Top);
end;

procedure TAtlasListDetailsFrameTests.ListTakesTheFocusBackAfterAReason;
begin
  // F5 blendet die Liste aus, bis das Ergebnis da ist; danach müssen ihre Tasten weiter gelten.
  Show(FForm, FFrame);
  FForm.Show;
  FFrame.ShowItems(['eins', 'zwei']);
  FFrame.List.SetFocus;
  FFrame.ShowReason('Wird geladen …');
  Assert.IsFalse(FFrame.List.Focused);
  FFrame.ShowItems(['eins', 'zwei']);
  Assert.IsTrue(FFrame.List.Focused, 'nach dem Laden');
  FFrame.ShowReason('Wird geladen …');
  FFrame.Search.Edit.SetFocus;
  FFrame.ShowItems(['eins', 'zwei']);
  Assert.IsFalse(FFrame.List.Focused, 'der Benutzer ist inzwischen woanders');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasListDetailsFrameTests);

end.

unit Atlas.Vcl.Forms.ListDetailsFrame.Tests;

// Gemeinsamer Aufbau der Fenster mit Liste und Einzelheiten (#2583, #3954): Spalten und Zeilen, Auswahl über den
// Schlüssel, Gründe anstelle der Liste, Tasten der Befehle und die Höhe der Einzelheiten.

interface

uses
  System.Classes,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Vcl.Forms.ListDetailsFrame;

type
  /// <summary>Frame mit den Zeilen aus Items; Schlüssel ist der Text, Einzelheiten sind Text und Stelle.</summary>
  TAtlasListDetailsProbe = class(TAtlasListDetailsFrame)
  private
    FItems: TArray<string>;
    FLastRun: Integer;
    FClicks: Integer;
    procedure CommandClick(Sender: TObject);
  protected
    procedure BuildHeader; override;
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
  end;

  [TestFixture]
  TAtlasListDetailsFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasListDetailsProbe;
    /// <summary>Taste AKey in der Liste.</summary>
    procedure PressInList(AKey: Word);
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

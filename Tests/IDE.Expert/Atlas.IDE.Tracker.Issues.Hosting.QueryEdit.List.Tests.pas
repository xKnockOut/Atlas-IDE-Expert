/// <summary>Tests der Vorschlagsliste des Eingabefelds für Abfragen (#2438).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.List.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.List;

type
  /// <summary>Zeigen, Wählen, Klicken und Abbau.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryListTests = class
  private
    /// <summary>Formular mit dem Feld.</summary>
    FForm: TForm;
    /// <summary>Leiste, in der das Feld liegt.</summary>
    FPanel: TPanel;
    /// <summary>Eingabefeld.</summary>
    FEdit: TEdit;
    /// <summary>Prüfling.</summary>
    FList: TAtlasQueryList;
    /// <summary>Zuletzt angeklickte Zeile; -1 ohne.</summary>
    FAccepted: Integer;
    /// <summary>Merkt die angeklickte Zeile.</summary>
    procedure Accepted(AIndex: Integer);
    /// <summary>Zwei Vorschläge für die ersten zwei Zeichen.</summary>
    function TwoItems: TArray<TAtlasQuerySuggestion>;
    /// <summary>Hängt die Leiste wie eine Kachel der Willkommensseite ein: ohne Parent, AHeight hoch.</summary>
    procedure MakeTile(AHeight: Integer);
    /// <summary>Liste auf AHost; nil ohne.</summary>
    function BoxOn(AHost: TWinControl): TListBox;
    /// <summary>Liste auf dem Formular; nil ohne.</summary>
    function Box: TListBox;
    /// <summary>Zeitgeber der Liste; nil ohne.</summary>
    function Watch: TTimer;
  public
    /// <summary>Feld in einer Leiste anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Liste liegt auf dem Formular unter dem Feld, nicht in der Leiste.</summary>
    [Test]
    procedure ListLiesOnTheForm;
    /// <summary>Ohne Vorschläge und nach Hide ist sie zu.</summary>
    [Test]
    procedure HidesWithoutItems;
    /// <summary>Tasten bewegen die Auswahl auch in der Liste.</summary>
    [Test]
    procedure MoveSelectsTheRow;
    /// <summary>Kommt beim Wählen eine neue Antwort, bleibt der gewählte Vorschlag gewählt.</summary>
    [Test]
    procedure NewItemsKeepTheSelection;
    /// <summary>Rollt die Seite unter der Liste weg, geht sie zu; sonst bleibt sie. Geprüft wird nur, solange sie
    /// offen ist.</summary>
    [Test]
    procedure ClosesWhenTheFieldMoves;
    /// <summary>In einer Kachel ohne Formular (nur ParentWindow) liegt sie auf der Kachel; ohne Fokus schließt sie der
    /// Zeitgeber.</summary>
    [Test]
    procedure LiesOnATileWithoutForm;
    /// <summary>Hat keine Zeile Platz, bleibt sie zu.</summary>
    [Test]
    procedure StaysClosedWithoutRoom;
    /// <summary>Ein Klick meldet die Zeile.</summary>
    [Test]
    procedure ClickAccepts;
    /// <summary>Das Formular gibt die Liste zuerst frei: danach geht es ohne sie weiter.</summary>
    [Test]
    procedure SurvivesTheBox;
    /// <summary>Ohne Fenster gibt es nur die Auswahl.</summary>
    [Test]
    procedure WorksWithoutWindow;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan;

{ TAtlasQueryListTests }

procedure TAtlasQueryListTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 400);
  FPanel := TPanel.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(0, 20, 500, 30);
  FEdit := TEdit.Create(FForm);
  FEdit.Parent := FPanel;
  FEdit.SetBounds(4, 2, 300, 24);
  FList := TAtlasQueryList.Create(FEdit, Accepted);
  FAccepted := -1;
end;

procedure TAtlasQueryListTests.TearDown;
begin
  FList.Free;
  FList := nil;
  FEdit := nil;
  FPanel := nil;
  FForm.Free;
  FForm := nil;
end;

procedure TAtlasQueryListTests.Accepted(AIndex: Integer);
begin
  FAccepted := AIndex;
end;

function TAtlasQueryListTests.TwoItems: TArray<TAtlasQuerySuggestion>;
begin
  Result := [TAtlasQuerySuggestion.Create('Offen', 'Wert', TAtlasQueryRange.Create(0, 2)),
    TAtlasQuerySuggestion.Create('Oft', '', TAtlasQueryRange.Create(0, 2))];
end;

procedure TAtlasQueryListTests.MakeTile(AHeight: Integer);
begin
  FPanel.Parent := nil;
  FPanel.ParentWindow := FForm.Handle;
  FPanel.Height := AHeight;
  FEdit.HandleNeeded;
end;

function TAtlasQueryListTests.Box: TListBox;
begin
  Result := BoxOn(FForm);
end;

function TAtlasQueryListTests.BoxOn(AHost: TWinControl): TListBox;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AHost.ControlCount - 1 do
  begin
    if AHost.Controls[mIndex] is TListBox then
    begin
      Result := TListBox(AHost.Controls[mIndex]);
    end;
  end;
end;

function TAtlasQueryListTests.Watch: TTimer;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to FEdit.ComponentCount - 1 do
  begin
    if FEdit.Components[mIndex] is TTimer then
    begin
      Result := TTimer(FEdit.Components[mIndex]);
    end;
  end;
end;

procedure TAtlasQueryListTests.ListLiesOnTheForm;
begin
  FEdit.HandleNeeded;
  FList.Show(TwoItems, 10);
  Assert.IsTrue(FList.Shown);
  Assert.IsNotNull(Box);
  Assert.IsTrue(Box.Visible);
  Assert.AreEqual(2, Box.Items.Count);
  Assert.AreEqual('Offen', Box.Items[0]);
  Assert.AreEqual(0, Box.ItemIndex);
  Assert.IsTrue(Box.Top + Box.Height <= FForm.ClientHeight, 'im Formular');
  FList.Show(TwoItems, 10);
  Assert.AreEqual(2, FForm.ControlCount, 'dieselbe Liste');
end;

procedure TAtlasQueryListTests.HidesWithoutItems;
begin
  FEdit.HandleNeeded;
  FList.Show(TwoItems, 10);
  FList.Hide;
  Assert.IsFalse(FList.Shown);
  Assert.IsFalse(Box.Visible);
  FList.Show(nil, 10);
  Assert.IsFalse(FList.Shown, 'ohne Vorschläge');
  Assert.IsFalse(Box.Visible);
end;

procedure TAtlasQueryListTests.MoveSelectsTheRow;
begin
  FEdit.HandleNeeded;
  FList.Show(TwoItems, 10);
  FList.Move(TAtlasQueryKey.Down);
  Assert.AreEqual(1, FList.Selected);
  Assert.AreEqual(1, Box.ItemIndex);
  FList.Move(TAtlasQueryKey.PageUp);
  Assert.AreEqual(0, FList.Selected);
end;

procedure TAtlasQueryListTests.NewItemsKeepTheSelection;
var
  mItems: TArray<TAtlasQuerySuggestion>;
begin
  FEdit.HandleNeeded;
  mItems := TwoItems;
  FList.Show([TAtlasQuerySuggestion.Create('Ofen', '', TAtlasQueryRange.Create(0, 2))] + mItems, 10);
  FList.Show(mItems, 10);
  Assert.AreEqual(0, FList.Selected, 'nicht bewegt: wieder die erste Zeile');
  FList.Move(TAtlasQueryKey.Down);
  FList.Show([TAtlasQuerySuggestion.Create('Often', '', TAtlasQueryRange.Create(0, 2))] + mItems, 10);
  Assert.AreEqual(2, FList.Selected, '„Oft“ steht jetzt an dritter Stelle');
  Assert.AreEqual(2, Box.ItemIndex);
  FList.Show(Copy(mItems, 0, 1), 10);
  Assert.AreEqual(0, FList.Selected, 'nicht mehr dabei');
  FList.Show(mItems, 10);
  FList.Move(TAtlasQueryKey.Down);
  FList.Hide;
  FList.Show(mItems, 10);
  Assert.AreEqual(0, FList.Selected, 'neu geöffnet');
end;

procedure TAtlasQueryListTests.ClosesWhenTheFieldMoves;
begin
  FEdit.HandleNeeded;
  FList.Show(TwoItems, 10);
  Assert.IsTrue(Watch.Enabled);
  Watch.OnTimer(Watch);
  Assert.IsTrue(FList.Shown, 'das Feld steht noch da');
  FPanel.Top := FPanel.Top + 40;
  Watch.OnTimer(Watch);
  Assert.IsFalse(FList.Shown);
  Assert.IsFalse(Box.Visible);
  Assert.IsFalse(Watch.Enabled);
  FList.Show(TwoItems, 10);
  Watch.OnTimer(Watch);
  Assert.IsTrue(FList.Shown, 'an der neuen Stelle');
end;

procedure TAtlasQueryListTests.LiesOnATileWithoutForm;
begin
  MakeTile(200);
  FList.Show(TwoItems, 10);
  Assert.IsTrue(FList.Shown);
  Assert.IsNull(Box, 'das Formular der IDE bleibt unberührt');
  Assert.IsNotNull(BoxOn(FPanel));
  Assert.IsTrue(BoxOn(FPanel).Visible);
  Assert.AreEqual(FEdit.Top + FEdit.Height, BoxOn(FPanel).Top);
  Watch.OnTimer(Watch);
  Assert.IsFalse(FList.Shown, 'weder Feld noch Liste haben den Fokus');
end;

procedure TAtlasQueryListTests.StaysClosedWithoutRoom;
begin
  MakeTile(FEdit.Top + FEdit.Height + 4);
  FList.Show(TwoItems, 10);
  Assert.IsFalse(FList.Shown, 'sonst nähme sie dem Feld Enter und Esc');
  Assert.IsFalse(BoxOn(FPanel).Visible);
end;

procedure TAtlasQueryListTests.ClickAccepts;
begin
  FEdit.HandleNeeded;
  FList.Show(TwoItems, 10);
  Box.ItemIndex := 1;
  Box.OnClick(Box);
  Assert.AreEqual(1, FAccepted);
end;

procedure TAtlasQueryListTests.SurvivesTheBox;
var
  mBox: TListBox;
begin
  FEdit.HandleNeeded;
  FList.Show(TwoItems, 10);
  mBox := Box;
  FList.Removed(mBox);
  mBox.Free;
  FList.Hide;
  FList.Show(TwoItems, 10);
  Assert.IsTrue(FList.Shown);
  Assert.IsNotNull(Box, 'neu angelegt');
end;

procedure TAtlasQueryListTests.WorksWithoutWindow;
begin
  FList.Show(TwoItems, 10);
  Assert.IsTrue(FList.Shown);
  Assert.IsNull(Box);
  FList.Move(TAtlasQueryKey.Down);
  Assert.AreEqual(1, FList.Selected);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryListTests);

end.

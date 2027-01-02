unit Atlas.IDE.Tracker.Issues.Hosting.FieldsView.Tests;

// Feldleiste im Fenster „Atlas-Issue“ (#2434): Spalten und Höhen, Zellen mit Name, Wert, Sperre und Meldung, Öffnen mit
// Maus und Tastatur, Auswahl samt später Antwort; Bild bzw. Initialen vor einer Person (#2455). Das Auswahlfenster
// selbst prüft Atlas.IDE.Tracker.Issues.Hosting.FieldPopup.Tests.

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Hosting.FieldsView;

type
  /// <summary>Raster ohne Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsGridTests = class
  public
    [Test]
    procedure ColumnsFollowWidth;
    /// <summary>Zellen einer Zeile sind gleich hoch; die letzte Zeile darf unvollständig sein.</summary>
    [Test]
    procedure CellsFillRows;
  end;

  /// <summary>Leiste mit Zellen und Auswahl.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsBarTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FBar: TAtlasIssueFieldsBar;
    /// <summary>Die Leiste, wie die Steuerung sie kennt.</summary>
    FView: IAtlasIssueFieldsView;
    /// <summary>Was die Leiste meldete: Öffnen, Suche, Antwort.</summary>
    FLog: TStringList;
    FChanges: Integer;
    /// <summary>Zählt OnChanged.</summary>
    procedure BarChanged(Sender: TObject);
    /// <summary>Protokoll in einer Zeile, danach leer.</summary>
    function Taken: string;
    /// <summary>Taste AKey in Zelle AIndex.</summary>
    procedure Press(AIndex: Integer; AKey: Word);
    /// <summary>Linke Maustaste auf Zelle AIndex drücken und loslassen.</summary>
    procedure ClickCell(AIndex: Integer);
    /// <summary>Farbe des Punkts oben im Kreis, den der Wert der Zelle AIndex zeigt.</summary>
    function MarkColor(AIndex: Integer): TColor;
    /// <summary>Taste AKey im offenen Auswahlfenster.</summary>
    procedure PressInPopup(AKey: Word);
    /// <summary>Nachricht zustellen, auf die die Leiste nach dem Schließen wartet.</summary>
    procedure Deliver;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsNameValueAndHint;
    /// <summary>Ab „|“ schnitte die VCL den Tooltip ab (#4333).</summary>
    [Test]
    procedure HintKeepsTextBehindABar;
    /// <summary>Gesperrte und gerade geschriebene Felder öffnen nichts und zeigen keine Hand.</summary>
    [Test]
    procedure LockedAndBusyDoNotOpen;
    [Test]
    procedure MouseAndKeysOpen;
    [Test]
    procedure ProblemMakesCellHigher;
    /// <summary>Dieselben Steuerelemente für neue Werte: Fokus und Bildlauf bleiben.</summary>
    [Test]
    procedure RowsReuseCells;
    /// <summary>Kreis vor dem Namen einer Person; mehrere Personen, andere Werte und ausgeschaltete Bilder haben
    /// keinen. Die Zellen bleiben so hoch, wie sie waren.</summary>
    [Test]
    procedure PersonStandsBeforeValue;
    /// <summary>Trifft das Bild ein, zeigt es dieselbe Zelle; die Leiste baut nichts neu.</summary>
    [Test]
    procedure ArrivedPictureKeepsCells;
    [Test]
    procedure NoteReplacesRows;
    [Test]
    procedure ColumnsFollowBarWidth;
    [Test]
    procedure HeightFollowsContent;
    [Test]
    procedure PromptOpensAndRefreshes;
    /// <summary>Die Antwort kommt erst mit der nächsten Nachricht: Dann ist das Auswahlfenster weg, und die Steuerung
    /// darf einen Dialog öffnen.</summary>
    [Test]
    procedure AnswerComesAfterMessage;
    /// <summary>Werte, die nach dem Schließen oder für ein anderes Feld eintreffen, öffnen nichts.</summary>
    [Test]
    procedure LatePromptOpensNothing;
    /// <summary>Der Klick auf das Feld, dessen Auswahl offen ist, schließt sie nur.</summary>
    [Test]
    procedure ClickOnOpenCellClosesOnly;
    /// <summary>Eine geänderte Eingabe bleibt offen; ein Klick auf ein anderes Feld führt zu ihr zurück.</summary>
    [Test]
    procedure TypedTextComesFirst;
    /// <summary>ClosePrompt schließt ohne Antwort und verwirft auch eine noch nicht zugestellte.</summary>
    [Test]
    procedure ClosePromptDropsAnswer;
    [Test]
    procedure RowsKeepPromptNoteClosesIt;
    [Test]
    procedure SearchAndCheckReachTheEvents;
    [Test]
    procedure DestroyWithOpenPrompt;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  System.NetEncoding,
  Vcl.Controls,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.FieldPopup,
  Atlas.IDE.Tracker.Issues.Internals.IssueFields.TestSupport;

type
  /// <summary>Zugriff auf Tasten und Maus der Steuerelemente.</summary>
  TWinControlAccess = class(TWinControl);

const
  cBarWidth = 240;
  cUrl = 'https://firma.youtrack.cloud/hub/anna.png';
  /// <summary>PNG, 8 × 8 Pixel, ganz rot.</summary>
  cRedPng = 'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR42mP4z8CAFTEMLQkAKP8/wc53yE8AAAAASUVORK5CYII=';

/// <summary>Zeile mit Kennung, Name und Wert.</summary>
function Row(const AId, ACaption, AText: string): TAtlasIssueFieldRow;
begin
  Result := Default(TAtlasIssueFieldRow);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Text := AText;
  Result.Hint := AText;
end;

/// <summary>Kanten von ARect: links, oben, rechts, unten.</summary>
function RectText(const ARect: TRect): string;
begin
  Result := Format('%d,%d,%d,%d', [ARect.Left, ARect.Top, ARect.Right, ARect.Bottom]);
end;

/// <summary>Drei Felder, das letzte gesperrt.</summary>
function SampleRows: TArray<TAtlasIssueFieldRow>;
begin
  SetLength(Result, 3);
  Result[0] := Row('p', 'Priorität', 'Hoch');
  Result[0].Color := '#cc0000';
  Result[1] := Row('v', 'Version', 'Keine');
  Result[1].IsEmpty := True;
  Result[2] := Row('t', 'Aufwand', '3h');
  Result[2].Locked := True;
  Result[2].Hint := 'Nur lesen: Summe der Zeiten.';
end;

/// <summary>Anna mit dem Bild cUrl.</summary>
function Anna: TAtlasTrackerUser;
begin
  Result := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.Avatar := cUrl;
end;

/// <summary>Farbe des Kreises mit Annas Initialen.</summary>
function AnnaColor: TColor;
begin
  Result := TColor(TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(Anna, TAtlasAvatarLook.cColorCount),
    TAtlasColors.Light).Background);
end;

/// <summary>Bearbeiter Anna, danach zwei Prüfer ohne einzelne Person.</summary>
function PeopleRows: TArray<TAtlasIssueFieldRow>;
begin
  SetLength(Result, 2);
  Result[0] := Row('a', 'Bearbeiter', 'Anna Berger');
  Result[0].Person := Anna;
  Result[1] := Row('r', 'Prüfer', 'Anna Berger, Ben Beispiel');
end;

/// <summary>Auswahl zum Feld AId mit zwei Werten.</summary>
function Prompt(const AId: string; AEditor: TAtlasIssueFieldEditor): TAtlasIssueFieldPrompt;
begin
  Result := Default(TAtlasIssueFieldPrompt);
  Result.FieldId := AId;
  Result.Caption := 'Priorität';
  Result.Editor := AEditor;
  SetLength(Result.Items, 2);
  Result.Items[0].Id := 'a';
  Result.Items[0].Caption := 'Hoch';
  Result.Items[0].Checked := True;
  Result.Items[1].Id := 'b';
  Result.Items[1].Caption := 'Niedrig';
end;

{ TAtlasIssueFieldsGridTests }

procedure TAtlasIssueFieldsGridTests.ColumnsFollowWidth;
begin
  Assert.AreEqual(1, TAtlasIssueFieldsGrid.Columns(0, 160), 'nie ohne Spalte');
  Assert.AreEqual(1, TAtlasIssueFieldsGrid.Columns(319, 160));
  Assert.AreEqual(2, TAtlasIssueFieldsGrid.Columns(320, 160));
  Assert.AreEqual(3, TAtlasIssueFieldsGrid.Columns(559, 160));
end;

procedure TAtlasIssueFieldsGridTests.CellsFillRows;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasIssueFieldsGrid.Rects(330, 2, 10, TArray<Integer>.Create(20, 30, 25));
  Assert.AreEqual(Integer(3), Integer(Length(mRects)));
  Assert.AreEqual('0,0,160,30', RectText(mRects[0]), 'so hoch wie der Nachbar');
  Assert.AreEqual('170,0,330,30', RectText(mRects[1]));
  Assert.AreEqual('0,40,160,65', RectText(mRects[2]), 'nächste Zeile');
  Assert.AreEqual(65, TAtlasIssueFieldsGrid.Height(mRects));
  Assert.AreEqual(0, TAtlasIssueFieldsGrid.Height(nil));
end;

{ TAtlasIssueFieldsBarTests }

procedure TAtlasIssueFieldsBarTests.Setup;
var
  mEvents: TAtlasIssueFieldsEvents;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := TStringList.Create;
  FChanges := 0;
  FHost := TForm.CreateNew(nil);
  FBar := TAtlasIssueFieldsBar.Create(FHost);
  FBar.Width := cBarWidth;
  FBar.Parent := FHost;
  // Ohne Fenster meldet die VCL keine neue Größe.
  FBar.HandleNeeded;
  FBar.OnChanged := BarChanged;
  FView := FBar;
  mEvents := Default(TAtlasIssueFieldsEvents);
  mEvents.Open :=
    procedure(AField: string)
    begin
      FLog.Add('öffnen ' + AField);
    end;
  mEvents.Search :=
    procedure(AText: string)
    begin
      FLog.Add('suchen ' + AText);
    end;
  mEvents.Check :=
    function(AField, AText: string): string
    begin
      Result := 'So nicht: ' + AText;
    end;
  mEvents.Answer :=
    procedure(AAnswer: TAtlasIssueFieldAnswer)
    begin
      FLog.Add(AAnswer.FieldId + ' = ' + string.Join(',', AAnswer.Ids));
    end;
  FView.Events := mEvents;
end;

procedure TAtlasIssueFieldsBarTests.TearDown;
begin
  FView := nil;
  FHost.Free;
  FLog.Free;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFieldsBarTests.BarChanged(Sender: TObject);
begin
  Inc(FChanges);
end;

function TAtlasIssueFieldsBarTests.Taken: string;
begin
  Result := TakeLog(FLog);
end;

procedure TAtlasIssueFieldsBarTests.Press(AIndex: Integer; AKey: Word);
var
  mKey: Word;
begin
  mKey := AKey;
  TWinControlAccess(FBar.Cells[AIndex]).KeyDown(mKey, []);
end;

procedure TAtlasIssueFieldsBarTests.ClickCell(AIndex: Integer);
var
  mCell: TWinControlAccess;
begin
  mCell := TWinControlAccess(FBar.Cells[AIndex]);
  mCell.MouseDown(TMouseButton.mbLeft, [ssLeft], 1, 1);
  mCell.Click;
end;

function TAtlasIssueFieldsBarTests.MarkColor(AIndex: Integer): TColor;
const
  cWidth = 200;
  // So hoch wie der Kreis; der Punkt liegt über den Initialen und über der Schrift.
  cHeight = 16;
  cTop = 1;
var
  mBitmap: Vcl.Graphics.TBitmap;
begin
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.PixelFormat := pf32bit;
    mBitmap.SetSize(cWidth, cHeight);
    mBitmap.Canvas.Brush.Color := clWhite;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, cWidth, cHeight));
    FBar.Cells[AIndex].PaintValue(mBitmap.Canvas, TRect.Create(0, 0, cWidth, cHeight));
    Result := ColorToRGB(mBitmap.Canvas.Pixels[cHeight div 2, cTop]);
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasIssueFieldsBarTests.PressInPopup(AKey: Word);
var
  mKey: Word;
begin
  mKey := AKey;
  TWinControlAccess(FBar.Popup.Parts.List).KeyDown(mKey, []);
end;

procedure TAtlasIssueFieldsBarTests.Deliver;
begin
  FBar.Perform(cWM_ATLAS_ISSUE_FIELD_CLOSED, 0, 0);
end;

procedure TAtlasIssueFieldsBarTests.HintKeepsTextBehindABar;
var
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mRows := SampleRows;
  mRows[0].Hint := 'Kunde A | Kunde B';
  FView.ShowRows(mRows);
  Assert.AreEqual('Kunde A ¦ Kunde B', FBar.Cells[0].Hint);
end;

procedure TAtlasIssueFieldsBarTests.ShowsNameValueAndHint;
begin
  FView.ShowRows(SampleRows);
  Assert.AreEqual(Integer(3), Integer(Length(FBar.Cells)));
  Assert.AreEqual('Priorität: Hoch', FBar.Cells[0].Caption, 'für Vorleseprogramme');
  Assert.AreEqual('Hoch', FBar.Cells[0].Hint);
  Assert.IsTrue(FBar.Cells[0].ShowHint);
  Assert.AreEqual('Nur lesen: Summe der Zeiten.', FBar.Cells[2].Hint, 'Grund der Sperre');
  Assert.IsTrue(FBar.Cells[2].TabStop, 'auch Gesperrtes ist mit Tab zu erreichen');
end;

procedure TAtlasIssueFieldsBarTests.LockedAndBusyDoNotOpen;
var
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  mRows := SampleRows;
  mRows[1].Busy := True;
  FView.ShowRows(mRows);
  Assert.IsTrue(FBar.Cells[0].Openable);
  Assert.AreEqual(Integer(crHandPoint), Integer(FBar.Cells[0].Cursor));
  ClickCell(1);
  Press(1, VK_RETURN);
  ClickCell(2);
  Press(2, VK_SPACE);
  Assert.AreEqual('', Taken);
  Assert.AreEqual(Integer(crDefault), Integer(FBar.Cells[2].Cursor));
  Assert.AreEqual('Wird gespeichert …', FBar.Cells[1].Hint);
end;

procedure TAtlasIssueFieldsBarTests.MouseAndKeysOpen;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  Press(1, VK_RETURN);
  Press(0, VK_SPACE);
  Press(0, VK_F2);
  Assert.AreEqual('öffnen p | öffnen v | öffnen p', Taken);
  FView.Events := Default(TAtlasIssueFieldsEvents);
  ClickCell(0);
  Assert.AreEqual('', Taken, 'ohne Steuerung geschieht nichts');
end;

procedure TAtlasIssueFieldsBarTests.ProblemMakesCellHigher;
var
  mRows: TArray<TAtlasIssueFieldRow>;
  mHeight, mBar: Integer;
begin
  mRows := SampleRows;
  FView.ShowRows(mRows);
  mHeight := FBar.Cells[1].Height;
  mBar := FBar.Height;
  mRows[1].Problem := 'Der Tracker hat den Wert abgelehnt: Die Version ist schon archiviert.';
  FView.ShowRows(mRows);
  Assert.IsTrue(FBar.Cells[1].Height > mHeight);
  Assert.AreEqual(mHeight, FBar.Cells[0].Height, 'einspaltig ohne Nachbarn');
  Assert.AreEqual(mBar + FBar.Cells[1].Height - mHeight, FBar.Height, 'die Leiste wächst mit');
end;

procedure TAtlasIssueFieldsBarTests.RowsReuseCells;
var
  mFirst, mThird: TAtlasIssueFieldCell;
begin
  FView.ShowRows(SampleRows);
  mFirst := FBar.Cells[0];
  mThird := FBar.Cells[2];
  FView.ShowRows([Row('x', 'Sprint', '14')]);
  Assert.AreEqual(Integer(1), Integer(Length(FBar.Cells)));
  Assert.AreSame(mFirst, FBar.Cells[0]);
  Assert.AreEqual('Sprint: 14', FBar.Cells[0].Caption);
  Assert.IsFalse(mThird.Visible, 'überzählige sind verborgen');
  FView.ShowRows(SampleRows);
  Assert.AreSame(mThird, FBar.Cells[2]);
  Assert.IsTrue(mThird.Visible);
end;

procedure TAtlasIssueFieldsBarTests.PersonStandsBeforeValue;
var
  mAvatars: IAtlasAvatars;
  mHeight: Integer;
begin
  FView.ShowRows(PeopleRows);
  mHeight := FBar.Cells[0].Height;
  Assert.AreEqual(Integer(clWhite), Integer(MarkColor(0)), 'Bilder aus: kein Kreis');
  mAvatars := TAtlasFakeAvatars.Create;
  TAtlasAvatarPainter.Source := mAvatars;
  try
    FView.ShowRows(PeopleRows);
    Assert.AreEqual(Integer(ColorToRGB(AnnaColor)), Integer(MarkColor(0)), 'Kreis');
    Assert.AreEqual(Integer(clWhite), Integer(MarkColor(1)), 'mehrere Personen');
    Assert.AreEqual('Bearbeiter: Anna Berger', FBar.Cells[0].Caption, 'der Name bleibt Text');
    Assert.AreEqual(mHeight, FBar.Cells[0].Height, 'nicht höher als ohne Kreis');
  finally
    TAtlasAvatarPainter.Source := nil;
  end;
end;

procedure TAtlasIssueFieldsBarTests.ArrivedPictureKeepsCells;
var
  mAvatars: TAtlasFakeAvatars;
  mKeep: IAtlasAvatars;
  mCell: TAtlasIssueFieldCell;
begin
  mAvatars := TAtlasFakeAvatars.Create;
  mKeep := mAvatars;
  TAtlasAvatarPainter.Source := mKeep;
  try
    FView.ShowRows(PeopleRows);
    mCell := FBar.Cells[0];
    Assert.AreEqual(Integer(ColorToRGB(AnnaColor)), Integer(MarkColor(0)), 'noch kein Bild');
    mAvatars.Arrive(cUrl, TNetEncoding.Base64.DecodeStringToBytes(cRedPng));
    Assert.AreSame(mCell, FBar.Cells[0]);
    Assert.AreEqual(1, FChanges, 'nur gezeichnet, nicht neu gefüllt');
    Assert.AreEqual(Integer(clRed), Integer(MarkColor(0)), 'Bild');
  finally
    TAtlasAvatarPainter.Source := nil;
  end;
end;

procedure TAtlasIssueFieldsBarTests.NoteReplacesRows;
begin
  Assert.IsFalse(FBar.HasContent);
  FView.ShowNote('Felder werden geladen …');
  Assert.IsTrue(FBar.HasContent);
  Assert.AreEqual('Felder werden geladen …', FBar.Note.Caption);
  Assert.IsTrue(FBar.Note.Visible);
  FView.ShowRows(SampleRows);
  Assert.IsFalse(FBar.Note.Visible, 'Zeilen ersetzen den Hinweis');
  FView.ShowNote('Der Tracker antwortet nicht.');
  Assert.AreEqual(Integer(0), Integer(Length(FBar.Cells)));
  FView.ShowNote('');
  Assert.IsFalse(FBar.HasContent);
  Assert.IsFalse(FBar.Note.Visible);
  Assert.AreEqual(4, FChanges);
end;

procedure TAtlasIssueFieldsBarTests.ColumnsFollowBarWidth;
begin
  FView.ShowRows(SampleRows);
  Assert.IsTrue(FBar.Cells[1].Top > FBar.Cells[0].Top, 'schmal: untereinander');
  Assert.AreEqual(cBarWidth, FBar.Cells[0].Width);
  FBar.Width := 2 * cBarWidth;
  Assert.AreEqual(FBar.Cells[0].Top, FBar.Cells[1].Top, 'breit: nebeneinander');
  Assert.AreEqual(FBar.Cells[0].Top, FBar.Cells[2].Top);
  Assert.IsTrue(FBar.Cells[2].Left > FBar.Cells[1].Left);
end;

procedure TAtlasIssueFieldsBarTests.HeightFollowsContent;
var
  mHigh: Integer;
begin
  FView.ShowRows(SampleRows);
  mHigh := FBar.Height;
  Assert.AreEqual(FBar.Cells[2].Top + FBar.Cells[2].Height, mHigh);
  FBar.Width := 2 * cBarWidth;
  Assert.IsTrue(FBar.Height < mHigh, 'eine Zeile statt drei');
end;

procedure TAtlasIssueFieldsBarTests.PromptOpensAndRefreshes;
var
  mPrompt: TAtlasIssueFieldPrompt;
  mPopup: TAtlasIssueFieldPopup;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  mPrompt := Prompt('p', TAtlasIssueFieldEditor.Single);
  mPrompt.Items := nil;
  mPrompt.Loading := True;
  FView.ShowPrompt(mPrompt);
  mPopup := FBar.Popup;
  Assert.IsNotNull(mPopup);
  Assert.AreEqual('p', mPopup.FieldId);
  Assert.IsTrue(FBar.Cells[0].Opened, 'Feld bleibt hervorgehoben');
  Assert.IsFalse(FBar.Cells[1].Opened);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  Assert.AreSame(mPopup, FBar.Popup, 'dasselbe Fenster');
  Assert.AreEqual(Integer(2), FBar.Popup.Parts.List.Items.Count);
end;

procedure TAtlasIssueFieldsBarTests.AnswerComesAfterMessage;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  Taken;
  PressInPopup(VK_DOWN);
  FBar.Popup.Parts.List.ItemIndex := 1;
  PressInPopup(VK_RETURN);
  Assert.IsNull(FBar.Popup);
  Assert.IsFalse(FBar.Cells[0].Opened);
  Assert.AreEqual('', Taken, 'noch in der Taste des Auswahlfensters');
  Deliver;
  Assert.AreEqual('p = b', Taken);
  Deliver;
  Assert.AreEqual('', Taken, 'nur einmal');
end;

procedure TAtlasIssueFieldsBarTests.LatePromptOpensNothing;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  PressInPopup(VK_ESCAPE);
  Deliver;
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  Assert.IsNull(FBar.Popup, 'schon geschlossen');
  ClickCell(1);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  Assert.IsNull(FBar.Popup, 'inzwischen ein anderes Feld');
  FView.ShowPrompt(Prompt('v', TAtlasIssueFieldEditor.Single));
  Assert.IsNotNull(FBar.Popup);
  Assert.AreEqual('v', FBar.Popup.FieldId);
end;

procedure TAtlasIssueFieldsBarTests.ClickOnOpenCellClosesOnly;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  Taken;
  // So kommt der Klick an: Das Auswahlfenster verliert den Fokus, dann erst die Maustaste, dann die Nachricht.
  FBar.Popup.OnDeactivate(FBar.Popup);
  ClickCell(0);
  Deliver;
  Assert.IsNull(FBar.Popup);
  Assert.AreEqual('', Taken);
  ClickCell(0);
  Assert.AreEqual('öffnen p', Taken, 'der nächste Klick öffnet wieder');
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  FBar.Popup.OnDeactivate(FBar.Popup);
  ClickCell(1);
  Assert.AreEqual('öffnen v', Taken, 'ein anderes Feld öffnet sofort');
end;

procedure TAtlasIssueFieldsBarTests.TypedTextComesFirst;
var
  mPopup: TAtlasIssueFieldPopup;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Line));
  Taken;
  mPopup := FBar.Popup;
  mPopup.Parts.Input.Text := 'halb fertig';
  mPopup.OnDeactivate(mPopup);
  ClickCell(1);
  Assert.AreEqual('', Taken);
  Assert.AreSame(mPopup, FBar.Popup);
  Assert.AreEqual('halb fertig', FBar.Popup.Parts.Input.Text);
end;

procedure TAtlasIssueFieldsBarTests.ClosePromptDropsAnswer;
begin
  FView.ShowRows(SampleRows);
  FView.ClosePrompt;
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Multi));
  Taken;
  PressInPopup(VK_SPACE);
  FView.ClosePrompt;
  Assert.IsNull(FBar.Popup);
  Deliver;
  Assert.AreEqual('', Taken, 'offen');
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Multi));
  Taken;
  PressInPopup(VK_SPACE);
  PressInPopup(VK_RETURN);
  FView.ClosePrompt;
  Deliver;
  Assert.AreEqual('', Taken, 'noch nicht zugestellt');
end;

procedure TAtlasIssueFieldsBarTests.RowsKeepPromptNoteClosesIt;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Single));
  FView.ShowRows(SampleRows);
  Assert.IsNotNull(FBar.Popup);
  Assert.IsTrue(FBar.Cells[0].Opened);
  FView.ShowNote('Felder werden geladen …');
  Assert.IsNull(FBar.Popup, 'ohne Feld keine Auswahl');
end;

procedure TAtlasIssueFieldsBarTests.SearchAndCheckReachTheEvents;
var
  mPrompt: TAtlasIssueFieldPrompt;
  mKey: Word;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  Taken;
  mPrompt := Prompt('p', TAtlasIssueFieldEditor.Single);
  mPrompt.SearchHint := 'Suchen';
  mPrompt.Remote := True;
  FView.ShowPrompt(mPrompt);
  FBar.Popup.Parts.Search.Text := 'be';
  FBar.Popup.Parts.Timer.OnTimer(FBar.Popup.Parts.Timer);
  Assert.AreEqual('suchen be', Taken);
  FView.ClosePrompt;
  ClickCell(1);
  FView.ShowPrompt(Prompt('v', TAtlasIssueFieldEditor.Line));
  FBar.Popup.Parts.Input.Text := '3x';
  mKey := VK_RETURN;
  TWinControlAccess(FBar.Popup.Parts.Input).KeyDown(mKey, []);
  Assert.AreEqual('So nicht: 3x', FBar.Popup.Parts.Note.Caption);
end;

procedure TAtlasIssueFieldsBarTests.DestroyWithOpenPrompt;
begin
  FView.ShowRows(SampleRows);
  ClickCell(0);
  FView.ShowPrompt(Prompt('p', TAtlasIssueFieldEditor.Multi));
  Taken;
  PressInPopup(VK_SPACE);
  FView := nil;
  FreeAndNil(FBar);
  Assert.AreEqual('', Taken, 'mit dem Fenster verfällt die Auswahl');
end;

procedure TAtlasIssueFieldsBarTests.EnglishTexts;
var
  mRows: TArray<TAtlasIssueFieldRow>;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  mRows := SampleRows;
  mRows[0].Busy := True;
  FView.ShowRows(mRows);
  Assert.AreEqual('Saving …', FBar.Cells[0].Hint);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsGridTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsBarTests);

end.

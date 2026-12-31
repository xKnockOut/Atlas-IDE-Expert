unit Atlas.IDE.Tracker.Issues.Hosting.BoardFrame.Tests;

// Tests des Fensters „Atlas-Board“ (#1272) ohne IDE: Farben aus "#rrggbb",
// Filter „Nur meine“ im Frame, sofortiges Verschieben mit Rücksprung,
// Beschriftung der Spalten, der Dialog „Verschieben“ und der Tooltip mit dem
// Zuständigen (#2455); Sperren der Karten ohne Recht im Tracker (#2437); Lage,
// Höhe und Sichtbarkeit des Abschnitts „Versionen“. Die Anordnung prüft
// Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.Tests, das Zeichnen
// Atlas.IDE.Tracker.Issues.Hosting.BoardPainter.Tests.

interface

uses
  System.Types,
  System.Classes,
  Vcl.Forms,
  Vcl.Menus,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.IDE.Tracker.Issues.Hosting.BoardFrame,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.Tests.TrackerVersions;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardFrameTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WebColors;
    [Test]
    procedure FrameFiltersOnlyMine;
    [Test]
    procedure MoveAndRevert;
    [Test]
    procedure ColumnCaptions;
    [Test]
    procedure NoticeHidesBoard;
    [Test]
    procedure MoveDialogTexts;
    /// <summary>Tooltip der Zeichenfläche (#2455): Name über dem Kreis des Zuständigen, sonst keiner
    /// bzw. der Grund der Sperre (#2437), auch mit ausgeschalteten Bildern.</summary>
    [Test]
    procedure HintOverPerson;
    /// <summary>#2436: Wer den Kommentar sieht, steht zwischen Kommentar und „Nicht mehr fragen“.</summary>
    [Test]
    procedure MoveDialogOffersAudience;
    /// <summary>Die Knöpfe stehen unter allen Zeilen, mit und ohne Klappliste.</summary>
    [Test]
    procedure MoveDialogButtonsAreLast;
    /// <summary>Ohne „Kommentieren“ (#2437) lässt sich der Kommentar nicht schreiben, der Grund steht als Hinweis
    /// daran, die Sichtbarkeit fehlt; verschieben geht weiter.</summary>
    [Test]
    procedure MoveDialogLocksComment;
  end;

  /// <summary>Karten ohne Recht im Tracker (#2437): kein Ziehen, Tooltip, Statuszeile und Kontextmenü mit Grund; ohne
  /// Sperre wie bisher.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardFrameLockTests = class
  strict private const
    /// <summary>Grund für Ziehen und Zuweisen.</summary>
    cChange = 'Kein Recht „Issue bearbeiten“ in ATL';
    /// <summary>Grund für „Prüfen …“.</summary>
    cReview = 'Prüfen gesperrt';
    /// <summary>Grund für „Beginnen“.</summary>
    cStart = 'Beginnen & Nachführen gesperrt';
    /// <summary>Statuszeile vor dem Versuch.</summary>
    cStatus = 'Stand vom 28.10.';
  strict private
    /// <summary>Formular des Frames: Ziehen braucht ein Fenster.</summary>
    FForm: TForm;
    /// <summary>Prüfling; gehört FForm.</summary>
    FFrame: TAtlasBoardFrame;
    /// <summary>Was die Steuerung erfuhr: „Ereignis Karte“, je mit Semikolon.</summary>
    FLog: string;
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Karte 0 mit cChange und AStart sperren, die übrigen sind frei.</summary>
    procedure Lock(const AStart: string);
    /// <summary>Mitte der Karte ACard auf der Zeichenfläche.</summary>
    function CardCenter(ACard: Integer): TPoint;
    /// <summary>Karte ACard mit der linken Taste greifen und zur Mitte der Karte ATarget ziehen, ohne loszulassen.
    /// </summary>
    procedure Drag(ACard, ATarget: Integer);
    /// <summary>Über der Karte ACard loslassen.</summary>
    procedure Drop(ACard: Integer);
    /// <summary>Hinweis der Zeichenfläche an APoint; '' = keiner.</summary>
    function HintAt(const APoint: TPoint): string;
  public
    /// <summary>Board aus SampleBoard mit der Statuszeile cStatus, breit angeordnet, Ziehen erlaubt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Fenster frei, Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Sperre wandert die Karte wie bisher, ein Klick öffnet sie.</summary>
    [Test]
    procedure FreeCardMovesAndOpens;
    /// <summary>Gesperrt: kein Ziehen, Mauszeiger und Statuszeile sagen es; das Loslassen öffnet auch nichts.</summary>
    [Test]
    procedure LockedCardStaysAndSaysWhy;
    /// <summary>Der Grund kommt je Griff nur einmal; verlässt die Maus das Board, ist der Versuch vorbei.</summary>
    [Test]
    procedure AttemptEndsWhenMouseLeaves;
    /// <summary>Ohne Loslassen (Meldung über dem Board, Wechsel des Programms) bleibt vom Versuch nichts: Die nächste
    /// Karte wandert wie immer.</summary>
    [Test]
    procedure LostAttemptDoesNotBlockNextDrag;
    /// <summary>Der Versuch gibt die Maus ab: Solange sie gefangen ist, wechselt Windows den Mauszeiger nicht.
    /// </summary>
    [Test]
    procedure AttemptReleasesMouse;
    /// <summary>Ein Klick ohne Ziehen öffnet auch die gesperrte Karte, ohne Hinweis in der Statuszeile.</summary>
    [Test]
    procedure LockedCardStillOpens;
    /// <summary>Nach dem Freigeben lässt sich die Karte ziehen, und der Grund weicht der Statuszeile von vorher.
    /// </summary>
    [Test]
    procedure ReleasedCardMovesAgain;
    /// <summary>GitHub Projects: Ist nur das Ändern des Issues gesperrt, wandert die Karte ohne Tooltip.</summary>
    [Test]
    procedure ProjectCardMoves;
    /// <summary>Gilt der Grund nach neu gelesenen Rechten weiter, bleibt er stehen.</summary>
    [Test]
    procedure ReasonStaysWhileLocked;
    /// <summary>Neuer Text der Steuerung geht vor und bleibt beim Freigeben stehen.</summary>
    [Test]
    procedure ReleaseKeepsNewerStatus;
    /// <summary>Ohne Verbindung bleibt es beim Hinweis „Stand vom …“.</summary>
    [Test]
    procedure OfflineKeepsItsNotice;
    /// <summary>Tooltip nur an der gesperrten Karte, begrenzt auf sie; nach dem Freigeben keiner.</summary>
    [Test]
    procedure TooltipNamesReason;
    /// <summary>Doppelklick beginnt nur ohne Sperre von „Beginnen“.</summary>
    [Test]
    procedure DoubleClickNeedsStart;
    /// <summary>Kontextmenü: gesperrte Einträge grau mit Grund, die übrigen frei; an der nächsten Karte alles frei.
    /// </summary>
    [Test]
    procedure MenuNamesReasons;
    /// <summary>Neuer Stand und Hinweis ohne Board vergessen die Sperren: Die Nummern gelten nicht mehr.</summary>
    [Test]
    procedure NewSnapshotForgetsLocks;
  end;

  /// <summary>Abschnitt „Versionen“ zwischen Statuszeile und Karten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardVersionsTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FFrame: TAtlasBoardFrame;
    FBars: TAtlasBarCustomizer;
    FHidden: string;
    FFake: TFakeTrackerVersions;
    FSource: IAtlasTrackerVersionsSource;
    /// <summary>Frame ohne Fenster; „Leiste anpassen“ merkt sich die Wahl in FHidden.</summary>
    procedure NewFrame;
    /// <summary>Frame ins Formular hängen, dessen Fenster da, aber nicht sichtbar ist.</summary>
    procedure Host;
    /// <summary>Stand AView melden.</summary>
    procedure Show(const AView: TAtlasTrackerVersionsView);
    /// <summary>Eintrag „Versionen“ in „Leiste anpassen“.</summary>
    function MenuItem: TMenuItem;
    /// <summary>Prüft die Reihenfolge von oben: Kopfleiste, Statuszeile (nur bei AStatus zu sehen), Versionen,
    /// Karten.</summary>
    procedure CheckOrder(AStatus: Boolean);
    /// <summary>AValue logische Pixel in Bildschirmpixeln.</summary>
    function Px(AValue: Integer): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Quelle, beim Laden und nach nil bleibt das Board, wie es ist.</summary>
    [Test]
    procedure NoSectionWithoutContent;
    /// <summary>Von oben: Kopfleiste, Statuszeile, Versionen, Karten; auch wenn der Status geht und
    /// wiederkommt.</summary>
    [Test]
    procedure SitsBelowStatus;
    /// <summary>Höchstens 40 % der Fensterhöhe, ein niedriges Fenster zeigt nur den Kopf.</summary>
    [Test]
    procedure HeightFollowsWindow;
    /// <summary>„Leiste anpassen“ blendet den Abschnitt aus und an derselben Stelle wieder ein.</summary>
    [Test]
    procedure CustomizeBar;
    /// <summary>Ausgeblendet bleibt der Abschnitt auch bei neuem Stand weg und lädt nichts.</summary>
    [Test]
    procedure HiddenStaysHidden;
    /// <summary>Die Quelle hört erst vom sichtbaren Fenster, und je Anzeige einmal.</summary>
    [Test]
    procedure AsksWhenVisible;
    /// <summary>Stand schon vor dem Fenster: kein Fehler, mit dem Fenster ist der Abschnitt da.</summary>
    [Test]
    procedure ContentBeforeWindow;
    /// <summary>Farben des Fensters erreichen den Abschnitt.</summary>
    [Test]
    procedure ColorsReachSection;
    /// <summary>Klick auf eine Version geht an die Quelle; das geschlossene Fenster hält sie nicht fest.</summary>
    [Test]
    procedure ReleasesSource;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Style.Palette,
  Atlas.Tests.MenuItems,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.VersionRows,
  Atlas.IDE.Tracker.Issues.Hosting.VersionsPanel,
  Atlas.IDE.Tracker.Issues.Hosting.BoardPainter,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Hosting.MoveDialog,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Contract.Board;

type
  /// <summary>Zugriff auf die geschützten Mausereignisse der Zeichenfläche.</summary>
  TViewAccess = class(TAtlasBoardView);

/// <summary>Regeln des Boards als Interface-Variable (ein Objekt direkt am const-Parameter würde nie frei).</summary>
function Rules: IAtlasBoardRules;
begin
  Result := TAtlasBoardRules.Create;
end;

/// <summary>Tooltip von AView an APoint, wie die VCL ihn erfragt, gültig in AArea; '' = keiner.</summary>
function HintOf(AView: TAtlasBoardView; const APoint: TPoint; out AArea: TRect): string;
var
  mInfo: THintInfo;
begin
  mInfo := Default(THintInfo);
  mInfo.HintControl := AView;
  mInfo.CursorPos := APoint;
  mInfo.CursorRect := AView.BoundsRect;
  Result := '';
  if AView.Perform(CM_HINTSHOW, 0, LPARAM(@mInfo)) = 0 then
  begin
    Result := mInfo.HintStr;
  end;
  AArea := mInfo.CursorRect;
end;

{ TAtlasBoardFrameTests }

procedure TAtlasBoardFrameTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBoardFrameTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasBoardFrameTests.WebColors;
var
  mColor: TColor;
begin
  Assert.IsTrue(TryWebColor('#ff0000', mColor));
  Assert.AreEqual(Integer(clRed), Integer(mColor));
  Assert.IsTrue(TryWebColor(' #0000FF ', mColor));
  Assert.AreEqual(Integer(clBlue), Integer(mColor));
  Assert.IsFalse(TryWebColor('red', mColor));
  Assert.IsFalse(TryWebColor('#12345', mColor));
  Assert.IsFalse(TryWebColor('#gg0000', mColor));
  Assert.AreEqual(Integer(clNone), Integer(mColor));
end;

procedure TAtlasBoardFrameTests.FrameFiltersOnlyMine;
var
  mFrame: TAtlasBoardFrame;
begin
  mFrame := TAtlasBoardFrame.Create(nil);
  mFrame.SetRules(Rules);
  try
    Assert.IsTrue(mFrame.OnlyMine, 'Vorgabe „Nur meine“');
    mFrame.SetSnapshot(SampleBoard, 'Stand vom 28.10.');
    Assert.IsTrue(mFrame.GetHasSnapshot);
    Assert.AreEqual('Stand vom 28.10.', mFrame.Parts.StatusText);
    Assert.AreEqual(2, Integer(Length(mFrame.VisibleCards)), 'ATL-1 und ATL-3');
    mFrame.SetOnlyMine(False);
    Assert.AreEqual(4, Integer(Length(mFrame.VisibleCards)));
    Assert.IsTrue(mFrame.Parts.All.Down);
    mFrame.Parts.Search.Text := 'atl-4';
    Assert.AreEqual(1, Integer(Length(mFrame.VisibleCards)));
    Assert.AreEqual(3, mFrame.VisibleCards[0]);
    mFrame.SetStatus('');
    Assert.AreEqual('', mFrame.Parts.StatusText);
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasBoardFrameTests.MoveAndRevert;
var
  mFrame: TAtlasBoardFrame;
  mOld: string;
begin
  mFrame := TAtlasBoardFrame.Create(nil);
  mFrame.SetRules(Rules);
  try
    mFrame.SetSnapshot(SampleBoard, '');
    mOld := mFrame.MoveCard(0, 1);
    Assert.AreEqual('Open', mOld);
    Assert.AreEqual('In Progress', mFrame.Card(0).State, 'erster Wert der Spalte');
    Assert.AreEqual(1, mFrame.GetSnapshot.CardColumn(0));
    mFrame.RevertMove('ATL-1', mOld);
    Assert.AreEqual(0, mFrame.GetSnapshot.CardColumn(0), 'zurückgesprungen');
    Assert.AreEqual('', mFrame.MoveCard(9, 1), 'unbekannte Karte');
    Assert.AreEqual('', mFrame.MoveCard(0, 7), 'unbekannte Spalte');
    mFrame.RevertMove('ATL-99', 'Done');
    Assert.AreEqual('', mFrame.Card(99).Key);
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasBoardFrameTests.ColumnCaptions;
var
  mFrame: TAtlasBoardFrame;
  mSnapshot: TAtlasBoardSnapshot;
begin
  mFrame := TAtlasBoardFrame.Create(nil);
  mFrame.SetRules(Rules);
  try
    mFrame.SetSnapshot(SampleBoard, '');
    Assert.AreEqual('In Arbeit', mFrame.ColumnCaption(1));
    Assert.AreEqual(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardNoColumn), mFrame.ColumnCaption(-1));
    mSnapshot := TAtlasBoardSnapshot.Empty;
    mSnapshot.Kind := TAtlasBoardKind.Repository;
    mSnapshot.Columns := [TAtlasBoardColumn.Create('open', TArray<string>.Create('open'), '', False),
      TAtlasBoardColumn.Create('closed', TArray<string>.Create('closed'), '', True)];
    mFrame.SetSnapshot(mSnapshot, '');
    Assert.AreEqual(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardColumnOpen), mFrame.ColumnCaption(0));
    Assert.AreEqual(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardColumnClosed), mFrame.ColumnCaption(1));
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasBoardFrameTests.NoticeHidesBoard;
var
  mFrame: TAtlasBoardFrame;
begin
  mFrame := TAtlasBoardFrame.Create(nil);
  mFrame.SetRules(Rules);
  try
    mFrame.SetSnapshot(SampleBoard, '');
    mFrame.ShowNotice('Kein Tracker');
    Assert.IsFalse(mFrame.GetHasSnapshot);
    Assert.IsFalse(mFrame.Parts.View.Visible);
    Assert.AreEqual('Kein Tracker', mFrame.Parts.Empty.Caption);
    Assert.AreEqual(0, Integer(Length(mFrame.VisibleCards)));
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasBoardFrameTests.MoveDialogTexts;
var
  mDialog: TAtlasBoardMoveDialog;
begin
  mDialog := TAtlasBoardMoveDialog.CreateDialog(nil, TAtlasBoardMoveAsk.Create('ATL-123', 'Zur Prüfung'));
  try
    Assert.AreEqual(TAtlasBoardStrings.Fmt(TAtlasBoardTextId.BoardMoveQuestion, ['ATL-123', 'Zur Prüfung']),
      mDialog.QuestionLabel.Caption);
    Assert.IsFalse(mDialog.DontAskCheck.Checked);
    Assert.IsTrue(mDialog.MoveButton.Default);
    Assert.AreEqual('', mDialog.Comment);
    mDialog.CommentMemo.Text := 'Bitte prüfen.' + sLineBreak + sLineBreak;
    Assert.AreEqual('Bitte prüfen.', mDialog.Comment, 'ohne Leerzeilen am Ende');
    Assert.IsNull(mDialog.AudiencePicker, 'keine Auswahl (#2436)');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasBoardFrameTests.MoveDialogOffersAudience;
var
  mDialog: TAtlasBoardMoveDialog;
  mAsk: TAtlasBoardMoveAsk;
  mAudience: IAtlasAudienceChoice;
  mRow: TWinControl;
begin
  mAudience := TAtlasAudienceChoice.Create(FixedDefault('Nur Entwicklung'), nil);
  mAsk := TAtlasBoardMoveAsk.Create('ATL-123', 'Zur Prüfung');
  mAsk.Audience := mAudience;
  mDialog := TAtlasBoardMoveDialog.CreateDialog(nil, mAsk);
  try
    Assert.IsTrue(mDialog.AudiencePicker.Source = mAudience);
    mRow := mDialog.AudiencePicker.Parent;
    Assert.IsTrue(mRow.Top >= mDialog.CommentMemo.Top + mDialog.CommentMemo.Height, 'unter dem Kommentar');
    Assert.IsTrue(mDialog.DontAskCheck.Top >= mRow.Top + mRow.Height, 'über „Nicht mehr fragen“');
    Assert.IsTrue(mDialog.ClientHeight >= mDialog.MoveButton.Parent.Top + mDialog.MoveButton.Parent.Height,
      'der Dialog wächst mit');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasBoardFrameTests.MoveDialogButtonsAreLast;
var
  mAsk: TAtlasBoardMoveAsk;

  procedure CheckRows(const ACase: string);
  var
    mDialog: TAtlasBoardMoveDialog;
    mCheck: TControl;
  begin
    mDialog := TAtlasBoardMoveDialog.CreateDialog(nil, mAsk);
    try
      mCheck := mDialog.DontAskCheck;
      Assert.IsTrue(mCheck.Top >= mDialog.CommentMemo.Top + mDialog.CommentMemo.Height, ACase + ': Kästchen');
      Assert.IsTrue(mDialog.MoveButton.Parent.Top >= mCheck.Top + mCheck.Height, ACase + ': Knöpfe zuletzt');
    finally
      mDialog.Free;
    end;
  end;

begin
  mAsk := TAtlasBoardMoveAsk.Create('ATL-123', 'Zur Prüfung');
  CheckRows('ohne Auswahl');
  mAsk.Audience := TAtlasAudienceChoice.Create(FixedDefault('Nur Entwicklung'), nil);
  CheckRows('mit Auswahl');
end;

procedure TAtlasBoardFrameTests.MoveDialogLocksComment;
const
  cReason = 'Kein Recht „Kommentieren“ in ATL';
var
  mDialog: TAtlasBoardMoveDialog;
  mAsk: TAtlasBoardMoveAsk;
begin
  mAsk := TAtlasBoardMoveAsk.Create('ATL-123', 'Zur Prüfung');
  mAsk.CommentLock := cReason;
  mDialog := TAtlasBoardMoveDialog.CreateDialog(nil, mAsk);
  try
    Assert.IsTrue(mDialog.CommentMemo.ReadOnly);
    Assert.AreEqual(cReason, mDialog.CommentMemo.Hint);
    Assert.IsTrue(mDialog.CommentMemo.ShowHint);
    Assert.StartsWith('🔒 ', mDialog.CommentLabel.Caption);
    Assert.IsTrue(mDialog.ActiveControl = mDialog.MoveButton, 'Fokus nicht im gesperrten Feld');
    Assert.IsTrue(mDialog.MoveButton.Enabled);
  finally
    mDialog.Free;
  end;
  mDialog := TAtlasBoardMoveDialog.CreateDialog(nil, TAtlasBoardMoveAsk.Create('ATL-123', 'Zur Prüfung'));
  try
    Assert.IsFalse(mDialog.CommentMemo.ReadOnly);
    Assert.IsTrue(mDialog.ActiveControl = mDialog.CommentMemo);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasBoardFrameTests.HintOverPerson;
const
  /// <summary>Kleiner als jede Textzeile: Die Mitte liegt sicher im Kreis.</summary>
  cSmallLine = 6;
var
  mAvatars: IAtlasAvatars;
  mBoard: TAtlasBoardSnapshot;
  mFrame: TAtlasBoardFrame;
  mPlace: TAtlasBoardPlace;
  mPerson: TPoint;
  mLocks: TArray<TAtlasBoardCardLock>;
  mArea: TRect;
begin
  mBoard := SampleBoard;
  mBoard.Cards[0].Assignee := 'Marco Bähring';
  mAvatars := TAtlasFakeAvatars.Create;
  TAtlasAvatarPainter.Source := mAvatars;
  mFrame := TAtlasBoardFrame.Create(nil);
  try
    mFrame.SetRules(Rules);
    mFrame.SetSnapshot(mBoard, '');
    Assert.IsTrue(mFrame.Parts.View.Layout.PlaceOf(0, mPlace));
    mPerson := TAtlasBoardPainter.PersonArea(mPlace.Bounds, cSmallLine).CenterPoint;
    Assert.IsTrue(mFrame.Parts.View.ShowHint);
    Assert.AreEqual('Zuständig: Marco Bähring', HintOf(mFrame.Parts.View, mPerson, mArea));
    Assert.AreEqual('', HintOf(mFrame.Parts.View, mPlace.Bounds.TopLeft, mArea), 'über der Kennung');
    mLocks := nil;
    SetLength(mLocks, Length(mBoard.Cards));
    mLocks[0].Move := 'Kein Recht';
    mFrame.SetLocks(mLocks);
    Assert.AreEqual('Zuständig: Marco Bähring', HintOf(mFrame.Parts.View, mPerson, mArea), 'gesperrt, über dem Kreis');
    Assert.AreEqual('Kein Recht', HintOf(mFrame.Parts.View, mPlace.Bounds.TopLeft, mArea), 'gesperrt, daneben');
    Assert.IsFalse(mArea.Contains(mPerson), 'über dem Kreis fragt die VCL neu');
    TAtlasAvatarPainter.Source := nil;
    Assert.AreEqual('Kein Recht', HintOf(mFrame.Parts.View, mPerson, mArea), 'Bilder aus');
  finally
    TAtlasAvatarPainter.Source := nil;
    mFrame.Free;
  end;
end;

{ TAtlasBoardFrameLockTests }

procedure TAtlasBoardFrameLockTests.Setup;
var
  mEvents: TAtlasBoardFrameEvents;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := '';
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 1000, 700);
  FFrame := TAtlasBoardFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.SetBounds(0, 0, 900, 600);
  FFrame.SetRules(Rules);
  FFrame.SetOnlyMine(False);
  mEvents := Default(TAtlasBoardFrameEvents);
  mEvents.Open :=
    procedure(ACard: Integer)
    begin
      FLog := FLog + Format('Open %d;', [ACard]);
    end;
  mEvents.Start :=
    procedure(ACard: Integer)
    begin
      FLog := FLog + Format('Start %d;', [ACard]);
    end;
  mEvents.Move :=
    procedure(ACard, AColumn: Integer)
    begin
      FLog := FLog + Format('Move %d nach %d;', [ACard, AColumn]);
    end;
  FFrame.SetEvents(mEvents);
  FFrame.SetSnapshot(SampleBoard, cStatus);
  FFrame.SetCanDrag(True);
  FFrame.Parts.View.Relayout(900);
end;

procedure TAtlasBoardFrameLockTests.TearDown;
begin
  FreeAndNil(FForm);
  FFrame := nil;
  FLog := '';
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasBoardFrameLockTests.Lock(const AStart: string);
var
  mLocks: TArray<TAtlasBoardCardLock>;
begin
  mLocks := nil;
  SetLength(mLocks, Length(FFrame.GetSnapshot.Cards));
  mLocks[0].Move := cChange;
  mLocks[0].Change := cChange;
  mLocks[0].Review := cReview;
  mLocks[0].Start := AStart;
  FFrame.SetLocks(mLocks);
end;

function TAtlasBoardFrameLockTests.CardCenter(ACard: Integer): TPoint;
var
  mPlace: TAtlasBoardPlace;
begin
  Assert.IsTrue(FFrame.Parts.View.Layout.PlaceOf(ACard, mPlace), 'Karte ist angeordnet');
  Result := mPlace.Bounds.CenterPoint;
end;

procedure TAtlasBoardFrameLockTests.Drag(ACard, ATarget: Integer);
var
  mFrom: TPoint;
  mTo: TPoint;
begin
  mFrom := CardCenter(ACard);
  mTo := CardCenter(ATarget);
  TViewAccess(FFrame.Parts.View).MouseDown(mbLeft, [ssLeft], mFrom.X, mFrom.Y);
  TViewAccess(FFrame.Parts.View).MouseMove([ssLeft], mTo.X, mTo.Y);
end;

procedure TAtlasBoardFrameLockTests.Drop(ACard: Integer);
var
  mPoint: TPoint;
begin
  mPoint := CardCenter(ACard);
  TViewAccess(FFrame.Parts.View).MouseUp(mbLeft, [], mPoint.X, mPoint.Y);
end;

function TAtlasBoardFrameLockTests.HintAt(const APoint: TPoint): string;
var
  mArea: TRect;
begin
  Result := HintOf(FFrame.Parts.View, APoint, mArea);
  if Result <> '' then
  begin
    Assert.AreEqual(FFrame.Parts.View.Layout.CardAt(APoint), FFrame.Parts.View.Layout.CardAt(mArea.TopLeft),
      'Hinweis gilt nur für die Karte');
  end;
end;

procedure TAtlasBoardFrameLockTests.FreeCardMovesAndOpens;
begin
  Drag(0, 2);
  Assert.AreEqual(Integer(crDrag), Integer(FFrame.Parts.View.Cursor));
  Drop(2);
  Assert.AreEqual('Move 0 nach 1;', FLog);
  Assert.AreEqual(Integer(crDefault), Integer(FFrame.Parts.View.Cursor));
  Drag(1, 1);
  Drop(1);
  Assert.AreEqual('Move 0 nach 1;Open 1;', FLog);
  Assert.AreEqual(cStatus, FFrame.Parts.StatusText);
end;

procedure TAtlasBoardFrameLockTests.LockedCardStaysAndSaysWhy;
begin
  Lock('');
  Drag(0, 2);
  Assert.AreEqual(cChange, FFrame.Parts.StatusText);
  Assert.AreEqual(Integer(crNoDrop), Integer(FFrame.Parts.View.Cursor));
  Drop(2);
  Assert.AreEqual(Integer(crDefault), Integer(FFrame.Parts.View.Cursor));
  Drag(0, 2);
  Drop(0);
  Assert.AreEqual('', FLog, 'weder verschoben noch geöffnet');
  Drag(1, 2);
  Drop(2);
  Assert.AreEqual('Move 1 nach 1;', FLog, 'andere Karte ist frei');
end;

procedure TAtlasBoardFrameLockTests.AttemptEndsWhenMouseLeaves;
begin
  Lock('');
  Drag(0, 2);
  FFrame.SetStatus('Aktualisiert');
  TViewAccess(FFrame.Parts.View).MouseMove([ssLeft], 1, 1);
  Assert.AreEqual('Aktualisiert', FFrame.Parts.StatusText, 'nur einmal je Griff');
  FFrame.Parts.View.Perform(CM_MOUSELEAVE, 0, 0);
  Assert.AreEqual(Integer(crDefault), Integer(FFrame.Parts.View.Cursor));
  Drop(0);
  Assert.AreEqual('', FLog, 'die Karte ist vergessen');
  Drag(0, 0);
  Drop(0);
  Assert.AreEqual('Open 0;', FLog, 'der nächste Klick zählt wieder');
end;

procedure TAtlasBoardFrameLockTests.LostAttemptDoesNotBlockNextDrag;
begin
  Lock('');
  Drag(0, 2);
  Drag(1, 2);
  Assert.AreEqual(Integer(crDrag), Integer(FFrame.Parts.View.Cursor));
  Drop(2);
  Assert.AreEqual('Move 1 nach 1;', FLog);
  Drag(0, 2);
  Drag(1, 1);
  Assert.AreEqual(Integer(crDefault), Integer(FFrame.Parts.View.Cursor), 'nur gedrückt');
  Drop(1);
  Assert.AreEqual('Move 1 nach 1;Open 1;', FLog);
end;

procedure TAtlasBoardFrameLockTests.AttemptReleasesMouse;
begin
  // Die VCL fängt die Maus beim Drücken (csCaptureMouse), hier kommt nur das Ereignis.
  Lock('');
  TViewAccess(FFrame.Parts.View).MouseCapture := True;
  Drag(0, 2);
  Assert.IsFalse(TViewAccess(FFrame.Parts.View).MouseCapture, 'gesperrte Karte');
  Drop(2);
  Drag(1, 2);
  Assert.IsTrue(TViewAccess(FFrame.Parts.View).MouseCapture, 'freie Karte');
  Drop(2);
  Assert.IsFalse(TViewAccess(FFrame.Parts.View).MouseCapture, 'losgelassen');
end;

procedure TAtlasBoardFrameLockTests.LockedCardStillOpens;
begin
  Lock(cStart);
  Drag(0, 0);
  Drop(0);
  Assert.AreEqual('Open 0;', FLog);
  Assert.AreEqual(cStatus, FFrame.Parts.StatusText);
end;

procedure TAtlasBoardFrameLockTests.ReleasedCardMovesAgain;
begin
  Lock('');
  Drag(0, 2);
  Drop(2);
  FFrame.SetLocks(nil);
  Assert.AreEqual(cStatus, FFrame.Parts.StatusText, 'der Grund gilt nicht mehr');
  Drag(0, 2);
  Drop(2);
  Assert.AreEqual('Move 0 nach 1;', FLog);
end;

procedure TAtlasBoardFrameLockTests.ProjectCardMoves;
var
  mLocks: TArray<TAtlasBoardCardLock>;
begin
  Lock(cStart);
  mLocks := nil;
  SetLength(mLocks, Length(FFrame.GetSnapshot.Cards));
  mLocks[0].Change := cChange;
  FFrame.SetLocks(mLocks);
  Assert.AreEqual('', HintAt(CardCenter(0)));
  Drag(0, 2);
  Drop(2);
  Assert.AreEqual('Move 0 nach 1;', FLog);
  Assert.AreEqual(cStatus, FFrame.Parts.StatusText);
end;

procedure TAtlasBoardFrameLockTests.ReasonStaysWhileLocked;
begin
  Lock(cStart);
  Drag(0, 2);
  Drop(2);
  Lock(cStart);
  Assert.AreEqual(cChange, FFrame.Parts.StatusText);
  FFrame.Parts.View.Events.Start(0);
  Lock(cStart);
  Assert.AreEqual(cStart, FFrame.Parts.StatusText);
  Lock('');
  Assert.AreEqual(cStatus, FFrame.Parts.StatusText, '„Beginnen“ ist frei');
end;

procedure TAtlasBoardFrameLockTests.ReleaseKeepsNewerStatus;
begin
  Lock('');
  Drag(0, 2);
  Drop(2);
  FFrame.SetStatus('Verschieben …');
  FFrame.SetLocks(nil);
  Assert.AreEqual('Verschieben …', FFrame.Parts.StatusText);
end;

procedure TAtlasBoardFrameLockTests.OfflineKeepsItsNotice;
begin
  Lock('');
  FFrame.SetCanDrag(False);
  Drag(0, 2);
  Drop(2);
  Assert.AreEqual(cStatus, FFrame.Parts.StatusText);
  Assert.AreEqual('', FLog);
end;

procedure TAtlasBoardFrameLockTests.TooltipNamesReason;
begin
  Assert.IsTrue(FFrame.Parts.View.ShowHint, 'sonst fragt die VCL nicht nach einem Hinweis');
  Assert.AreEqual('', HintAt(CardCenter(0)), 'ohne Sperre');
  Lock('');
  Assert.AreEqual(cChange, HintAt(CardCenter(0)));
  Assert.AreEqual('', HintAt(CardCenter(1)), 'freie Karte');
  Assert.AreEqual('', HintAt(Point(0, 0)), 'neben den Karten');
  FFrame.SetLocks(nil);
  Assert.AreEqual('', HintAt(CardCenter(0)), 'wieder frei');
end;

procedure TAtlasBoardFrameLockTests.DoubleClickNeedsStart;
begin
  Lock('');
  FFrame.Parts.View.Events.Start(0);
  Assert.AreEqual('Start 0;', FLog, 'lokal und frei, obwohl die Karte nicht zu ändern ist');
  Lock(cStart);
  FFrame.Parts.View.Events.Start(0);
  Assert.AreEqual('Start 0;', FLog);
  Assert.AreEqual(cStart, FFrame.Parts.StatusText);
  FFrame.SetLocks(nil);
  FFrame.Parts.View.Events.Start(0);
  Assert.AreEqual('Start 0;Start 0;', FLog);
end;

procedure TAtlasBoardFrameLockTests.MenuNamesReasons;
const
  // Reihenfolge der Einträge.
  cStartItem = 0;
  cReviewItem = 1;
  cPreviewItem = 2;
  cAssignItem = 5;
var
  mMenu: TAtlasBoardCardMenu;
  mItems: TMenuItem;
begin
  mMenu := TAtlasBoardCardMenu.Create(FFrame);
  try
    mItems := mMenu.Menu.Items;
    Lock(cStart);
    mMenu.Prepare(0);
    Assert.AreEqual('🔒 Beginnen – Beginnen && Nachführen gesperrt', mItems[cStartItem].Caption);
    Assert.IsFalse(mItems[cStartItem].Enabled);
    Assert.AreEqual('🔒 Prüfen … – ' + cReview, mItems[cReviewItem].Caption);
    Assert.IsFalse(mItems[cReviewItem].Enabled);
    Assert.AreEqual('🔒 ' + TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuAssign) + ' – ' + cChange,
      mItems[cAssignItem].Caption);
    Assert.IsFalse(mItems[cAssignItem].Enabled);
    Assert.AreEqual(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuPreview), mItems[cPreviewItem].Caption);
    Assert.IsTrue(mItems[cPreviewItem].Enabled);
    mMenu.Prepare(1);
    Assert.AreEqual('Beginnen', mItems[cStartItem].Caption, 'freie Karte');
    Assert.IsTrue(mItems[cStartItem].Enabled);
    Assert.AreEqual('Prüfen …', mItems[cReviewItem].Caption);
    Assert.IsTrue(mItems[cReviewItem].Enabled and mItems[cAssignItem].Enabled);
  finally
    mMenu.Free;
  end;
end;

procedure TAtlasBoardFrameLockTests.NewSnapshotForgetsLocks;
begin
  Lock(cStart);
  Assert.AreEqual(cChange, FFrame.Parts.View.LockOf(0).Change);
  Assert.AreEqual('', FFrame.Parts.View.LockOf(-1).Change, 'keine Karte');
  Assert.AreEqual('', FFrame.Parts.View.LockOf(99).Change, 'unbekannte Karte');
  FFrame.SetSnapshot(SampleBoard, cStatus);
  Assert.AreEqual('', FFrame.Parts.View.LockOf(0).Change);
  Lock(cStart);
  FFrame.ShowNotice('Kein Tracker');
  Assert.AreEqual('', FFrame.Parts.View.LockOf(0).Change);
end;

{ TAtlasBoardVersionsTests }

procedure TAtlasBoardVersionsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  TAtlasTrackerVersionsPanel.Fold := TAtlasTrackerVersionsFold.Auto;
  FHidden := '';
  FFake := TFakeTrackerVersions.Create;
  FSource := FFake;
  FHost := TForm.CreateNew(nil);
  FHost.SetBounds(-20000, -20000, FHost.ScaleValue(800), FHost.ScaleValue(900));
  NewFrame;
end;

procedure TAtlasBoardVersionsTests.TearDown;
begin
  // Der Abschnitt meldet sein Erscheinen über die Warteschlange des Hauptthreads; sie hält sonst die Quelle fest.
  CheckSynchronize;
  FreeAndNil(FFrame);
  FreeAndNil(FHost);
  FBars := nil;
  FSource := nil;
  FFake := nil;
  FHidden := '';
  TAtlasTrackerVersionsPanel.Fold := TAtlasTrackerVersionsFold.Auto;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBoardVersionsTests.NewFrame;
var
  mStore: TAtlasBarStore;
  mIndex: Integer;
begin
  FFrame := TAtlasBoardFrame.Create(nil);
  for mIndex := 0 to FFrame.ComponentCount - 1 do
  begin
    if FFrame.Components[mIndex] is TAtlasBarCustomizer then
    begin
      FBars := TAtlasBarCustomizer(FFrame.Components[mIndex]);
    end;
  end;
  mStore.Load :=
    function: string
    begin
      Result := FHidden;
    end;
  mStore.Save :=
    procedure(AText: string)
    begin
      FHidden := AText;
    end;
  FBars.SetStore(mStore);
  FBars.Load;
end;

procedure TAtlasBoardVersionsTests.Host;
begin
  FFrame.Align := alClient;
  FFrame.Parent := FHost;
  FFrame.HandleNeeded;
end;

procedure TAtlasBoardVersionsTests.Show(const AView: TAtlasTrackerVersionsView);
begin
  FFake.Shows := AView;
  FFrame.ShowVersions(FSource);
end;

function TAtlasBoardVersionsTests.MenuItem: TMenuItem;
begin
  Result := TAtlasTestMenus.ItemOf(FBars.BarMenu.Items[0], 'Versionen und Meilensteine');
  Assert.IsNotNull(Result);
end;

function TAtlasBoardVersionsTests.Px(AValue: Integer): Integer;
begin
  Result := FFrame.ScaleValue(AValue);
end;

procedure TAtlasBoardVersionsTests.CheckOrder(AStatus: Boolean);
var
  mParts: TAtlasBoardFrameParts;
begin
  mParts := FFrame.Parts;
  Assert.AreEqual(AStatus, mParts.Status.Visible);
  Assert.IsTrue(mParts.Versions.Visible);
  Assert.IsTrue(mParts.Versions.Top >= mParts.Head.Top + mParts.Head.Height, 'unter der Kopfleiste');
  if AStatus then
  begin
    Assert.IsTrue(mParts.Status.Top >= mParts.Head.Top + mParts.Head.Height, 'Status unter der Kopfleiste');
    Assert.IsTrue(mParts.Versions.Top >= mParts.Status.Top + mParts.Status.Height, 'Versionen unter dem Status');
  end;
  Assert.AreEqual(mParts.Versions.Top + mParts.Versions.Height, mParts.Scroll.Top, 'darunter die Karten');
end;

procedure TAtlasBoardVersionsTests.NoSectionWithoutContent;
var
  mShows: TAtlasTrackerVersionsView;
  mTop: Integer;
begin
  Host;
  mTop := FFrame.Parts.Scroll.Top;
  Assert.IsFalse(FFrame.Parts.Versions.Visible);
  mShows := Default(TAtlasTrackerVersionsView);
  mShows.Status := TAtlasTrackerVersionsStatus.Loading;
  Show(mShows);
  Assert.IsFalse(FFrame.Parts.Versions.Visible);
  Assert.IsFalse(MenuItem.Enabled, 'gibt es gerade nicht');
  Show(TTestVersions.Many(2));
  Assert.IsTrue(FFrame.Parts.Versions.Visible);
  Assert.IsTrue(MenuItem.Enabled);
  FFrame.ShowVersions(nil);
  Assert.IsFalse(FFrame.Parts.Versions.Visible);
  Assert.AreEqual(mTop, FFrame.Parts.Scroll.Top);
end;

procedure TAtlasBoardVersionsTests.SitsBelowStatus;
begin
  Host;
  // Erst sichtbar bricht die Kopfleiste um.
  FHost.Show;
  FFrame.SetStatus('Stand vom 28.10.');
  Show(TTestVersions.Many(2));
  CheckOrder(True);
  FFrame.SetStatus('');
  CheckOrder(False);
  // Schmal steht die Kopfleiste in mehreren Zeilen und der Status tiefer als später die Versionen.
  FHost.ClientWidth := Px(250);
  FFrame.SetStatus('Lädt …');
  CheckOrder(True);
  FFrame.SetStatus('');
  FHost.ClientWidth := Px(800);
  FFrame.SetStatus('Lädt …');
  CheckOrder(True);
  Show(TTestVersions.Many(3));
  CheckOrder(True);
  Assert.AreEqual(Px(22) + 3 * Px(26) + Px(24), FFrame.Parts.Versions.Height);
end;

procedure TAtlasBoardVersionsTests.HeightFollowsWindow;
begin
  Host;
  Show(TTestVersions.Many(8));
  Assert.AreEqual(Px(22) + 4 * Px(26) + Px(24), FFrame.Parts.Versions.Height, 'vier Zeilen');
  FHost.ClientHeight := Px(300);
  Assert.AreEqual(Px(300) * 40 div 100, FFrame.Parts.Versions.Height);
  CheckOrder(False);
  FHost.ClientHeight := Px(259);
  Assert.AreEqual(Px(22), FFrame.Parts.Versions.Height, 'nur der Kopf');
  CheckOrder(False);
  FHost.ClientHeight := Px(800);
  FHost.ClientWidth := Px(300);
  Assert.AreEqual(Px(22) + 4 * Px(42) + FFrame.Parts.Versions.Commands.Height, FFrame.Parts.Versions.Height,
    'schmal zweizeilig');
  CheckOrder(False);
end;

procedure TAtlasBoardVersionsTests.CustomizeBar;
begin
  Host;
  FFrame.SetStatus('Stand vom 28.10.');
  Show(TTestVersions.Many(2));
  Assert.IsTrue(MenuItem.Checked);
  MenuItem.Click;
  Assert.IsFalse(FFrame.Parts.Versions.Visible);
  Assert.AreEqual('versions', FHidden);
  MenuItem.Click;
  Assert.AreEqual('', FHidden);
  CheckOrder(True);
end;

procedure TAtlasBoardVersionsTests.HiddenStaysHidden;
begin
  FHidden := 'versions';
  FBars.Load;
  Host;
  FHost.Show;
  Show(TTestVersions.Many(2));
  Assert.IsFalse(FFrame.Parts.Versions.Visible);
  Assert.AreEqual('', FFake.TakeCalls);
  MenuItem.Click;
  Assert.IsTrue(FFrame.Parts.Versions.Visible);
  Assert.AreEqual('shown', FFake.TakeCalls, 'wieder eingeblendet');
end;

procedure TAtlasBoardVersionsTests.AsksWhenVisible;
begin
  Host;
  Show(Default(TAtlasTrackerVersionsView));
  Assert.AreEqual('', FFake.TakeCalls, 'die IDE legt das Fenster auch versteckt an');
  FHost.Show;
  Assert.AreEqual('shown', FFake.TakeCalls);
  Show(TTestVersions.Many(2));
  Assert.AreEqual('', FFake.TakeCalls);
  Assert.IsTrue(FFrame.Parts.Versions.Showing);
  FFrame.Visible := False;
  FFrame.Visible := True;
  Assert.AreEqual('shown', FFake.TakeCalls, 'nach dem Verstecken wieder');
end;

procedure TAtlasBoardVersionsTests.ContentBeforeWindow;
begin
  Show(TTestVersions.Many(2));
  Assert.IsFalse(FFrame.HandleAllocated);
  Assert.IsFalse(FFrame.Parts.Versions.Visible);
  FFrame.Align := alClient;
  FFrame.Parent := FHost;
  FHost.Show;
  CheckOrder(False);
  Assert.IsTrue(FFrame.Parts.Versions.Showing);
  Assert.AreEqual(Px(22) + 2 * Px(26) + Px(24), FFrame.Parts.Versions.Height);
end;

procedure TAtlasBoardVersionsTests.ColorsReachSection;
begin
  FFrame.ApplyColors(TAtlasColors.Dark);
  Assert.AreEqual(Integer(TColor(TAtlasColors.Dark.Text)), Integer(FFrame.Parts.Versions.Head.Font.Color));
  Assert.AreEqual(Integer(TColor(TAtlasColors.Dark.Surface)), Integer(FFrame.Parts.Versions.Scroll.Color));
end;

procedure TAtlasBoardVersionsTests.ReleasesSource;
var
  mRows: TAtlasTrackerVersionRowsView;
begin
  Host;
  FHost.Show;
  Show(TTestVersions.Many(2));
  FFake.TakeCalls;
  mRows := FFrame.Parts.Versions.Rows;
  mRows.ClickAt(mRows.HitTest(Px(20), Px(10), mRows.Width));
  Assert.AreEqual('open id-v1', FFake.TakeCalls);
  FreeAndNil(FFrame);
  Assert.AreEqual(1, Integer(FFake.RefCount), 'nur der Test hält die Quelle');
end;

end.

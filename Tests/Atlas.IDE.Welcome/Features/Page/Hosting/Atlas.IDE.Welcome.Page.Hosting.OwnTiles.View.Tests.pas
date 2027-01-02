/// <summary>Tests der Ansichten eigener Kacheln: Inhalt je Zustand, Klicks, Umbruch, Einhängen.</summary>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.View.Tests;

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.View,
  Atlas.IDE.Welcome.Page.OwnTiles.TestSupport;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileViewTests = class
  private
    FHost: TForm;
    FView: TAtlasOwnTileView;
    FFake: TFakeOwnTile;
    FSource: IAtlasOwnTileSource;
    FHeights: Integer;
    /// <summary>Was Press von der Taste übrig ließ; 0 = verbraucht.</summary>
    FLeft: Word;
    /// <summary>Die Kachel AWidth breit zeigen.</summary>
    procedure Show(AWidth: Integer);
    /// <summary>Taste AKey mit AShift an die Fläche der Kachel.</summary>
    procedure Press(AKey: Word; AShift: TShiftState);
    /// <summary>Beschriftungen der Knöpfe; gesperrte in Klammern.</summary>
    function Captions: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure QueryShowsRowsAndNote;
    [Test]
    procedure ClickOnARowOpensItsPreview;
    /// <summary>#4347: Pfeiltasten wählen einen Treffer, Enter und Leertaste öffnen ihn.</summary>
    [Test]
    procedure KeysChooseAndOpenRows;
    /// <summary>#4347: Kästchen und Links einer Notiz in Lesereihenfolge.</summary>
    [Test]
    procedure KeysReachTasksAndLinksOfANote;
    [Test]
    procedure FailureOffersRetryAndEdit;
    [Test]
    procedure OldHitsStayUnderAnError;
    [Test]
    procedure LinksDisableUnknownCommands;
    [Test]
    procedure ButtonsWrapAndReportTheHeight;
    [Test]
    procedure NumbersNeedAProject;
    /// <summary>Auf der Willkommensseite der IDE nennt der Titel das Projekt nicht: Dann steht es über den Zahlen.
    /// </summary>
    [Test]
    procedure NumbersNameTheProjectOnlyWithoutATitle;
    [Test]
    procedure UnknownNumberTellsWhy;
    [Test]
    procedure NoteFollowsTasksAndLinks;
    /// <summary>Ein Link „issue:312“ (#1123) nennt im Hinweis die Seite des Issues im Tracker.</summary>
    [Test]
    procedure NoteLinksIssues;
    [Test]
    procedure OtherKindReplacesTheContent;
    [Test]
    procedure SourceKnowsWhetherTheViewIsPlaced;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  Vcl.StdCtrls,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Box,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Note,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Numbers,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Panel,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Query,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Zugriff auf Klick und Hinweis.</summary>
  TPanelAccess = class(TAtlasOwnTilePanel);
  /// <summary>Zugriff auf die Tasten der Fläche.</summary>
  TBoxAccess = class(TAtlasOwnTileBox);
  /// <summary>Zugriff auf den Klick auf ein Ziel.</summary>
  TNoteAccess = class(TAtlasOwnTileNotePanel);

{ TAtlasOwnTileViewTests }

procedure TAtlasOwnTileViewTests.Setup;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  FFake := TFakeOwnTile.Create;
  FSource := FFake;
  FHost := TForm.CreateNew(nil);
  FHeights := 0;
end;

procedure TAtlasOwnTileViewTests.TearDown;
begin
  FView := nil;
  FreeAndNil(FHost);
  FSource := nil;
  FFake := nil;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasOwnTileViewTests.Show(AWidth: Integer);
begin
  FView := TAtlasOwnTileView.Create(FHost, TAtlasWelcomeRuleProviders.All.Work);
  FView.Parent := FHost;
  FView.SetBounds(0, 0, AWidth, 200);
  FHost.Show;
  FView.Connect(FSource,
    procedure
    begin
      Inc(FHeights);
    end);
end;

function TAtlasOwnTileViewTests.Captions: string;
var
  mButton: TButton;
begin
  Result := '';
  for mButton in FView.Panel.Buttons do
  begin
    if mButton.Enabled then
    begin
      Result := Result + mButton.Caption + ' ';
    end
    else
    begin
      Result := Result + '(' + mButton.Caption + ') ';
    end;
  end;
  Result := Result.Trim;
end;

procedure TAtlasOwnTileViewTests.QueryShowsRowsAndNote;
begin
  FFake.SetHits(TAtlasOwnTilePhase.Ready, 3, 12);
  Show(400);
  Assert.AreEqual(3, Integer(Length((FView.Panel as TAtlasOwnTileQueryPanel).Rows)));
  Assert.AreEqual('', FView.Panel.Message.Text);
  Assert.AreEqual('', Captions);
  Assert.StartsWith('12 · ', FView.TitleNote);
  Assert.IsTrue(FView.BodyHeight >= 4 * FView.ScaleValue(TAtlasOwnTileQueryPanel.cRowHeight), 'drei Zeilen und Fuß');
  FFake.SetHits(TAtlasOwnTilePhase.Loading, 0, 0);
  FView.UpdateContent;
  Assert.AreEqual('Loading …', FView.Panel.Message.Text);
  Assert.AreEqual('Loading …', FView.TitleNote);
  Assert.IsTrue(FHeights > 0, 'die Seite ordnet neu');
end;

procedure TAtlasOwnTileViewTests.ClickOnARowOpensItsPreview;
var
  mRow: TRect;
begin
  FFake.SetHits(TAtlasOwnTilePhase.Ready, 3, 3);
  Show(400);
  mRow := (FView.Panel as TAtlasOwnTileQueryPanel).Rows[1];
  Assert.StartsWith('K-2 ', TPanelAccess(FView.Panel).HintAt(mRow.Left + 1, mRow.Top + 1));
  Assert.AreEqual(1, TPanelAccess(FView.Panel).Box.TargetAt(mRow.Left + 1, mRow.Top + 1));
  TPanelAccess(FView.Panel).Box.ClickAt(mRow.Left + 1, mRow.Top + 1);
  TPanelAccess(FView.Panel).Box.ClickAt(mRow.Left + 1, 0);
  Assert.AreEqual('Issue K-2', FFake.Log);
end;

procedure TAtlasOwnTileViewTests.Press(AKey: Word; AShift: TShiftState);
var
  mKey: Word;
begin
  mKey := AKey;
  TBoxAccess(TPanelAccess(FView.Panel).Box).KeyDown(mKey, AShift);
  FLeft := mKey;
end;

procedure TAtlasOwnTileViewTests.KeysChooseAndOpenRows;
var
  mBox: TAtlasOwnTileBox;
begin
  FFake.SetHits(TAtlasOwnTilePhase.Loading, 0, 0);
  Show(400);
  mBox := TPanelAccess(FView.Panel).Box;
  Assert.IsFalse(mBox.TabStop, 'ohne Treffer kein Tabstopp');
  Press(VK_DOWN, []);
  Assert.AreEqual(Integer(VK_DOWN), Integer(FLeft), 'ohne Treffer bleibt die Taste der IDE');
  FFake.SetHits(TAtlasOwnTilePhase.Ready, 3, 3);
  FView.UpdateContent;
  Assert.IsTrue(mBox.TabStop);
  Press(VK_UP, []);
  Assert.AreEqual(0, mBox.Active, 'oben ist Schluss');
  Press(VK_DOWN, []);
  Press(VK_RETURN, []);
  Assert.AreEqual(0, Integer(FLeft), 'die Taste ist verbraucht');
  Press(VK_RIGHT, []);
  Press(VK_DOWN, []);
  Press(VK_SPACE, []);
  Press(VK_RETURN, [ssCtrl]);
  Assert.AreEqual('Issue K-2|Issue K-3', FFake.Log);
  FFake.SetHits(TAtlasOwnTilePhase.Ready, 2, 2);
  FView.UpdateContent;
  Assert.AreEqual(1, mBox.Active, 'die Auswahl bleibt innerhalb der Treffer');
end;

procedure TAtlasOwnTileViewTests.KeysReachTasksAndLinksOfANote;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Note;
  FFake.Tile_.Text := '- [ ] a'#10'- [ ] b [Wiki](https://example.com)';
  Show(400);
  Assert.AreEqual(3, Integer(Length(TPanelAccess(FView.Panel).Box.Targets)));
  Press(VK_DOWN, []);
  Press(VK_SPACE, []);
  Press(VK_DOWN, []);
  Press(VK_RETURN, []);
  Assert.AreEqual('Kästchen 1 in ' + FFake.Tile_.Text + '|Web https://example.com', FFake.Log);
  FFake.Tile_.Text := 'a';
  FView.UpdateContent;
  Assert.IsFalse(TPanelAccess(FView.Panel).Box.TabStop, 'nur Text');
end;

procedure TAtlasOwnTileViewTests.FailureOffersRetryAndEdit;
begin
  FFake.Editable := True;
  FFake.SetHits(TAtlasOwnTilePhase.Failed, 0, 0);
  Show(400);
  Assert.AreEqual('Retry Edit …', Captions);
  Assert.IsTrue(FView.Panel.Message.Failed);
  FView.Panel.Buttons[0].Click;
  FView.Panel.Buttons[1].Click;
  Assert.AreEqual('Aktualisieren|Bearbeiten', FFake.Log);
  FFake.Editable := False;
  FView.UpdateContent;
  Assert.AreEqual('Retry', Captions);
end;

procedure TAtlasOwnTileViewTests.OldHitsStayUnderAnError;
var
  mPanel: TAtlasOwnTileQueryPanel;
begin
  FFake.SetHits(TAtlasOwnTilePhase.Failed, 2, 2);
  Show(400);
  mPanel := FView.Panel as TAtlasOwnTileQueryPanel;
  Assert.AreEqual(2, Integer(Length(mPanel.Rows)));
  Assert.IsTrue(mPanel.Rows[0].Top >= mPanel.Buttons[0].Top + mPanel.Buttons[0].Height, 'unter dem Knopf');
end;

procedure TAtlasOwnTileViewTests.LinksDisableUnknownCommands;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Links;
  FFake.AddButton('Q && A', 'https://example.com/?a=1|2', True);
  FFake.AddButton('Old', 'Atlas.Weg', False);
  Show(400);
  Assert.AreEqual('Q &&&& A (Old)', Captions, 'das Zeichen & ist Text, kein Kürzel');
  Assert.AreEqual('https://example.com/?a=1¦2', FView.Panel.Buttons[0].Hint);
  Assert.Contains(FView.Panel.Buttons[1].Hint, 'Atlas.Weg');
  Assert.AreEqual(FView.Panel.Buttons[1].Hint, TPanelAccess(FView.Panel).HintAt(FView.Panel.Buttons[1].Left + 1,
    FView.Panel.Buttons[1].Top + 1), 'die Fläche zeigt den Hinweis des gesperrten Knopfs');
  FView.Panel.Buttons[0].Click;
  Assert.AreEqual('Knopf 0', FFake.Log);
  Assert.AreEqual('Links', FView.TitleNote);
end;

procedure TAtlasOwnTileViewTests.ButtonsWrapAndReportTheHeight;
var
  mHeight, mIndex: Integer;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Links;
  for mIndex := 1 to 4 do
  begin
    FFake.AddButton('Button', 'https://example.com', True);
  end;
  Show(800);
  mHeight := FView.BodyHeight;
  FHeights := 0;
  FView.SetBounds(0, 0, 130, 200);
  Assert.IsTrue(FHeights > 0);
  Assert.AreEqual(mHeight + 3 * FView.ScaleValue(TAtlasOwnTilePanel.cButtonHeight + TAtlasOwnTilePanel.cGap),
    FView.BodyHeight, 'je Knopf eine Reihe');
  Assert.IsTrue(FView.Panel.Buttons[3].Left + FView.Panel.Buttons[3].Width <= 130);
end;

procedure TAtlasOwnTileViewTests.NumbersNeedAProject;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Numbers;
  Show(400);
  Assert.StartsWith('No project is open', FView.Panel.Message.Text);
  Assert.AreEqual('', FView.TitleNote);
  FFake.Numbers_.Project := 'App';
  FView.UpdateContent;
  Assert.AreEqual('', FView.Panel.Message.Text);
  Assert.AreEqual('Numbers', FView.TitleNote);
  Assert.AreEqual(4, Integer(Length((FView.Panel as TAtlasOwnTileNumbersPanel).Rects)));
end;

procedure TAtlasOwnTileViewTests.NumbersNameTheProjectOnlyWithoutATitle;
var
  mHeight, mTop: Integer;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Numbers;
  FFake.Numbers_.Project := 'App';
  Show(400);
  Assert.AreEqual('', FView.Panel.Message.Text, 'die Tafel nennt es im Titel');
  mHeight := FView.BodyHeight;
  mTop := (FView.Panel as TAtlasOwnTileNumbersPanel).Rects[0].Top;
  FView.TitleShown := False;
  FView.UpdateContent;
  Assert.AreEqual('App', FView.Panel.Message.Text);
  Assert.IsFalse(FView.Panel.Message.Failed);
  Assert.IsTrue(FView.BodyHeight > mHeight);
  Assert.IsTrue((FView.Panel as TAtlasOwnTileNumbersPanel).Rects[0].Top > mTop, 'über den Zahlen');
  FFake.Numbers_.Project := 'Lib';
  FView.UpdateContent;
  Assert.AreEqual('Lib', FView.Panel.Message.Text, 'folgt dem aktiven Projekt');
  FFake.Tile_.Kind := TAtlasOwnTileKind.Links;
  FFake.AddButton('Wiki', 'https://example.com', True);
  FView.UpdateContent;
  Assert.AreEqual('', FView.Panel.Message.Text, 'nur die Zahlen haben ein Projekt');
  FFake.Tile_.Kind := TAtlasOwnTileKind.Numbers;
  FView.UpdateContent;
  Assert.AreEqual('Lib', FView.Panel.Message.Text, 'auch nach einem Wechsel der Art');
  FFake.Numbers_.Project := '';
  FView.UpdateContent;
  Assert.StartsWith('No project is open', FView.Panel.Message.Text);
end;

procedure TAtlasOwnTileViewTests.UnknownNumberTellsWhy;
var
  mRect: TRect;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Numbers;
  FFake.Numbers_.Project := 'App';
  FFake.Numbers_.FindingsKnown := True;
  Show(400);
  mRect := (FView.Panel as TAtlasOwnTileNumbersPanel).Rects[0];
  Assert.AreEqual('', TPanelAccess(FView.Panel).HintAt(mRect.Left, mRect.Top));
  mRect := (FView.Panel as TAtlasOwnTileNumbersPanel).Rects[2];
  Assert.AreNotEqual('', TPanelAccess(FView.Panel).HintAt(mRect.Left, mRect.Top));
end;

procedure TAtlasOwnTileViewTests.NoteFollowsTasksAndLinks;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Note;
  FFake.Tile_.Text := '- [ ] a'#10'- [ ] b';
  Show(400);
  Assert.AreEqual('', FView.Panel.Message.Text);
  TNoteAccess(FView.Panel).Follow('atlas-task:1');
  TNoteAccess(FView.Panel).Follow('https://example.com');
  TNoteAccess(FView.Panel).Follow('');
  Assert.AreEqual('Kästchen 1 in ' + FFake.Tile_.Text + '|Web https://example.com', FFake.Log);
  FFake.Tile_.Text := ' ';
  FView.UpdateContent;
  Assert.AreNotEqual('', FView.Panel.Message.Text);
  Assert.AreEqual('Note', FView.TitleNote);
end;

/// <summary>Erster Hinweis auf eine Webadresse in APanel, Punkt für Punkt gesucht; '' ohne.</summary>
function FirstWebHint(APanel: TAtlasOwnTilePanel): string;
var
  mX, mY: Integer;
begin
  for mY := 0 to APanel.Height div 2 do
  begin
    for mX := 0 to APanel.Width div 4 do
    begin
      Result := TPanelAccess(APanel).HintAt(mX * 4, mY * 2);
      if Result.StartsWith('https://') then
      begin
        Exit;
      end;
    end;
  end;
  Result := '';
end;

procedure TAtlasOwnTileViewTests.NoteLinksIssues;
begin
  FFake.Tile_.Kind := TAtlasOwnTileKind.Note;
  FFake.Tile_.Text := '[Issue 312](issue:312)';
  Show(400);
  Assert.AreEqual('https://tracker.example.com/312', FirstWebHint(FView.Panel));
end;

procedure TAtlasOwnTileViewTests.OtherKindReplacesTheContent;
begin
  FFake.SetHits(TAtlasOwnTilePhase.Ready, 1, 1);
  Show(400);
  FFake.Tile_.Kind := TAtlasOwnTileKind.Links;
  FFake.AddButton('Wiki', 'https://example.com', True);
  FView.UpdateContent;
  Assert.AreEqual('Wiki', Captions);
  Assert.AreEqual(1, FView.ControlCount, 'die alte Ansicht ist fort');
  Assert.AreEqual(400, FView.Panel.Width);
end;

procedure TAtlasOwnTileViewTests.SourceKnowsWhetherTheViewIsPlaced;
var
  mView: IAtlasOwnTileContent;
begin
  FFake.SetHits(TAtlasOwnTilePhase.Loading, 0, 0);
  FHost.HandleNeeded;
  mView := TAtlasOwnTileContent.Create(FSource, TAtlasWelcomeRuleProviders.All.Work, nil);
  Assert.AreEqual('Loading …', mView.TitleNote);
  mView.Place(FHost.Handle, Rect(0, 0, 300, 100), 96);
  mView.Place(FHost.Handle, Rect(0, 0, 200, 100), 96);
  Assert.AreEqual('hängt', FFake.Log);
  mView.Place(0, Rect(0, 0, 0, 0), 0);
  Assert.AreEqual('hängt|fort 1', FFake.Log);
  mView.Place(FHost.Handle, Rect(0, 0, 200, 100), 96);
  mView := nil;
  Assert.AreEqual('hängt|fort 1|hängt|fort 2', FFake.Log);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileViewTests);

end.

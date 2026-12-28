/// <summary>Tests der Leiste aus Schildern (#2457): Umbruch, Maus, Tasten und Tooltip. Die Leisten darauf prüfen
/// Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes.Tests und Atlas.IDE.Tracker.Issues.Hosting.ReactionBar.Tests.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Hosting.ChipBar.Tests;

interface

uses
  System.Types,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.ChipLook,
  Atlas.IDE.Tracker.Issues.Hosting.ChipBar;

type
  /// <summary>Bedient eine Leiste wie ein Benutzer; auch für die Tests der abgeleiteten Leisten.</summary>
  TAtlasChipBarUser = class
  public
    /// <summary>Punkt mitten im Schild AIndex.</summary>
    class function Middle(ABar: TAtlasIssueChipBar; AIndex: Integer): TPoint; static;
    /// <summary>Linke Maustaste auf Schild AFrom drücken und auf Schild ATo loslassen.</summary>
    class procedure Drag(ABar: TAtlasIssueChipBar; AFrom, ATo: Integer); static;
    /// <summary>Schild AIndex anklicken.</summary>
    class procedure Click(ABar: TAtlasIssueChipBar; AIndex: Integer); static;
    /// <summary>Maus auf Schild AIndex bewegen.</summary>
    class procedure Hover(ABar: TAtlasIssueChipBar; AIndex: Integer); static;
    /// <summary>Taste AKey drücken, Enter und Leertaste samt Zeichen; True, wenn die Leiste sie verarbeitet hat.
    /// </summary>
    class function Press(ABar: TAtlasIssueChipBar; AKey: Word): Boolean; static;
    /// <summary>Tooltip am Punkt APoint, AArea ist sein Bereich; '' ohne.</summary>
    class function HintAt(ABar: TAtlasIssueChipBar; const APoint: TPoint; out AArea: TRect): string; static;
  end;

  /// <summary>Leiste, die Klicks aufschreibt.</summary>
  TAtlasRecordingChipBar = class(TAtlasIssueChipBar)
  private
    /// <summary>Ausgelöste Schilder, durch Leerzeichen getrennt.</summary>
    FLog: string;
  protected
    /// <inheritdoc/>
    procedure ChipClick(AIndex: Integer); override;
  public
    /// <summary>Schilder ATexts, anklickbar wo APattern ein „x“ oder „o“ (eigenes) hat; Tooltip „zu “ und der Text,
    /// sonst keiner.</summary>
    procedure Fill(const ATexts: TArray<string>; const APattern: string);
    /// <summary>Ausgelöste Schilder, danach leer.</summary>
    function Taken: string;
  end;

  /// <summary>Tests von TAtlasIssueChipBar auf einem Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueChipBarTests = class
  private
    /// <summary>Fenster, auf dem die Leiste liegt.</summary>
    FHost: TForm;
    /// <summary>Die Leiste; gehört FHost.</summary>
    FBar: TAtlasRecordingChipBar;
    /// <summary>Zweite Leiste, die den Fokus nehmen kann; gehört FHost.</summary>
    FOther: TAtlasRecordingChipBar;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Leiste auf einem Fenster, noch ohne Schilder.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Fenster frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Schilder, die vor dem Fenster gesetzt wurden, liegen, sobald es da ist.</summary>
    [Test]
    procedure ArrangesOnceThereIsAWindow;
    /// <summary>Schmal: mehr Zeilen, die Leiste wächst, und jedes Schild liegt ganz darin.</summary>
    [Test]
    procedure WrapsWhenNarrow;
    /// <summary>Hand nur über einem anklickbaren Schild.</summary>
    [Test]
    procedure HandOnlyOverClickable;
    /// <summary>Tooltip je Schild, begrenzt auf seine Fläche.</summary>
    [Test]
    procedure HintBelongsToItsChip;
    /// <summary>Gedrückt und losgelassen auf demselben anklickbaren Schild.</summary>
    [Test]
    procedure ClickNeedsTheSameChip;
    /// <summary>Tab erreicht die Leiste nur, wenn etwas anklickbar ist.</summary>
    [Test]
    procedure TabStopOnlyWithClickable;
    /// <summary>Pfeile wechseln, Enter und Leertaste lösen aus.</summary>
    [Test]
    procedure KeysMoveAndFire;
    /// <summary>Tasten mit Strg gehören dem Fenster (Strg+Enter sendet einen Kommentar).</summary>
    [Test]
    procedure ControlKeysPass;
    /// <summary>Nach einem Klick gelten die Tasten dem angeklickten Schild.</summary>
    [Test]
    procedure ClickMovesTheKeys;
    /// <summary>Ohne anklickbares Schild gehören die Tasten dem Fenster darüber.</summary>
    [Test]
    procedure KeysPassWithoutClickable;
    /// <summary>Die Pfeiltasten wechseln nicht das Steuerelement.</summary>
    [Test]
    procedure WantsArrowKeys;
    /// <summary>Der Text der Leiste nennt alle Schilder.</summary>
    [Test]
    procedure CaptionNamesTheChips;
    /// <summary>Mit dem Fokus nennt er nur das Schild der Tasten, mit „eigene“ und Tooltip.</summary>
    [Test]
    procedure FocusedCaptionNamesTheCurrentChip;
    /// <summary>Den Tooltip gibt es auch ohne Maus: beim Schild der Tasten, solange die Leiste den Fokus hat.</summary>
    [Test]
    procedure KeysShowTheHint;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Classes,
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Atlas.Plugin.Style.Palette;

type
  /// <summary>Zugriff auf Tasten und Maus der Steuerelemente.</summary>
  TWinControlAccess = class(TWinControl);

const
  cWide = 2000;
  cNarrow = 60;

/// <summary>Kanten von ARect: links, oben, rechts, unten.</summary>
function RectText(const ARect: TRect): string;
begin
  Result := Format('%d,%d,%d,%d', [ARect.Left, ARect.Top, ARect.Right, ARect.Bottom]);
end;

{ TAtlasChipBarUser }

class function TAtlasChipBarUser.Middle(ABar: TAtlasIssueChipBar; AIndex: Integer): TPoint;
begin
  Result := ABar.Rects[AIndex].CenterPoint;
end;

class procedure TAtlasChipBarUser.Drag(ABar: TAtlasIssueChipBar; AFrom, ATo: Integer);
var
  mPoint: TPoint;
begin
  mPoint := Middle(ABar, AFrom);
  TWinControlAccess(ABar).MouseDown(TMouseButton.mbLeft, [ssLeft], mPoint.X, mPoint.Y);
  mPoint := Middle(ABar, ATo);
  TWinControlAccess(ABar).MouseUp(TMouseButton.mbLeft, [], mPoint.X, mPoint.Y);
end;

class procedure TAtlasChipBarUser.Click(ABar: TAtlasIssueChipBar; AIndex: Integer);
begin
  Drag(ABar, AIndex, AIndex);
end;

class procedure TAtlasChipBarUser.Hover(ABar: TAtlasIssueChipBar; AIndex: Integer);
var
  mPoint: TPoint;
begin
  mPoint := Middle(ABar, AIndex);
  TWinControlAccess(ABar).MouseMove([], mPoint.X, mPoint.Y);
end;

class function TAtlasChipBarUser.Press(ABar: TAtlasIssueChipBar; AKey: Word): Boolean;
var
  mKey: Word;
  mChar: Char;
begin
  mKey := AKey;
  TWinControlAccess(ABar).KeyDown(mKey, []);
  Result := mKey = 0;
  if (AKey = VK_RETURN) or (AKey = VK_SPACE) then
  begin
    // Bei beiden ist das Zeichen gleich dem Tastencode.
    mChar := Char(AKey);
    TWinControlAccess(ABar).KeyPress(mChar);
    Result := Result or (mChar = #0);
  end;
end;

class function TAtlasChipBarUser.HintAt(ABar: TAtlasIssueChipBar; const APoint: TPoint; out AArea: TRect): string;
var
  mInfo: THintInfo;
begin
  Result := '';
  AArea := TRect.Empty;
  mInfo := Default(THintInfo);
  mInfo.CursorPos := APoint;
  if ABar.Perform(CM_HINTSHOW, 0, LPARAM(@mInfo)) = 0 then
  begin
    Result := mInfo.HintStr;
    AArea := mInfo.CursorRect;
  end;
end;

{ TAtlasRecordingChipBar }

procedure TAtlasRecordingChipBar.ChipClick(AIndex: Integer);
begin
  FLog := Trim(FLog + ' ' + Chips[AIndex].Text);
end;

procedure TAtlasRecordingChipBar.Fill(const ATexts: TArray<string>; const APattern: string);
var
  mChips: TArray<TAtlasIssueChip>;
  mIndex: Integer;
begin
  mChips := nil;
  SetLength(mChips, Length(ATexts));
  for mIndex := 0 to High(mChips) do
  begin
    mChips[mIndex] := Default(TAtlasIssueChip);
    mChips[mIndex].Text := ATexts[mIndex];
    mChips[mIndex].Active := APattern[mIndex + 1] = 'o';
    mChips[mIndex].Clickable := mChips[mIndex].Active or (APattern[mIndex + 1] = 'x');
    if mChips[mIndex].Clickable then
    begin
      mChips[mIndex].Hint := 'zu ' + ATexts[mIndex];
    end;
  end;
  ShowChips(mChips, TAtlasColors.Light);
end;

function TAtlasRecordingChipBar.Taken: string;
begin
  Result := FLog;
  FLog := '';
end;

{ TAtlasIssueChipBarTests }

procedure TAtlasIssueChipBarTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  FHost := TForm.CreateNew(nil);
  FOther := TAtlasRecordingChipBar.Create(FHost);
  FOther.Parent := FHost;
  FBar := TAtlasRecordingChipBar.Create(FHost);
  FBar.Width := cWide;
  FBar.Parent := FHost;
end;

procedure TAtlasIssueChipBarTests.TearDown;
begin
  FreeAndNil(FHost);
  FBar := nil;
  FOther := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueChipBarTests.ArrangesOnceThereIsAWindow;
begin
  FBar.Fill(TArray<string>.Create('eins', 'zwei'), 'xx');
  FBar.HandleNeeded;
  Assert.AreEqual(2, Integer(Length(FBar.Rects)));
  Assert.AreEqual(FBar.Rects[0].Top, FBar.Rects[1].Top, 'nebeneinander');
  Assert.IsTrue(FBar.Rects[1].Left > FBar.Rects[0].Right, 'mit Abstand');
  Assert.IsTrue(FBar.Height >= FBar.Rects[0].Bottom, 'hoch genug');
end;

procedure TAtlasIssueChipBarTests.WrapsWhenNarrow;
var
  mRect: TRect;
  mHeight: Integer;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins', 'zwei', 'drei', 'ein ganz langer Text'), '----');
  mHeight := FBar.Height;
  FBar.Width := cNarrow;
  Assert.IsTrue(FBar.Height > mHeight, 'höher');
  Assert.AreEqual(4, Integer(Length(FBar.Rects)));
  for mRect in FBar.Rects do
  begin
    Assert.IsTrue((mRect.Left >= 0) and (mRect.Right <= cNarrow), 'nicht abgeschnitten');
    Assert.IsTrue(mRect.Bottom <= FBar.Height, 'keins fehlt unten');
  end;
  FBar.Fill(nil, '');
  Assert.IsTrue(FBar.Height < mHeight, 'ohne Schilder fast nichts');
end;

procedure TAtlasIssueChipBarTests.HandOnlyOverClickable;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins', 'zwei'), '-x');
  TAtlasChipBarUser.Hover(FBar, 1);
  Assert.AreEqual(Integer(crHandPoint), Integer(FBar.Cursor));
  TAtlasChipBarUser.Hover(FBar, 0);
  Assert.AreEqual(Integer(crDefault), Integer(FBar.Cursor));
end;

procedure TAtlasIssueChipBarTests.HintBelongsToItsChip;
var
  mArea: TRect;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins', 'zwei'), 'x-');
  Assert.IsTrue(FBar.ShowHint);
  Assert.AreEqual('zu eins', TAtlasChipBarUser.HintAt(FBar, TAtlasChipBarUser.Middle(FBar, 0), mArea));
  Assert.AreEqual(RectText(FBar.Rects[0]), RectText(mArea), 'gilt nur für das Schild');
  Assert.AreEqual('', TAtlasChipBarUser.HintAt(FBar, TAtlasChipBarUser.Middle(FBar, 1), mArea), 'ohne Tooltip');
  Assert.AreEqual('', TAtlasChipBarUser.HintAt(FBar, TPoint.Create(cWide - 1, 1), mArea), 'daneben');
end;

procedure TAtlasIssueChipBarTests.ClickNeedsTheSameChip;
var
  mPoint: TPoint;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins', 'zwei', 'drei'), 'xx-');
  TAtlasChipBarUser.Click(FBar, 1);
  Assert.AreEqual('zwei', FBar.Taken);
  TAtlasChipBarUser.Drag(FBar, 0, 1);
  Assert.AreEqual('', FBar.Taken, 'woanders losgelassen');
  TAtlasChipBarUser.Click(FBar, 2);
  Assert.AreEqual('', FBar.Taken, 'nicht anklickbar');
  mPoint := TAtlasChipBarUser.Middle(FBar, 0);
  TWinControlAccess(FBar).MouseDown(TMouseButton.mbRight, [ssRight], mPoint.X, mPoint.Y);
  TWinControlAccess(FBar).MouseUp(TMouseButton.mbRight, [], mPoint.X, mPoint.Y);
  Assert.AreEqual('', FBar.Taken, 'rechte Taste');
  TWinControlAccess(FBar).MouseUp(TMouseButton.mbLeft, [], mPoint.X, mPoint.Y);
  Assert.AreEqual('', FBar.Taken, 'nicht hier gedrückt');
end;

procedure TAtlasIssueChipBarTests.TabStopOnlyWithClickable;
begin
  Assert.IsFalse(FBar.TabStop, 'leer');
  FBar.Fill(TArray<string>.Create('eins', 'zwei'), '-x');
  Assert.IsTrue(FBar.TabStop);
  FBar.Fill(TArray<string>.Create('eins', 'zwei'), '--');
  Assert.IsFalse(FBar.TabStop);
end;

procedure TAtlasIssueChipBarTests.KeysMoveAndFire;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins', 'zwei', 'drei', 'vier', 'fünf'), '-xx-x');
  Assert.IsTrue(TAtlasChipBarUser.Press(FBar, VK_RETURN));
  Assert.AreEqual('zwei', FBar.Taken, 'erstes anklickbares');
  Assert.IsTrue(TAtlasChipBarUser.Press(FBar, VK_RIGHT));
  TAtlasChipBarUser.Press(FBar, VK_SPACE);
  TAtlasChipBarUser.Press(FBar, VK_RIGHT);
  TAtlasChipBarUser.Press(FBar, VK_RIGHT);
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  TAtlasChipBarUser.Press(FBar, VK_LEFT);
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  Assert.AreEqual('drei fünf drei', FBar.Taken);
  Assert.IsFalse(TAtlasChipBarUser.Press(FBar, VK_F2), 'andere Tasten nicht');
end;

procedure TAtlasIssueChipBarTests.ControlKeysPass;
var
  mKey: Word;
  mChar: Char;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins', 'zwei'), 'xx');
  mKey := VK_RIGHT;
  TWinControlAccess(FBar).KeyDown(mKey, [ssCtrl]);
  Assert.AreEqual(Integer(VK_RIGHT), Integer(mKey));
  // Windows liefert zu Strg+Enter dieses Zeichen.
  mChar := #10;
  TWinControlAccess(FBar).KeyPress(mChar);
  Assert.AreEqual(10, Ord(mChar));
  Assert.AreEqual('', FBar.Taken);
end;

procedure TAtlasIssueChipBarTests.ClickMovesTheKeys;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins', 'zwei', 'drei'), 'xxx');
  TAtlasChipBarUser.Click(FBar, 1);
  TAtlasChipBarUser.Press(FBar, VK_RIGHT);
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  Assert.AreEqual('zwei drei', FBar.Taken);
end;

procedure TAtlasIssueChipBarTests.KeysPassWithoutClickable;
begin
  FBar.HandleNeeded;
  FBar.Fill(TArray<string>.Create('eins'), '-');
  Assert.IsFalse(TAtlasChipBarUser.Press(FBar, VK_RETURN));
  Assert.IsFalse(TAtlasChipBarUser.Press(FBar, VK_RIGHT));
  Assert.AreEqual('', FBar.Taken);
end;

procedure TAtlasIssueChipBarTests.WantsArrowKeys;
var
  mMessage: TWMGetDlgCode;
begin
  FBar.HandleNeeded;
  mMessage := Default(TWMGetDlgCode);
  mMessage.Msg := WM_GETDLGCODE;
  FBar.Dispatch(mMessage);
  Assert.AreEqual(Integer(DLGC_WANTARROWS), Integer(mMessage.Result and DLGC_WANTARROWS));
end;

procedure TAtlasIssueChipBarTests.CaptionNamesTheChips;
begin
  FBar.Fill(TArray<string>.Create('eins', 'zwei'), 'x-');
  Assert.AreEqual('eins, zwei', FBar.Caption, 'für Vorleseprogramme');
end;

procedure TAtlasIssueChipBarTests.FocusedCaptionNamesTheCurrentChip;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  FHost.Show;
  FBar.Fill(TArray<string>.Create('eins', 'zwei', 'drei'), 'xo-');
  FBar.SetFocus;
  Assert.AreEqual('eins, zu eins', FBar.Caption);
  TAtlasChipBarUser.Press(FBar, VK_RIGHT);
  Assert.AreEqual('zwei, eigene, zu zwei', FBar.Caption);
  FBar.Fill(TArray<string>.Create('eins', 'vier', 'drei'), 'xx-');
  Assert.AreEqual('vier, zu vier', FBar.Caption, 'neuer Stand nach dem Klick');
  FOther.SetFocus;
  Assert.AreEqual('eins, vier, drei', FBar.Caption, 'ohne Fokus alle');
end;

procedure TAtlasIssueChipBarTests.KeysShowTheHint;
begin
  FHost.Show;
  FBar.Fill(TArray<string>.Create('eins', 'zwei', 'drei'), 'xx-');
  Assert.AreEqual('', FBar.Tip.Text, 'ohne Fokus nur mit der Maus');
  FBar.SetFocus;
  Assert.AreEqual('zu eins', FBar.Tip.Text);
  TAtlasChipBarUser.Press(FBar, VK_RIGHT);
  Assert.AreEqual('zu zwei', FBar.Tip.Text);
  TAtlasChipBarUser.Press(FBar, VK_RETURN);
  Assert.AreEqual('', FBar.Tip.Text, 'der Klick schließt ihn');
  TAtlasChipBarUser.Press(FBar, VK_LEFT);
  FOther.SetFocus;
  Assert.AreEqual('', FBar.Tip.Text, 'Fokus woanders');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueChipBarTests);

end.

/// <summary>Tests des Eingabefelds für Abfragen (#2438) in einer Leiste, ohne Dialog und mit festen Antworten.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Tests;

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Feld, dessen Fokus der Test bestimmt: Ein nicht gezeigtes Formular hat keinen.</summary>
  TFocusQueryEdit = class(TAtlasQueryEdit)
  public
    /// <summary>Tut so, als hätte das Feld den Fokus.</summary>
    HasFocus: Boolean;
    /// <inheritdoc/>
    function Focused: Boolean; override;
    /// <summary>Taste AKey mit AShift; True, wenn das Feld sie verbraucht.</summary>
    function Press(AKey: Word; AShift: TShiftState = []): Boolean;
    /// <summary>Taste AKey losgelassen.</summary>
    procedure ReleaseKey(AKey: Word);
    /// <summary>Zeichen AChar; #0, wenn das Feld es verschluckt.</summary>
    function Typed(AChar: Char): Char;
    /// <summary>Der Fokus verlässt das Feld.</summary>
    procedure Leave;
  end;

  /// <summary>Tippen, Übernehmen, Schließen, Fehlerstellen und Abbau.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryEditTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TAtlasLanguage;
    /// <summary>Formular.</summary>
    FForm: TForm;
    /// <summary>Leiste mit dem Feld.</summary>
    FPanel: TPanel;
    /// <summary>Prüfling.</summary>
    FEdit: TFocusQueryEdit;
    /// <summary>Feste Antworten.</summary>
    FFake: TFakeQueryAssist;
    /// <summary>Hält FFake.</summary>
    FFakeRef: IAtlasQueryAssist;
    /// <summary>Zuletzt gemeldeter Text des Felds.</summary>
    FChanged: string;
    /// <summary>YouTrack-Ziel.</summary>
    function Target(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>OnChange des Besitzers.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Ersetzt den ganzen Text durch AText, wie getippt: Einfügemarke am Ende.</summary>
    procedure TypeText(const AText: string);
    /// <summary>AText hinter die Einfügemarke tippen.</summary>
    procedure TypeOn(const AText: string);
    /// <summary>Hängt die Leiste wie eine Kachel der Willkommensseite ein: ohne Parent, nur mit Fenster.</summary>
    procedure MakeTile;
    /// <summary>Hinweis am Zeichen AIndex, wie ihn die VCL abfragt; '' ohne.</summary>
    function HintAt(AIndex: Integer): string;
  public
    /// <summary>Feld in einer Leiste anlegen, Antworten sofort.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„Status: Of“, Enter: „Offen“ steht im Feld, der Besitzer erfährt es.</summary>
    [Test]
    procedure EnterAcceptsTheSuggestion;
    /// <summary>Pfeil und Tab übernehmen den zweiten Vorschlag mitten im Text.</summary>
    [Test]
    procedure TabAcceptsInTheMiddle;
    /// <summary>Esc schließt erst die Liste und gehört dann dem Dialog.</summary>
    [Test]
    procedure EscapeClosesTheListOnly;
    /// <summary>Enter, Tab und Esc verlangt das Feld nur mit offener Liste.</summary>
    [Test]
    procedure SpecialKeysOnlyWithList;
    /// <summary>Strg+Leertaste öffnet auch hinter einem Wert, das Leerzeichen kommt nicht ins Feld.</summary>
    [Test]
    procedure CtrlSpaceOpensTheList;
    /// <summary>Ohne Hilfe ist es ein gewöhnliches Feld.</summary>
    [Test]
    procedure WithoutAssistItIsAPlainEdit;
    /// <summary>Gesetzter Text fragt nicht und schließt die Liste.</summary>
    [Test]
    procedure ProgrammaticTextDoesNotAsk;
    /// <summary>Übernommen ist das Wort fertig, auch wenn ein anderer Vorschlag damit beginnt: Die Liste bleibt zu, bis
    /// weitergetippt wird.</summary>
    [Test]
    procedure AcceptedWordLeavesTheListClosed;
    /// <summary>Ein übernommenes Feld geht mit seinen Werten weiter.</summary>
    [Test]
    procedure AcceptedFieldOffersItsValues;
    /// <summary>Ein anderer Tracker vergisst die Fehlerstellen des vorigen.</summary>
    [Test]
    procedure ForgetDropsTheErrors;
    /// <summary>Verlassen schließt die Liste; die späte Antwort zeigt nur noch Fehler.</summary>
    [Test]
    procedure LeavingClosesTheList;
    /// <summary>Weitergetippt bleibt die Liste offen und wird kürzer.</summary>
    [Test]
    procedure ListStaysWhileTyping;
    /// <summary>Esc gilt auch für die Antwort, die noch aussteht; weitergetippt geht die Liste wieder auf.</summary>
    [Test]
    procedure EscapeAlsoCoversTheLateAnswer;
    /// <summary>Bewegt sich die Einfügemarke weg, schließt die Liste.</summary>
    [Test]
    procedure MovingTheCaretClosesTheList;
    /// <summary>„Offn“ bekommt eine Fehlerstelle und den Tooltip „Meintest du …“.</summary>
    [Test]
    procedure ErrorPlaceHasATooltip;
    /// <summary>In einer Kachel ohne Formular (Willkommensseite) ist die Liste zu sehen, übernimmt und schließt, wenn
    /// der Fokus geht.</summary>
    [Test]
    procedure WorksOnATileWithoutForm;
    /// <summary>TakeFocus nimmt den Fokus auch ohne Formular.</summary>
    [Test]
    procedure TakesFocusOnATile;
    /// <summary>Klick auf eine Zeile übernimmt sie.</summary>
    [Test]
    procedure ClickAccepts;
    /// <summary>Formular mit offener Liste schließen; eine späte Antwort trifft kein Feld mehr.</summary>
    [Test]
    procedure FormMayCloseWithOpenList;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Drawing;

{ TFocusQueryEdit }

function TFocusQueryEdit.Focused: Boolean;
begin
  Result := HasFocus;
end;

function TFocusQueryEdit.Press(AKey: Word; AShift: TShiftState): Boolean;
var
  mKey: Word;
begin
  mKey := AKey;
  KeyDown(mKey, AShift);
  Result := mKey = 0;
end;

procedure TFocusQueryEdit.ReleaseKey(AKey: Word);
var
  mKey: Word;
begin
  mKey := AKey;
  KeyUp(mKey, []);
end;

function TFocusQueryEdit.Typed(AChar: Char): Char;
begin
  Result := AChar;
  KeyPress(Result);
end;

procedure TFocusQueryEdit.Leave;
begin
  HasFocus := False;
  DoExit;
end;

{ TAtlasQueryEditTests }

procedure TAtlasQueryEditTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeQueryAssist.Create;
  FFakeRef := FFake;
  FFake.Options := ['Offen', 'Offline', 'Behoben'];
  FFake.Unknown := ['Offn'];
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 400);
  FPanel := TPanel.Create(FForm);
  FPanel.Parent := FForm;
  FPanel.SetBounds(0, 0, 500, 30);
  FEdit := TFocusQueryEdit.Create(FForm);
  FEdit.HasFocus := True;
  FEdit.Parent := FPanel;
  FEdit.SetBounds(4, 2, 400, 24);
  FEdit.OnChange := Changed;
  FEdit.OnTarget := Target;
  FEdit.Assist := FFakeRef;
  FEdit.RequestDelay := 0;
  FEdit.HandleNeeded;
end;

procedure TAtlasQueryEditTests.TearDown;
begin
  FEdit := nil;
  FPanel := nil;
  FreeAndNil(FForm);
  FFake := nil;
  FFakeRef := nil;
  FChanged := '';
  TAtlasStrings.Language := FSaved;
end;

function TAtlasQueryEditTests.Target(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := YouTrackTarget;
  Result := True;
end;

procedure TAtlasQueryEditTests.Changed(Sender: TObject);
begin
  FChanged := FEdit.Text;
end;

procedure TAtlasQueryEditTests.TypeText(const AText: string);
begin
  FEdit.SelStart := 0;
  FEdit.SelLength := Length(FEdit.Text);
  FEdit.Perform(EM_REPLACESEL, 1, LPARAM(PChar(AText)));
end;

procedure TAtlasQueryEditTests.MakeTile;
begin
  FPanel.Parent := nil;
  FPanel.ParentWindow := FForm.Handle;
  FPanel.Height := 300;
  FEdit.HandleNeeded;
end;

procedure TAtlasQueryEditTests.TypeOn(const AText: string);
begin
  FEdit.Perform(EM_REPLACESEL, 1, LPARAM(PChar(AText)));
end;

function TAtlasQueryEditTests.HintAt(AIndex: Integer): string;
var
  mInfo: THintInfo;
begin
  mInfo := Default(THintInfo);
  mInfo.CursorPos := TAtlasQueryEditDrawing.RangeRect(FEdit, TAtlasQueryRange.Create(AIndex, 1)).CenterPoint;
  // Die VCL füllt den Hinweis des Steuerelements vor.
  mInfo.HintStr := FEdit.Hint;
  Result := '';
  if FEdit.Perform(CM_HINTSHOW, 0, LPARAM(@mInfo)) = 0 then
  begin
    Result := mInfo.HintStr;
  end;
end;

procedure TAtlasQueryEditTests.EnterAcceptsTheSuggestion;
begin
  TypeText('Status: Of');
  Assert.IsTrue(FEdit.ListShown);
  FFake.Questions := '';
  Assert.IsTrue(FEdit.Press(VK_RETURN));
  Assert.AreEqual('Status: Offen', FEdit.Text);
  Assert.AreEqual(13, FEdit.SelStart);
  Assert.AreEqual('Status: Offen', FChanged, 'OnChange des Besitzers');
  Assert.IsFalse(FEdit.ListShown, 'der einzige Vorschlag steht schon da');
  Assert.AreEqual('Status: Offen^13;', FFake.Questions, 'einmal neu gefragt');
  Assert.IsFalse(FEdit.Press(VK_RETURN), 'Enter gehört wieder dem Dialog');
end;

procedure TAtlasQueryEditTests.TabAcceptsInTheMiddle;
begin
  FEdit.HasFocus := False;
  FEdit.Text := 'Status: Off Typ: Bug';
  FEdit.SelStart := 11;
  FEdit.Check;
  Assert.IsTrue(FEdit.Press(VK_DOWN));
  Assert.IsTrue(FEdit.Press(VK_TAB));
  Assert.AreEqual('Status: Offline Typ: Bug', FEdit.Text);
  Assert.AreEqual(15, FEdit.SelStart);
end;

procedure TAtlasQueryEditTests.EscapeClosesTheListOnly;
begin
  TypeText('Status: Of');
  Assert.IsTrue(FEdit.Press(VK_ESCAPE));
  Assert.IsFalse(FEdit.ListShown);
  Assert.AreEqual('Status: Of', FEdit.Text);
  Assert.IsFalse(FEdit.Press(VK_ESCAPE), 'jetzt schließt der Dialog');
end;

procedure TAtlasQueryEditTests.SpecialKeysOnlyWithList;
begin
  Assert.AreEqual(0, Integer(FEdit.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0)), 'ohne Liste');
  TypeText('Status: Of');
  Assert.AreEqual(1, Integer(FEdit.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0)), 'Enter');
  Assert.AreEqual(1, Integer(FEdit.Perform(CM_WANTSPECIALKEY, VK_ESCAPE, 0)), 'Esc');
  Assert.AreEqual(1, Integer(FEdit.Perform(CM_WANTSPECIALKEY, VK_TAB, 0)), 'Tab');
  Assert.AreEqual(0, Integer(FEdit.Perform(CM_WANTSPECIALKEY, VK_F1, 0)), 'andere Taste');
end;

procedure TAtlasQueryEditTests.CtrlSpaceOpensTheList;
begin
  TypeText('Status: Offen ');
  Assert.IsFalse(FEdit.ListShown, 'nicht von selbst');
  Assert.IsTrue(FEdit.Press(VK_SPACE, [ssCtrl]));
  Assert.AreEqual(0, Integer(Ord(FEdit.Typed(' '))), 'Leerzeichen verschluckt');
  Assert.IsTrue(FEdit.ListShown);
  Assert.IsFalse(FEdit.Press(VK_F1));
  Assert.AreEqual('x', string(FEdit.Typed('x')), 'das nächste Zeichen kommt an');
end;

procedure TAtlasQueryEditTests.WithoutAssistItIsAPlainEdit;
begin
  FEdit.Assist := nil;
  TypeText('Status: Offn');
  Assert.AreEqual('', FFake.Questions);
  Assert.IsFalse(FEdit.ListShown);
  Assert.AreEqual(0, Integer(Length(FEdit.Errors)));
  Assert.IsFalse(FEdit.Press(VK_RETURN));
  Assert.AreEqual('', HintAt(9));
  Assert.AreEqual('Status: Offn', FChanged);
end;

procedure TAtlasQueryEditTests.ProgrammaticTextDoesNotAsk;
begin
  TypeText('Status: Of');
  FFake.Questions := '';
  FEdit.HasFocus := False;
  FEdit.Text := 'Status: Offn';
  Assert.AreEqual('', FFake.Questions);
  Assert.IsFalse(FEdit.ListShown);
  Assert.AreEqual(0, Integer(Length(FEdit.Errors)));
end;

procedure TAtlasQueryEditTests.AcceptedWordLeavesTheListClosed;
begin
  FFake.Options := ['anna', 'anna.berger'];
  TypeText('assignee: an');
  Assert.IsTrue(FEdit.Press(VK_RETURN));
  Assert.AreEqual('assignee: anna', FEdit.Text);
  Assert.IsFalse(FEdit.ListShown);
  Assert.IsFalse(FEdit.Press(VK_RETURN), 'Enter gehört dem Dialog');
  Assert.IsFalse(FEdit.Press(VK_TAB), 'Tab auch');
  TypeOn('.');
  Assert.IsTrue(FEdit.ListShown, 'weitergetippt');
  TypeText('assignee: anna.berger');
  TypeText('assignee: anna');
  Assert.IsFalse(FEdit.Press(VK_RETURN), 'ganz getippt');
end;

procedure TAtlasQueryEditTests.AcceptedFieldOffersItsValues;
begin
  FFake.Options := ['Status: ', 'Offen'];
  TypeText('Sta');
  Assert.IsTrue(FEdit.Press(VK_RETURN));
  Assert.AreEqual('Status: ', FEdit.Text);
  Assert.IsTrue(FEdit.ListShown);
end;

procedure TAtlasQueryEditTests.ForgetDropsTheErrors;
begin
  TypeText('Status: Offn');
  Assert.AreEqual(1, Integer(Length(FEdit.Errors)));
  FFake.Questions := '';
  FEdit.Forget;
  Assert.AreEqual(0, Integer(Length(FEdit.Errors)));
  Assert.AreEqual('', FFake.Questions, 'gefragt wird erst beim Tippen');
  TypeText('Status: Offn');
  Assert.AreEqual(1, Integer(Length(FEdit.Errors)));
end;

procedure TAtlasQueryEditTests.LeavingClosesTheList;
begin
  TypeText('Status: O');
  Assert.IsTrue(FEdit.ListShown);
  FFake.Held := True;
  TypeText('Offn Of');
  FEdit.Leave;
  Assert.IsFalse(FEdit.ListShown, 'verlassen');
  FFake.Release;
  Assert.IsFalse(FEdit.ListShown, 'die späte Antwort öffnet nichts');
  Assert.AreEqual(1, Integer(Length(FEdit.Errors)), 'zeigt aber die Fehler');
end;

procedure TAtlasQueryEditTests.ListStaysWhileTyping;
begin
  TypeText('Status: O');
  FFake.Held := True;
  TypeOn('f');
  Assert.IsTrue(FEdit.ListShown);
  Assert.IsTrue(FEdit.Press(VK_RETURN));
  Assert.AreEqual('Status: Offen', FEdit.Text);
end;

procedure TAtlasQueryEditTests.EscapeAlsoCoversTheLateAnswer;
begin
  TypeText('Status: O');
  FFake.Held := True;
  TypeOn('f');
  Assert.IsTrue(FEdit.Press(VK_ESCAPE));
  FFake.Release;
  Assert.IsFalse(FEdit.ListShown);
  FFake.Held := False;
  TypeOn('f');
  Assert.IsTrue(FEdit.ListShown, 'weitergetippt');
end;

procedure TAtlasQueryEditTests.MovingTheCaretClosesTheList;
begin
  TypeText('Status: Of');
  FEdit.ReleaseKey(VK_CONTROL);
  Assert.IsTrue(FEdit.ListShown, 'die Einfügemarke steht noch da');
  FEdit.SelStart := 2;
  FEdit.ReleaseKey(VK_LEFT);
  Assert.IsFalse(FEdit.ListShown);
end;

procedure TAtlasQueryEditTests.ErrorPlaceHasATooltip;
begin
  TypeText('Status: Offn');
  Assert.AreEqual(1, Integer(Length(FEdit.Errors)));
  Assert.AreEqual(8, FEdit.Errors[0].Start);
  Assert.AreEqual('YouTrack versteht „Offn“ nicht. Meintest du „Offen“?', HintAt(9));
  Assert.AreEqual('', HintAt(2), 'neben der Stelle');
  FEdit.Perform(WM_PAINT, 0, 0);
  FEdit.Hint := 'Abfrage in der Sprache des Trackers';
  Assert.AreEqual(FEdit.Hint, HintAt(2), 'der Hinweis des Besitzers bleibt');
end;

procedure TAtlasQueryEditTests.WorksOnATileWithoutForm;
var
  mBox: TControl;
begin
  MakeTile;
  TypeText('Status: Of');
  Assert.IsTrue(FEdit.ListShown);
  mBox := FPanel.Controls[FPanel.ControlCount - 1];
  Assert.IsTrue(mBox is TListBox, 'auf der Kachel');
  Assert.IsTrue(mBox.Visible);
  Assert.IsTrue(FEdit.Press(VK_RETURN));
  Assert.AreEqual('Status: Offen', FEdit.Text);
  TypeText('Status: Of');
  Assert.IsTrue(FEdit.ListShown);
  FEdit.Perform(WM_KILLFOCUS, WPARAM(TWinControl(mBox).Handle), 0);
  Assert.IsTrue(FEdit.ListShown, 'Klick auf die Liste');
  FEdit.HasFocus := False;
  FEdit.Perform(WM_KILLFOCUS, 0, 0);
  Assert.IsFalse(FEdit.ListShown, 'ohne Formular kommt kein CM_EXIT');
end;

procedure TAtlasQueryEditTests.TakesFocusOnATile;
begin
  MakeTile;
  FEdit.TakeFocus;
  Assert.IsTrue(GetFocus = FEdit.Handle);
end;

procedure TAtlasQueryEditTests.ClickAccepts;
var
  mBox: TListBox;
begin
  TypeText('Status: Of');
  mBox := FForm.Controls[FForm.ControlCount - 1] as TListBox;
  mBox.ItemIndex := 1;
  mBox.OnClick(mBox);
  Assert.AreEqual('Status: Offline', FEdit.Text);
end;

procedure TAtlasQueryEditTests.FormMayCloseWithOpenList;
begin
  TypeText('Status: Of');
  Assert.IsTrue(FEdit.ListShown);
  FFake.Held := True;
  TypeText('Status: Off');
  FreeAndNil(FForm);
  FFake.Release;
  Assert.AreEqual('Status: Off', FChanged);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryEditTests);

end.

unit Atlas.IDE.Search.Find.Hosting.Bar;

// Suchleiste der Atlas-Suche (#877, #878, #893): Zeilen am unteren Rand des
// Editors (statt des früheren Suchdialogs).
// - Suchzeile, von links: Knopf zum Auf- und Zuklappen der Ersetzen-Zeile
//   (nur mit search.replace); Suchfeld mit Verlauf; Optionen Groß-/Klein-
//   schreibung, ganzes Wort, Bezeichner statt Text und „.*“ (Regex, nur mit
//   search.regex); Bereich Unit, Methode, Auswahl (nur mit Auswahl) und mit
//   search.multiFile „Offene Dateien“, „Projekt“, „Projektgruppe“; bei Methode
//   die Stufe (innerste … äußerste umgebende Routine); bei Bereichen über Dateien
//   und mit search.fileMasks das Feld „Dateien: *.dfm; !Tests\*“ (#2287); Zähler „n von m“;
//   voriger/nächster Treffer; „In Meldungen“; „Abbrechen“ während der Suche
//   über Dateien; rechts Schließen.
// - Ersetzen-Zeile: Feld „Ersetzen durch“ mit Verlauf, Schalter „AB“ (Schreibweise
//   erhalten, #2285, nur mit search.preserveCase), „Ersetzen“ (aktuellen
//   Treffer ersetzen, zum nächsten springen), „Alle ersetzen“ und „Auswahl …“
//   (Treffer einzeln wählen, Fenster „Atlas-Suche: Ersetzen“).
// - Hinweiszeile, nur wenn es etwas zu sagen gibt: Fehlertext eines
//   ungültigen Ausdrucks (das Suchfeld ist dann rot umrandet) bzw. einer
//   ungültigen Dateimaske (das Maskenfeld), die Vorschau
//   des aktuellen Treffers (alter Text durchgestrichen → neuer Text) und
//   Meldungen wie „12 Ersetzungen in 3 Dateien“.
// Tasten in allen Feldern: Enter nächster Treffer und Liste in den Meldungen
// (OnNext, dann OnList), Umschalt+Enter voriger Treffer, F3 bzw. Umschalt+F3
// wie im Editor, Esc schließt (OnClose). Im Ersetzen-Feld ersetzt Enter den
// aktuellen Treffer, Strg+Enter alle. Pfeil hoch/runter im Such-, Ersetzen- und
// Maskenfeld blättert im Verlauf (TAtlasSearchHistory), Alt+↓ öffnet die
// Liste. Bearbeitungstasten wie Strg+V behalten Such- und Ersetzen-Feld
// selbst (TAtlasSearchCombo, #1243). Jede Änderung an Text, Optionen oder
// Bereich meldet OnQueryChanged.
// Bekommt ein Feld der Leiste den Fokus, meldet OnControlEnter es (der
// Aufrufer prüft, ob die IDE ihn gleich wieder in den Editor holt). Reine
// VCL; gesucht, markiert, ersetzt und gesprungen wird vom Aufrufer
// (Atlas.IDE.Search.Find.Hosting.Commands). Die Listen brauchen ein Fenster: gefüllt wird
// in CreateWnd bzw. sofort, wenn es schon eins gibt; die Verlaufsliste beim
// Aufklappen. Ohne Fenster liest die Leiste Bereich und Stufe aus der
// vorbereiteten Suche statt aus den Listen (Features vor dem Einhängen,
// Delphi 12).
// Aufbau: Die Steuerelemente stehen in TAtlasSearchBarParts (Aufbau TAtlasSearchBarBuilder), die Ereignisse für
// den Aufrufer in TAtlasSearchBarEvents, die Hinweiszeile zeichnet TAtlasSearchInfoLine (alle
// Atlas.IDE.Search.Find.Hosting.BarParts); was die Felder zeigen, hält TAtlasSearchBarFields.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.IDE.Search.Find.Hosting.History,
  Atlas.IDE.Search.Find.Hosting.BarParts,
  Atlas.IDE.Search.Find.Hosting.BarFields,
  Atlas.IDE.Search.Find.Hosting.SnippetMenu,
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Schritt zum nächsten bzw. vorigen Treffer (für Aufrufer ohne BarParts).</summary>
  TAtlasSearchBarStep = Atlas.IDE.Search.Find.Hosting.BarParts.TAtlasSearchBarStep;
  /// <summary>Teile der Leiste nach den Einstellungen (für Aufrufer ohne BarParts).</summary>
  TAtlasSearchBarFeatures = Atlas.IDE.Search.Find.Hosting.BarParts.TAtlasSearchBarFeatures;

  TAtlasSearchBar = class(TCustomPanel)
  private
    FParts: TAtlasSearchBarParts;
    FEvents: TAtlasSearchBarEvents;
    /// <summary>Was die Felder zeigen.</summary>
    FFields: TAtlasSearchBarFields;
    /// <summary>Menü der Regex-Bausteine (#2293).</summary>
    FSnippetMenu: TAtlasSearchSnippetMenu;
    procedure FitWidths;
    procedure RegexContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    /// <summary>Baustein eingefügt: Regex an, Suche bzw. Vorschau neu, Fokus ins Feld.</summary>
    procedure SnippetInserted(ABox: TComboBox);
    procedure ControlEnter(Sender: TObject);
    procedure ControlKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonClick(Sender: TObject);
    function GetFeatures: TAtlasSearchBarFeatures;
    procedure SetFeatures(const AValue: TAtlasSearchBarFeatures);
    function GetReplaceShown: Boolean;
    procedure SetReplaceShown(AValue: Boolean);
    /// <summary>Zeilen ein- bzw. ausblenden und die Höhe danach.</summary>
    procedure UpdateLayout;
    /// <summary>Verlauf merken, dann nächster bzw. voriger Treffer.</summary>
    procedure Step(ABackward: Boolean);
    /// <summary>Enter: im Ersetzen-Feld ersetzen (Strg: alle), sonst nächster bzw. voriger Treffer und Liste.
    /// </summary>
    procedure PressReturn(ASender: TObject; AShift: TShiftState);
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Felder nach AQuery setzen; ALevels sind die umgebenden Routinen (innerste zuerst).</summary>
    procedure Prepare(const AQuery: TAtlasSearchQuery; const ALevels: TArray<string>; AHasSelection: Boolean);
    /// <summary>Suche nach den Feldern der Leiste.</summary>
    function Query: TAtlasSearchQuery;
    /// <summary>Text des Zählers: „3 von 9“, „9 Treffer“, „Keine Treffer“ oder eine Meldung.</summary>
    procedure SetCounter(const AText: string);
    /// <summary>Fehlertext eines ungültigen Ausdrucks ('' = keiner): Suchfeld rot umrandet, Zeile darunter.
    /// </summary>
    procedure SetError(const AText: string);
    /// <summary>Ungültige Dateimaske (#2287): Maskenfeld rot umrandet, Fehlertext nach dem Code; ADetail ist die
    /// betroffene Maske. SetError('') nimmt beides zurück.</summary>
    procedure SetMaskError(AError: TAtlasFileMaskError; const ADetail: string);
    /// <summary>Vorschau des aktuellen Treffers (alter Text durchgestrichen → neuer Text).</summary>
    procedure SetPreview(const ABefore, AAfter: string);
    procedure ClearPreview;
    /// <summary>Meldung in der Hinweiszeile ('' = keine), etwa „12 Ersetzungen in 3 Dateien“.</summary>
    procedure SetNotice(const AText: string);
    /// <summary>Text der Hinweiszeile, wie er gezeichnet wird (für Tests und das Protokoll).</summary>
    function InfoText: string;
    function HasError: Boolean;
    /// <summary>Suche über Dateien läuft: „Abbrechen“ zeigen.</summary>
    procedure SetSearching(AValue: Boolean);
    /// <summary>Schaltfläche „In Meldungen“ (search.resultsInMessages).</summary>
    procedure SetListVisible(AValue: Boolean);
    /// <summary>Verläufe für Such-, Ersetzen- und Maskenfeld (gehören dem Aufrufer; nil = kein Verlauf).</summary>
    procedure SetHistories(ASearch, AReplace, AMasks: TAtlasSearchHistory);
    /// <summary>Vorgabe für das Maskenfeld (search.fileMasks.default), nur in ein leeres Feld.</summary>
    procedure SetDefaultMasks(const AText: string);
    /// <summary>Suchtext (und bei offener Ersetzen-Zeile den Ersatztext) in den Verlauf.</summary>
    procedure Remember;
    /// <summary>Menü der Regex-Bausteine (#2293) unter dem Pfeil am Schalter „.*“ bzw. am Ersetzen-Feld zeigen.
    /// </summary>
    procedure ShowSnippets(AReplace: Boolean);
    /// <summary>Menü für das Such- bzw. Ersetzen-Feld füllen, ohne es zu zeigen; meldet ungültige eigene
    /// Bausteine in der Hinweiszeile.</summary>
    procedure FillSnippets(AReplace: Boolean);
    /// <summary>Fokus ins Suchfeld, Text markiert.</summary>
    procedure FocusText;
    /// <summary>Hat ein Feld der Leiste den Fokus?</summary>
    function HasFocus: Boolean;
    function ReplaceText: string;
    /// <summary>Name des Bereichs in der Auswahlliste („Unit“, „Projekt“ …).</summary>
    class function ScopeCaption(AScope: TAtlasSearchScope): string; static;
    property Features: TAtlasSearchBarFeatures read GetFeatures write SetFeatures;
    /// <summary>Ersetzen-Zeile offen (nur mit Features.Replace).</summary>
    property ReplaceShown: Boolean read GetReplaceShown write SetReplaceShown;
    property Events: TAtlasSearchBarEvents read FEvents;
    property Parts: TAtlasSearchBarParts read FParts;
    property SnippetMenu: TAtlasSearchSnippetMenu read FSnippetMenu;
  end;

implementation

uses
  System.Types,
  Winapi.Windows,
  Vcl.StdCtrls,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Search.Find.Hosting.Services;

/// <summary>Rahmen eines Felds rot (Fehler) oder wie der Hintergrund der Leiste.</summary>
procedure MarkFrame(AFrame: TPanel; ABad: Boolean);
begin
  if ABad then
  begin
    AFrame.ParentBackground := False;
    AFrame.StyleElements := AFrame.StyleElements - [seClient];
    AFrame.Color := TAtlasSearchInfoLine.cErrorColor;
  end
  else
  begin
    AFrame.StyleElements := AFrame.StyleElements + [seClient];
    AFrame.ParentColor := True;
    AFrame.ParentBackground := True;
  end;
end;

/// <summary>Pfeil hoch/runter ohne Alt: blättert im Verlauf (Alt+Pfeil öffnet die Liste).</summary>
function IsHistoryKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := ((AKey = VK_UP) or (AKey = VK_DOWN)) and not (ssAlt in AShift);
end;

procedure FocusBox(ABox: TComboBox);
begin
  if ABox.CanFocus then
  begin
    ABox.SetFocus;
    ABox.SelectAll;
  end;
end;

{ TAtlasSearchBar }

constructor TAtlasSearchBar.Create(AOwner: TComponent);
var
  mHandlers: TAtlasSearchBarHandlers;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  ShowCaption := False;
  ShowHint := True;
  FEvents := TAtlasSearchBarEvents.Create(Self);
  FFields := TAtlasSearchBarFields.Create(FEvents);
  mHandlers := Default(TAtlasSearchBarHandlers);
  mHandlers.OnChanged := FFields.Changed;
  mHandlers.OnReplaceChanged := FFields.ReplaceChanged;
  mHandlers.OnDropDown := FFields.HistoryDropDown;
  mHandlers.OnEnter := ControlEnter;
  mHandlers.OnKeyDown := ControlKeyDown;
  mHandlers.OnButton := ButtonClick;
  FParts := TAtlasSearchBarBuilder.Build(Self, mHandlers,
    function(AValue: Integer): Integer
    begin
      Result := ScaleValue(AValue);
    end);
  FFields.Parts := FParts;
  FSnippetMenu := TAtlasSearchSnippetMenu.Create(Self);
  FSnippetMenu.OnInserted := SnippetInserted;
  // Rechtsklick auf „.*“ öffnet die Bausteine (#2293).
  FParts.RegexBox.OnContextPopup := RegexContextPopup;
  UpdateLayout;
end;

destructor TAtlasSearchBar.Destroy;
begin
  // Die Steuerelemente gehören der Leiste und gehen mit ihr; die Felder halten nur Verweise darauf.
  FreeAndNil(FFields);
  inherited Destroy;
end;

procedure TAtlasSearchBar.FitWidths;
const
  // Zur Textbreite: Kästchen samt Abstand bzw. Rand des Knopfs (logische Pixel).
  cCheckBoxExtra = 24;
  cButtonExtra = 20;
var
  mBoxes: TArray<TCheckBox>;
  mBox: TCheckBox;
  mButtons: TArray<TButton>;
  mButton: TButton;
begin
  Canvas.Font := Font;
  mBoxes := [FParts.CaseBox, FParts.WholeBox, FParts.IdentifierBox, FParts.RegexBox, FParts.PreserveCaseBox];
  for mBox in mBoxes do
  begin
    mBox.Width := Canvas.TextWidth(mBox.Caption) + ScaleValue(cCheckBoxExtra);
  end;
  mButtons := [FParts.ListButton, FParts.CancelButton, FParts.ReplaceOneButton, FParts.ReplaceAllButton,
    FParts.ChooseButton];
  for mButton in mButtons do
  begin
    mButton.Width := Canvas.TextWidth(mButton.Caption) + ScaleValue(cButtonExtra);
  end;
end;

procedure TAtlasSearchBar.ControlEnter(Sender: TObject);
begin
  if Assigned(FEvents.OnControlEnter) and (Sender is TWinControl) then
  begin
    FEvents.OnControlEnter(TWinControl(Sender));
  end;
end;

procedure TAtlasSearchBar.ControlKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mKey: Word;
begin
  // Offene Auswahlliste: Enter, Esc und die Pfeile gehören ihr.
  if (Sender is TComboBox) and TComboBox(Sender).DroppedDown then
  begin
    Exit;
  end;
  mKey := Key;
  // Alt+↓ auf dem Schalter „.*“: Bausteine (#2293).
  if (Sender = FParts.RegexBox) and (mKey = VK_DOWN) and (ssAlt in Shift) and FFields.Features.Regex then
  begin
    Key := 0;
    ShowSnippets(False);
    Exit;
  end;
  // Pfeil hoch/runter im Such- bzw. Ersetzen-Feld: Verlauf (Alt+↓ öffnet die Liste wie gewohnt).
  if IsHistoryKey(mKey, Shift) and
    ((Sender = FParts.TextEdit) or (Sender = FParts.ReplaceEdit) or (Sender = FParts.MaskEdit)) then
  begin
    Key := 0;
    FFields.StepHistory(TAtlasSearchCombo(Sender), mKey = VK_UP);
    Exit;
  end;
  case mKey of
    VK_RETURN:
      begin
        Key := 0;
        PressReturn(Sender, Shift);
      end;
    VK_F3:
      begin
        Key := 0;
        Step(ssShift in Shift);
      end;
    VK_ESCAPE:
      begin
        Key := 0;
        TAtlasCalls.Call(FEvents.OnClose);
      end;
  else
    // Übrige Tasten gehören dem Feld.
  end;
end;

procedure TAtlasSearchBar.ButtonClick(Sender: TObject);
var
  mEvent: TProc;
begin
  if FEvents.RememberingButton(FParts, Sender, mEvent) then
  begin
    Remember;
    TAtlasCalls.Call(mEvent);
  end
  else if Sender = FParts.ToggleButton then
  begin
    ReplaceShown := not ReplaceShown;
    if ReplaceShown then
    begin
      FocusBox(FParts.ReplaceEdit);
    end
    else
    begin
      FocusBox(FParts.TextEdit);
    end;
    TAtlasCalls.Call(FEvents.OnReplaceShown);
  end
  else if (Sender = FParts.PreviousButton) or (Sender = FParts.NextButton) then
  begin
    Step(Sender = FParts.PreviousButton);
  end
  else if (Sender = FParts.RegexMenuButton) or (Sender = FParts.ReplaceMenuButton) then
  begin
    ShowSnippets(Sender = FParts.ReplaceMenuButton);
  end
  else if Sender = FParts.CancelButton then
  begin
    TAtlasCalls.Call(FEvents.OnCancel);
  end
  else if Sender = FParts.CloseButton then
  begin
    TAtlasCalls.Call(FEvents.OnClose);
  end;
end;

function TAtlasSearchBar.GetFeatures: TAtlasSearchBarFeatures;
begin
  Result := FFields.Features;
end;

procedure TAtlasSearchBar.SetFeatures(const AValue: TAtlasSearchBarFeatures);
begin
  FFields.Features := AValue;
  if not AValue.Regex then
  begin
    FParts.RegexBox.Checked := False;
    ClearPreview;
  end;
  FFields.UpdateStates;
  UpdateLayout;
  if HandleAllocated and not FFields.Pending then
  begin
    // Bereiche neu aufbauen (Dateien ein/aus), Auswahl beibehalten.
    FFields.Reapply;
  end;
end;

function TAtlasSearchBar.GetReplaceShown: Boolean;
begin
  Result := FFields.ReplaceShown;
end;

procedure TAtlasSearchBar.SetReplaceShown(AValue: Boolean);
var
  mShown: Boolean;
begin
  mShown := AValue and FFields.Features.Replace;
  if mShown = FFields.ReplaceShown then
  begin
    Exit;
  end;
  FFields.ReplaceShown := mShown;
  if not FFields.ReplaceShown then
  begin
    ClearPreview;
  end;
  UpdateLayout;
end;

procedure TAtlasSearchBar.UpdateLayout;
begin
  Height := FFields.Arrange * ScaleValue(TAtlasSearchBarBuilder.cRowHeight);
end;

procedure TAtlasSearchBar.Step(ABackward: Boolean);
begin
  Remember;
  if Assigned(FEvents.OnStep) then
  begin
    FEvents.OnStep(ABackward);
  end;
end;

procedure TAtlasSearchBar.PressReturn(ASender: TObject; AShift: TShiftState);
begin
  if ASender = FParts.ReplaceEdit then
  begin
    Remember;
    if ssCtrl in AShift then
    begin
      TAtlasCalls.Call(FEvents.OnReplaceAll);
    end
    else
    begin
      TAtlasCalls.Call(FEvents.OnReplace);
    end;
    Exit;
  end;
  Step(ssShift in AShift);
  if not (ssShift in AShift) and FParts.ListButton.Visible then
  begin
    TAtlasCalls.Call(FEvents.OnList);
  end;
end;

procedure TAtlasSearchBar.CreateWnd;
begin
  inherited CreateWnd;
  FitWidths;
  if FFields.Pending then
  begin
    FFields.Apply;
  end;
end;

procedure TAtlasSearchBar.Prepare(const AQuery: TAtlasSearchQuery; const ALevels: TArray<string>;
  AHasSelection: Boolean);
begin
  FFields.Prepare(AQuery, ALevels, AHasSelection);
  if HandleAllocated then
  begin
    FFields.Apply;
  end;
end;

function TAtlasSearchBar.Query: TAtlasSearchQuery;
begin
  Result := FFields.Query;
end;

procedure TAtlasSearchBar.SetCounter(const AText: string);
begin
  FParts.CounterLabel.Caption := AText;
end;

procedure TAtlasSearchBar.SetError(const AText: string);
begin
  if AText <> '' then
  begin
    FParts.InfoLine.ShowError(AText);
  end
  else
  begin
    FParts.InfoLine.ClearError;
  end;
  MarkFrame(FParts.TextFrame, AText <> '');
  MarkFrame(FParts.MaskFrame, False);
  UpdateLayout;
end;

procedure TAtlasSearchBar.SetMaskError(AError: TAtlasFileMaskError; const ADetail: string);
var
  mText: string;
begin
  case AError of
    TAtlasFileMaskError.EmptyExclude:
      mText := TAtlasFindStrings.Text(TAtlasFindTextId.SearchMasksEmptyExclude);
    TAtlasFileMaskError.InvalidChar:
      mText := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchMasksInvalidChar, [ADetail]);
    TAtlasFileMaskError.InvalidPattern:
      mText := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchMasksInvalidPattern, [ADetail]);
  else
    mText := '';
  end;
  if mText = '' then
  begin
    SetError('');
    Exit;
  end;
  FParts.InfoLine.ShowErrorText(mText);
  MarkFrame(FParts.TextFrame, False);
  MarkFrame(FParts.MaskFrame, True);
  UpdateLayout;
end;

procedure TAtlasSearchBar.SetPreview(const ABefore, AAfter: string);
begin
  FParts.InfoLine.ShowPreview(ABefore, AAfter);
  UpdateLayout;
end;

procedure TAtlasSearchBar.ClearPreview;
begin
  FParts.InfoLine.ClearPreview;
  UpdateLayout;
end;

procedure TAtlasSearchBar.SetNotice(const AText: string);
begin
  if FParts.InfoLine.IsError then
  begin
    Exit;
  end;
  FParts.InfoLine.ShowNotice(AText);
  UpdateLayout;
end;

function TAtlasSearchBar.InfoText: string;
begin
  Result := FParts.InfoLine.Content;
end;

function TAtlasSearchBar.HasError: Boolean;
begin
  Result := FParts.InfoLine.IsError;
end;

procedure TAtlasSearchBar.SetSearching(AValue: Boolean);
begin
  FParts.CancelButton.Visible := AValue;
end;

procedure TAtlasSearchBar.SetListVisible(AValue: Boolean);
begin
  FParts.ListButton.Visible := AValue;
end;

procedure TAtlasSearchBar.SetHistories(ASearch, AReplace, AMasks: TAtlasSearchHistory);
begin
  FParts.TextEdit.History := ASearch;
  FParts.ReplaceEdit.History := AReplace;
  FParts.MaskEdit.History := AMasks;
end;

procedure TAtlasSearchBar.SetDefaultMasks(const AText: string);
begin
  FFields.SetDefaultMasks(AText);
end;

procedure TAtlasSearchBar.Remember;
var
  mMasks: TAtlasFileMasks;
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  if FParts.TextEdit.History <> nil then
  begin
    FParts.TextEdit.History.Remember(FParts.TextEdit.Text);
  end;
  if FFields.ReplaceShown and (FParts.ReplaceEdit.History <> nil) then
  begin
    FParts.ReplaceEdit.History.Remember(FParts.ReplaceEdit.Text);
  end;
  // Nur gültige Masken: Eine ungültige im Verlauf wäre beim Blättern wieder rot.
  if (FParts.MaskEdit.History <> nil) and (FFields.MaskText <> '') and
    FindLogic.ParseMasks(FFields.MaskText, mMasks, mError, mDetail) then
  begin
    FParts.MaskEdit.History.Remember(FFields.MaskText);
  end;
end;

procedure TAtlasSearchBar.RegexContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  if FFields.Features.Regex then
  begin
    Handled := True;
    ShowSnippets(False);
  end;
end;

procedure TAtlasSearchBar.FillSnippets(AReplace: Boolean);
var
  mBox: TComboBox;
  mInvalid: string;
begin
  mBox := FParts.TextEdit;
  if AReplace then
  begin
    mBox := FParts.ReplaceEdit;
  end;
  // Im Modus „Bezeichner“ fallen Kommentare und Strings heraus, auch mit Regex.
  mInvalid := FSnippetMenu.Fill(mBox, AReplace, FFields.Features.RegexSnippets, FParts.IdentifierBox.Checked);
  // Ungültige eigene Bausteine nicht still weglassen, sondern nennen.
  if mInvalid <> '' then
  begin
    SetNotice(TAtlasFindStrings.Fmt(TAtlasFindTextId.SnippetInvalid, [mInvalid]));
  end;
end;

procedure TAtlasSearchBar.ShowSnippets(AReplace: Boolean);
var
  mAnchor: TControl;
begin
  FillSnippets(AReplace);
  mAnchor := FParts.RegexMenuButton;
  if AReplace then
  begin
    mAnchor := FParts.ReplaceMenuButton;
  end;
  if mAnchor.Parent <> nil then
  begin
    FSnippetMenu.Popup(mAnchor.ClientToScreen(Point(0, mAnchor.Height)));
  end;
end;

procedure TAtlasSearchBar.SnippetInserted(ABox: TComboBox);
var
  mCaret: Integer;
begin
  mCaret := ABox.SelStart;
  if ABox = FParts.ReplaceEdit then
  begin
    // Ersatz-Bausteine gelten nur mit Regex.
    if not FParts.RegexBox.Checked then
    begin
      FParts.RegexBox.Checked := True;
    end;
    FFields.ReplaceChanged(ABox);
  end
  else if not FParts.RegexBox.Checked then
  begin
    // Klick setzt den Haken und meldet die geänderte Suche (OnClick).
    FParts.RegexBox.Checked := True;
  end
  else
  begin
    FFields.Changed(ABox);
  end;
  if ABox.CanFocus and Showing then
  begin
    // Der Fokus markiert den ganzen Text: Schreibmarke danach wieder hinter den Baustein.
    ABox.SetFocus;
    ABox.SelStart := mCaret;
    ABox.SelLength := 0;
  end;
end;

procedure TAtlasSearchBar.FocusText;
begin
  FocusBox(FParts.TextEdit);
end;

function TAtlasSearchBar.HasFocus: Boolean;
var
  mFocused: HWND;
begin
  mFocused := Winapi.Windows.GetFocus;
  Result := HandleAllocated and (mFocused <> 0) and ((mFocused = Handle) or IsChild(Handle, mFocused));
end;

function TAtlasSearchBar.ReplaceText: string;
begin
  Result := FParts.ReplaceEdit.Text;
end;

class function TAtlasSearchBar.ScopeCaption(AScope: TAtlasSearchScope): string;
begin
  Result := TAtlasSearchBarFields.ScopeCaption(AScope);
end;

end.

/// <summary>Suchleiste der Atlas-Suche am unteren Rand des Editors mit Such- und Ersetzen-Zeile.</summary>
/// <remarks>
/// Suchleiste der Atlas-Suche (#877, #878, #893): Zeilen am unteren Rand des
/// Editors (statt des früheren Suchdialogs).
/// - Suchzeile in Gruppen, die als Ganzes umbrechen, wenn der Editor schmal ist (#3552; Umbruch über
///   IAtlasFindLogic.BarPlaces, Trennstrich zwischen Gruppen derselben Zeile), von links: Knopf zum Auf- und
///   Zuklappen der Ersetzen-Zeile (nur mit search.replace), Suchfeld mit Verlauf und Hinweistext „Suchen“,
///   voriger/nächster Treffer, Zähler „n von m“ (ohne Treffer „0 von 0“ und das Suchfeld rot umrandet);
///   Optionen als Umschalter (Text im Tooltip) Aa Groß-/Kleinschreibung, ab ganzes Wort, Id Bezeichner statt Text,
///   „.*“ (Regex, nur mit search.regex) und „Wert“ (#2607, nur mit search.value); Bereich Unit, Methode, Auswahl
///   (nur mit Auswahl) und mit search.multiFile „Offene Dateien“, „Projekt“, „Projektgruppe“; bei Methode
///   die Stufe (innerste … äußerste umgebende Routine); bei Bereichen über Dateien
///   und mit search.fileMasks das Feld „Dateien: *.dfm; !Tests\*“ (#2287); „Alle markieren“ (#2284, mit
///   search.selectAll); „In Meldungen“; „Abbrechen“ während der Suche über Dateien; oben rechts Schließen.
/// - Ersetzen-Zeile: Feld mit Hinweistext „Ersetzen durch“ und Verlauf, Schalter „AB“ (Schreibweise
///   erhalten, #2285, nur mit search.preserveCase), „Ersetzen“ (aktuellen
///   Treffer ersetzen, zum nächsten springen), „Alle ersetzen“ und „Auswahl …“
///   (Treffer einzeln wählen, Fenster „Atlas-Suche: Ersetzen“).
/// - Hinweiszeile, nur wenn es etwas zu sagen gibt: Fehlertext eines
///   ungültigen Ausdrucks (das Suchfeld ist dann rot umrandet) bzw. einer
///   ungültigen Dateimaske (das Maskenfeld), die Vorschau
///   des aktuellen Treffers (alter Text durchgestrichen → neuer Text) und
///   Meldungen wie „12 Ersetzungen in 3 Dateien“.
/// Tasten in allen Feldern: Enter nächster Treffer und Liste in den Meldungen
/// (OnNext, dann OnList), Umschalt+Enter voriger Treffer, F3 bzw. Umschalt+F3
/// wie im Editor, Esc schließt (OnClose), keys.searchSelectAll (Alt+Enter) markiert alle Treffer
/// (OnSelectAll), keys.searchKeepResults hält die Liste fest (OnKeep). Im Ersetzen-Feld ersetzt Enter den
/// aktuellen Treffer, Strg+Enter alle. Pfeil hoch/runter im Such-, Ersetzen- und
/// Maskenfeld blättert im Verlauf (TAtlasSearchHistory), Alt+↓ öffnet die
/// Liste. Bearbeitungstasten wie Strg+V behalten Such- und Ersetzen-Feld
/// selbst (TAtlasSearchCombo, #1243). Jede Änderung an Text, Optionen oder
/// Bereich meldet OnQueryChanged.
/// Bekommt ein Feld der Leiste den Fokus, meldet OnControlEnter es (der
/// Aufrufer prüft, ob die IDE ihn gleich wieder in den Editor holt). Reine
/// VCL; gesucht, markiert, ersetzt und gesprungen wird vom Aufrufer
/// (Atlas.IDE.Search.Find.Hosting.Commands). Die Listen brauchen ein Fenster: gefüllt wird
/// in CreateWnd bzw. sofort, wenn es schon eins gibt; die Verlaufsliste beim
/// Aufklappen. Ohne Fenster liest die Leiste Bereich und Stufe aus der
/// vorbereiteten Suche statt aus den Listen (Features vor dem Einhängen,
/// Delphi 12).
/// Aufbau: Die Steuerelemente stehen in TAtlasSearchBarParts (Aufbau TAtlasSearchBarBuilder), die Ereignisse für
/// den Aufrufer in TAtlasSearchBarEvents, die Hinweiszeile zeichnet TAtlasSearchInfoLine (alle
/// Atlas.IDE.Search.Find.Hosting.BarParts); was die Felder zeigen, hält TAtlasSearchBarFields.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Bar;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.IDE.Search.Find.Hosting.History,
  Atlas.IDE.Search.Find.Hosting.BarParts,
  Atlas.IDE.Search.Find.Hosting.BarFields,
  Atlas.IDE.Search.Find.Hosting.BarArrange,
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
    /// <summary>Umbruch der Suchzeile und roter Rahmen des Suchfelds (#3552); gehört der Leiste.</summary>
    FArrange: TAtlasSearchBarArrange;
    /// <summary>Tasten in Such-, Ersetzen- und Maskenfeld: Enter, Umschalt+Enter, Esc, Festhalten und Alle
    /// markieren.</summary>
    procedure ControlKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Klick auf einen Knopf der Leiste: löst das passende Ereignis aus oder klappt die
    /// Ersetzen-Zeile.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Liefert die Freigaben der Leiste (Ersetzen, Regex, Dateien, Masken, Wert).</summary>
    function GetFeatures: TAtlasSearchBarFeatures;
    /// <summary>Setzt die Freigaben und schaltet Optionen ab, die nicht mehr erlaubt sind.</summary>
    procedure SetFeatures(const AValue: TAtlasSearchBarFeatures);
    /// <summary>Liefert, ob die Ersetzen-Zeile offen ist.</summary>
    function GetReplaceShown: Boolean;
    /// <summary>Öffnet oder schließt die Ersetzen-Zeile; ohne Freigabe für Ersetzen bleibt sie zu.</summary>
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
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Felder nach AQuery setzen; ALevels sind die umgebenden Routinen (innerste zuerst).</summary>
    procedure Prepare(const AQuery: TAtlasSearchQuery; const ALevels: TArray<string>; AHasSelection: Boolean);
    /// <summary>Suche nach den Feldern der Leiste.</summary>
    function Query: TAtlasSearchQuery;
    /// <summary>Text des Zählers: „3 von 9“, „9 Treffer“, „0 von 0“ oder eine Meldung; ANoHits umrandet das
    /// Suchfeld rot (#3552).</summary>
    procedure SetCounter(const AText: string; ANoHits: Boolean);
    /// <summary>Fehlertext eines ungültigen Ausdrucks ('' = keiner): Suchfeld rot umrandet, Zeile darunter.
    /// APlain: Text so zeigen, ohne „Ungültiger Ausdruck“ davor (kein Wert, #2607).</summary>
    procedure SetError(const AText: string; APlain: Boolean);
    /// <summary>Ungültige Dateimaske (#2287): Maskenfeld rot umrandet, Fehlertext nach dem Code; ADetail ist die
    /// betroffene Maske. SetError('', False) nimmt beides zurück.</summary>
    procedure SetMaskError(AError: TAtlasFileMaskError; const ADetail: string);
    /// <summary>Vorschau des aktuellen Treffers (alter Text durchgestrichen → neuer Text).</summary>
    procedure SetPreview(const ABefore, AAfter: string);
    /// <summary>Entfernt die Vorschau der Ersetzung aus der Hinweiszeile und richtet die Leiste neu aus.</summary>
    procedure ClearPreview;
    /// <summary>Meldung in der Hinweiszeile ('' = keine), etwa „12 Ersetzungen in 3 Dateien“.</summary>
    procedure SetNotice(const AText: string);
    /// <summary>Text der Hinweiszeile, wie er gezeichnet wird (für Tests und das Protokoll).</summary>
    function InfoText: string;
    /// <summary>Zeigt die Hinweiszeile einen Fehler (ungültiger Ausdruck)?</summary>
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
    /// <summary>Fokus ins Suchfeld, Text markiert.</summary>
    procedure FocusText;
    /// <summary>Hat ein Feld der Leiste den Fokus?</summary>
    function HasFocus: Boolean;
    /// <summary>Text im Ersetzen-Feld.</summary>
    function ReplaceText: string;
    /// <summary>Name des Bereichs in der Auswahlliste („Unit“, „Projekt“ …).</summary>
    class function ScopeCaption(AScope: TAtlasSearchScope): string; static;
    /// <summary>Freigaben der Leiste: welche Optionen, Bereiche und Zeilen sie anbietet.</summary>
    property Features: TAtlasSearchBarFeatures read GetFeatures write SetFeatures;
    /// <summary>Ersetzen-Zeile offen (nur mit Features.Replace).</summary>
    property ReplaceShown: Boolean read GetReplaceShown write SetReplaceShown;
    /// <summary>Ereignisse der Leiste an den Aufrufer.</summary>
    property Events: TAtlasSearchBarEvents read FEvents;
    /// <summary>Steuerelemente der Leiste.</summary>
    property Parts: TAtlasSearchBarParts read FParts;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Hosting.BarSnippets;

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
  mHandlers.OnEnter := FEvents.ControlEnter;
  mHandlers.OnKeyDown := ControlKeyDown;
  mHandlers.OnButton := ButtonClick;
  FParts := TAtlasSearchBarBuilder.Build(Self, mHandlers,
    function(AValue: Integer): Integer
    begin
      Result := ScaleValue(AValue);
    end);
  FFields.Parts := FParts;
  FArrange := TAtlasSearchBarArrange.Create(Self, FParts,
    function(AValue: Integer): Integer
    begin
      Result := ScaleValue(AValue);
    end,
    procedure
    begin
      UpdateLayout;
    end);
  // Regex-Bausteine (#2293) an „.*“ und am Ersetzen-Feld; gehören der Leiste.
  TAtlasSearchBarSnippets.Create(Self, FFields,
    procedure(AText: string)
    begin
      SetNotice(AText);
    end);
  UpdateLayout;
end;

destructor TAtlasSearchBar.Destroy;
begin
  // Die Steuerelemente gehören der Leiste und gehen mit ihr; die Felder halten nur Verweise darauf. Der Umbruch geht
  // zuerst: Er löst seine Ereignisse an Gruppen und Suchzeile, bevor diese beim Abbau neu ausrichten.
  FreeAndNil(FArrange);
  FreeAndNil(FFields);
  inherited Destroy;
end;

procedure TAtlasSearchBar.ControlKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mKey: Word;
  mEvent: TProc;
begin
  // Offene Auswahlliste: Enter, Esc und die Pfeile gehören ihr.
  if (Sender is TComboBox) and TComboBox(Sender).DroppedDown then
  begin
    Exit;
  end;
  mKey := Key;
  // Einstellbare Tasten vor Enter: Festhalten Strg+Umschalt+Enter, Alle markieren Alt+Enter.
  if FEvents.KeyEvent(FParts, ShortCut(mKey, Shift), mEvent) then
  begin
    Key := 0;
    Remember;
    TAtlasCalls.Call(mEvent);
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
  if not AValue.Value then
  begin
    FParts.ValueBox.Checked := False;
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
var
  mLines: Integer;
begin
  if (FArrange = nil) or FArrange.Arranging then
  begin
    Exit;
  end;
  FArrange.Arranging := True;
  try
    FArrange.LaidWidth := Width;
    mLines := FArrange.SearchRowLines;
    // Arrange zählt die Suchzeile als eine; jede weitere Zeile der umgebrochenen Suchzeile kommt dazu.
    Height := (FFields.Arrange + mLines - 1) * ScaleValue(TAtlasSearchBarBuilder.cRowHeight);
  finally
    FArrange.Arranging := False;
  end;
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

procedure TAtlasSearchBar.Resize;
begin
  inherited Resize;
  // Erst beim Einhängen kommt die echte Breite (erstes Strg+F): neu umbrechen, sonst bleibt die Leiste hoch.
  if (FArrange <> nil) and (Width <> FArrange.LaidWidth) then
  begin
    UpdateLayout;
  end;
end;

procedure TAtlasSearchBar.CreateWnd;
begin
  inherited CreateWnd;
  Canvas.Font := Font;
  FArrange.FitWidths(Canvas);
  UpdateLayout;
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

procedure TAtlasSearchBar.SetCounter(const AText: string; ANoHits: Boolean);
begin
  FParts.CounterLabel.Caption := AText;
  FArrange.SetNoHits(ANoHits);
  UpdateLayout;
end;

procedure TAtlasSearchBar.SetError(const AText: string; APlain: Boolean);
begin
  if (AText <> '') and APlain then
  begin
    FParts.InfoLine.ShowErrorText(AText);
  end
  else if AText <> '' then
  begin
    FParts.InfoLine.ShowError(AText);
  end
  else
  begin
    FParts.InfoLine.ClearError;
  end;
  FArrange.MarkText(AText <> '');
  TAtlasSearchBarArrange.MarkFrame(FParts.MaskFrame, False);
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
    SetError('', False);
    Exit;
  end;
  FParts.InfoLine.ShowErrorText(mText);
  FArrange.MarkText(False);
  TAtlasSearchBarArrange.MarkFrame(FParts.MaskFrame, True);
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

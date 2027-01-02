/// <summary>Steuerelemente der Suchleiste, ihre Ereignisse und der Aufbau der Zeilen.</summary>
/// <remarks>
/// Steuerelemente der Suchleiste (#877, #878, #893) und ihr Aufbau, reine VCL:
/// Such- bzw. Ersetzen-Feld mit Verlauf (TAtlasSearchCombo, #1243),
/// Hinweiszeile (TAtlasSearchInfoLine), Ereignisse für den Aufrufer
/// (TAtlasSearchBarEvents), die Steuerelemente selbst (TAtlasSearchBarParts)
/// und der Aufbau der Zeilen (TAtlasSearchBarBuilder). Was die Felder zeigen,
/// hält TAtlasSearchBarFields, die Leiste selbst ist TAtlasSearchBar.
/// Die Suchzeile besteht aus Gruppen (TAtlasSearchBarGroup, #3552), die als Ganzes umbrechen: Suchfeld mit ↑, ↓
/// und Zähler; Optionen als Umschalter (Aa, ab, Id, .*, Wert); Bereich mit Masken und Stufe; Knöpfe. Lage,
/// Trennstriche und Schließen setzt TAtlasSearchBarArrange (…Hosting.BarArrange); statt
/// Beschriftungen tragen die Felder Hinweistexte.</remarks>
unit Atlas.IDE.Search.Find.Hosting.BarParts;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.ToggleButton,
  Atlas.IDE.Search.Find.Hosting.History,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasSearchBarStep = reference to procedure(ABackward: Boolean);

{$SCOPEDENUMS ON}
  /// <summary>Gruppen der Suchzeile in ihrer Reihenfolge; jede bricht als Ganzes um (#3552).</summary>
  TAtlasSearchBarGroupKind = (Find, Options, Scope, Commands);
{$SCOPEDENUMS OFF}

  /// <summary>Panel einer Gruppe der Suchzeile. Richtet es seine Elemente neu aus (eines sichtbar geworden, Zähler
  /// mit neuem Text), meldet es OnRealigned: Die Leiste bricht dann neu um.</summary>
  TAtlasSearchBarGroup = class(TPanel)
  private
    FOnRealigned: TNotifyEvent;
  protected
    procedure AlignControls(AControl: TControl; var Rect: TRect); override;
  public
    /// <summary>Breite der sichtbaren Elemente samt Rändern; 0 = nichts sichtbar.</summary>
    function ContentWidth: Integer;
    /// <summary>Wird ausgelöst, nachdem die Gruppe ihre Elemente neu ausgerichtet hat.</summary>
    property OnRealigned: TNotifyEvent read FOnRealigned write FOnRealigned;
  end;

  /// <summary>Teile der Leiste nach den Einstellungen (#893); Vorgabe (Default) alles aus.</summary>
  TAtlasSearchBarFeatures = record
    /// <summary>search.replace: Ersetzen-Zeile und Knopf zum Aufklappen.</summary>
    Replace: Boolean;
    /// <summary>search.regex: Option „.*“ und Vorschau.</summary>
    Regex: Boolean;
    /// <summary>search.multiFile: Bereiche über Dateien.</summary>
    MultiFile: Boolean;
    /// <summary>search.fileMasks (#2287): Maskenfeld für die Bereiche über Dateien.</summary>
    FileMasks: Boolean;
    /// <summary>search.preserveCase (#2285): Schalter „AB“ (Schreibweise erhalten) in der Ersetzen-Zeile.</summary>
    PreserveCase: Boolean;
    /// <summary>search.value (#2607): Schalter „Wert“ (Zahlen und Farben in allen Schreibweisen).</summary>
    Value: Boolean;
    /// <summary>search.history.vcs (#2289): Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“.</summary>
    VcsHistory: Boolean;
    /// <summary>search.regexSnippets (#2293): eigene Regex-Bausteine als JSON-Text; '' oder '[]' = keine.</summary>
    RegexSnippets: string;
    /// <summary>Freigaben mit Ersetzen, Regex, Dateien und Masken; Schreibweise erhalten, Wert und Verlauf
    /// aus.</summary>
    class function Create(AReplace, ARegex, AMultiFile, AFileMasks: Boolean): TAtlasSearchBarFeatures; static;
  end;

  /// <summary>Such- bzw. Ersetzen-Feld mit Verlauf, das Bearbeitungstasten (Strg+V/C/X/A/Z/Y, Entf, Umschalt+Einfg …)
  /// selbst behält (#1243). Sonst prüft das Editorfenster der IDE sie zuerst als eigene Tastenkürzel und fügt etwa in
  /// den Editor ein. CN_KEYDOWN des inneren Eingabefelds kommt bei der Combobox an.</summary>
  TAtlasSearchCombo = class(TComboBox)
  private
    FHistory: TAtlasSearchHistory;
    /// <summary>Behält Tastenkürzel des Feldes, bevor das Formular sie als Menütaste auswertet.</summary>
    procedure CNKeyDown(var Message: TWMKeyDown); message CN_KEYDOWN;
  public
    /// <summary>Verlauf des Felds (gehört dem Aufrufer; nil = kein Verlauf).</summary>
    property History: TAtlasSearchHistory read FHistory write FHistory;
    /// <summary>Bleibt die Taste im Feld, statt als Tastenkürzel der IDE zu gelten?</summary>
    class function KeepsKey(AKey: Word; AShift: TShiftState): Boolean; static;
  end;

  /// <summary>Hinweiszeile: Fehlertext eines ungültigen Ausdrucks, Vorschau des aktuellen Treffers (alter Text
  /// durchgestrichen → neuer Text) und Meldungen.</summary>
  TAtlasSearchInfoLine = class(TPaintBox)
  public const
    /// <summary>Farbe eines Fehlers (Text der Zeile, Rahmen des Suchfelds).</summary>
    cErrorColor = TColor($0000C0);
  private type
{$SCOPEDENUMS ON}
    TKind = (None, Error, Notice);
{$SCOPEDENUMS OFF}
  private
    FKind: TKind;
    FMessage: string;
    FBefore: string;
    FAfter: string;
    FHasPreview: Boolean;
  protected
    procedure Paint; override;
  public
    /// <summary>Zeigt AText als Fehler des regulären Ausdrucks.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Fehler mit fertigem Text (etwa eine ungültige Dateimaske), ohne den Rahmen „Ungültiger Ausdruck“.
    /// </summary>
    procedure ShowErrorText(const AText: string);
    /// <summary>Entfernt einen angezeigten Fehler.</summary>
    procedure ClearError;
    /// <summary>Zeigt die Vorschau der Ersetzung von ABefore nach AAfter.</summary>
    procedure ShowPreview(const ABefore, AAfter: string);
    /// <summary>Entfernt die Vorschau der Ersetzung.</summary>
    procedure ClearPreview;
    /// <summary>Meldung ('' = keine); bei einem Fehler ohne Wirkung.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Text der Zeile, wie er gezeichnet wird.</summary>
    function Content: string;
    /// <summary>Zeigt die Zeile gerade einen Fehler?</summary>
    function IsError: Boolean;
    /// <summary>Gibt es etwas zu zeigen?</summary>
    function HasContent: Boolean;
  end;

  /// <summary>Steuerelemente der Leiste (gehören der Leiste; auch für Tests). Ein Record: Nach dem Aufbau
  /// ändern sich die Verweise nicht mehr, Leiste und Felder halten dieselben.</summary>
  TAtlasSearchBarParts = record
    SearchRow: TPanel;
    ReplaceRow: TPanel;
    InfoRow: TPanel;
    /// <summary>Gruppen der Suchzeile (#3552) und der Trennstrich vor jeder (sichtbar nur mitten in einer Zeile).
    /// </summary>
    Groups: array[TAtlasSearchBarGroupKind] of TAtlasSearchBarGroup;
    Separators: array[TAtlasSearchBarGroupKind] of TBevel;
    ToggleButton: TButton;
    TextFrame: TPanel;
    TextEdit: TAtlasSearchCombo;
    CaseBox: TAtlasToggleButton;
    WholeBox: TAtlasToggleButton;
    IdentifierBox: TAtlasToggleButton;
    RegexBox: TAtlasToggleButton;
    /// <summary>Pfeil am Schalter „.*“: Menü der Regex-Bausteine (#2293).</summary>
    RegexMenuButton: TButton;
    /// <summary>„Wert“ (#2607): Suchtext als Wert in allen Schreibweisen.</summary>
    ValueBox: TAtlasToggleButton;
    ScopeBox: TComboBox;
    /// <summary>Dateimasken (#2287), nur bei Bereichen über Dateien; im Rahmen (rot bei ungültiger Maske).</summary>
    MaskFrame: TPanel;
    MaskEdit: TAtlasSearchCombo;
    LevelBox: TComboBox;
    CounterLabel: TLabel;
    PreviousButton: TButton;
    NextButton: TButton;
    /// <summary>„Alle markieren“ (#2284): jeder Treffer eine Mehrfachmarke; Tag = Taste (keys.searchSelectAll).
    /// </summary>
    SelectAllButton: TButton;
    ListButton: TButton;
    /// <summary>„Festhalten“ (#2292): Liste im Reiter „Atlas-Suche“ als eigenen Reiter ablegen. Tag trägt die
    /// Taste (TShortCut; 0 = keine).</summary>
    KeepButton: TButton;
    CancelButton: TButton;
    /// <summary>„Zuletzt entfernt“ (#2289): Unterschied des jüngsten Commits, der den Suchtext herausgenommen hat;
    /// sichtbar, sobald die Suche im Verlauf einen fand.</summary>
    LastRemovedButton: TButton;
    CloseButton: TButton;
    ReplaceEdit: TAtlasSearchCombo;
    /// <summary>Pfeil am Ersetzen-Feld: Menü der Ersatz-Bausteine (#2293).</summary>
    ReplaceMenuButton: TButton;
    /// <summary>„AB“: Schreibweise des Treffers beim Ersetzen erhalten (#2285).</summary>
    PreserveCaseBox: TAtlasToggleButton;
    ReplaceOneButton: TButton;
    ReplaceAllButton: TButton;
    ChooseButton: TButton;
    InfoLine: TAtlasSearchInfoLine;
  end;

  /// <summary>Ereignisse der Leiste für den Aufrufer.</summary>
  TAtlasSearchBarEvents = class(TComponent)
  private
    FOnQueryChanged: TProc;
    FOnStep: TAtlasSearchBarStep;
    FOnList: TProc;
    FOnListAgain: TProc;
    FOnKeep: TProc;
    FOnSelectAll: TProc;
    FOnClose: TProc;
    FOnControlEnter: TProc<TWinControl>;
    FOnReplace: TProc;
    FOnReplaceAll: TProc;
    FOnChoose: TProc;
    FOnCancel: TProc;
    FOnReplaceShown: TProc;
    FOnLastRemoved: TProc;
  public
    /// <summary>Text, Optionen oder Bereich geändert.</summary>
    property OnQueryChanged: TProc read FOnQueryChanged write FOnQueryChanged;
    /// <summary>Schritt zum vorigen oder nächsten Treffer.</summary>
    property OnStep: TAtlasSearchBarStep read FOnStep write FOnStep;
    /// <summary>Treffer im Reiter „Atlas-Suche“ auflisten (Enter).</summary>
    property OnList: TProc read FOnList write FOnList;
    /// <summary>„In Meldungen“: wie OnList, eine fertige Suche im Verlauf beginnt neu (#4306).</summary>
    property OnListAgain: TProc read FOnListAgain write FOnListAgain;
    /// <summary>„Festhalten“ bzw. keys.searchKeepResults in der Leiste (#2292).</summary>
    property OnKeep: TProc read FOnKeep write FOnKeep;
    /// <summary>„Alle markieren“ bzw. keys.searchSelectAll in der Leiste (#2284).</summary>
    property OnSelectAll: TProc read FOnSelectAll write FOnSelectAll;
    /// <summary>Leiste schließen.</summary>
    property OnClose: TProc read FOnClose write FOnClose;
    /// <summary>Ein Feld der Leiste hat den Fokus bekommen.</summary>
    property OnControlEnter: TProc<TWinControl> read FOnControlEnter write FOnControlEnter;
    /// <summary>Den aktuellen Treffer ersetzen.</summary>
    property OnReplace: TProc read FOnReplace write FOnReplace;
    /// <summary>Alle Treffer ersetzen.</summary>
    property OnReplaceAll: TProc read FOnReplaceAll write FOnReplaceAll;
    /// <summary>Auswahl in einem Feld bestätigt.</summary>
    property OnChoose: TProc read FOnChoose write FOnChoose;
    /// <summary>Abbruch mit Esc.</summary>
    property OnCancel: TProc read FOnCancel write FOnCancel;
    /// <summary>Ersetzen-Zeile auf- oder zugeklappt bzw. Ersatztext geändert.</summary>
    property OnReplaceShown: TProc read FOnReplaceShown write FOnReplaceShown;
    /// <summary>„Zuletzt entfernt“ (#2289).</summary>
    property OnLastRemoved: TProc read FOnLastRemoved write FOnLastRemoved;
    /// <summary>Knöpfe, die vorher den Verlauf merken (In Meldungen, Ersetzen, Alle ersetzen, Auswählen): True mit
    /// dem Ereignis des Knopfs ASender aus AParts.</summary>
    function RememberingButton(const AParts: TAtlasSearchBarParts; ASender: TObject; out AEvent: TProc): Boolean;
    /// <summary>Einstellbare Tasten der Leiste (Festhalten #2292, Alle markieren #2284; Kürzel im Tag des sichtbaren
    /// Knopfs): True mit dem Ereignis, wenn AShortCut eine davon ist.</summary>
    function KeyEvent(const AParts: TAtlasSearchBarParts; AShortCut: Integer; out AEvent: TProc): Boolean;
    /// <summary>OnEnter der Felder: meldet das Feld über OnControlEnter.</summary>
    procedure ControlEnter(Sender: TObject);
  end;

  /// <summary>Stand der Leiste: vorbereitete Suche, Stufen, angebotene Bereiche, Einstellungen.</summary>
  TAtlasSearchBarState = record
    Query: TAtlasSearchQuery;
    Levels: TArray<string>;
    Scopes: TArray<TAtlasSearchScope>;
    HasSelection: Boolean;
    Features: TAtlasSearchBarFeatures;
    ReplaceShown: Boolean;
    // Prepare ohne Fenster: Apply folgt in CreateWnd.
    Pending: Boolean;
    // Felder werden per Programm gesetzt: keine Änderung melden.
    Updating: Boolean;
  end;

  /// <summary>Ereignisse der Steuerelemente, die der Aufbau verdrahtet.</summary>
  TAtlasSearchBarHandlers = record
    /// <summary>Text, Option, Bereich oder Stufe geändert.</summary>
    OnChanged: TNotifyEvent;
    OnReplaceChanged: TNotifyEvent;
    OnDropDown: TNotifyEvent;
    OnEnter: TNotifyEvent;
    OnKeyDown: TKeyEvent;
    OnButton: TNotifyEvent;
  end;

  /// <summary>Baut die Zeilen der Leiste (Such-, Ersetzen- und Hinweiszeile) und liefert ihre Steuerelemente.</summary>
  TAtlasSearchBarBuilder = class
  public const
    /// <summary>Höhe einer Zeile vor dem Skalieren.</summary>
    cRowHeight = 30;
    /// <summary>Platz für einen Trennstrich zwischen zwei Gruppen vor dem Skalieren (#3552).</summary>
    cSeparatorWidth = 9;
    /// <summary>Strich: Breite und Abstand oben und unten in der Zeile vor dem Skalieren.</summary>
    cSeparatorLine = 2;
    cSeparatorInset = 7;
    /// <summary>Rand um den Kurztext eines Umschalters bzw. den Text eines Knopfs vor dem Skalieren (#3552).
    /// </summary>
    cToggleRoom = 10;
    cButtonRoom = 12;
    /// <summary>Breite von ↑, ↓, × und dem Knopf zum Aufklappen vor dem Skalieren.</summary>
    cButtonWidth = 22;
    /// <summary>Abstand der Elemente vor dem Skalieren.</summary>
    cGap = 6;
  private
    FBar: TWinControl;
    FParts: TAtlasSearchBarParts;
    FHandlers: TAtlasSearchBarHandlers;
    FScale: TFunc<Integer, Integer>;
    /// <summary>Legt eine neue Zeile der Leiste an der Position ATop an.</summary>
    function AddRow(ATop: Integer): TPanel;
    /// <summary>Hängt AControl mit der Breite AWidth rechts an die bisherigen Elemente der Zeile ARow.</summary>
    procedure Place(ARow: TPanel; AControl: TControl; AWidth: Integer);
    /// <summary>Legt eine Beschriftung ACaption in der Zeile ARow an.</summary>
    function AddLabel(ARow: TPanel; const ACaption: string): TLabel;
    /// <summary>Legt ein leeres Panel der Breite AWidth in der Zeile ARow an.</summary>
    function AddPanel(ARow: TPanel; AWidth: Integer): TPanel;
    /// <summary>Legt eine Gruppe der Suchzeile an, die als Ganzes umbricht.</summary>
    function AddGroup(AKind: TAtlasSearchBarGroupKind): TAtlasSearchBarGroup;
    /// <summary>Legt einen Umschalter mit Text ACaption und Tooltip AHint in der Zeile ARow an.</summary>
    function AddToggle(ARow: TPanel; const ACaption: string; AHint: TAtlasFindTextId): TAtlasToggleButton;
    /// <summary>Legt einen Knopf mit Text ACaption, Tooltip AHint und Breite AWidth in der Zeile ARow an.</summary>
    function AddButton(ARow: TPanel; const ACaption: string; AHint: TAtlasFindTextId; AWidth: Integer): TButton;
    /// <summary>Legt ein Feld mit Verlauf und den Tasten des Suchfelds in AParent an.</summary>
    function AddCombo(AParent: TWinControl; AStyle: TComboBoxStyle): TAtlasSearchCombo;
    procedure BuildTextPart;
    procedure BuildMaskPart;
    procedure BuildSearchRow;
    procedure BuildReplaceRow;
  public
    /// <summary>Steuerelemente in ABar (Besitzer und Eltern); AScale skaliert Bildpunkte nach der DPI der Leiste.
    /// </summary>
    class function Build(ABar: TWinControl; const AHandlers: TAtlasSearchBarHandlers;
      const AScale: TFunc<Integer, Integer>): TAtlasSearchBarParts; static;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.Themes;

/// <summary>Rahmen eines Felds einmal beim Aufbau einrichten, damit MarkFrame (…Hosting.BarArrange) ihn rot färben
/// kann: Er malt seine Farbe selbst und folgt dem Stil nicht. ParentBackground und StyleElements erst beim Umfärben
/// zu ändern, ließ das Suchfeld darin den Fokus verlieren (#3755).</summary>
procedure PrepareFrame(AFrame: TPanel);
begin
  AFrame.ParentBackground := False;
  AFrame.StyleElements := AFrame.StyleElements - [seClient];
  AFrame.Color := StyleServices(AFrame).GetStyleColor(scPanel);
end;

const
  cGap = TAtlasSearchBarBuilder.cGap;
  cToggleWidth = TAtlasSearchBarBuilder.cButtonWidth;
  cTextBoxWidth = 200;
  cScopeWidth = 120;
  cMaskBoxWidth = 160;
  cLevelWidth = 240;
  cButtonWidth = TAtlasSearchBarBuilder.cButtonWidth;
  // Abstand eines Umschalters zum vorigen: Optionen stehen dicht.
  cToggleGap = 2;
  // Pfeil der Bausteinmenüs (#2293) dicht am Schalter bzw. Feld.
  cMenuButtonWidth = 16;
  // Knöpfe mit Text (Abbrechen, Ersetzen, Auswählen) und „Alle ersetzen“.
  cTextButtonWidth = 90;
  cReplaceAllWidth = 110;
  // Rand über und unter jedem Element einer Zeile.
  cMarginY = 3;
  // Abstand der Left-Werte, nach denen alLeft die Elemente einer Zeile ordnet.
  cPlaceStep = 10000;
  // Top-Werte, nach denen alTop die Zeilen ordnet: Suche, Ersetzen, Hinweis.
  cReplaceRowTop = 1000;
  cInfoRowTop = 2000;

{ TAtlasSearchBarGroup }

procedure TAtlasSearchBarGroup.AlignControls(AControl: TControl; var Rect: TRect);
begin
  inherited AlignControls(AControl, Rect);
  if Assigned(FOnRealigned) then
  begin
    FOnRealigned(Self);
  end;
end;

function TAtlasSearchBarGroup.ContentWidth: Integer;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := 0;
  for mIndex := 0 to ControlCount - 1 do
  begin
    mControl := Controls[mIndex];
    if mControl.Visible then
    begin
      Inc(Result, mControl.Width + mControl.Margins.Left + mControl.Margins.Right);
    end;
  end;
end;

{ TAtlasSearchBarFeatures }

class function TAtlasSearchBarFeatures.Create(AReplace, ARegex, AMultiFile, AFileMasks: Boolean):
  TAtlasSearchBarFeatures;
begin
  Result.Replace := AReplace;
  Result.Regex := ARegex;
  Result.MultiFile := AMultiFile;
  Result.FileMasks := AFileMasks;
  Result.PreserveCase := False;
  Result.Value := False;
  Result.VcsHistory := False;
  Result.RegexSnippets := '';
end;

{ TAtlasSearchCombo }

procedure TAtlasSearchCombo.CNKeyDown(var Message: TWMKeyDown);
begin
  // Vor der Prüfung der Tastenkürzel des Formulars (IsMenuKey): Result 0 lässt die Taste als WM_KEYDOWN ins Feld.
  if KeepsKey(Message.CharCode, KeyDataToShiftState(Message.KeyData)) then
  begin
    Message.Result := 0;
    Exit;
  end;
  inherited;
end;

class function TAtlasSearchCombo.KeepsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  if AShift = [ssCtrl] then
  begin
    Result := CharInSet(Char(AKey), ['A', 'C', 'V', 'X', 'Y', 'Z']) or (AKey = VK_INSERT) or (AKey = VK_BACK) or
      (AKey = VK_DELETE) or (AKey = VK_LEFT) or (AKey = VK_RIGHT);
  end
  else if AShift = [ssShift] then
  begin
    Result := (AKey = VK_INSERT) or (AKey = VK_DELETE) or (AKey = VK_HOME) or (AKey = VK_END) or (AKey = VK_LEFT) or
      (AKey = VK_RIGHT);
  end
  else if AShift = [ssCtrl, ssShift] then
  begin
    Result := (AKey = Ord('Z')) or (AKey = VK_LEFT) or (AKey = VK_RIGHT);
  end
  else if AShift = [] then
  begin
    Result := (AKey = VK_DELETE) or (AKey = VK_HOME) or (AKey = VK_END) or (AKey = VK_BACK);
  end
  else
  begin
    Result := False;
  end;
end;

{ TAtlasSearchInfoLine }

procedure TAtlasSearchInfoLine.Paint;
var
  mX, mY: Integer;

  procedure Put(const AText: string; AStyle: TFontStyles);
  begin
    Canvas.Font.Style := AStyle;
    Canvas.TextOut(mX, mY, AText);
    Inc(mX, Canvas.TextWidth(AText));
  end;

begin
  Canvas.Font := Font;
  Canvas.Brush.Style := bsClear;
  mY := (Height - Canvas.TextHeight('Ag')) div 2;
  mX := 0;
  if FKind = TKind.Error then
  begin
    Canvas.Font.Color := cErrorColor;
    Put(FMessage, []);
    Exit;
  end;
  if FHasPreview then
  begin
    Put(TAtlasFindStrings.Text(TAtlasFindTextId.SearchPreviewLabel) + ' ', []);
    Put(FBefore, [fsStrikeOut]);
    Put(' → ', []);
    Put(FAfter, [fsBold]);
    if FMessage <> '' then
    begin
      Put('   ·   ', []);
    end;
  end;
  Put(FMessage, []);
end;

procedure TAtlasSearchInfoLine.ShowError(const AText: string);
begin
  FKind := TKind.Error;
  FMessage := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchRegexError, [AText]);
end;

procedure TAtlasSearchInfoLine.ShowErrorText(const AText: string);
begin
  FKind := TKind.Error;
  FMessage := AText;
end;

procedure TAtlasSearchInfoLine.ClearError;
begin
  if FKind = TKind.Error then
  begin
    FKind := TKind.None;
    FMessage := '';
  end;
end;

procedure TAtlasSearchInfoLine.ShowPreview(const ABefore, AAfter: string);
begin
  FBefore := ABefore;
  FAfter := AAfter;
  FHasPreview := True;
  if FKind = TKind.None then
  begin
    FKind := TKind.Notice;
  end;
end;

procedure TAtlasSearchInfoLine.ClearPreview;
begin
  FHasPreview := False;
  FBefore := '';
  FAfter := '';
  if (FKind = TKind.Notice) and (FMessage = '') then
  begin
    FKind := TKind.None;
  end;
end;

procedure TAtlasSearchInfoLine.ShowNotice(const AText: string);
begin
  if FKind = TKind.Error then
  begin
    Exit;
  end;
  FMessage := AText;
  if (AText <> '') or FHasPreview then
  begin
    FKind := TKind.Notice;
  end
  else
  begin
    FKind := TKind.None;
  end;
end;

function TAtlasSearchInfoLine.Content: string;
begin
  Result := '';
  case FKind of
    TKind.Error:
      Result := FMessage;
    TKind.Notice:
      begin
        if FHasPreview then
        begin
          Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchPreviewLabel) + ' ' + FBefore + ' → ' + FAfter;
        end;
        if (Result <> '') and (FMessage <> '') then
        begin
          Result := Result + '   ·   ';
        end;
        Result := Result + FMessage;
      end;
  else
    // Ohne Inhalt bleibt die Zeile leer.
  end;
end;

function TAtlasSearchInfoLine.IsError: Boolean;
begin
  Result := FKind = TKind.Error;
end;

function TAtlasSearchInfoLine.HasContent: Boolean;
begin
  Result := FKind <> TKind.None;
end;

{ TAtlasSearchBarEvents }

function TAtlasSearchBarEvents.RememberingButton(const AParts: TAtlasSearchBarParts; ASender: TObject;
  out AEvent: TProc): Boolean;
begin
  AEvent := nil;
  Result := True;
  if ASender = AParts.ListButton then
  begin
    AEvent := OnListAgain;
  end
  else if ASender = AParts.SelectAllButton then
  begin
    AEvent := OnSelectAll;
  end
  else if ASender = AParts.KeepButton then
  begin
    AEvent := OnKeep;
  end
  else if ASender = AParts.ReplaceOneButton then
  begin
    AEvent := OnReplace;
  end
  else if ASender = AParts.ReplaceAllButton then
  begin
    AEvent := OnReplaceAll;
  end
  else if ASender = AParts.ChooseButton then
  begin
    AEvent := OnChoose;
  end
  else if ASender = AParts.LastRemovedButton then
  begin
    AEvent := OnLastRemoved;
  end
  else
  begin
    Result := False;
  end;
end;

procedure TAtlasSearchBarEvents.ControlEnter(Sender: TObject);
begin
  if Assigned(FOnControlEnter) and (Sender is TWinControl) then
  begin
    FOnControlEnter(TWinControl(Sender));
  end;
end;

function TAtlasSearchBarEvents.KeyEvent(const AParts: TAtlasSearchBarParts; AShortCut: Integer;
  out AEvent: TProc): Boolean;
var
  mButtons: TArray<TButton>;
  mButton: TButton;
begin
  AEvent := nil;
  mButtons := [AParts.KeepButton, AParts.SelectAllButton];
  for mButton in mButtons do
  begin
    if (mButton.Tag <> 0) and mButton.Visible and (AShortCut = mButton.Tag) then
    begin
      Exit(RememberingButton(AParts, mButton, AEvent));
    end;
  end;
  Result := False;
end;

{ TAtlasSearchBarBuilder }

function TAtlasSearchBarBuilder.AddRow(ATop: Integer): TPanel;
begin
  Result := TPanel.Create(FBar);
  Result.Parent := FBar;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.ShowCaption := False;
  Result.Top := ATop;
  Result.Height := FScale(cRowHeight);
  Result.Align := alTop;
end;

procedure TAtlasSearchBarBuilder.Place(ARow: TPanel; AControl: TControl; AWidth: Integer);
begin
  // alLeft ordnet nach Left: jedes neue Element rechts an die vorigen (Tag zählt je Zeile).
  ARow.Tag := ARow.Tag + cPlaceStep;
  AControl.Left := ARow.Tag;
  AControl.Align := alLeft;
  AControl.AlignWithMargins := True;
  AControl.Margins.SetBounds(FScale(cGap), FScale(cMarginY), 0, FScale(cMarginY));
  if AWidth > 0 then
  begin
    AControl.Width := FScale(AWidth);
  end;
end;

function TAtlasSearchBarBuilder.AddLabel(ARow: TPanel; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(FBar);
  Result.Parent := ARow;
  Result.ShowAccelChar := False;
  Result.Layout := tlCenter;
  Result.AutoSize := True;
  Result.Caption := ACaption;
  Place(ARow, Result, 0);
  Result.Margins.Top := 0;
  Result.Margins.Bottom := 0;
end;

function TAtlasSearchBarBuilder.AddPanel(ARow: TPanel; AWidth: Integer): TPanel;
begin
  Result := TPanel.Create(FBar);
  Result.Parent := ARow;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.ShowCaption := False;
  Place(ARow, Result, AWidth);
end;

function TAtlasSearchBarBuilder.AddGroup(AKind: TAtlasSearchBarGroupKind): TAtlasSearchBarGroup;
begin
  // Lage und Größe setzt der Umbruch (TAtlasSearchBarArrange); bis dahin eine Zeile hoch.
  Result := TAtlasSearchBarGroup.Create(FBar);
  Result.Parent := FParts.SearchRow;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.ShowCaption := False;
  Result.Height := FScale(cRowHeight);
  FParts.Groups[AKind] := Result;
  FParts.Separators[AKind] := TBevel.Create(FBar);
  FParts.Separators[AKind].Parent := FParts.SearchRow;
  FParts.Separators[AKind].Shape := bsLeftLine;
  FParts.Separators[AKind].Visible := False;
end;

function TAtlasSearchBarBuilder.AddToggle(ARow: TPanel; const ACaption: string; AHint: TAtlasFindTextId):
  TAtlasToggleButton;
begin
  Result := TAtlasToggleButton.Create(FBar);
  Result.Parent := ARow;
  Result.Caption := ACaption;
  Result.Hint := TAtlasFindStrings.Text(AHint);
  // Breite nach dem Text erst mit Fenster (FitWidths); bis dahin quadratisch.
  Place(ARow, Result, cButtonWidth);
  Result.Margins.Left := FScale(cToggleGap);
  Result.OnClick := FHandlers.OnChanged;
  Result.OnKeyDown := FHandlers.OnKeyDown;
  Result.OnEnter := FHandlers.OnEnter;
end;

function TAtlasSearchBarBuilder.AddButton(ARow: TPanel; const ACaption: string; AHint: TAtlasFindTextId;
  AWidth: Integer): TButton;
begin
  Result := TButton.Create(FBar);
  Result.Parent := ARow;
  Result.Caption := ACaption;
  Result.Hint := TAtlasFindStrings.Text(AHint);
  Place(ARow, Result, AWidth);
  Result.OnClick := FHandlers.OnButton;
  Result.OnKeyDown := FHandlers.OnKeyDown;
  Result.OnEnter := FHandlers.OnEnter;
end;

function TAtlasSearchBarBuilder.AddCombo(AParent: TWinControl; AStyle: TComboBoxStyle): TAtlasSearchCombo;
begin
  // Mit Tasten wie im Suchfeld (#1243): Im Ersetzen-Feld fügte Strg+V sonst in den Editor ein.
  Result := TAtlasSearchCombo.Create(FBar);
  Result.Parent := AParent;
  Result.Style := AStyle;
  // Ohne Vervollständigung aus dem Verlauf: Sie setzt den Text per Programm (der ergänzte Rest markiert) und
  // verschluckt die Taste, ohne OnChange auszulösen. Im Feld stand dann etwa „acmemmo“ aus dem Verlauf, gesucht
  // und gesprungen wurde aber noch mit dem Text vor der Taste („acme“ trifft „acMem“). Den Verlauf gibt es weiter
  // über Pfeil hoch/runter und die Liste.
  Result.AutoComplete := False;
  Result.OnKeyDown := FHandlers.OnKeyDown;
  Result.OnEnter := FHandlers.OnEnter;
end;

/// <summary>Schließen oben rechts (Lage setzt die Leiste), Gruppe Suchfeld: Knopf zum Aufklappen, Suchfeld im
/// Rahmen (rot bei ungültigem Ausdruck und ohne Treffer), ↑, ↓ und Zähler.</summary>
procedure TAtlasSearchBarBuilder.BuildTextPart;
var
  mGroup: TAtlasSearchBarGroup;
begin
  FParts.CloseButton := TButton.Create(FBar);
  FParts.CloseButton.Parent := FParts.SearchRow;
  FParts.CloseButton.SetBounds(0, FScale(cMarginY), FScale(cButtonWidth), FScale(cRowHeight - 2 * cMarginY));
  FParts.CloseButton.Caption := '×';
  FParts.CloseButton.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchCloseHint);
  FParts.CloseButton.OnClick := FHandlers.OnButton;
  FParts.CloseButton.OnKeyDown := FHandlers.OnKeyDown;
  FParts.CloseButton.OnEnter := FHandlers.OnEnter;
  mGroup := AddGroup(TAtlasSearchBarGroupKind.Find);
  FParts.ToggleButton := AddButton(mGroup, '▸', TAtlasFindTextId.SearchToggleReplaceHint, cToggleWidth);
  FParts.TextFrame := AddPanel(mGroup, cTextBoxWidth + 2);
  FParts.TextFrame.Padding.SetBounds(1, 1, 1, 1);
  FParts.TextFrame.Margins.SetBounds(FScale(cGap), FScale(2), 0, FScale(2));
  // Eigene Farbe statt Stil, damit der Rahmen rot werden kann (#3755).
  PrepareFrame(FParts.TextFrame);
  FParts.TextEdit :=AddCombo(FParts.TextFrame, csDropDown);
  FParts.TextEdit.Align := alClient;
  FParts.TextEdit.TextHint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchTextHint);
  FParts.TextEdit.OnChange := FHandlers.OnChanged;
  FParts.TextEdit.OnDropDown := FHandlers.OnDropDown;
  // ↑ ↓ direkt am Suchfeld, dahinter der Zähler „3 von 17“ (#3552).
  FParts.PreviousButton := AddButton(mGroup, '↑', TAtlasFindTextId.SearchPreviousHint, cButtonWidth);
  FParts.PreviousButton.Margins.Left := FScale(cToggleGap + 1);
  FParts.NextButton := AddButton(mGroup, '↓', TAtlasFindTextId.SearchNextHint, cButtonWidth);
  FParts.NextButton.Margins.Left := FScale(cToggleGap);
  FParts.CounterLabel := AddLabel(mGroup, '');
end;

/// <summary>Dateimasken (#2287) hinter dem Bereich: Feld im Rahmen wie das Suchfeld, unsichtbar, bis die Leiste
/// einen Bereich über Dateien zeigt.</summary>
procedure TAtlasSearchBarBuilder.BuildMaskPart;
begin
  FParts.MaskFrame := AddPanel(FParts.Groups[TAtlasSearchBarGroupKind.Scope], cMaskBoxWidth + 2);
  FParts.MaskFrame.Padding.SetBounds(1, 1, 1, 1);
  FParts.MaskFrame.Margins.SetBounds(FScale(cGap), FScale(2), 0, FScale(2));
  FParts.MaskFrame.Visible := False;
  PrepareFrame(FParts.MaskFrame);
  FParts.MaskEdit := AddCombo(FParts.MaskFrame, csDropDown);
  FParts.MaskEdit.Align := alClient;
  FParts.MaskEdit.TextHint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchMasksHint);
  FParts.MaskEdit.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchMasksTip);
  FParts.MaskEdit.OnChange := FHandlers.OnChanged;
  FParts.MaskEdit.OnDropDown := FHandlers.OnDropDown;
end;

/// <summary>Gruppen der Suchzeile: Suchfeld, Optionen als Umschalter (Text im Tooltip), Bereich mit Masken und
/// Stufe, Knöpfe.</summary>
procedure TAtlasSearchBarBuilder.BuildSearchRow;
var
  mGroup: TAtlasSearchBarGroup;
begin
  BuildTextPart;
  mGroup := AddGroup(TAtlasSearchBarGroupKind.Options);
  FParts.CaseBox := AddToggle(mGroup, 'Aa', TAtlasFindTextId.SearchCaseHint);
  FParts.CaseBox.Margins.Left := FScale(cGap);
  FParts.WholeBox := AddToggle(mGroup, 'ab', TAtlasFindTextId.SearchWholeHint);
  FParts.WholeBox.Underline := True;
  FParts.IdentifierBox := AddToggle(mGroup, 'Id', TAtlasFindTextId.SearchIdentifierHint);
  FParts.RegexBox := AddToggle(mGroup, '.*', TAtlasFindTextId.SearchRegexHint);
  FParts.RegexMenuButton := AddButton(mGroup, '▾', TAtlasFindTextId.SnippetMenuHint, cMenuButtonWidth);
  FParts.RegexMenuButton.Margins.Left := 0;
  FParts.ValueBox := AddToggle(mGroup, TAtlasFindStrings.Text(TAtlasFindTextId.SearchValue),
    TAtlasFindTextId.SearchValueHint);
  FParts.ValueBox.Visible := False;
  mGroup := AddGroup(TAtlasSearchBarGroupKind.Scope);
  FParts.ScopeBox := AddCombo(mGroup, csDropDownList);
  Place(mGroup, FParts.ScopeBox, cScopeWidth);
  FParts.ScopeBox.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeHint);
  FParts.ScopeBox.OnChange := FHandlers.OnChanged;
  BuildMaskPart;
  FParts.LevelBox := AddCombo(mGroup, csDropDownList);
  Place(mGroup, FParts.LevelBox, cLevelWidth);
  FParts.LevelBox.OnChange := FHandlers.OnChanged;
  mGroup := AddGroup(TAtlasSearchBarGroupKind.Commands);
  // Alle markieren (#2284): sichtbar mit search.selectAll.
  FParts.SelectAllButton := AddButton(mGroup, TAtlasFindStrings.Text(TAtlasFindTextId.SearchSelectAllButton),
    TAtlasFindTextId.SearchSelectAllHint, cTextButtonWidth);
  FParts.SelectAllButton.Visible := False;
  FParts.ListButton := AddButton(mGroup, TAtlasFindStrings.Text(TAtlasFindTextId.SearchListButton),
    TAtlasFindTextId.SearchListHint, cTextButtonWidth);
  FParts.KeepButton := AddButton(mGroup, TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeepButton),
    TAtlasFindTextId.SearchKeepHint, cTextButtonWidth);
  FParts.KeepButton.Visible := False;
  FParts.LastRemovedButton := AddButton(mGroup, TAtlasFindStrings.Text(TAtlasFindTextId.HistoryLastRemoved),
    TAtlasFindTextId.HistoryLastRemovedHint, cTextButtonWidth);
  FParts.LastRemovedButton.Visible := False;
  FParts.CancelButton := AddButton(mGroup, TAtlasFindStrings.Text(TAtlasFindTextId.SearchCancelButton),
    TAtlasFindTextId.SearchCancelHint, cTextButtonWidth);
  FParts.CancelButton.Visible := False;
end;

/// <summary>Ersetzen-Zeile: das Feld steht genau unter dem Suchfeld (Platz für den Knopf zum Aufklappen), ohne
/// Beschriftung, mit Hinweistext.</summary>
procedure TAtlasSearchBarBuilder.BuildReplaceRow;
begin
  AddPanel(FParts.ReplaceRow, cToggleWidth);
  FParts.ReplaceEdit := AddCombo(FParts.ReplaceRow, csDropDown);
  Place(FParts.ReplaceRow, FParts.ReplaceEdit, cTextBoxWidth);
  // Wie das Suchfeld im Rahmen: 1 Pixel Rahmen, damit die Felder bündig untereinander stehen.
  FParts.ReplaceEdit.Margins.SetBounds(FScale(cGap) + 1, FScale(2) + 1, 0, FScale(2) + 1);
  FParts.ReplaceEdit.TextHint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceTextHint);
  FParts.ReplaceEdit.OnChange := FHandlers.OnReplaceChanged;
  FParts.ReplaceEdit.OnDropDown := FHandlers.OnDropDown;
  FParts.ReplaceMenuButton := AddButton(FParts.ReplaceRow, '▾', TAtlasFindTextId.SnippetReplaceMenuHint,
    cMenuButtonWidth);
  FParts.ReplaceMenuButton.Margins.Left := 0;
  // Schreibweise erhalten (#2285): ändert nur den Ersatz, nicht die Treffer.
  FParts.PreserveCaseBox := AddToggle(FParts.ReplaceRow, 'AB', TAtlasFindTextId.SearchPreserveCaseHint);
  // Ändert die Suche (Last), damit Vorschau, Ersetzen und Liste sie sehen; gefunden wird dasselbe.
  FParts.PreserveCaseBox.OnClick := FHandlers.OnChanged;
  FParts.ReplaceOneButton := AddButton(FParts.ReplaceRow,
    TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceButton), TAtlasFindTextId.SearchReplaceHint,
    cTextButtonWidth);
  FParts.ReplaceAllButton := AddButton(FParts.ReplaceRow,
    TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceAllButton), TAtlasFindTextId.SearchReplaceAllHint,
    cReplaceAllWidth);
  FParts.ChooseButton := AddButton(FParts.ReplaceRow,
    TAtlasFindStrings.Text(TAtlasFindTextId.SearchChooseButton), TAtlasFindTextId.SearchChooseHint,
    cTextButtonWidth);
  FParts.InfoLine := TAtlasSearchInfoLine.Create(FBar);
  FParts.InfoLine.Parent := FParts.InfoRow;
  FParts.InfoLine.Align := alClient;
  FParts.InfoLine.AlignWithMargins := True;
  FParts.InfoLine.Margins.SetBounds(FScale(cGap + cToggleWidth), FScale(2), FScale(cGap), FScale(2));
end;

class function TAtlasSearchBarBuilder.Build(ABar: TWinControl; const AHandlers: TAtlasSearchBarHandlers;
  const AScale: TFunc<Integer, Integer>): TAtlasSearchBarParts;
var
  mBuilder: TAtlasSearchBarBuilder;
begin
  mBuilder := TAtlasSearchBarBuilder.Create;
  try
    mBuilder.FBar := ABar;
    mBuilder.FParts := Default(TAtlasSearchBarParts);
    mBuilder.FHandlers := AHandlers;
    mBuilder.FScale := AScale;
    mBuilder.FParts.SearchRow := mBuilder.AddRow(0);
    mBuilder.FParts.ReplaceRow := mBuilder.AddRow(cReplaceRowTop);
    mBuilder.FParts.InfoRow := mBuilder.AddRow(cInfoRowTop);
    mBuilder.BuildSearchRow;
    mBuilder.BuildReplaceRow;
    Result := mBuilder.FParts;
  finally
    mBuilder.Free;
  end;
end;

end.

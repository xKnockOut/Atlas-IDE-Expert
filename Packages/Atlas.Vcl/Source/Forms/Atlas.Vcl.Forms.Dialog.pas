/// <summary>Gemeinsame Basis der im Code gebauten Atlas-Dialoge (#2062): Rahmen, Position, Schrift, Breite, Knöpfe und
/// Thema an einer Stelle.</summary>
/// <remarks>
/// Gemeinsame Basis der im Code gebauten Atlas-Dialoge (#2062). Vorher setzte
/// jeder der 61 Dialoge Rahmen, Position, Schrift und Breite selbst, baute
/// eigene Knopf-Helfer (46 Units) und färbte Fehlertexte mit clRed; 36 Dialoge
/// bekamen nie das Thema der IDE. TAtlasDialog bringt mit:
/// - CreateDialog: CreateNew, bsDialog, poMainFormCenter, Dialogschrift aus
///   TAtlasUiTheme, Breite in logischen Pixeln (96 dpi), Abo beim Themendienst.
///   Das Fenster entsteht nur, wenn eine Breite übergeben wird (ClientWidth
///   braucht es); sonst erst mit dem Dialog selbst. Nachfahren mit eigenem
///   CreateWnd, Resize oder CreateParams sehen dann ein fertiges Objekt;
/// - DoShow: IDE-Thema an der Wurzel (Kinder erben den Stil), ThemeChanged bei
///   jedem Wechsel, solange der Dialog lebt; Abmelden im Destroy;
/// - AddRow, AddLabel, AddButtonRow, AddNote: Zeilen von oben nach unten,
///   Größen in logischen Pixeln, skaliert über das Formular;
/// - FitHeight: Höhe bis unter das letzte Element;
/// - AllowResize: Rahmen ziehbar, die gebaute Größe ist die kleinste; eine
///   Zeile (Liste, Textfeld) nimmt zusätzliche Höhe, alles darunter bleibt
///   unten. Felder, die mitwachsen sollen, verankert der Dialog rechts
///   (FitRight).
/// TAtlasButtonRow misst die Knöpfe nach ihrem Text, TAtlasNoteLabel zeigt
/// Hinweise in der Textfarbe der Palette (Fehler, Warnung, Ok); Hinweise ohne
/// Aussage zeichnet der Stil. Eigene Farben holt ein Dialog in ThemeChanged.
/// TAtlasPopupForm ist die Basis der selbst gezeichneten Fenster, die anders
/// als TAtlasPopupWindow den Fokus nehmen (Erzeugen-Menü, Unit-Suche,
/// Befehlspalette, Komponentensuche, Statusfeld, Schnellschalter,
/// Benachrichtigungen, Beschriftung im Designer): ohne Rahmen, mit Schatten
/// und Dialogschrift, Farben aus TAtlasUiTheme, ohne Fenster im Konstruktor.
/// Rahmenlose Fenster gehören hierher, nicht auf TAtlasDialog mit bsNone.
/// Es setzt keinen VCL-Stil (das Fenster zeichnet alles selbst und behandelt
/// seinen Rand teils selbst), folgt aber jedem Themenwechsel mit neuen Farben.
/// Mit ThemedControls bekommen Knöpfe und Auswahllisten im Fenster das
/// IDE-Thema wie in einem Dialog (vor dem Zeigen und bei jedem Wechsel).
/// Mit Rounded rundet ab Windows 11 der Fenstermanager die Ecken und zeichnet
/// den Rand in der Akzentfarbe (ältere Systeme übergehen beides).
/// Mit PaintsAll füllt Paint die ganze Fläche selbst, und das Fenster löscht
/// seinen Hintergrund nie. Sonst malt der Stil der IDE (ThemedControls hängt
/// ihn ans Fenster) bei jedem Invalidate erst die ganze Fläche leer und am
/// Bildschirm vorbei an der Doppelpufferung; beim Überfahren der Zeilen
/// flackert es. Dismiss schließt ein solches Fenster genau einmal und gibt es
/// frei; TAtlasPopupFormHolder hält höchstens eins davon (Liste über dem
/// Statusfeld) und erfährt, wenn es sich selbst freigibt.</remarks>
unit Atlas.Vcl.Forms.Dialog;

interface

uses
  Winapi.Messages,
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.ListBox;

type
{$SCOPEDENUMS ON}
  /// <summary>Rolle eines Knopfs: normal, Vorgabe (Eingabetaste) oder Abbrechen (Esc, mrCancel).</summary>
  TAtlasButtonKind = (Plain, Default, Cancel);
{$SCOPEDENUMS OFF}

  /// <summary>Knopfleiste eines Dialogs; Knöpfe von links nach rechts, Breite nach Text.</summary>
  TAtlasButtonRow = class(TFlowPanel)
  public const
    /// <summary>Mindestbreite und Rand rechts und links des Texts, logische Pixel.</summary>
    cButtonMinWidth = 75;
    cButtonPadding = 32;
    cButtonGap = 8;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Knopf anfügen; Breite aus dem Text in der Schrift der Leiste.</summary>
    function AddButton(const ACaption: string; AKind: TAtlasButtonKind): TButton; overload;
    /// <summary>Normalen Knopf anfügen.</summary>
    function AddButton(const ACaption: string): TButton; overload;
    /// <summary>Breite eines Knopfs mit ACaption in Gerätepixeln.</summary>
    function ButtonWidth(const ACaption: string): Integer;
  end;

  /// <summary>Hinweis- oder Fehlerzeile eines Dialogs in der Textfarbe der Palette; folgt dem Thema.</summary>
  TAtlasNoteLabel = class(TLabel)
  private
    FKind: TAtlasSignalKind;
    /// <summary>Setzt die Schriftfarbe nach Kind aus der Palette; bei Bedeutungen in normaler Textfarbe zeichnet der
    /// VCL-Stil die Schrift (seFont), sonst die eigene Farbe.</summary>
    procedure ApplyKind;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Text und Bedeutung setzen; leerer Text leert die Zeile.</summary>
    procedure ShowNote(const AText: string; AKind: TAtlasSignalKind);
    /// <summary>Bedeutung der Zeile (etwa Fehler oder Hinweis) aus dem letzten ShowNote; bestimmt die
    /// Textfarbe.</summary>
    property Kind: TAtlasSignalKind read FKind;
  end;

  TAtlasDialog = class(TForm)
  public const
    /// <summary>Abstand am Rand und zwischen Zeilen, logische Pixel.</summary>
    cRowGap = 8;
    /// <summary>Abstand einer Beschriftung vom oberen Rand ihrer Zeile, logische Pixel.</summary>
    cRowLabelTop = 4;
    /// <summary>Höchstens dieser Anteil (Prozent) der Arbeitsfläche als Anfangsgröße eines Dialogs.</summary>
    cMaxScreenShare = 80;
    /// <summary>Knöpfe aus NewFooterButton: Rand neben dem Text, Mindestbreite und Höhe, logische Pixel.</summary>
    cFooterButtonPadding = 32;
    cFooterButtonMinWidth = 90;
    cFooterButtonHeight = 28;
  private
    /// <summary>Wendet nach einem Themenwechsel das IDE-Thema auf den Dialog an und ruft ThemeChanged für
    /// Nachfahren.</summary>
    procedure HandleThemeChanged;
  protected
    /// <summary>Thema anwenden, bevor das Fenster sichtbar wird: Das IDE-Thema setzt StyleName und erzeugt das
    /// Fenster neu; mitten im Anzeigen (DoShow) bricht die VCL das mit einem Fehler ab.</summary>
    procedure VisibleChanging; override;
    /// <summary>Thema der IDE hat gewechselt (nach dem Anwenden an der Wurzel): eigene Farben neu holen.</summary>
    procedure ThemeChanged; virtual;
    /// <summary>Oberkante unter dem bisher untersten Element (alTop stapelt nach Top).</summary>
    function NextTop: Integer;
  public
    /// <summary>Breite von AText in AFont, Gerätepixel (Font.Height ist schon in Gerätepixeln des Steuerelements).
    /// </summary>
    class function TextWidth(AFont: TFont; const AText: string): Integer; static;
    /// <summary>Arbeitsfläche des Monitors, auf dem das Hauptfenster liegt; ohne Hauptfenster die des
    /// Hauptmonitors. Dialoge erscheinen über dem Hauptfenster (poMainFormCenter), dessen Monitor begrenzt ihre
    /// Größe.</summary>
    class function MainFormWorkArea: TRect; static;
    /// <summary>Größte Anfangsgröße eines Dialogs: cMaxScreenShare Prozent der Arbeitsfläche aus MainFormWorkArea,
    /// Gerätepixel.</summary>
    class function MaxInitialSize: TSize; static;
    /// <summary>Ja/Nein-Frage AQuestion über AHook (Tests, Einbettung), ohne ihn als Meldung; True bei Ja.
    /// </summary>
    class function Confirmed(const AHook: TFunc<string, Boolean>; const AQuestion: string): Boolean; static;
    /// <summary>Leeren Dialog mit Titel ACaption und Innenbreite AWidth96 (logische Pixel) anlegen. Mit 0 setzt
    /// der Dialog die Breite selbst; das Fenster entsteht dann noch nicht im Konstruktor.</summary>
    constructor CreateDialog(AOwner: TComponent; const ACaption: string; AWidth96: Integer);
    destructor Destroy; override;
    /// <summary>Meldet die Zeit im Dialog an (#4009): Ein Hänger darin gehört nicht der Funktion, die ihn öffnete.
    /// Application.OnModalBegin kommt nur beim äußersten Dialog, dieser hier auch bei einem aus einem anderen heraus.
    /// </summary>
    function ShowModal: Integer; override;
    /// <summary>Zeile ohne Rahmen mit Höhe AHeight96 (logische Pixel) unter dem bisher Untersten.</summary>
    function AddRow(AHeight96: Integer): TPanel;
    /// <summary>Liste mit Höhe AHeight96 unter dem bisher Untersten, seitlich Rand wie die Zeilen, oben ATopGap96
    /// (logische Pixel).</summary>
    function AddList(AHeight96, ATopGap96: Integer): TAtlasListBox;
    /// <summary>Beschriftung links in AParent.</summary>
    function AddLabel(AParent: TWinControl; const ACaption: string): TLabel;
    /// <summary>Knopfleiste unter dem bisher Untersten.</summary>
    function AddButtonRow: TAtlasButtonRow;
    /// <summary>Fließzeile (passt ihre Höhe an) hinter allen bisherigen alTop-Zeilen; Rand AGap96 seitlich, die
    /// Hälfte oben (logische Pixel).</summary>
    function NewFlowRow(AGap96: Integer): TFlowPanel;
    /// <summary>Knopf ACaption in AParent, so breit wie sein Text plus APadding96; Rand rechts AGap96, unten die
    /// Hälfte (logische Pixel).</summary>
    function NewTextButton(AParent: TWinControl; const ACaption: string; APadding96, AGap96: Integer): TButton;
    /// <summary>Knopf ACaption mit AClick in einer frei gesetzten Fußzeile AParent: so breit wie sein Text plus
    /// cFooterButtonPadding, mindestens cFooterButtonMinWidth, cRowGap unter der Oberkante, rechts verankert
    /// (logische Pixel). Left setzt der Aufrufer.</summary>
    function NewFooterButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Hinweiszeile mit Höhe AHeight96 (logische Pixel) unter dem bisher Untersten; anfangs leer.</summary>
    function AddNote(AHeight96: Integer): TAtlasNoteLabel;
    /// <summary>Innenhöhe bis unter das unterste Element plus Rand.</summary>
    procedure FitHeight;
    /// <summary>Größe ziehbar machen, nachdem alles gebaut ist: Rahmen bsSizeable, die jetzige Größe ist die
    /// kleinste. AGrow (direktes Kind, alTop) nimmt zusätzliche Höhe auf, die alTop-Elemente darunter bleiben
    /// am unteren Rand; ohne AGrow (nil) nur breiter. In frei gesetzten Dialogen (alNone) wird AGrow unten
    /// verankert und alles darunter vom oberen an den unteren Rand umgehängt.</summary>
    procedure AllowResize(AGrow: TControl);
    /// <summary>AControl wächst mit der Breite seiner Zeile: rechter Rand wie der linke Abstand zur Zeile, oder
    /// bündig, wenn es links bei 0 steht.</summary>
    procedure FitRight(AControl: TControl);
    /// <summary>Mehrzeiliges Feld AMemo: Strg+Enter ruft AAccept, Enter allein beginnt eine neue Zeile; das
    /// Zeichen #10, das Strg+Enter zusätzlich schickt, fügt keine Zeile ein. Setzt OnKeyDown und OnKeyPress.
    /// </summary>
    class procedure AcceptOnCtrlEnter(AMemo: TMemo; const AAccept: TProc); static;
  end;

  /// <summary>Nicht modale Frage, die nur eine Antwort annimmt: Answer schließt das Fenster und führt die Aktion
  /// danach im Hauptthread aus.</summary>
  TAtlasAnswerDialog = class(TAtlasDialog)
  private
    FAnswered: Boolean;
  protected
    /// <summary>Nur die erste Antwort zählt: schließen, AProc (darf nil sein) danach einreihen.</summary>
    procedure Answer(const AProc: TProc);
  public
    /// <summary>Eine Antwort ist gegeben.</summary>
    property Answered: Boolean read FAnswered;
  end;

  /// <summary>Selbst gezeichnetes Fenster ohne Rahmen, das den Fokus nimmt; Farben folgen dem IDE-Thema.</summary>
  TAtlasPopupForm = class(TForm)
  private
    FColors: TAtlasColors;
    FRounded: Boolean;
    FThemedControls: Boolean;
    FPaintsAll: Boolean;
    FClosing: Boolean;
    /// <summary>Mit AValue zeichnet das Fenster jeden Pixel selbst: csOpaque, damit Invalidate kein Löschen des
    /// Hintergrunds anfordert.</summary>
    procedure SetPaintsAll(AValue: Boolean);
    /// <summary>Übernimmt nach einem Themenwechsel die neuen Farben (mit ThemedControls auch das Thema für die
    /// Steuerelemente), setzt Rand und Ecken neu, ruft ColorsChanged und zeichnet neu.</summary>
    procedure HandleThemeChanged;
    /// <summary>Runde Ecken und Rand in der Akzentfarbe beim Fenstermanager setzen (nur mit Rounded und Fenster).
    /// </summary>
    procedure ApplyFrame;
  protected
    /// <summary>Schatten wie die Popups (CS_DROPSHADOW).</summary>
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    /// <summary>Mit PaintsAll Löschen des Hintergrunds übergehen, bevor der Stil der IDE es sieht.</summary>
    procedure WndProc(var Message: TMessage); override;
    /// <summary>Mit ThemedControls das IDE-Thema anwenden, bevor das Fenster sichtbar wird (wie TAtlasDialog).
    /// </summary>
    procedure VisibleChanging; override;
    /// <summary>Thema der IDE hat gewechselt, Colors und Color sind neu gesetzt; danach wird neu gezeichnet.
    /// </summary>
    procedure ColorsChanged; virtual;
  public
    /// <summary>Leeres Fenster ohne Rahmen in den Farben AColors (bis zum nächsten Themenwechsel).</summary>
    constructor CreatePopup(AOwner: TComponent; const AColors: TAtlasColors);
    destructor Destroy; override;
    /// <summary>Farben des Fensters; aus CreatePopup, nach jedem Themenwechsel aus dem IDE-Thema.</summary>
    property Colors: TAtlasColors read FColors;
    /// <summary>Ecken rund und Rand in der Akzentfarbe vom Fenstermanager (ab Windows 11); vor dem Zeigen setzen.
    /// </summary>
    property Rounded: Boolean read FRounded write FRounded;
    /// <summary>VCL-Steuerelemente im Fenster (Knöpfe, Auswahllisten) bekommen das IDE-Thema, vor dem Zeigen und
    /// bei jedem Wechsel; ohne bleibt das Fenster beim VCL-Stil außen vor. Vor dem Zeigen setzen.</summary>
    property ThemedControls: Boolean read FThemedControls write FThemedControls;
    /// <summary>Paint füllt die ganze Fläche selbst: Invalidate und Windows löschen den Hintergrund nie (kein
    /// Flackern beim Neuzeichnen, auch unter dem Stil der IDE).</summary>
    property PaintsAll: Boolean read FPaintsAll write SetPaintsAll;
    /// <summary>Schließen und freigeben (Release); nur der erste Aufruf wirkt.</summary>
    procedure Dismiss;
    /// <summary>Hat Dismiss das Fenster schon geschlossen?</summary>
    property Closing: Boolean read FClosing;
  end;

  /// <summary>Hält höchstens ein Fenster T: Gibt es sich selbst frei (Dismiss), steht Window wieder auf nil;
  /// Destroy gibt ein offenes frei.</summary>
  TAtlasPopupFormHolder<T: TAtlasPopupForm> = class(TComponent)
  private
    FWindow: T;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    /// <summary>AWindow als Fenster übernehmen (vorher keins offen).</summary>
    procedure Hold(AWindow: T);
    /// <summary>Offenes Fenster sofort freigeben; ohne nichts.</summary>
    procedure FreeWindow;
    /// <summary>Offenes Fenster; nil ohne.</summary>
    property Window: T read FWindow;
  public
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Dwmapi,
  System.Math,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.Plugin.Diagnostics.RunningFeature,
  Atlas.Vcl.Theme.Service;

type
  /// <summary>Tastenbehandlung von AcceptOnCtrlEnter; gehört dem Textfeld.</summary>
  TAtlasCtrlEnterHook = class(TComponent)
  private
    FAccept: TProc;
    procedure KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure KeyPress(Sender: TObject; var Key: Char);
  end;

procedure TAtlasCtrlEnterHook.KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (ssCtrl in Shift) then
  begin
    Key := 0;
    if Assigned(FAccept) then
    begin
      FAccept();
    end;
  end;
end;

procedure TAtlasCtrlEnterHook.KeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #10 then
  begin
    Key := #0;
  end;
end;

{ TAtlasButtonRow }

constructor TAtlasButtonRow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Align := alTop;
  AutoSize := True;
  BevelOuter := bvNone;
  Caption := '';
  AlignWithMargins := True;
end;

function TAtlasButtonRow.AddButton(const ACaption: string; AKind: TAtlasButtonKind): TButton;
begin
  Result := TButton.Create(Owner);
  Result.Parent := Self;
  Result.Caption := ACaption;
  Result.Width := ButtonWidth(ACaption);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(0, 0, ScaleValue(cButtonGap), ScaleValue(cButtonGap div 2));
  Result.Default := AKind = TAtlasButtonKind.Default;
  Result.Cancel := AKind = TAtlasButtonKind.Cancel;
  if Result.Cancel then
  begin
    Result.ModalResult := mrCancel;
  end;
end;

function TAtlasButtonRow.AddButton(const ACaption: string): TButton;
begin
  Result := AddButton(ACaption, TAtlasButtonKind.Plain);
end;

function TAtlasButtonRow.ButtonWidth(const ACaption: string): Integer;
begin
  Result := TAtlasDialog.TextWidth(Font, ACaption) + ScaleValue(cButtonPadding);
  if Result < ScaleValue(cButtonMinWidth) then
  begin
    Result := ScaleValue(cButtonMinWidth);
  end;
end;

{ TAtlasNoteLabel }

constructor TAtlasNoteLabel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FKind := TAtlasSignalKind.Info;
  Caption := '';
  WordWrap := True;
  TAtlasUiTheme.Subscribe(Self,
    procedure
    begin
      ApplyKind;
    end);
end;

destructor TAtlasNoteLabel.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  inherited;
end;

procedure TAtlasNoteLabel.ApplyKind;
begin
  // Mit seFont zeichnet der VCL-Stil die Schrift in seiner Textfarbe und übergeht Font.Color.
  if TAtlasUiTheme.UsesStyleText(FKind) then
  begin
    StyleElements := StyleElements + [seFont];
  end
  else
  begin
    StyleElements := StyleElements - [seFont];
  end;
  Font.Color := TAtlasUiTheme.TextColor(FKind);
end;

procedure TAtlasNoteLabel.ShowNote(const AText: string; AKind: TAtlasSignalKind);
begin
  FKind := AKind;
  ApplyKind;
  Caption := AText;
end;

{ TAtlasDialog }

constructor TAtlasDialog.CreateDialog(AOwner: TComponent; const ACaption: string; AWidth96: Integer);
begin
  // Vor dem ersten Handle des Dialogs (#4010). Die Klasse, nicht der Titel: Der kann eine Unit nennen.
  TAtlasHandleEvents.Opening(TAtlasHandleOwner.Window, ClassName);
  inherited CreateNew(AOwner);
  Caption := ACaption;
  BorderStyle := bsDialog;
  Position := poMainFormCenter;
  TAtlasUiTheme.AssignDialogFont(Font);
  // ClientWidth legt das Fenster an: nur, wenn der Dialog die Breite wirklich hier setzen lässt.
  if AWidth96 > 0 then
  begin
    ClientWidth := ScaleValue(AWidth96);
  end;
  TAtlasUiTheme.Subscribe(Self,
    procedure
    begin
      HandleThemeChanged;
    end);
end;

destructor TAtlasDialog.Destroy;
var
  mName: string;
begin
  mName := ClassName;
  TAtlasUiTheme.Unsubscribe(Self);
  inherited;
  TAtlasHandleEvents.Closed(TAtlasHandleOwner.Window, mName);
end;

function TAtlasDialog.ShowModal: Integer;
begin
  TAtlasRunningFeature.ModalBegin;
  try
    Result := inherited ShowModal;
  finally
    TAtlasRunningFeature.ModalEnd;
  end;
end;

class function TAtlasDialog.TextWidth(AFont: TFont; const AText: string): Integer;
var
  mBitmap: Vcl.Graphics.TBitmap;
begin
  // Ausdrücklich die Klasse: Winapi.Windows steht hinter Vcl.Graphics und hat einen Record TBitmap.
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.Canvas.Font.Assign(AFont);
    Result := mBitmap.Canvas.TextWidth(AText);
  finally
    mBitmap.Free;
  end;
end;

class function TAtlasDialog.MainFormWorkArea: TRect;
begin
  Result := Screen.WorkAreaRect;
  if (Application.MainForm <> nil) and (Application.MainForm.Monitor <> nil) then
  begin
    Result := Application.MainForm.Monitor.WorkareaRect;
  end;
end;

class function TAtlasDialog.MaxInitialSize: TSize;
var
  mArea: TRect;
begin
  mArea := MainFormWorkArea;
  Result := TSize.Create(mArea.Width * cMaxScreenShare div 100, mArea.Height * cMaxScreenShare div 100);
end;

class function TAtlasDialog.Confirmed(const AHook: TFunc<string, Boolean>; const AQuestion: string): Boolean;
begin
  if Assigned(AHook) then
  begin
    Result := AHook(AQuestion);
  end
  else
  begin
    Result := MessageDlg(AQuestion, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
  end;
end;

procedure TAtlasDialog.VisibleChanging;
begin
  if not Visible then
  begin
    TAtlasUiTheme.Apply(Self);
  end;
  inherited;
end;

procedure TAtlasDialog.HandleThemeChanged;
begin
  TAtlasUiTheme.Apply(Self);
  ThemeChanged;
end;

procedure TAtlasDialog.ThemeChanged;
begin
end;

function TAtlasDialog.NextTop: Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to ControlCount - 1 do
  begin
    if Controls[mIndex].Top + Controls[mIndex].Height + 1 > Result then
    begin
      Result := Controls[mIndex].Top + Controls[mIndex].Height + 1;
    end;
  end;
end;

function TAtlasDialog.AddRow(AHeight96: Integer): TPanel;
var
  mTop: Integer;
begin
  mTop := NextTop;
  Result := TPanel.Create(Self);
  // Lage vor Align und Parent: Sonst ordnet die VCL alTop-Zeilen beim Anlegen des Fensters nach der
  // vorläufigen Lage und kann die Reihenfolge vertauschen.
  Result.Top := mTop;
  Result.Height := ScaleValue(AHeight96);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap div 2), ScaleValue(cRowGap), 0);
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.Align := alTop;
  Result.Parent := Self;
end;

function TAtlasDialog.AddList(AHeight96, ATopGap96: Integer): TAtlasListBox;
var
  mTop: Integer;
begin
  mTop := NextTop;
  Result := TAtlasListBox.Create(Self);
  // Lage vor Align und Parent wie bei AddRow.
  Result.Top := mTop;
  Result.Height := ScaleValue(AHeight96);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(ATopGap96), ScaleValue(cRowGap), 0);
  Result.Align := alTop;
  Result.Parent := Self;
end;

function TAtlasDialog.NewFlowRow(AGap96: Integer): TFlowPanel;
const
  // Vorläufige Lage hinter allen bisherigen Zeilen (alTop ordnet nach Top).
  cBelowAll = 2000;
begin
  Result := TFlowPanel.Create(Self);
  Result.Parent := Self;
  Result.Align := alTop;
  Result.AutoSize := True;
  Result.BevelOuter := bvNone;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(AGap96), ScaleValue(AGap96 div 2), ScaleValue(AGap96), 0);
  Result.Top := ScaleValue(cBelowAll) + ComponentCount;
end;

function TAtlasDialog.NewTextButton(AParent: TWinControl; const ACaption: string; APadding96,
  AGap96: Integer): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Width := TextWidth(Font, ACaption) + ScaleValue(APadding96);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(0, 0, ScaleValue(AGap96), ScaleValue(AGap96 div 2));
end;

function TAtlasDialog.NewFooterButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.OnClick := AClick;
  Result.Width := Max(TextWidth(Font, ACaption) + ScaleValue(cFooterButtonPadding), ScaleValue(cFooterButtonMinWidth));
  Result.Top := ScaleValue(cRowGap);
  Result.Height := ScaleValue(cFooterButtonHeight);
  Result.Anchors := [akTop, akRight];
end;

function TAtlasDialog.AddLabel(AParent: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := 0;
  Result.Top := ScaleValue(cRowLabelTop);
end;

function TAtlasDialog.AddButtonRow: TAtlasButtonRow;
var
  mTop: Integer;
begin
  mTop := NextTop;
  Result := TAtlasButtonRow.Create(Self);
  // Lage vor Parent wie bei AddRow: Mit Top 0 reihte die VCL die Leiste beim Einhängen zuoberst ein und schob alle
  // Zeilen nach unten; das danach gesetzte alte NextTop lag dann über den letzten Zeilen, die Leiste rutschte
  // zwischen sie, und mit AllowResize blieb Leerraum unter den Knöpfen (#3884).
  Result.Top := mTop;
  Result.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap), ScaleValue(cRowGap), ScaleValue(cRowGap));
  Result.Parent := Self;
end;

function TAtlasDialog.AddNote(AHeight96: Integer): TAtlasNoteLabel;
var
  mRow: TPanel;
begin
  mRow := AddRow(AHeight96);
  Result := TAtlasNoteLabel.Create(Self);
  Result.Parent := mRow;
  Result.Align := alClient;
end;

procedure TAtlasDialog.FitHeight;
begin
  ClientHeight := NextTop + ScaleValue(cRowGap);
end;

procedure TAtlasDialog.AllowResize(AGrow: TControl);
var
  mIndex, mClientWidth, mClientHeight: Integer;
  mControl: TControl;
begin
  mClientWidth := ClientWidth;
  mClientHeight := ClientHeight;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  // Der breitere Rahmen nimmt sonst Platz vom Inhalt.
  ClientWidth := mClientWidth;
  ClientHeight := mClientHeight;
  Constraints.MinWidth := Width;
  Constraints.MinHeight := Height;
  if AGrow = nil then
  begin
    Constraints.MaxHeight := Height;
    Exit;
  end;
  DisableAlign;
  try
    for mIndex := 0 to ControlCount - 1 do
    begin
      mControl := Controls[mIndex];
      if (mControl = AGrow) or (mControl.Top <= AGrow.Top) then
      begin
        Continue;
      end;
      if mControl.Align = alTop then
      begin
        mControl.Align := alBottom;
      end
      else if mControl.Align = alNone then
      begin
        // Frei gesetzte Dialoge: am unteren Rand verankern statt oben.
        mControl.Anchors := mControl.Anchors - [akTop] + [akBottom];
      end;
    end;
    if AGrow.Align = alTop then
    begin
      AGrow.Align := alClient;
    end
    else if AGrow.Align = alNone then
    begin
      AGrow.Anchors := AGrow.Anchors + [akBottom];
    end;
  finally
    EnableAlign;
  end;
end;

class procedure TAtlasDialog.AcceptOnCtrlEnter(AMemo: TMemo; const AAccept: TProc);
var
  mHook: TAtlasCtrlEnterHook;
begin
  mHook := TAtlasCtrlEnterHook.Create(AMemo);
  mHook.FAccept := AAccept;
  AMemo.OnKeyDown := mHook.KeyDown;
  AMemo.OnKeyPress := mHook.KeyPress;
end;

procedure TAtlasDialog.FitRight(AControl: TControl);
var
  mParent: TWinControl;
begin
  mParent := AControl.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  // Ohne Fenster ordnet die VCL die Zeilen nicht an, ihre Breite wäre die vorläufige.
  HandleNeeded;
  AControl.Width := mParent.ClientWidth - AControl.Left - Min(AControl.Left, ScaleValue(cRowGap));
  AControl.Anchors := [akLeft, akTop, akRight];
end;

const
  // Ab Windows 11; in älteren Winapi.Dwmapi nicht deklariert, ältere Systeme übergehen die Attribute.
  cDwmCornerPreference = 33;
  cDwmBorderColor = 34;
  cDwmRoundCorners = 2;

{ TAtlasPopupForm }

constructor TAtlasPopupForm.CreatePopup(AOwner: TComponent; const AColors: TAtlasColors);
begin
  inherited CreateNew(AOwner);
  FColors := AColors;
  BorderStyle := bsNone;
  Position := poDesigned;
  KeyPreview := False;
  DoubleBuffered := True;
  Color := TColor(FColors.Surface);
  TAtlasUiTheme.AssignDialogFont(Font);
  TAtlasUiTheme.Subscribe(Self,
    procedure
    begin
      HandleThemeChanged;
    end);
end;

destructor TAtlasPopupForm.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  inherited;
end;

procedure TAtlasPopupForm.Dismiss;
begin
  if FClosing then
  begin
    Exit;
  end;
  FClosing := True;
  Close;
  Release;
end;

procedure TAtlasPopupForm.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.WindowClass.Style := Params.WindowClass.Style or CS_DROPSHADOW;
end;

procedure TAtlasPopupForm.CreateWnd;
begin
  inherited CreateWnd;
  ApplyFrame;
end;

procedure TAtlasPopupForm.SetPaintsAll(AValue: Boolean);
begin
  FPaintsAll := AValue;
  // Mit csOpaque fordert Invalidate kein Löschen an (InvalidateRect mit bErase = False).
  if AValue then
  begin
    ControlStyle := ControlStyle + [csOpaque];
  end
  else
  begin
    ControlStyle := ControlStyle - [csOpaque];
  end;
end;

procedure TAtlasPopupForm.WndProc(var Message: TMessage);
begin
  // Vor inherited: Der Stil der IDE bekommt die Nachricht dort zuerst und füllte die Fläche am Bildschirm. Wenn ein
  // Kind den Hintergrund der Eltern in seinen DC holt (wParam = lParam), bleibt es beim Üblichen.
  if FPaintsAll and (Message.Msg = WM_ERASEBKGND) and (Message.WParam <> WPARAM(Message.LParam)) then
  begin
    Message.Result := 1;
    Exit;
  end;
  inherited WndProc(Message);
end;

procedure TAtlasPopupForm.VisibleChanging;
begin
  if FThemedControls and not Visible then
  begin
    TAtlasUiTheme.Apply(Self);
  end;
  inherited;
end;

procedure TAtlasPopupForm.ApplyFrame;
var
  mPreference, mBorder: DWORD;
begin
  if not FRounded or not HandleAllocated then
  begin
    Exit;
  end;
  mPreference := cDwmRoundCorners;
  DwmSetWindowAttribute(Handle, cDwmCornerPreference, @mPreference, SizeOf(mPreference));
  mBorder := DWORD(FColors.Accent);
  DwmSetWindowAttribute(Handle, cDwmBorderColor, @mBorder, SizeOf(mBorder));
end;

procedure TAtlasPopupForm.HandleThemeChanged;
begin
  if FThemedControls then
  begin
    TAtlasUiTheme.Apply(Self);
  end;
  FColors := TAtlasUiTheme.Colors;
  Color := TColor(FColors.Surface);
  ApplyFrame;
  ColorsChanged;
  Invalidate;
end;

procedure TAtlasPopupForm.ColorsChanged;
begin
end;

{ TAtlasAnswerDialog }

procedure TAtlasAnswerDialog.Answer(const AProc: TProc);
begin
  if FAnswered then
  begin
    Exit;
  end;
  FAnswered := True;
  Close;
  if Assigned(AProc) then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.Settings,
      procedure
      begin
        AProc();
      end);
  end;
end;

{ TAtlasPopupFormHolder<T> }

destructor TAtlasPopupFormHolder<T>.Destroy;
begin
  FreeWindow;
  inherited;
end;

procedure TAtlasPopupFormHolder<T>.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = TComponent(FWindow)) then
  begin
    FWindow := nil;
  end;
end;

procedure TAtlasPopupFormHolder<T>.Hold(AWindow: T);
begin
  FWindow := AWindow;
  FWindow.FreeNotification(Self);
end;

procedure TAtlasPopupFormHolder<T>.FreeWindow;
var
  mWindow: T;
begin
  mWindow := FWindow;
  FWindow := nil;
  if mWindow <> nil then
  begin
    mWindow.RemoveFreeNotification(Self);
    mWindow.Free;
  end;
end;

end.

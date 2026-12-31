/// <summary>Auswahlfenster zu einem Feld der Feldleiste: Liste mit Suche, Häkchen oder Eingabe.</summary>
/// <remarks>
/// Auswahlfenster zu einem Feld der Feldleiste im Fenster „Atlas-Issue“ (#2434), links neben dem Feld:
///   Erlaubte Übergänge          Überschrift, nur bei festen Übergängen
///   [Suchen …            ]      nur mit Hinweis für das Suchfeld
///   ✓ ■ 2.1.0                   Häkchen, Farbe, Name, gedämpft dahinter der Zusatz (Anmeldename, Board)
///     ■ 2.2.0
///   ✓ (AB) Anna Berger anna     bei Personen der Kreis mit Bild bzw. Initialen (#2455)
///   Werte werden geladen …      Zeile für Laden, Fehler, „Keine Treffer“
///   [ ] Mit Kommentar …         nur, wo ein Kommentar möglich ist; ebenso Strg+Klick und Strg+Enter
/// Ein Wert: Enter oder Klick wählt. Mehrere: Leertaste oder Klick setzt Häkchen, Enter oder ein Klick daneben
/// übernimmt. Steht Text im Suchfeld, ist die Leertaste dort ein Leerzeichen, bis eine Pfeiltaste die Markierung
/// bewegt; Strg+Leertaste setzt das Häkchen immer. Zeile: Enter, mehrere Zeilen: Strg+Enter schreibt, vorher prüft die
/// Steuerung. Esc verwirft immer. Hat sich nichts geändert, schließt das Fenster ohne Antwort; eine geänderte Eingabe
/// bleibt beim Klick daneben offen, damit nichts Getipptes verloren geht.
/// Sucht der Tracker (Remote), ist nach der Antwort der erste Treffer markiert und bis dahin nichts: Enter wählt nie
/// etwas, das der Benutzer nicht gesucht hat. Eine Markierung, die er seit der Suche selbst gesetzt hat, bleibt.
/// Welche Einträge Personen sind, sagt TAtlasIssueFieldItem.Person (mit Anmeldenamen). Gibt es eine, haben alle Zeilen
/// Platz für den Kreis, auch „Leer“: Die Namen stehen untereinander. Bei ausgeschalteten Bildern (issues.avatars)
/// entfällt der Kreis samt Platz. Trifft ein Bild ein, zeichnet sich die Liste nur neu.
/// Gewählt wird erst gemeldet, wenn das Fenster zu ist. Es lebt danach bis zur nächsten Nachricht weiter
/// (TAtlasPopupForm.Dismiss); wer auf die Antwort hin einen Dialog öffnet, wartet diese ab. Die Zeilen legt
/// TAtlasIssueStack ab. Die Rechnung steht ohne Fenster in TAtlasIssueFieldItems und TAtlasIssueFieldPopupLayout,
/// gezeichnet wird mit TAtlasIssueFieldDraw.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.FieldPopup;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Rechnet mit den Einträgen der Auswahl: filtern, Häkchen setzen, nach dem Nachladen zusammenführen.
  /// </summary>
  TAtlasIssueFieldItems = class
  public
    /// <summary>Indizes der Einträge, in deren Namen oder Zusatz jedes Wort von AText steht (ohne Groß- und
    /// Kleinschreibung), in ihrer Reihenfolge; ohne Text alle.</summary>
    class function Filter(const AItems: TArray<TAtlasIssueFieldItem>; const AText: string): TArray<Integer>; static;
    /// <summary>AItems mit umgekehrtem Häkchen bei AIndex. „Leer“ (Id '') und Werte schließen sich aus: Ein Wert
    /// nimmt „Leer“ weg und umgekehrt, ohne Werte gilt „Leer“, wenn es das gibt.</summary>
    class function Toggle(const AItems: TArray<TAtlasIssueFieldItem>; AIndex: Integer): TArray<TAtlasIssueFieldItem>;
      static;
    /// <summary>Neue Einträge ANew mit den Häkchen aus AOld; gewählte aus AOld, die in ANew fehlen, hängen hinten an.
    /// Ohne AOld gelten die Häkchen von ANew.</summary>
    class function Merge(const AOld, ANew: TArray<TAtlasIssueFieldItem>): TArray<TAtlasIssueFieldItem>; static;
    /// <summary>Kennungen der Einträge mit Häkchen.</summary>
    class function CheckedIds(const AItems: TArray<TAtlasIssueFieldItem>): TArray<string>; static;
    /// <summary>Dieselben Kennungen, gleich in welcher Reihenfolge.</summary>
    class function SameIds(const ALeft, ARight: TArray<string>): Boolean; static;
    /// <summary>Index des Eintrags mit der Kennung AId; -1 ohne.</summary>
    class function IndexOf(const AItems: TArray<TAtlasIssueFieldItem>; const AId: string): Integer; static;
    /// <summary>Trägt ein Eintrag eine Person?</summary>
    class function HasPeople(const AItems: TArray<TAtlasIssueFieldItem>): Boolean; static;
  end;

  /// <summary>Rechnet Lage und Größe des Auswahlfensters, alles in Gerätepixeln.</summary>
  TAtlasIssueFieldPopupLayout = class
  public const
    /// <summary>Höchstens so viele Zeilen zeigt die Liste, danach blättert sie.</summary>
    cMaxRows = 10;
  public
    /// <summary>Fenster der Größe ASize links neben dem Feld AField (Bildschirm), AGap Abstand; ohne Platz dort unter
    /// dem Feld, ohne Platz darunter darüber. Bleibt in der Arbeitsfläche AArea.</summary>
    class function Place(const AField, AArea: TRect; const ASize: TSize; AGap: Integer): TRect; static;
    /// <summary>Zeilen der Liste bei ACount Einträgen: mindestens eine, höchstens cMaxRows.</summary>
    class function Rows(ACount: Integer): Integer; static;
    /// <summary>Breite für den Inhalt AContent zwischen AMin und AMax.</summary>
    class function Width(AContent, AMin, AMax: Integer): Integer; static;
  end;

  /// <summary>Wie ein Eintrag der Liste gezeichnet wird; Maße in Gerätepixeln.</summary>
  TAtlasIssueFieldItemLook = record
    Colors: TAtlasColors;
    /// <summary>Kästchen vor jedem Eintrag; sonst nur ein Häkchen vor dem gewählten.</summary>
    Boxes: Boolean;
    Selected: Boolean;
    /// <summary>Abstand zwischen den Teilen und zum Rand.</summary>
    Gap: Integer;
    /// <summary>Kante des Kästchens und des Farbfelds.</summary>
    Mark: Integer;
    Swatch: Integer;
    /// <summary>Durchmesser des Kreises vor dem Namen einer Person, ohne Person bleibt der Platz frei („Leer“); 0 =
    /// keine Kreise.</summary>
    Avatar: Integer;
  end;

  /// <summary>Zeichenbausteine der Feldleiste und ihrer Auswahl.</summary>
  TAtlasIssueFieldDraw = class
  public
    /// <summary>Farbfeld mit Rand in ARect; ohne gültige Farbe AHex (#rrggbb) nichts und False.</summary>
    class function Swatch(ACanvas: TCanvas; const ARect: TRect; const AHex: string;
      const AColors: TAtlasColors): Boolean; static;
    /// <summary>Quadrat der Kante ASize links in AArea, senkrecht mittig.</summary>
    class function Square(const AArea: TRect; ASize: Integer): TRect; static;
    /// <summary>AText einzeilig in ARect, zu lang mit „…“.</summary>
    class procedure Text(ACanvas: TCanvas; const ARect: TRect; const AText: string; AColor: TColor); static;
    /// <summary>Eintrag AItem der Liste in ARect.</summary>
    class procedure Item(ACanvas: TCanvas; const ARect: TRect; const AItem: TAtlasIssueFieldItem;
      const ALook: TAtlasIssueFieldItemLook); static;
  end;

  /// <summary>Meldungen des Auswahlfensters; nil = nichts.</summary>
  TAtlasIssueFieldPopupEvents = record
    /// <summary>Suchtext nach einer kurzen Pause beim Tippen, nur mit TAtlasIssueFieldPrompt.Remote.</summary>
    Search: TProc<string>;
    /// <summary>Prüft die Eingabe (Feld, Text) vor der Antwort: '' = in Ordnung, sonst der Grund.</summary>
    Check: TFunc<string, string, string>;
    /// <summary>Fenster vom Benutzer geschlossen, vor Answer. True: mit Taste oder Wahl, der Fokus gehört zurück ans
    /// Feld; False: Er hat woanders hingeklickt.</summary>
    Closed: TProc<Boolean>;
    /// <summary>Gewählt bzw. eingegeben.</summary>
    Answer: TProc<TAtlasIssueFieldAnswer>;
  end;

  /// <summary>Steuerelemente des Auswahlfensters; sie gehören ihm. Search, List und Comment gibt es nur bei einer
  /// Auswahl, Input nur bei einer Eingabe; sonst nil.</summary>
  TAtlasIssueFieldPopupParts = record
    /// <summary>Ablagefläche aller Zeilen.</summary>
    Stack: TAtlasIssueStack;
    Heading: TLabel;
    /// <summary>Suchfeld; nil auch ohne Hinweis dafür.</summary>
    Search: TEdit;
    List: TAtlasListBox;
    /// <summary>TEdit für eine Zeile, TMemo für mehrere.</summary>
    Input: TCustomEdit;
    /// <summary>Laden, Fehler, „Keine Treffer“, Grund einer abgelehnten Eingabe.</summary>
    Note: TLabel;
    /// <summary>„Mit Kommentar …“.</summary>
    Comment: TCheckBox;
    /// <summary>Tasten bzw. Schreibweise.</summary>
    Hint: TLabel;
    /// <summary>Pause beim Tippen, bevor die Suche den Tracker fragt.</summary>
    Timer: TTimer;
  end;

  /// <summary>Auswahlfenster zu einem Feld: nimmt den Fokus und schließt sich nach Wahl, Esc oder Klick daneben.
  /// </summary>
  TAtlasIssueFieldPopup = class(TAtlasPopupForm)
  public const
    /// <summary>Pause beim Tippen bis zur Suche beim Tracker.</summary>
    cSearchDelayMs = 300;
  private
    FPrompt: TAtlasIssueFieldPrompt;
    FEvents: TAtlasIssueFieldPopupEvents;
    FParts: TAtlasIssueFieldPopupParts;
    /// <summary>Feld auf dem Bildschirm, neben dem das Fenster steht.</summary>
    FAnchor: TRect;
    /// <summary>Gezeigte Zeilen: Indizes in FPrompt.Items.</summary>
    FShown: TArray<Integer>;
    /// <summary>Häkchen, wie das Feld sie kennt: Unverändert gibt es keine Antwort.</summary>
    FStartIds: TArray<string>;
    /// <summary>Geschlossen; weitere Tasten und Klicks zählen nicht.</summary>
    FDone: Boolean;
    /// <summary>Die Taste ist verbraucht, ihr Zeichen kommt nicht im Feld an.</summary>
    FSwallow: Boolean;
    /// <summary>Der Benutzer hat die Markierung seit der letzten Änderung am Suchtext selbst gesetzt.</summary>
    FMoved: Boolean;
    /// <summary>Teil in die Ablagefläche einhängen; Tasten gehen an PartKeyDown.</summary>
    procedure PlacePart(AControl: TControl);
    /// <summary>Verborgene, umbrechende Zeile.</summary>
    function AddLabel: TLabel;
    /// <summary>Suchfeld, Liste und „Mit Kommentar …“.</summary>
    procedure AddList;
    /// <summary>Eingabefeld für eine bzw. mehrere Zeilen.</summary>
    procedure AddInput;
    /// <summary>Liste nach Suchtext füllen; markiert bleibt AKeepId, sonst der gewählte Eintrag, beim Suchen der
    /// erste Treffer (Remote: FPrompt.Hit, ohne Treffer nichts).</summary>
    procedure ShowItems(const AKeepId: string);
    /// <summary>Zeilen über und unter der Liste; AProblem '' = Stand der Auswahl.</summary>
    procedure ShowNotes(const AProblem: string);
    /// <summary>Durchmesser der Kreise; 0, wenn kein Eintrag eine Person ist oder die Bilder aus sind.</summary>
    function AvatarSize: Integer;
    /// <summary>Höhen und Lage zum Inhalt; das Fenster bleibt am Feld.</summary>
    procedure Arrange;
    /// <summary>Markierung in der Liste um ADelta Zeilen verschieben.</summary>
    procedure Step(ADelta: Integer);
    /// <summary>Index des markierten Eintrags in FPrompt.Items; False ohne.</summary>
    function SelectedIndex(out AIndex: Integer): Boolean;
    /// <summary>Häkchen der markierten Zeile umkehren.</summary>
    procedure ToggleSelected;
    /// <summary>Markierte Zeile, Häkchen bzw. Eingabe übernehmen. AControl: Strg war gedrückt (mit Kommentar);
    /// AFocus wie Closed.</summary>
    procedure Accept(AControl, AFocus: Boolean);
    /// <summary>Geänderte Eingabe prüfen und AAnswer damit füllen; False: abgelehnt, der Grund steht darunter.
    /// </summary>
    function TakeInput(var AAnswer: TAtlasIssueFieldAnswer; out AChanged: Boolean): Boolean;
    /// <summary>Schließen und melden; nur der erste Aufruf wirkt.</summary>
    procedure Finish(const AAnswer: TAtlasIssueFieldAnswer; AAnswered, AFocus: Boolean);
    /// <summary>Taste AKey aus ASender ausführen; False: Sie gehört dem Steuerelement.</summary>
    function UseKey(ASender: TObject; AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Taste in Suchfeld, Liste, Eingabe oder „Mit Kommentar …“.</summary>
    procedure PartKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeichen einer verbrauchten Taste verwerfen.</summary>
    procedure PartKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Text geändert: filtern, Suche anstoßen bzw. Meldung wegnehmen.</summary>
    procedure TextChange(Sender: TObject);
    /// <summary>Tipppause vorbei: beim Tracker suchen lassen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Klick in die Liste wählt bzw. setzt das Häkchen.</summary>
    procedure ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Zeile der Liste zeichnen.</summary>
    procedure ListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    /// <summary>Klick daneben: übernehmen, verwerfen oder, bei geänderter Eingabe, offen bleiben.</summary>
    procedure FormDeactivate(Sender: TObject);
  protected
    /// <summary>Rand in der Akzentfarbe.</summary>
    procedure Paint; override;
    /// <summary>Farben der Steuerelemente nach einem Themenwechsel.</summary>
    procedure ColorsChanged; override;
  public
    /// <summary>Fenster in den Farben AColors, noch ohne Inhalt; es gehört AOwner.</summary>
    constructor CreateField(AOwner: TComponent; const AColors: TAtlasColors;
      const AEvents: TAtlasIssueFieldPopupEvents);
    /// <summary>Auswahl APrompt neben dem Feld AField (Bildschirm) zeigen; einmal je Fenster.</summary>
    procedure Open(const APrompt: TAtlasIssueFieldPrompt; const AField: TRect);
    /// <summary>Einträge und Hinweise der offenen Auswahl auffrischen; Suchtext, Markierung, Häkchen und Eingabe des
    /// Benutzers bleiben.</summary>
    procedure Refresh(const APrompt: TAtlasIssueFieldPrompt); reintroduce;
    /// <summary>Schließen, ohne etwas zu melden.</summary>
    procedure Discard;
    /// <summary>Feld, zu dem das Fenster gehört.</summary>
    property FieldId: string read FPrompt.FieldId;
    /// <summary>Einträge mit den Häkchen des Benutzers, auch die gerade nicht gezeigten.</summary>
    property Items: TArray<TAtlasIssueFieldItem> read FPrompt.Items;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasIssueFieldPopupParts read FParts;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Forms,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

type
  /// <summary>Zugriff auf Farbe und Schrift jedes Steuerelements.</summary>
  TControlAccess = class(TControl);

const
  /// <summary>Maße bei 96 dpi: Rand des Fensters, Abstand zum Feld und am Rand der Fläche, Abstand der Teile.</summary>
  cFrame = 1;
  cGap = 6;
  cInnerGap = 3;
  /// <summary>Breite einer Auswahl und einer mehrzeiligen Eingabe.</summary>
  cMinWidth = 220;
  cMaxWidth = 400;
  cMemoWidth = 340;
  cMemoHeight = 90;
  /// <summary>Kästchen und Farbfeld vor einem Eintrag; Platz neben seinem Text für beide, Abstände und Bildlaufleiste.
  /// </summary>
  cMarkSize = 12;
  cSwatchSize = 10;
  cItemExtra = 72;
  /// <summary>Kreis mit Bild bzw. Initialen vor einer Person.</summary>
  cAvatarSize = 20;
  /// <summary>Oberer und unterer Rand der Liste zusammen.</summary>
  cListBorder = 4;
  cCheckMark = '✓';

/// <summary>Breite des längsten Eintrags aus AItems in AFont und Zeilenhöhe ALine, ohne Fenster gemessen.</summary>
function MeasureItems(AFont: TFont; const AItems: TArray<TAtlasIssueFieldItem>; out ALine: Integer): Integer;
var
  mBitmap: Vcl.Graphics.TBitmap;
  mItem: TAtlasIssueFieldItem;
begin
  Result := 0;
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.Canvas.Font.Assign(AFont);
    ALine := mBitmap.Canvas.TextHeight('Wg');
    for mItem in AItems do
    begin
      Result := Max(Result, mBitmap.Canvas.TextWidth(mItem.Caption + mItem.Detail));
    end;
  finally
    mBitmap.Free;
  end;
end;

/// <summary>Zeile unter der Liste: lädt, Hinweis der Steuerung oder warum die Liste leer ist; '' ohne.</summary>
function StatusText(const APrompt: TAtlasIssueFieldPrompt; AShown: Integer): string;
begin
  Result := APrompt.Note;
  if APrompt.Loading then
  begin
    Result := TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId.Loading);
  end
  else if (Result = '') and (AShown = 0) then
  begin
    Result := TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId.NoMatch);
    if Length(APrompt.Items) = 0 then
    begin
      Result := TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId.NoValues);
    end;
  end;
end;

/// <summary>Tasten und Schreibweise zur Art der Auswahl; '' ohne.</summary>
function HintText(const APrompt: TAtlasIssueFieldPrompt): string;
begin
  Result := APrompt.InputHint;
  if APrompt.Editor = TAtlasIssueFieldEditor.Multi then
  begin
    Result := TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId.MultiKeys);
  end
  else if APrompt.Editor = TAtlasIssueFieldEditor.Memo then
  begin
    if Result <> '' then
    begin
      Result := Result + #13#10;
    end;
    Result := Result + TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId.MemoKeys);
  end;
end;

/// <summary>Zeilen, um die eine Pfeil- oder Bildtaste die Markierung verschiebt.</summary>
function StepOf(AKey: Word): Integer;
begin
  Result := 1;
  if AKey in [VK_PRIOR, VK_NEXT] then
  begin
    Result := TAtlasIssueFieldPopupLayout.cMaxRows - 1;
  end;
  if AKey in [VK_UP, VK_PRIOR] then
  begin
    Result := -Result;
  end;
end;

/// <summary>Text im Suchfeld AEdit ohne Leerraum am Rand; '' ohne Suchfeld.</summary>
function TextOf(AEdit: TEdit): string;
begin
  Result := '';
  if AEdit <> nil then
  begin
    Result := Trim(AEdit.Text);
  end;
end;

/// <summary>AText mit #10 als Zeilenende, wie die Tracker es liefern.</summary>
function PlainBreaks(const AText: string): string;
begin
  Result := StringReplace(AText, #13#10, #10, [rfReplaceAll]);
end;

/// <summary>ALabel mit AText zeigen, ohne Text verbergen.</summary>
procedure ShowText(ALabel: TLabel; const AText: string);
begin
  ALabel.Caption := AText;
  ALabel.Visible := AText <> '';
end;

/// <summary>Fokus auf AControl, sofern es ihn nehmen kann.</summary>
procedure FocusOn(AControl: TWinControl);
begin
  if AControl.Showing and AControl.CanFocus then
  begin
    AControl.SetFocus;
  end;
end;

{ TAtlasIssueFieldItems }

class function TAtlasIssueFieldItems.Filter(const AItems: TArray<TAtlasIssueFieldItem>;
  const AText: string): TArray<Integer>;
var
  mIndex, mCount: Integer;
  mText, mWord: string;
  mWords: TArray<string>;
  mFits: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  mWords := AnsiLowerCase(AText).Split([' ']);
  mCount := 0;
  for mIndex := 0 to High(AItems) do
  begin
    mText := AnsiLowerCase(AItems[mIndex].Caption + ' ' + AItems[mIndex].Detail);
    mFits := True;
    for mWord in mWords do
    begin
      mFits := mFits and ((mWord = '') or mText.Contains(mWord));
    end;
    if mFits then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasIssueFieldItems.Toggle(const AItems: TArray<TAtlasIssueFieldItem>;
  AIndex: Integer): TArray<TAtlasIssueFieldItem>;
var
  mIndex, mEmpty: Integer;
  mAny: Boolean;
begin
  Result := Copy(AItems);
  Result[AIndex].Checked := not Result[AIndex].Checked;
  mEmpty := IndexOf(Result, '');
  if mEmpty < 0 then
  begin
    Exit;
  end;
  mAny := False;
  for mIndex := 0 to High(Result) do
  begin
    if mIndex <> mEmpty then
    begin
      Result[mIndex].Checked := Result[mIndex].Checked and (AIndex <> mEmpty);
      mAny := mAny or Result[mIndex].Checked;
    end;
  end;
  Result[mEmpty].Checked := not mAny;
end;

class function TAtlasIssueFieldItems.Merge(const AOld,
  ANew: TArray<TAtlasIssueFieldItem>): TArray<TAtlasIssueFieldItem>;
var
  mIndex, mOld: Integer;
begin
  Result := Copy(ANew);
  if Length(AOld) = 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result) do
  begin
    mOld := IndexOf(AOld, Result[mIndex].Id);
    if mOld >= 0 then
    begin
      Result[mIndex].Checked := AOld[mOld].Checked;
    end;
  end;
  for mIndex := 0 to High(AOld) do
  begin
    if AOld[mIndex].Checked and (IndexOf(ANew, AOld[mIndex].Id) < 0) then
    begin
      Result := Result + [AOld[mIndex]];
    end;
  end;
end;

class function TAtlasIssueFieldItems.CheckedIds(const AItems: TArray<TAtlasIssueFieldItem>): TArray<string>;
var
  mItem: TAtlasIssueFieldItem;
begin
  Result := nil;
  for mItem in AItems do
  begin
    if mItem.Checked then
    begin
      Result := Result + [mItem.Id];
    end;
  end;
end;

class function TAtlasIssueFieldItems.SameIds(const ALeft, ARight: TArray<string>): Boolean;
var
  mLeft, mRight: string;
  mFound: Boolean;
begin
  Result := Length(ALeft) = Length(ARight);
  for mLeft in ALeft do
  begin
    mFound := False;
    for mRight in ARight do
    begin
      mFound := mFound or (mLeft = mRight);
    end;
    Result := Result and mFound;
  end;
end;

class function TAtlasIssueFieldItems.IndexOf(const AItems: TArray<TAtlasIssueFieldItem>; const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := High(AItems) downto 0 do
  begin
    if AItems[mIndex].Id = AId then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasIssueFieldItems.HasPeople(const AItems: TArray<TAtlasIssueFieldItem>): Boolean;
var
  mItem: TAtlasIssueFieldItem;
begin
  Result := False;
  for mItem in AItems do
  begin
    Result := Result or (mItem.Person.Login <> '');
  end;
end;

{ TAtlasIssueFieldPopupLayout }

class function TAtlasIssueFieldPopupLayout.Place(const AField, AArea: TRect; const ASize: TSize;
  AGap: Integer): TRect;
var
  mLeft, mTop: Integer;
begin
  mLeft := AField.Left - AGap - ASize.cx;
  mTop := AField.Top;
  if mLeft < AArea.Left then
  begin
    mLeft := AField.Left;
    mTop := AField.Bottom;
    if (mTop + ASize.cy > AArea.Bottom) and (AField.Top - ASize.cy >= AArea.Top) then
    begin
      mTop := AField.Top - ASize.cy;
    end;
  end;
  // Obere linke Ecke zuletzt: Ist die Fläche zu klein, bleiben Suchfeld und Anfang der Liste sichtbar.
  mLeft := Max(AArea.Left, Min(mLeft, AArea.Right - ASize.cx));
  mTop := Max(AArea.Top, Min(mTop, AArea.Bottom - ASize.cy));
  Result := TRect.Create(mLeft, mTop, mLeft + ASize.cx, mTop + ASize.cy);
end;

class function TAtlasIssueFieldPopupLayout.Rows(ACount: Integer): Integer;
begin
  Result := EnsureRange(ACount, 1, cMaxRows);
end;

class function TAtlasIssueFieldPopupLayout.Width(AContent, AMin, AMax: Integer): Integer;
begin
  Result := EnsureRange(AContent, AMin, AMax);
end;

{ TAtlasIssueFieldDraw }

class function TAtlasIssueFieldDraw.Swatch(ACanvas: TCanvas; const ARect: TRect; const AHex: string;
  const AColors: TAtlasColors): Boolean;
var
  mColor: TAtlasColor;
begin
  Result := TAtlasColors.ParseColor(AHex, mColor);
  if not Result then
  begin
    Exit;
  end;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(mColor);
  // Rand, damit auch ein weißes Feld auf heller Fläche zu sehen ist.
  ACanvas.Pen.Color := TColor(AColors.Muted);
  ACanvas.Rectangle(ARect);
end;

class function TAtlasIssueFieldDraw.Square(const AArea: TRect; ASize: Integer): TRect;
var
  mTop: Integer;
begin
  mTop := AArea.Top + (AArea.Height - ASize) div 2;
  Result := TRect.Create(AArea.Left, mTop, AArea.Left + ASize, mTop + ASize);
end;

class procedure TAtlasIssueFieldDraw.Text(ACanvas: TCanvas; const ARect: TRect; const AText: string; AColor: TColor);
var
  mRect: TRect;
begin
  mRect := ARect;
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Color := AColor;
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), mRect, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX or DT_END_ELLIPSIS);
  ACanvas.Brush.Style := bsSolid;
end;

class procedure TAtlasIssueFieldDraw.Item(ACanvas: TCanvas; const ARect: TRect; const AItem: TAtlasIssueFieldItem;
  const ALook: TAtlasIssueFieldItemLook);
var
  mRest, mMark: TRect;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(ALook.Colors.Surface);
  if ALook.Selected then
  begin
    ACanvas.Brush.Color := TColor(ALook.Colors.Selection);
  end;
  ACanvas.FillRect(ARect);
  mRest := ARect;
  Inc(mRest.Left, ALook.Gap);
  Dec(mRest.Right, ALook.Gap);
  mMark := Square(mRest, ALook.Mark);
  if ALook.Boxes then
  begin
    ACanvas.Pen.Color := TColor(ALook.Colors.Muted);
    ACanvas.Rectangle(mMark);
  end;
  if AItem.Checked then
  begin
    // Etwas breiter als das Kästchen: Das Zeichen selbst wird nicht gekürzt.
    Text(ACanvas, TRect.Create(mMark.Left, ARect.Top, mMark.Right + ALook.Gap, ARect.Bottom), cCheckMark,
      TColor(ALook.Colors.Accent));
  end;
  mRest.Left := mMark.Right + ALook.Gap;
  if ALook.Avatar > 0 then
  begin
    if AItem.Person.Login <> '' then
    begin
      TAtlasAvatarPainter.Paint(ACanvas, Square(mRest, ALook.Avatar), AItem.Person, ALook.Colors);
    end;
    // Auch ohne Person: Die Namen stehen untereinander.
    Inc(mRest.Left, ALook.Avatar + ALook.Gap);
  end;
  if Swatch(ACanvas, Square(mRest, ALook.Swatch), AItem.Color, ALook.Colors) then
  begin
    Inc(mRest.Left, ALook.Swatch + ALook.Gap);
  end;
  Text(ACanvas, mRest, AItem.Caption, TColor(ALook.Colors.Text));
  if AItem.Detail <> '' then
  begin
    mRest.Left := Min(mRest.Right, mRest.Left + ACanvas.TextWidth(AItem.Caption) + ALook.Gap);
    Text(ACanvas, mRest, AItem.Detail, TColor(ALook.Colors.Muted));
  end;
end;

{ TAtlasIssueFieldPopup }

constructor TAtlasIssueFieldPopup.CreateField(AOwner: TComponent; const AColors: TAtlasColors;
  const AEvents: TAtlasIssueFieldPopupEvents);
begin
  inherited CreatePopup(AOwner, AColors);
  FEvents := AEvents;
  // Bildlaufleisten und Häkchen im IDE-Thema; Fläche und Schrift setzt das Fenster selbst.
  ThemedControls := True;
  StyleElements := [seBorder];
  PaintsAll := True;
  OnDeactivate := FormDeactivate;
  // Ohne Liste und Suchfeld (Laden) hat das Fenster selbst den Fokus; Esc muss auch dann schließen.
  OnKeyDown := PartKeyDown;
  FParts.Stack := TAtlasIssueStack.Create(Self);
  FParts.Stack.Parent := Self;
  TAtlasControlScaling.SetPadding(FParts.Stack, cInnerGap, cInnerGap, cInnerGap, cInnerGap);
  FParts.Timer := TTimer.Create(Self);
  FParts.Timer.Enabled := False;
  FParts.Timer.Interval := cSearchDelayMs;
  FParts.Timer.OnTimer := TimerTick;
  TAtlasAvatarPainter.Listen(Self,
    procedure
    begin
      if FParts.List <> nil then
      begin
        FParts.List.Invalidate;
      end;
    end);
end;

procedure TAtlasIssueFieldPopup.PlacePart(AControl: TControl);
begin
  AControl.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(AControl, cInnerGap);
  AControl.StyleElements := [seBorder];
  AControl.Parent := FParts.Stack;
end;

function TAtlasIssueFieldPopup.AddLabel: TLabel;
begin
  Result := TAtlasWrapLabel.Create(Self);
  Result.Visible := False;
  PlacePart(Result);
end;

procedure TAtlasIssueFieldPopup.AddList;
begin
  if FPrompt.SearchHint <> '' then
  begin
    FParts.Search := TEdit.Create(Self);
    PlacePart(FParts.Search);
    FParts.Search.TextHint := FPrompt.SearchHint;
    FParts.Search.OnKeyDown := PartKeyDown;
    FParts.Search.OnKeyPress := PartKeyPress;
    FParts.Search.OnChange := TextChange;
  end;
  FParts.List := TAtlasListBox.Create(Self);
  PlacePart(FParts.List);
  FParts.List.Style := lbOwnerDrawFixed;
  FParts.List.OnDrawItem := ListDrawItem;
  FParts.List.OnMouseUp := ListMouseUp;
  FParts.List.OnKeyDown := PartKeyDown;
  FParts.List.OnKeyPress := PartKeyPress;
  FParts.Note := AddLabel;
  FParts.Comment := TCheckBox.Create(Self);
  FParts.Comment.Visible := False;
  PlacePart(FParts.Comment);
  // Kästchen und Text zeichnet der Stil der IDE, sonst wäre die Schrift im dunklen Thema schwarz.
  FParts.Comment.StyleElements := [seFont, seClient, seBorder];
  FParts.Comment.OnKeyDown := PartKeyDown;
end;

procedure TAtlasIssueFieldPopup.AddInput;
var
  mEdit: TEdit;
  mMemo: TMemo;
begin
  if FPrompt.Editor = TAtlasIssueFieldEditor.Memo then
  begin
    mMemo := TMemo.Create(Self);
    PlacePart(mMemo);
    mMemo.Height := ScaleValue(cMemoHeight);
    mMemo.ScrollBars := TScrollStyle.ssVertical;
    mMemo.OnKeyDown := PartKeyDown;
    mMemo.OnKeyPress := PartKeyPress;
    mMemo.Text := AdjustLineBreaks(FPrompt.Text, tlbsCRLF);
    mMemo.OnChange := TextChange;
    FParts.Input := mMemo;
  end
  else
  begin
    mEdit := TEdit.Create(Self);
    PlacePart(mEdit);
    mEdit.OnKeyDown := PartKeyDown;
    mEdit.OnKeyPress := PartKeyPress;
    mEdit.Text := FPrompt.Text;
    mEdit.OnChange := TextChange;
    FParts.Input := mEdit;
  end;
  FParts.Note := AddLabel;
end;

procedure TAtlasIssueFieldPopup.Open(const APrompt: TAtlasIssueFieldPrompt; const AField: TRect);
begin
  FPrompt := APrompt;
  FAnchor := AField;
  FStartIds := TAtlasIssueFieldItems.CheckedIds(FPrompt.Items);
  // Titel für Vorleseprogramme; zu sehen ist er nicht.
  Caption := FPrompt.Caption;
  FParts.Heading := AddLabel;
  if FPrompt.Editor in [TAtlasIssueFieldEditor.Line, TAtlasIssueFieldEditor.Memo] then
  begin
    AddInput;
  end
  else
  begin
    AddList;
    ShowItems('');
  end;
  FParts.Hint := AddLabel;
  ColorsChanged;
  ShowNotes('');
  Arrange;
  Show;
  // Auf einem Bildschirm mit anderer Auflösung skaliert Windows das Fenster erst beim Zeigen.
  Arrange;
  if FParts.Input <> nil then
  begin
    FocusOn(FParts.Input);
    FParts.Input.SelectAll;
  end
  else if FParts.Search <> nil then
  begin
    FocusOn(FParts.Search);
  end
  else
  begin
    FocusOn(FParts.List);
  end;
end;

procedure TAtlasIssueFieldPopup.Refresh(const APrompt: TAtlasIssueFieldPrompt);
var
  mItems: TArray<TAtlasIssueFieldItem>;
  mIndex: Integer;
  mKeep: string;
  mHidden, mAsk: Boolean;
begin
  if FDone then
  begin
    Exit;
  end;
  mKeep := '';
  if SelectedIndex(mIndex) then
  begin
    mKeep := FPrompt.Items[mIndex].Id;
  end;
  mAsk := APrompt.Remote and not FPrompt.Remote and (TextOf(FParts.Search) <> '');
  mItems := APrompt.Items;
  if FPrompt.Editor = TAtlasIssueFieldEditor.Multi then
  begin
    mItems := TAtlasIssueFieldItems.Merge(FPrompt.Items, APrompt.Items);
  end;
  FStartIds := TAtlasIssueFieldItems.CheckedIds(APrompt.Items);
  FPrompt := APrompt;
  FPrompt.Items := mItems;
  mHidden := (FParts.List <> nil) and not FParts.List.Visible;
  if FParts.List <> nil then
  begin
    ShowItems(mKeep);
  end;
  ShowNotes('');
  Arrange;
  if mAsk then
  begin
    // Beim Laden getippt: Erst jetzt steht fest, dass der Tracker sucht.
    FParts.Timer.Enabled := True;
  end;
  if mHidden and (FParts.Search = nil) then
  begin
    // Bis hier hatte das Fenster selbst den Fokus.
    FocusOn(FParts.List);
  end;
end;

procedure TAtlasIssueFieldPopup.ShowItems(const AKeepId: string);
var
  mIndex, mSelected, mRow: Integer;
  mText, mFilter, mMark: string;
begin
  mText := TextOf(FParts.Search);
  mFilter := mText;
  mMark := AKeepId;
  mSelected := -1;
  if FPrompt.Remote then
  begin
    mFilter := '';
    if (mText <> '') and not FMoved then
    begin
      mMark := FPrompt.Hit;
    end;
  end
  else if mText <> '' then
  begin
    mSelected := 0;
  end;
  FShown := TAtlasIssueFieldItems.Filter(FPrompt.Items, mFilter);
  mRow := 0;
  FParts.List.Items.BeginUpdate;
  try
    FParts.List.Items.Clear;
    for mIndex in FShown do
    begin
      // Der Name steht in der Zeile, damit die Liste ohne Suchfeld beim Tippen springt.
      FParts.List.Items.Add(FPrompt.Items[mIndex].Caption);
      // Beim Suchen zählt der erste Treffer, nicht der bisherige Wert: Enter soll das Gesuchte wählen.
      if (mSelected < 0) and (mText = '') and FPrompt.Items[mIndex].Checked then
      begin
        mSelected := mRow;
      end;
      if (mMark <> '') and (FPrompt.Items[mIndex].Id = mMark) then
      begin
        mSelected := mRow;
      end;
      Inc(mRow);
    end;
  finally
    FParts.List.Items.EndUpdate;
  end;
  if (mSelected < 0) and (mText = '') then
  begin
    mSelected := 0;
  end;
  if Length(FShown) > 0 then
  begin
    FParts.List.ItemIndex := mSelected;
  end;
  FParts.List.Visible := Length(FShown) > 0;
end;

procedure TAtlasIssueFieldPopup.ShowNotes(const AProblem: string);
begin
  ShowText(FParts.Heading, FPrompt.Heading);
  ShowText(FParts.Hint, HintText(FPrompt));
  FParts.Note.Font.Color := TColor(Colors.Muted);
  if AProblem <> '' then
  begin
    FParts.Note.Font.Color := TColor(Colors.Error);
    ShowText(FParts.Note, AProblem);
  end
  else if FParts.List <> nil then
  begin
    ShowText(FParts.Note, StatusText(FPrompt, Length(FShown)));
    FParts.Comment.Caption := FPrompt.CommentCaption;
    FParts.Comment.Visible := FPrompt.CommentCaption <> '';
  end
  else
  begin
    ShowText(FParts.Note, FPrompt.Note);
  end;
end;

function TAtlasIssueFieldPopup.AvatarSize: Integer;
begin
  Result := 0;
  if TAtlasAvatarPainter.Enabled and TAtlasIssueFieldItems.HasPeople(FPrompt.Items) then
  begin
    Result := ScaleValue(cAvatarSize);
  end;
end;

procedure TAtlasIssueFieldPopup.Arrange;
var
  mWidth, mLine, mFrame, mAvatar: Integer;
  mSize: TSize;
begin
  mFrame := ScaleValue(cFrame);
  mAvatar := AvatarSize;
  mWidth := TAtlasIssueFieldPopupLayout.Width(MeasureItems(Font, FPrompt.Items, mLine) + ScaleValue(cItemExtra) +
    mAvatar, ScaleValue(cMinWidth), ScaleValue(cMaxWidth));
  if FPrompt.Editor = TAtlasIssueFieldEditor.Memo then
  begin
    mWidth := ScaleValue(cMemoWidth);
  end;
  if FParts.List <> nil then
  begin
    FParts.List.ItemHeight := Max(mLine, mAvatar) + ScaleValue(2 * cInnerGap);
    FParts.List.Height := TAtlasIssueFieldPopupLayout.Rows(Length(FShown)) * FParts.List.ItemHeight +
      ScaleValue(cListBorder);
  end;
  FParts.Stack.SetBounds(mFrame, mFrame, mWidth, FParts.Stack.Height);
  FParts.Stack.Arrange;
  mSize := TSize.Create(mWidth + 2 * mFrame, FParts.Stack.Height + 2 * mFrame);
  BoundsRect := TAtlasIssueFieldPopupLayout.Place(FAnchor, Screen.MonitorFromRect(FAnchor).WorkareaRect, mSize,
    ScaleValue(cGap));
end;

function TAtlasIssueFieldPopup.SelectedIndex(out AIndex: Integer): Boolean;
begin
  AIndex := -1;
  if FParts.List <> nil then
  begin
    AIndex := FParts.List.ItemIndex;
  end;
  Result := (AIndex >= 0) and (AIndex <= High(FShown));
  if Result then
  begin
    AIndex := FShown[AIndex];
  end;
end;

procedure TAtlasIssueFieldPopup.Step(ADelta: Integer);
begin
  FMoved := True;
  if Length(FShown) > 0 then
  begin
    FParts.List.ItemIndex := EnsureRange(FParts.List.ItemIndex + ADelta, 0, High(FShown));
  end;
end;

procedure TAtlasIssueFieldPopup.ToggleSelected;
var
  mIndex: Integer;
begin
  if SelectedIndex(mIndex) then
  begin
    FPrompt.Items := TAtlasIssueFieldItems.Toggle(FPrompt.Items, mIndex);
    FParts.List.Invalidate;
  end;
end;

function TAtlasIssueFieldPopup.TakeInput(var AAnswer: TAtlasIssueFieldAnswer; out AChanged: Boolean): Boolean;
var
  mProblem: string;
begin
  AAnswer.Text := PlainBreaks(FParts.Input.Text);
  AChanged := AAnswer.Text <> PlainBreaks(FPrompt.Text);
  mProblem := '';
  if AChanged and Assigned(FEvents.Check) then
  begin
    mProblem := FEvents.Check(FPrompt.FieldId, AAnswer.Text);
  end;
  Result := mProblem = '';
  if not Result then
  begin
    ShowNotes(mProblem);
    Arrange;
  end;
end;

procedure TAtlasIssueFieldPopup.Accept(AControl, AFocus: Boolean);
var
  mAnswer: TAtlasIssueFieldAnswer;
  mIndex: Integer;
  mReady, mChanged: Boolean;
begin
  mAnswer := Default(TAtlasIssueFieldAnswer);
  mAnswer.FieldId := FPrompt.FieldId;
  if FParts.Input <> nil then
  begin
    mReady := TakeInput(mAnswer, mChanged);
  end
  else
  begin
    mAnswer.WithComment := (FPrompt.CommentCaption <> '') and (AControl or FParts.Comment.Checked);
    if FPrompt.Editor = TAtlasIssueFieldEditor.Multi then
    begin
      mReady := True;
      mAnswer.Ids := TAtlasIssueFieldItems.CheckedIds(FPrompt.Items);
      mChanged := not TAtlasIssueFieldItems.SameIds(mAnswer.Ids, FStartIds);
    end
    else
    begin
      mReady := SelectedIndex(mIndex);
      mChanged := mReady and not FPrompt.Items[mIndex].Checked;
      if mReady then
      begin
        mAnswer.Ids := [FPrompt.Items[mIndex].Id];
      end;
    end;
  end;
  if mReady then
  begin
    Finish(mAnswer, mChanged, AFocus);
  end;
end;

procedure TAtlasIssueFieldPopup.Finish(const AAnswer: TAtlasIssueFieldAnswer; AAnswered, AFocus: Boolean);
var
  mEvents: TAtlasIssueFieldPopupEvents;
begin
  if FDone then
  begin
    Exit;
  end;
  // Zuerst merken: Schließen nimmt dem Fenster den Fokus und ruft FormDeactivate.
  FDone := True;
  FParts.Timer.Enabled := False;
  mEvents := FEvents;
  FEvents := Default(TAtlasIssueFieldPopupEvents);
  Dismiss;
  if Assigned(mEvents.Closed) then
  begin
    mEvents.Closed(AFocus);
  end;
  if AAnswered and Assigned(mEvents.Answer) then
  begin
    mEvents.Answer(AAnswer);
  end;
end;

procedure TAtlasIssueFieldPopup.Discard;
begin
  FEvents := Default(TAtlasIssueFieldPopupEvents);
  Finish(Default(TAtlasIssueFieldAnswer), False, False);
end;

function TAtlasIssueFieldPopup.UseKey(ASender: TObject; AKey: Word; AShift: TShiftState): Boolean;
begin
  case AKey of
    VK_ESCAPE:
      Result := True;
    VK_RETURN:
      // In mehreren Zeilen beginnt Enter allein eine neue.
      Result := (FPrompt.Editor <> TAtlasIssueFieldEditor.Memo) or (ssCtrl in AShift);
    VK_SPACE:
      Result := (FPrompt.Editor = TAtlasIssueFieldEditor.Multi) and (ASender <> FParts.Comment) and
        ((ASender <> FParts.Search) or FMoved or (ssCtrl in AShift) or (TextOf(FParts.Search) = ''));
    VK_UP, VK_DOWN, VK_PRIOR, VK_NEXT:
      // Die Liste selbst blättert von allein.
      Result := (FParts.Search <> nil) and (ASender = FParts.Search);
  else
    Result := False;
  end;
  if Result then
  begin
    case AKey of
      VK_ESCAPE:
        Finish(Default(TAtlasIssueFieldAnswer), False, True);
      VK_RETURN:
        Accept(ssCtrl in AShift, True);
      VK_SPACE:
        ToggleSelected;
    else
      Step(StepOf(AKey));
    end;
  end;
end;

procedure TAtlasIssueFieldPopup.PartKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // In der Liste selbst bewegt jede Taste die Markierung, auch ein Buchstabe.
  FMoved := FMoved or (Sender = FParts.List);
  FSwallow := UseKey(Sender, Key, Shift);
  if FSwallow then
  begin
    Key := 0;
  end;
end;

procedure TAtlasIssueFieldPopup.PartKeyPress(Sender: TObject; var Key: Char);
begin
  if FSwallow then
  begin
    Key := #0;
  end;
  FSwallow := False;
end;

procedure TAtlasIssueFieldPopup.TextChange(Sender: TObject);
begin
  if FParts.List = nil then
  begin
    if FParts.Note.Visible then
    begin
      ShowNotes('');
      Arrange;
    end;
  end
  else if FPrompt.Remote then
  begin
    // Bis zur Antwort passt keine Zeile zum Text.
    FMoved := False;
    FParts.List.ItemIndex := -1;
    // Neu starten: erst nach einer Tipppause fragen.
    FParts.Timer.Enabled := False;
    FParts.Timer.Enabled := True;
  end
  else
  begin
    FMoved := False;
    ShowItems('');
    ShowNotes('');
    Arrange;
  end;
end;

procedure TAtlasIssueFieldPopup.TimerTick(Sender: TObject);
begin
  FParts.Timer.Enabled := False;
  if not FDone and Assigned(FEvents.Search) then
  begin
    FEvents.Search(FParts.Search.Text);
  end;
end;

procedure TAtlasIssueFieldPopup.ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mRow: Integer;
begin
  mRow := FParts.List.ItemAtPos(TPoint.Create(X, Y), True);
  // Neben der Zeile losgelassen, auf der gedrückt wurde: nichts.
  if (Button <> TMouseButton.mbLeft) or (mRow < 0) or (mRow <> FParts.List.ItemIndex) then
  begin
    Exit;
  end;
  FMoved := True;
  if FPrompt.Editor = TAtlasIssueFieldEditor.Multi then
  begin
    ToggleSelected;
  end
  else
  begin
    Accept(ssCtrl in Shift, True);
  end;
end;

procedure TAtlasIssueFieldPopup.ListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
var
  mLook: TAtlasIssueFieldItemLook;
begin
  if (Index < 0) or (Index > High(FShown)) then
  begin
    Exit;
  end;
  mLook := Default(TAtlasIssueFieldItemLook);
  mLook.Colors := Colors;
  mLook.Boxes := FPrompt.Editor = TAtlasIssueFieldEditor.Multi;
  mLook.Selected := odSelected in State;
  mLook.Gap := ScaleValue(cGap);
  mLook.Mark := ScaleValue(cMarkSize);
  mLook.Swatch := ScaleValue(cSwatchSize);
  mLook.Avatar := AvatarSize;
  TAtlasIssueFieldDraw.Item(FParts.List.Canvas, Rect, FPrompt.Items[FShown[Index]], mLook);
end;

procedure TAtlasIssueFieldPopup.FormDeactivate(Sender: TObject);
begin
  if FDone or (csDestroying in ComponentState) then
  begin
    Exit;
  end;
  if FPrompt.Editor = TAtlasIssueFieldEditor.Multi then
  begin
    Accept(False, False);
  end
  else if (FParts.Input = nil) or (PlainBreaks(FParts.Input.Text) = PlainBreaks(FPrompt.Text)) then
  begin
    Finish(Default(TAtlasIssueFieldAnswer), False, False);
  end;
end;

procedure TAtlasIssueFieldPopup.Paint;
begin
  // Der Rand ist, was die Ablagefläche frei lässt.
  Canvas.Brush.Color := TColor(Colors.Accent);
  Canvas.FillRect(ClientRect);
end;

procedure TAtlasIssueFieldPopup.ColorsChanged;
var
  mIndex: Integer;
  mPart: TControl;
begin
  TControlAccess(FParts.Stack).Color := TColor(Colors.Surface);
  for mIndex := 0 to FParts.Stack.ControlCount - 1 do
  begin
    mPart := FParts.Stack.Controls[mIndex];
    TControlAccess(mPart).Color := TColor(Colors.Surface);
    TControlAccess(mPart).Font.Color := TColor(Colors.Text);
    if mPart is TLabel then
    begin
      TControlAccess(mPart).Font.Color := TColor(Colors.Muted);
    end;
  end;
end;

end.

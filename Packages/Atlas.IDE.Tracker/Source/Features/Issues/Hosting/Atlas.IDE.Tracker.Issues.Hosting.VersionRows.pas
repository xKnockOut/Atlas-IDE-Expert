/// <summary>Versionen des Projekts als gezeichnete Zeilen, gemeinsam für die Kachel „Versionen“ und den Abschnitt im
/// Fenster „Atlas-Board“.</summary>
/// <remarks>
/// Breit (ab 380 logischen Pixeln) eine Zeile je Version:
///   v2.2.0   ██████████▓▓▓▒   12 offen · 2 blockiert   23.12.
/// schmal zwei:
///   v2.2.0                            23.12.
///   ██████████▓▓▓▒          12 offen · 2 bl.
/// und unter 220 ohne Balken. Darunter „+ 3 weitere Versionen“, die Befehle der gewählten (sonst der ersten) Version
/// und der Stand. Der Balken zeigt erledigt, offen und blockiert in den Farben Add, Accent und Error; dieselbe Aussage
/// steht immer auch als Text daneben. Die Aufteilung rechnet TAtlasTrackerVersionLayout, ohne Fenster mit geschätzter
/// Textbreite. Wünsche gehen an IAtlasTrackerVersionsSource, nie im eigenen Mausereignis: Die Quelle füllt die Ansicht
/// danach neu.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionRows;

interface

uses
  Winapi.Messages,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Theme.Canvas,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView;

type
{$SCOPEDENUMS ON}
  /// <summary>Was unter der Maus liegt. Menu: Kontextmenü einer Zeile (Rechtsklick, Kontextmenütaste); Notice: Hinweis
  /// mit „zuordnen …“.</summary>
  TAtlasTrackerVersionHitKind = (None, Row, Menu, Release, Move, Cancel, More, Notice);

  /// <summary>Gezeigter Teil: alles (Kachel) oder im Board nur die Zeilen, die rollen, bzw. nur Befehle und Stand, die
  /// fest darunter stehen.</summary>
  TAtlasTrackerVersionPart = (All, Rows, Commands);
{$SCOPEDENUMS OFF}

  /// <summary>Treffer in der Ansicht.</summary>
  TAtlasTrackerVersionHit = record
    /// <summary>Art des Treffers.</summary>
    Kind: TAtlasTrackerVersionHitKind;
    /// <summary>Platz der Zeile bei Row und Menu, sonst -1.</summary>
    Index: Integer;
    /// <summary>Treffer der Art AKind in Zeile AIndex.</summary>
    class function Create(AKind: TAtlasTrackerVersionHitKind; AIndex: Integer): TAtlasTrackerVersionHit; static;
  end;

  /// <summary>Texte der Ansicht in der Sprache der Oberfläche.</summary>
  TAtlasTrackerVersionTexts = class
  public
    /// <summary>„12 offen · 2 blockiert“, AShort „12 offen · 2 bl.“; „–“, wenn offen unbekannt ist.</summary>
    class function NumbersText(const ACounts: TAtlasTrackerVersionCounts; AShort: Boolean): string; static;
    /// <summary>„20.11.“ bzw. „ohne Datum“.</summary>
    class function DateText(ADate: TDateTime): string; static;
    /// <summary>Tooltip der Zeile ARow.</summary>
    class function RowHint(const ARow: TAtlasTrackerVersionRow; AKind: TAtlasTrackerVersionKind): string; static;
    /// <summary>Hinweis anstelle der Zeilen; '' mit Zeilen.</summary>
    class function NoticeText(const AView: TAtlasTrackerVersionsView): string; static;
    /// <summary>Zeile unten: lädt, „Stand vom … · Grund“ oder der Grund fehlender Zahlen; '' ohne.</summary>
    class function StatusText(const AView: TAtlasTrackerVersionsView): string; static;
    /// <summary>„+ 3 weitere Versionen“; '' ohne.</summary>
    class function MoreText(AMore: Integer; AKind: TAtlasTrackerVersionKind): string; static;
    /// <summary>„Versionen“ bzw. „Meilensteine“.</summary>
    class function TitleText(AKind: TAtlasTrackerVersionKind): string; static;
  end;

  /// <summary>Breite von AText in Pixeln.</summary>
  TAtlasTrackerVersionMeasure = reference to function(const AText: string): Integer;

  /// <summary>Wovon die Aufteilung abhängt.</summary>
  TAtlasTrackerVersionLayoutInput = record
    /// <summary>Gezeigter Stand, schon auf die erlaubte Zahl Zeilen gekürzt.</summary>
    View: TAtlasTrackerVersionsView;
    /// <summary>Gezeigter Teil.</summary>
    Part: TAtlasTrackerVersionPart;
    /// <summary>Zeile, der die Befehle gelten; -1 ohne.</summary>
    Active: Integer;
    /// <summary>Breite in Pixeln.</summary>
    Width: Integer;
    /// <summary>Auflösung, in der Breite und Maße gelten.</summary>
    PixelsPerInch: Integer;
    /// <summary>Misst Text; nil ohne Fenster, dann wird geschätzt.</summary>
    Measure: TAtlasTrackerVersionMeasure;
  end;

  /// <summary>Flächen einer Zeile; leer = nicht gezeichnet.</summary>
  TAtlasTrackerVersionLine = record
    /// <summary>Ganze Zeile, Fläche für Klick und Rahmen.</summary>
    Bounds: TRect;
    /// <summary>Name der Version.</summary>
    Name: TRect;
    /// <summary>Balken.</summary>
    Bar: TRect;
    /// <summary>Zahlen, rechtsbündig neben dem Balken.</summary>
    Numbers: TRect;
    /// <summary>Datum des Releases.</summary>
    Date: TRect;
    /// <summary>Zahlen in der Fassung, die hineinpasst.</summary>
    NumbersText: string;
  end;

  /// <summary>Aufteilung der Ansicht: wo steht was, wie hoch wird sie. Ohne VCL-Fenster.</summary>
  TAtlasTrackerVersionLayout = record
  public const
    /// <summary>Ab dieser Breite steht jede Version in einer Zeile.</summary>
    cWideFrom = 380;
    /// <summary>Ab dieser Breite hat eine zweizeilige Version einen Balken.</summary>
    cBarFrom = 220;
    /// <summary>Ohne Messung stehen die Befehle unter dieser Breite untereinander.</summary>
    cStackBelow = 460;
  private
    FInput: TAtlasTrackerVersionLayoutInput;
    /// <summary>Oberkante des nächsten Teils.</summary>
    FTop: Integer;
    /// <summary>AValue logische Pixel in der Auflösung der Ansicht.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Breite von AText, gemessen oder geschätzt.</summary>
    function TextWidth(const AText: string): Integer;
    /// <summary>Nächster Streifen von AHeight logischen Pixeln zwischen den Rändern.</summary>
    function TakeLine(AHeight: Integer): TRect;
    /// <summary>ARect, höchstens so breit wie AText.</summary>
    function Fitted(const ARect: TRect; const AText: string): TRect;
    /// <summary>Zahlen aller Zeilen setzen, lang oder kurz (AShort); Ergebnis: Breite der Spalte.</summary>
    function FillNumbers(AShort: Boolean): Integer;
    /// <summary>Breite der Spalte mit dem Datum.</summary>
    function DatesWidth: Integer;
    /// <summary>Zeilen und „+ n weitere“.</summary>
    procedure PlaceRows;
    /// <summary>Zeilen einzeilig.</summary>
    procedure PlaceWide;
    /// <summary>Zeilen zweizeilig.</summary>
    procedure PlaceNarrow;
    /// <summary>Hinweis anstelle der Zeilen.</summary>
    procedure PlaceNotice;
    /// <summary>Befehle der aktiven Zeile oder der Fortschritt.</summary>
    procedure PlaceCommands;
    /// <summary>Fortschritt mit „Abbrechen“ anstelle der Befehle.</summary>
    procedure PlaceProgress;
  public
    /// <summary>Zeilen von oben; leer mit einem Hinweis.</summary>
    Rows: TArray<TAtlasTrackerVersionLine>;
    /// <summary>Hinweis anstelle der Zeilen.</summary>
    Notice: TRect;
    /// <summary>„+ 3 weitere Versionen“.</summary>
    More: TRect;
    /// <summary>Befehl „… als veröffentlicht markieren …“.</summary>
    Release: TRect;
    /// <summary>Befehl „… offene Issues verschieben …“.</summary>
    Move: TRect;
    /// <summary>Fortschritt des Verschiebens.</summary>
    Progress: TRect;
    /// <summary>„Abbrechen“ neben dem Fortschritt.</summary>
    Cancel: TRect;
    /// <summary>Stand bzw. Grund fehlender Zahlen.</summary>
    Status: TRect;
    /// <summary>Höhe des Ganzen in Pixeln.</summary>
    Height: Integer;
    /// <summary>Aufteilung zu AInput.</summary>
    class function Build(const AInput: TAtlasTrackerVersionLayoutInput): TAtlasTrackerVersionLayout; static;
    /// <summary>Teil an (AX, AY); Notice auch ohne „zuordnen …“.</summary>
    function HitAt(AX, AY: Integer): TAtlasTrackerVersionHit;
    /// <summary>Passt AText nicht in ARect?</summary>
    function IsCut(const ARect: TRect; const AText: string): Boolean;
  end;

  /// <summary>Zeichnet die Versionen und meldet Klicks und Tasten an die Quelle.</summary>
  /// <remarks>Ohne SetColors gelten die Farben der Fensterfläche (Kachel), sonst die gesetzten (Board).</remarks>
  TAtlasTrackerVersionRowsView = class(TAtlasStyledCanvas)
  private
    FShown: TAtlasTrackerVersionsView;
    FSource: IAtlasTrackerVersionsSource;
    FPart: TAtlasTrackerVersionPart;
    FColors: TAtlasColors;
    /// <summary>SetColors war gerufen: FColors statt der Farben der Fensterfläche.</summary>
    FFixedColors: Boolean;
    FSelected: Integer;
    FOnSelected: TNotifyEvent;
    /// <summary>Wählt die Zeile AValue; -1 oder ein Platz ohne Zeile hebt die Auswahl auf.</summary>
    procedure SetSelected(AValue: Integer);
    /// <summary>Zeigt nur AValue; die Tasten gehören dem Teil mit den Zeilen.</summary>
    procedure SetPart(AValue: TAtlasTrackerVersionPart);
    /// <summary>Gewählte, sonst erste Zeile; -1 ohne Zeilen.</summary>
    function ActiveRow: Integer;
    /// <summary>Breite der Ansicht, ohne ein Fenster anzulegen.</summary>
    function ContentWidth: Integer;
    /// <summary>Kennung der Zeile, der AHit gilt: die getroffene, sonst die aktive.</summary>
    function IdOf(const AHit: TAtlasTrackerVersionHit): string;
    /// <summary>Löst AHit jetzt etwas aus? Falsch für Gesperrtes und Abwesendes.</summary>
    function CanClick(const AHit: TAtlasTrackerVersionHit): Boolean;
    /// <summary>Treffer an (AX, AY) in ALayout; ein Hinweis ohne „zuordnen …“ ist keiner.</summary>
    function HitIn(const ALayout: TAtlasTrackerVersionLayout; AX, AY: Integer): TAtlasTrackerVersionHit;
    /// <summary>Tooltip an (AX, AY) in ALayout.</summary>
    function HintIn(const ALayout: TAtlasTrackerVersionLayout; AX, AY: Integer): string;
    /// <summary>Wunsch zu AHit an die Quelle, sobald das laufende Ereignis vorbei ist; APoint für das Menü.</summary>
    procedure Post(const AHit: TAtlasTrackerVersionHit; const APoint: TPoint);
    /// <summary>Tastaturfokus nehmen, auch in der Kachel, die kein Formular über sich hat.</summary>
    procedure TakeFocus;
    /// <summary>Pfeiltasten für die Auswahl statt für den Fokus.</summary>
    procedure WMGetDlgCode(var AMessage: TWMGetDlgCode); message WM_GETDLGCODE;
    /// <summary>Fokus erhalten: Rahmen zeigen.</summary>
    procedure WMSetFocus(var AMessage: TWMSetFocus); message WM_SETFOCUS;
    /// <summary>Fokus verloren: Rahmen weg.</summary>
    procedure WMKillFocus(var AMessage: TWMKillFocus); message WM_KILLFOCUS;
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>AView zeigen, höchstens AMaxRows Zeilen; die übrigen zählt die Restzeile mit. Die Auswahl bleibt bei
    /// ihrer Version.</summary>
    procedure SetView(const AView: TAtlasTrackerVersionsView; AMaxRows: Integer);
    /// <summary>Feste Farben statt der Fensterfläche.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Aufteilung bei der Breite AWidth: mit Fenster gemessen, sonst geschätzt.</summary>
    function LayoutFor(AWidth: Integer): TAtlasTrackerVersionLayout;
    /// <summary>Höhe bei der Breite AWidth.</summary>
    function HeightFor(AWidth: Integer): Integer;
    /// <summary>Treffer an (AX, AY) bei der Breite AWidth.</summary>
    function HitTest(AX, AY, AWidth: Integer): TAtlasTrackerVersionHit;
    /// <summary>Tooltip an (AX, AY) bei der Breite AWidth; '' ohne.</summary>
    function HintAt(AX, AY, AWidth: Integer): string;
    /// <summary>Klick wie mit der Maus: wählt die Zeile und meldet den Wunsch an die Quelle.</summary>
    procedure ClickAt(const AHit: TAtlasTrackerVersionHit);
    /// <summary>Inhalt in der Breite AWidth und den Farben AColors auf ACanvas zeichnen, ohne den Grund.</summary>
    procedure DrawTo(ACanvas: TCanvas; AWidth: Integer; const AColors: TAtlasColors);
    /// <summary>Gezeigter Stand mit höchstens so vielen Zeilen wie erlaubt.</summary>
    property Shown: TAtlasTrackerVersionsView read FShown;
    /// <summary>Gewählte Zeile; -1 ohne.</summary>
    property Selected: Integer read FSelected write SetSelected;
    /// <summary>Gezeigter Teil.</summary>
    property Part: TAtlasTrackerVersionPart read FPart write SetPart;
    /// <summary>Empfänger der Wünsche; nil = Klicks bewirken nichts.</summary>
    property Source: IAtlasTrackerVersionsSource read FSource write FSource;
    /// <summary>Die Auswahl hat gewechselt.</summary>
    property OnSelected: TNotifyEvent read FOnSelected write FOnSelected;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  System.SysUtils,
  System.DateUtils,
  Vcl.Forms,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.VersionShares;

const
  cPercent = 100;
  cPartSeparator = ' · ';
  cUnknownNumber = '–';
  /// <summary>„mindestens“ in der Kurzform.</summary>
  cAtLeastSign = '≥ ';
  /// <summary>Uhrzeit hinter dem Tag des Standes.</summary>
  cTimeFormat = ' hh:nn';
  // Maße in logischen Pixeln.
  cInset = 8;
  cGap = 8;
  /// <summary>Lücken zwischen Name, Balken, Zahlen und Datum.</summary>
  cWideGaps = 3;
  cWideRow = 26;
  cNarrowRow = 42;
  /// <summary>Zeilen einer zweizeiligen Version: Abstand oben, Höhe je Zeile.</summary>
  cNarrowTop = 3;
  cNarrowLine = 18;
  cBarHeight = 10;
  cBarMin = 80;
  cNamePercent = 28;
  cNameMax = 140;
  cNameMin = 60;
  cMoreHeight = 20;
  cCommandHeight = 24;
  cCommandGap = 16;
  cStatusHeight = 20;
  cNoticeHeight = 40;
  cNoticeLine = 16;
  cNoticePad = 8;
  /// <summary>Geschätzte Breite eines Zeichens, solange niemand messen kann.</summary>
  cCharWidth = 6;
  /// <summary>Anteil, um den umbrochener Text länger wird, als er am Stück ist.</summary>
  cWrapPercent = 110;
  /// <summary>Abstand des Rahmens der Auswahl vom Rand der Ansicht.</summary>
  cFrameInset = 2;

/// <summary>Farbe der Palette für die Zeichenfläche.</summary>
function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

/// <summary>Blockierte Issues, nie mehr als offene: Beide zählt der Tracker nacheinander.</summary>
function BlockedOf(const ACounts: TAtlasTrackerVersionCounts): Integer;
begin
  Result := Min(ACounts.Blocked, ACounts.Open);
end;

/// <summary>AText einzeilig in ARect, senkrecht mittig, gekürzt mit „…“; AFlags für die Ausrichtung.</summary>
procedure DrawLine(ACanvas: TCanvas; const AText: string; const ARect: TRect; AColor: TAtlasColor;
  AFlags: Cardinal);
var
  mRect: TRect;
begin
  if ARect.IsEmpty or (AText = '') then
  begin
    Exit;
  end;
  mRect := ARect;
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Color := ToColor(AColor);
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), mRect,
    AFlags or DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

/// <summary>Balken in ARect: Schiene, darauf erledigt, offen und blockiert.</summary>
procedure DrawBar(ACanvas: TCanvas; const ARect: TRect; const ACounts: TAtlasTrackerVersionCounts;
  const AColors: TAtlasColors);
var
  mShares: TArray<Integer>;
  mColors: array[0..2] of TAtlasColor;
  mIndex, mLeft: Integer;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := ToColor(AColors.Line);
  ACanvas.FillRect(ARect);
  mColors[0] := AColors.Add;
  mColors[1] := AColors.Accent;
  mColors[2] := AColors.Error;
  mShares := TAtlasVersionShares.Widths(ACounts, ARect.Width);
  mLeft := ARect.Left;
  for mIndex := 0 to High(mShares) do
  begin
    if mShares[mIndex] > 0 then
    begin
      ACanvas.Brush.Color := ToColor(mColors[mIndex]);
      ACanvas.FillRect(Rect(mLeft, ARect.Top, mLeft + mShares[mIndex], ARect.Bottom));
      Inc(mLeft, mShares[mIndex]);
    end;
  end;
  ACanvas.Brush.Style := bsClear;
end;

/// <summary>Gepunkteter Rahmen um ARect (Auswahl und Fokus).</summary>
procedure DrawFrame(ACanvas: TCanvas; const ARect: TRect; AColor: TAtlasColor);
begin
  ACanvas.Brush.Style := bsClear;
  ACanvas.Pen.Color := ToColor(AColor);
  ACanvas.Pen.Width := 1;
  ACanvas.Pen.Style := psDot;
  ACanvas.Rectangle(ARect);
  ACanvas.Pen.Style := psSolid;
end;

/// <summary>Farbe eines Befehls: gesperrt gedämpft.</summary>
function CommandColor(const ALocked: string; const AColors: TAtlasColors): TAtlasColor;
begin
  Result := AColors.Accent;
  if ALocked <> '' then
  begin
    Result := AColors.Muted;
  end;
end;

/// <summary>Meldet den Wunsch AKind zur Version AId an ASource.</summary>
procedure Deliver(const ASource: IAtlasTrackerVersionsSource; AKind: TAtlasTrackerVersionHitKind; const AId: string;
  const APoint: TPoint);
begin
  case AKind of
    TAtlasTrackerVersionHitKind.Row:
      ASource.ShowOpen(AId);
    TAtlasTrackerVersionHitKind.Menu:
      ASource.ShowMenu(AId, APoint);
    TAtlasTrackerVersionHitKind.Release:
      ASource.Release(AId);
    TAtlasTrackerVersionHitKind.Move:
      ASource.MoveOpen(AId);
    TAtlasTrackerVersionHitKind.Cancel:
      ASource.CancelMove;
    TAtlasTrackerVersionHitKind.More:
      ASource.Browse;
    TAtlasTrackerVersionHitKind.Notice:
      ASource.AssignProject;
    TAtlasTrackerVersionHitKind.None:
      Exit;
  end;
end;

{ TAtlasTrackerVersionHit }

class function TAtlasTrackerVersionHit.Create(AKind: TAtlasTrackerVersionHitKind;
  AIndex: Integer): TAtlasTrackerVersionHit;
begin
  Result.Kind := AKind;
  Result.Index := AIndex;
end;

{ TAtlasTrackerVersionTexts }

class function TAtlasTrackerVersionTexts.NumbersText(const ACounts: TAtlasTrackerVersionCounts;
  AShort: Boolean): string;
var
  mBlocked: Integer;
begin
  if ACounts.Open < 0 then
  begin
    Exit(cUnknownNumber);
  end;
  if ACounts.Open = 1 then
  begin
    Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.OpenCountOne);
  end
  else
  begin
    Result := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.OpenCount, [ACounts.Open]);
  end;
  mBlocked := BlockedOf(ACounts);
  if mBlocked <= 0 then
  begin
    Exit;
  end;
  Result := Result + cPartSeparator;
  if AShort then
  begin
    if ACounts.BlockedAtLeast then
    begin
      Result := Result + cAtLeastSign;
    end;
    Result := Result + TAtlasVersionStrings.Fmt(TAtlasVersionTextId.BlockedShort, [mBlocked]);
  end
  else if ACounts.BlockedAtLeast then
  begin
    Result := Result + TAtlasVersionStrings.Fmt(TAtlasVersionTextId.BlockedAtLeast, [mBlocked]);
  end
  else
  begin
    Result := Result + TAtlasVersionStrings.Fmt(TAtlasVersionTextId.BlockedCount, [mBlocked]);
  end;
end;

class function TAtlasTrackerVersionTexts.DateText(ADate: TDateTime): string;
begin
  if ADate = 0 then
  begin
    Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.NoDate);
  end
  else
  begin
    // Feste Namen der Monate, passend zum englischen Text; das Datum ist schon ein Kalendertag.
    Result := FormatDateTime(TAtlasVersionStrings.Text(TAtlasVersionTextId.DayShort), ADate,
      TFormatSettings.Invariant);
  end;
end;

class function TAtlasTrackerVersionTexts.RowHint(const ARow: TAtlasTrackerVersionRow;
  AKind: TAtlasTrackerVersionKind): string;
var
  mBlocked: Integer;
begin
  Result := ARow.Name + cPartSeparator;
  if ARow.ReleaseDate = 0 then
  begin
    Result := Result + TAtlasVersionStrings.Text(TAtlasVersionTextId.NoDate);
  end
  else
  begin
    Result := Result + TAtlasVersionStrings.Fmt(TAtlasVersionTextId.HintDue, [FormatDateTime(
      TAtlasVersionStrings.Text(TAtlasVersionTextId.DayLong), ARow.ReleaseDate, TFormatSettings.Invariant)]);
  end;
  mBlocked := BlockedOf(ARow.Counts);
  Result := Result + sLineBreak;
  if not ARow.Counts.Known then
  begin
    Result := Result + TAtlasVersionStrings.Text(TAtlasVersionTextId.HintCountsUnknown);
  end
  else if mBlocked <= 0 then
  begin
    Result := Result + TAtlasVersionStrings.Fmt(TAtlasVersionTextId.HintCountsPlain, [ARow.Counts.Done,
      ARow.Counts.Open]);
    if mBlocked < 0 then
    begin
      Result := Result + sLineBreak + TAtlasVersionStrings.Text(TAtlasVersionTextId.HintBlockedUnknown);
    end;
  end
  else if ARow.Counts.BlockedAtLeast then
  begin
    Result := Result + TAtlasVersionStrings.Fmt(TAtlasVersionTextId.HintCountsAtLeast, [ARow.Counts.Done,
      ARow.Counts.Open, mBlocked]);
  end
  else
  begin
    Result := Result + TAtlasVersionStrings.Fmt(TAtlasVersionTextId.HintCounts, [ARow.Counts.Done, ARow.Counts.Open,
      mBlocked]);
  end;
  if AKind = TAtlasTrackerVersionKind.Milestone then
  begin
    Result := Result + sLineBreak + TAtlasVersionStrings.Text(TAtlasVersionTextId.HintPulls);
  end;
  Result := Result + sLineBreak + TAtlasVersionStrings.Text(TAtlasVersionTextId.HintClick);
end;

class function TAtlasTrackerVersionTexts.NoticeText(const AView: TAtlasTrackerVersionsView): string;
begin
  case AView.Status of
    TAtlasTrackerVersionsStatus.NoProject:
      Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.NoProject);
    TAtlasTrackerVersionsStatus.NoTracker:
      Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.NoTracker);
    TAtlasTrackerVersionsStatus.NoField:
      Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.NoField);
    TAtlasTrackerVersionsStatus.NoVersions:
      if AView.Kind = TAtlasTrackerVersionKind.Milestone then
      begin
        Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.NoMilestones);
      end
      else
      begin
        Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.NoVersions);
      end;
    TAtlasTrackerVersionsStatus.Loading:
      Result := TAtlasVersionStrings.Text(TAtlasVersionTextId.Loading);
    TAtlasTrackerVersionsStatus.Failed:
      Result := AView.ErrorText;
  else
    Result := '';
  end;
end;

class function TAtlasTrackerVersionTexts.StatusText(const AView: TAtlasTrackerVersionsView): string;
begin
  Result := '';
  if AView.Status <> TAtlasTrackerVersionsStatus.Ready then
  begin
    Exit;
  end;
  // Kein „Wird geladen …“ über gezeigten Zeilen: Der alte Stand bleibt stehen, und die Höhe springt nicht.
  if AView.Stale and (AView.Fetched > 0) then
  begin
    Result := TAtlasVersionStrings.Fmt(TAtlasVersionTextId.Stale, [FormatDateTime(
      TAtlasVersionStrings.Text(TAtlasVersionTextId.DayShort) + cTimeFormat,
      TTimeZone.Local.ToLocalTime(AView.Fetched), TFormatSettings.Invariant), AView.ErrorText]);
  end
  else
  begin
    Result := AView.CountsText;
  end;
end;

class function TAtlasTrackerVersionTexts.MoreText(AMore: Integer; AKind: TAtlasTrackerVersionKind): string;
const
  cOne: array[TAtlasTrackerVersionKind] of TAtlasVersionTextId = (TAtlasVersionTextId.MoreVersionsOne,
    TAtlasVersionTextId.MoreMilestonesOne);
  cMany: array[TAtlasTrackerVersionKind] of TAtlasVersionTextId = (TAtlasVersionTextId.MoreVersions,
    TAtlasVersionTextId.MoreMilestones);
begin
  Result := '';
  if AMore = 1 then
  begin
    Result := TAtlasVersionStrings.Text(cOne[AKind]);
  end
  else if AMore > 1 then
  begin
    Result := TAtlasVersionStrings.Fmt(cMany[AKind], [AMore]);
  end;
end;

class function TAtlasTrackerVersionTexts.TitleText(AKind: TAtlasTrackerVersionKind): string;
const
  cTitles: array[TAtlasTrackerVersionKind] of TAtlasVersionTextId = (TAtlasVersionTextId.Title,
    TAtlasVersionTextId.TitleMilestones);
begin
  Result := TAtlasVersionStrings.Text(cTitles[AKind]);
end;

{ TAtlasTrackerVersionLayout }

function TAtlasTrackerVersionLayout.Scaled(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FInput.PixelsPerInch, USER_DEFAULT_SCREEN_DPI);
end;

function TAtlasTrackerVersionLayout.TextWidth(const AText: string): Integer;
begin
  if Assigned(FInput.Measure) then
  begin
    Result := FInput.Measure(AText);
  end
  else
  begin
    Result := Scaled(cCharWidth * Length(AText));
  end;
end;

function TAtlasTrackerVersionLayout.TakeLine(AHeight: Integer): TRect;
begin
  Result := Rect(Scaled(cInset), FTop, Max(Scaled(cInset), FInput.Width - Scaled(cInset)), FTop + Scaled(AHeight));
  FTop := Result.Bottom;
end;

function TAtlasTrackerVersionLayout.Fitted(const ARect: TRect; const AText: string): TRect;
begin
  Result := ARect;
  Result.Right := Min(ARect.Right, ARect.Left + TextWidth(AText));
end;

function TAtlasTrackerVersionLayout.IsCut(const ARect: TRect; const AText: string): Boolean;
begin
  Result := TextWidth(AText) > ARect.Width;
end;

function TAtlasTrackerVersionLayout.FillNumbers(AShort: Boolean): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(Rows) do
  begin
    Rows[mIndex].NumbersText := TAtlasTrackerVersionTexts.NumbersText(FInput.View.Rows[mIndex].Counts, AShort);
    Result := Max(Result, TextWidth(Rows[mIndex].NumbersText));
  end;
end;

function TAtlasTrackerVersionLayout.DatesWidth: Integer;
var
  mRow: TAtlasTrackerVersionRow;
begin
  Result := 0;
  for mRow in FInput.View.Rows do
  begin
    Result := Max(Result, TextWidth(TAtlasTrackerVersionTexts.DateText(mRow.ReleaseDate)));
  end;
end;

procedure TAtlasTrackerVersionLayout.PlaceWide;
var
  mIndex, mSpace, mName, mNumbers, mDates, mBar, mGap: Integer;
  mLine: TRect;
begin
  mGap := Scaled(cGap);
  mDates := DatesWidth;
  mNumbers := FillNumbers(False);
  mSpace := FInput.Width - 2 * Scaled(cInset) - cWideGaps * mGap - mDates;
  mName := Min(FInput.Width * cNamePercent div cPercent, Scaled(cNameMax));
  if mSpace - mName - mNumbers < Scaled(cBarMin) then
  begin
    mNumbers := FillNumbers(True);
  end;
  // Reicht auch das nicht, gibt der Name nach: Er steht vollständig im Tooltip.
  mBar := mSpace - mName - mNumbers;
  if mBar < Scaled(cBarMin) then
  begin
    mName := Max(Scaled(cNameMin), mName - Scaled(cBarMin) + mBar);
    mBar := Max(0, mSpace - mName - mNumbers);
  end;
  for mIndex := 0 to High(Rows) do
  begin
    mLine := TakeLine(cWideRow);
    Rows[mIndex].Bounds := Rect(0, mLine.Top, FInput.Width, mLine.Bottom);
    Rows[mIndex].Name := Rect(mLine.Left, mLine.Top, mLine.Left + mName, mLine.Bottom);
    Rows[mIndex].Date := Rect(mLine.Right - mDates, mLine.Top, mLine.Right, mLine.Bottom);
    Rows[mIndex].Numbers := Rect(mLine.Right - mDates - mGap - mNumbers, mLine.Top, mLine.Right - mDates - mGap,
      mLine.Bottom);
    Rows[mIndex].Bar := TRect.Create(Point(Rows[mIndex].Name.Right + mGap,
      mLine.Top + (mLine.Height - Scaled(cBarHeight)) div 2), mBar, Scaled(cBarHeight));
  end;
end;

procedure TAtlasTrackerVersionLayout.PlaceNarrow;
var
  mIndex, mNumbers, mMiddle, mLeft: Integer;
  mLine: TRect;
begin
  mNumbers := FillNumbers(True);
  for mIndex := 0 to High(Rows) do
  begin
    mLine := TakeLine(cNarrowRow);
    Rows[mIndex].Bounds := Rect(0, mLine.Top, FInput.Width, mLine.Bottom);
    mMiddle := mLine.Top + Scaled(cNarrowTop) + Scaled(cNarrowLine);
    mLeft := Max(mLine.Left,
      mLine.Right - TextWidth(TAtlasTrackerVersionTexts.DateText(FInput.View.Rows[mIndex].ReleaseDate)));
    Rows[mIndex].Date := Rect(mLeft, mLine.Top + Scaled(cNarrowTop), mLine.Right, mMiddle);
    Rows[mIndex].Name := Rect(mLine.Left, mLine.Top + Scaled(cNarrowTop), Max(mLine.Left, mLeft - Scaled(cGap)),
      mMiddle);
    if FInput.Width < Scaled(cBarFrom) then
    begin
      Rows[mIndex].Numbers := Rect(mLine.Left, mMiddle, mLine.Right, mMiddle + Scaled(cNarrowLine));
      Rows[mIndex].Bar := TRect.Empty;
    end
    else
    begin
      mLeft := Max(mLine.Left, mLine.Right - mNumbers);
      Rows[mIndex].Numbers := Rect(mLeft, mMiddle, mLine.Right, mMiddle + Scaled(cNarrowLine));
      Rows[mIndex].Bar := TRect.Create(Point(mLine.Left,
        mMiddle + (Scaled(cNarrowLine) - Scaled(cBarHeight)) div 2), Max(0, mLeft - Scaled(cGap) - mLine.Left),
        Scaled(cBarHeight));
    end;
  end;
end;

procedure TAtlasTrackerVersionLayout.PlaceRows;
var
  mText: string;
begin
  SetLength(Rows, Length(FInput.View.Rows));
  if FInput.Width >= Scaled(cWideFrom) then
  begin
    PlaceWide;
  end
  else
  begin
    PlaceNarrow;
  end;
  mText := TAtlasTrackerVersionTexts.MoreText(FInput.View.More, FInput.View.Kind);
  if mText <> '' then
  begin
    More := Fitted(TakeLine(cMoreHeight), mText);
  end;
end;

procedure TAtlasTrackerVersionLayout.PlaceNotice;
var
  mSpace, mLines: Integer;
begin
  mSpace := Max(1, FInput.Width - 2 * Scaled(cInset));
  mLines := 1 + TextWidth(TAtlasTrackerVersionTexts.NoticeText(FInput.View)) * cWrapPercent div cPercent div mSpace;
  Notice := TakeLine(Max(cNoticeHeight, cNoticePad + mLines * cNoticeLine));
end;

procedure TAtlasTrackerVersionLayout.PlaceProgress;
var
  mLine: TRect;
  mCancel: Integer;
begin
  mLine := TakeLine(cCommandHeight);
  mCancel := TextWidth(TAtlasVersionStrings.Text(TAtlasVersionTextId.Cancel));
  // Der Fortschritt gibt nach, „Abbrechen“ bleibt ganz.
  Progress := mLine;
  Progress.Right := Max(mLine.Left, mLine.Right - Scaled(cCommandGap) - mCancel);
  Progress := Fitted(Progress, FInput.View.Progress);
  Cancel := mLine;
  Cancel.Left := Min(mLine.Right, Progress.Right + Scaled(cCommandGap));
  Cancel.Right := Min(mLine.Right, Cancel.Left + mCancel);
end;

procedure TAtlasTrackerVersionLayout.PlaceCommands;
var
  mRow: TAtlasTrackerVersionRow;
  mBeside: Boolean;
begin
  if FInput.View.Progress <> '' then
  begin
    PlaceProgress;
    Exit;
  end;
  mRow := FInput.View.Rows[FInput.Active];
  mBeside := FInput.Width >= Scaled(cStackBelow);
  if Assigned(FInput.Measure) then
  begin
    mBeside := TextWidth(mRow.ReleaseText) + Scaled(cCommandGap) + TextWidth(mRow.MoveText) <=
      FInput.Width - 2 * Scaled(cInset);
  end;
  Release := Fitted(TakeLine(cCommandHeight), mRow.ReleaseText);
  if mRow.MoveText = '' then
  begin
    Exit;
  end;
  if mBeside then
  begin
    Move := Release;
    Move.Left := Release.Right + Scaled(cCommandGap);
    Move.Right := Min(FInput.Width - Scaled(cInset), Move.Left + TextWidth(mRow.MoveText));
  end
  else
  begin
    Move := Fitted(TakeLine(cCommandHeight), mRow.MoveText);
  end;
end;

class function TAtlasTrackerVersionLayout.Build(
  const AInput: TAtlasTrackerVersionLayoutInput): TAtlasTrackerVersionLayout;
var
  mText: string;
begin
  Result := Default(TAtlasTrackerVersionLayout);
  Result.FInput := AInput;
  if AInput.Part <> TAtlasTrackerVersionPart.Commands then
  begin
    if AInput.View.Rows <> nil then
    begin
      Result.PlaceRows;
    end
    else
    begin
      Result.PlaceNotice;
    end;
  end;
  if AInput.Part <> TAtlasTrackerVersionPart.Rows then
  begin
    if AInput.View.Rows <> nil then
    begin
      Result.PlaceCommands;
    end;
    mText := TAtlasTrackerVersionTexts.StatusText(AInput.View);
    if mText <> '' then
    begin
      Result.Status := Result.Fitted(Result.TakeLine(cStatusHeight), mText);
    end;
  end;
  Result.Height := Result.FTop;
end;

function TAtlasTrackerVersionLayout.HitAt(AX, AY: Integer): TAtlasTrackerVersionHit;
var
  mPoint: TPoint;
  mIndex: Integer;
begin
  mPoint := Point(AX, AY);
  Result := TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.None, -1);
  for mIndex := 0 to High(Rows) do
  begin
    if Rows[mIndex].Bounds.Contains(mPoint) then
    begin
      Result := TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Row, mIndex);
    end;
  end;
  if More.Contains(mPoint) then
  begin
    Result.Kind := TAtlasTrackerVersionHitKind.More;
  end
  else if Release.Contains(mPoint) then
  begin
    Result.Kind := TAtlasTrackerVersionHitKind.Release;
  end
  else if Move.Contains(mPoint) then
  begin
    Result.Kind := TAtlasTrackerVersionHitKind.Move;
  end
  else if Cancel.Contains(mPoint) then
  begin
    Result.Kind := TAtlasTrackerVersionHitKind.Cancel;
  end
  else if Notice.Contains(mPoint) then
  begin
    Result.Kind := TAtlasTrackerVersionHitKind.Notice;
  end;
end;

{ TAtlasTrackerVersionRowsView }

constructor TAtlasTrackerVersionRowsView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSelected := -1;
  ShowHint := True;
  TabStop := True;
end;

procedure TAtlasTrackerVersionRowsView.SetView(const AView: TAtlasTrackerVersionsView; AMaxRows: Integer);
var
  mIndex: Integer;
  mId: string;
begin
  mId := '';
  if FSelected >= 0 then
  begin
    mId := FShown.Rows[FSelected].Id;
  end;
  FShown := AView;
  if Length(AView.Rows) > AMaxRows then
  begin
    FShown.Rows := Copy(AView.Rows, 0, AMaxRows);
    FShown.More := AView.More + Length(AView.Rows) - AMaxRows;
  end;
  FSelected := -1;
  for mIndex := 0 to High(FShown.Rows) do
  begin
    if (mId <> '') and (FShown.Rows[mIndex].Id = mId) then
    begin
      FSelected := mIndex;
    end;
  end;
  Invalidate;
end;

procedure TAtlasTrackerVersionRowsView.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  FFixedColors := True;
  Invalidate;
end;

procedure TAtlasTrackerVersionRowsView.SetPart(AValue: TAtlasTrackerVersionPart);
begin
  FPart := AValue;
  TabStop := AValue <> TAtlasTrackerVersionPart.Commands;
  Invalidate;
end;

procedure TAtlasTrackerVersionRowsView.SetSelected(AValue: Integer);
var
  mValue: Integer;
begin
  mValue := AValue;
  if (mValue < 0) or (mValue > High(FShown.Rows)) then
  begin
    mValue := -1;
  end;
  if mValue = FSelected then
  begin
    Exit;
  end;
  FSelected := mValue;
  Invalidate;
  if Assigned(FOnSelected) then
  begin
    FOnSelected(Self);
  end;
end;

function TAtlasTrackerVersionRowsView.ActiveRow: Integer;
begin
  Result := Max(0, FSelected);
  if FShown.Rows = nil then
  begin
    Result := -1;
  end;
end;

function TAtlasTrackerVersionRowsView.ContentWidth: Integer;
begin
  Result := Width;
  if HandleAllocated then
  begin
    Result := ClientWidth;
  end;
end;

function TAtlasTrackerVersionRowsView.LayoutFor(AWidth: Integer): TAtlasTrackerVersionLayout;
var
  mInput: TAtlasTrackerVersionLayoutInput;
begin
  mInput := Default(TAtlasTrackerVersionLayoutInput);
  mInput.View := FShown;
  mInput.Part := FPart;
  mInput.Active := ActiveRow;
  mInput.Width := AWidth;
  mInput.PixelsPerInch := CurrentPPI;
  if HandleAllocated then
  begin
    Canvas.Font.Assign(Font);
    mInput.Measure :=
      function(const AText: string): Integer
      begin
        Result := Canvas.TextWidth(AText);
      end;
  end;
  Result := TAtlasTrackerVersionLayout.Build(mInput);
end;

function TAtlasTrackerVersionRowsView.HeightFor(AWidth: Integer): Integer;
begin
  Result := LayoutFor(AWidth).Height;
end;

function TAtlasTrackerVersionRowsView.HitTest(AX, AY, AWidth: Integer): TAtlasTrackerVersionHit;
begin
  Result := HitIn(LayoutFor(AWidth), AX, AY);
end;

function TAtlasTrackerVersionRowsView.HintAt(AX, AY, AWidth: Integer): string;
begin
  Result := HintIn(LayoutFor(AWidth), AX, AY);
end;

function TAtlasTrackerVersionRowsView.HitIn(const ALayout: TAtlasTrackerVersionLayout; AX,
  AY: Integer): TAtlasTrackerVersionHit;
begin
  Result := ALayout.HitAt(AX, AY);
  if (Result.Kind = TAtlasTrackerVersionHitKind.Notice) and not CanClick(Result) then
  begin
    Result.Kind := TAtlasTrackerVersionHitKind.None;
  end;
end;

function TAtlasTrackerVersionRowsView.HintIn(const ALayout: TAtlasTrackerVersionLayout; AX, AY: Integer): string;

  /// <summary>Grund der Sperre, sonst der volle Text, wenn er gekürzt ist.</summary>
  function CommandHint(const ALocked, AText: string; const ARect: TRect): string;
  begin
    Result := ALocked;
    if (Result = '') and ALayout.IsCut(ARect, AText) then
    begin
      Result := AText;
    end;
  end;

var
  mHit: TAtlasTrackerVersionHit;
  mActive: TAtlasTrackerVersionRow;
begin
  Result := '';
  mHit := HitIn(ALayout, AX, AY);
  case mHit.Kind of
    TAtlasTrackerVersionHitKind.Row:
      Result := TAtlasTrackerVersionTexts.RowHint(FShown.Rows[mHit.Index], FShown.Kind);
    TAtlasTrackerVersionHitKind.Release:
      begin
        mActive := FShown.Rows[ActiveRow];
        Result := CommandHint(mActive.ReleaseLocked, mActive.ReleaseText, ALayout.Release);
      end;
    TAtlasTrackerVersionHitKind.Move:
      begin
        mActive := FShown.Rows[ActiveRow];
        Result := CommandHint(mActive.MoveLocked, mActive.MoveText, ALayout.Move);
      end;
    TAtlasTrackerVersionHitKind.None:
      if ALayout.Status.Contains(Point(AX, AY)) then
      begin
        Result := CommandHint('', TAtlasTrackerVersionTexts.StatusText(FShown), ALayout.Status);
      end
      else if ALayout.Progress.Contains(Point(AX, AY)) then
      begin
        Result := CommandHint('', FShown.Progress, ALayout.Progress);
      end;
  else
    // Menü, „Abbrechen“, „+ n weitere“ und Hinweis stehen vollständig da.
    Exit;
  end;
end;

function TAtlasTrackerVersionRowsView.IdOf(const AHit: TAtlasTrackerVersionHit): string;
var
  mIndex: Integer;
begin
  mIndex := AHit.Index;
  if mIndex < 0 then
  begin
    mIndex := ActiveRow;
  end;
  Result := '';
  if (mIndex >= 0) and (mIndex <= High(FShown.Rows)) then
  begin
    Result := FShown.Rows[mIndex].Id;
  end;
end;

function TAtlasTrackerVersionRowsView.CanClick(const AHit: TAtlasTrackerVersionHit): Boolean;
var
  mRow: TAtlasTrackerVersionRow;
begin
  mRow := Default(TAtlasTrackerVersionRow);
  if ActiveRow >= 0 then
  begin
    mRow := FShown.Rows[ActiveRow];
  end;
  case AHit.Kind of
    TAtlasTrackerVersionHitKind.Row:
      Result := (AHit.Index >= 0) and (AHit.Index <= High(FShown.Rows));
    TAtlasTrackerVersionHitKind.Menu:
      Result := HandleAllocated and (AHit.Index >= 0) and (AHit.Index <= High(FShown.Rows));
    TAtlasTrackerVersionHitKind.Release:
      Result := (FShown.Progress = '') and (mRow.ReleaseText <> '') and (mRow.ReleaseLocked = '');
    TAtlasTrackerVersionHitKind.Move:
      Result := (FShown.Progress = '') and (mRow.MoveText <> '') and (mRow.MoveLocked = '');
    TAtlasTrackerVersionHitKind.Cancel:
      Result := FShown.Progress <> '';
    TAtlasTrackerVersionHitKind.More:
      Result := FShown.More > 0;
    TAtlasTrackerVersionHitKind.Notice:
      Result := FShown.CanAssign and (FShown.Status in [TAtlasTrackerVersionsStatus.NoTracker,
        TAtlasTrackerVersionsStatus.NoField]);
  else
    Result := False;
  end;
end;

procedure TAtlasTrackerVersionRowsView.Post(const AHit: TAtlasTrackerVersionHit; const APoint: TPoint);
var
  mSource: IAtlasTrackerVersionsSource;
  mKind: TAtlasTrackerVersionHitKind;
  mId: string;
  mPoint: TPoint;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  // Nur die Quelle einfangen, nicht die Ansicht: Sie kann bis dahin freigegeben sein.
  mSource := FSource;
  mKind := AHit.Kind;
  mId := IdOf(AHit);
  mPoint := APoint;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tracker,
    procedure
    begin
      Deliver(mSource, mKind, mId, mPoint);
    end);
end;

procedure TAtlasTrackerVersionRowsView.ClickAt(const AHit: TAtlasTrackerVersionHit);
var
  mPoint: TPoint;
begin
  if not CanClick(AHit) then
  begin
    Exit;
  end;
  mPoint := Point(0, 0);
  if AHit.Kind = TAtlasTrackerVersionHitKind.Menu then
  begin
    mPoint := ClientToScreen(Point(ScaleValue(cInset), LayoutFor(ContentWidth).Rows[AHit.Index].Bounds.Bottom));
  end;
  if AHit.Index >= 0 then
  begin
    Selected := AHit.Index;
  end;
  Post(AHit, mPoint);
end;

procedure TAtlasTrackerVersionRowsView.TakeFocus;
begin
  if not TabStop then
  begin
    Exit;
  end;
  // Die Willkommensseite hängt ihre Kacheln ohne Formular ein; dort kennt die VCL den Fokus nicht.
  if GetParentForm(Self) = nil then
  begin
    Winapi.Windows.SetFocus(Handle);
  end
  else if TAtlasControls.CanFocusNow(Self) then
  begin
    SetFocus;
  end;
end;

procedure TAtlasTrackerVersionRowsView.KeyDown(var Key: Word; Shift: TShiftState);
var
  mActive: Integer;
begin
  inherited KeyDown(Key, Shift);
  if Shift <> [] then
  begin
    Exit;
  end;
  mActive := ActiveRow;
  case Key of
    VK_UP:
      Selected := Max(0, mActive - 1);
    VK_DOWN:
      Selected := Min(High(FShown.Rows), mActive + 1);
    VK_RETURN:
      if mActive >= 0 then
      begin
        ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Row, mActive));
      end
      else
      begin
        ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Notice, -1));
      end;
  else
    Exit;
  end;
  Key := 0;
end;

procedure TAtlasTrackerVersionRowsView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  TakeFocus;
end;

procedure TAtlasTrackerVersionRowsView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mLayout: TAtlasTrackerVersionLayout;
  mHint: string;
begin
  inherited MouseMove(Shift, X, Y);
  mLayout := LayoutFor(ContentWidth);
  if CanClick(HitIn(mLayout, X, Y)) then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
  mHint := HintIn(mLayout, X, Y);
  if mHint <> Hint then
  begin
    Hint := mHint;
    Application.CancelHint;
  end;
end;

procedure TAtlasTrackerVersionRowsView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if Button = mbLeft then
  begin
    ClickAt(HitTest(X, Y, ContentWidth));
  end;
end;

procedure TAtlasTrackerVersionRowsView.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
var
  mHit: TAtlasTrackerVersionHit;
begin
  inherited DoContextPopup(MousePos, Handled);
  if Handled then
  begin
    Exit;
  end;
  // Die Taste meldet (-1, -1): Menü unter der aktiven Zeile.
  if (MousePos.X = -1) and (MousePos.Y = -1) then
  begin
    mHit := TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Menu, ActiveRow);
    Handled := CanClick(mHit);
    ClickAt(mHit);
    Exit;
  end;
  mHit := HitTest(MousePos.X, MousePos.Y, ContentWidth);
  if mHit.Kind = TAtlasTrackerVersionHitKind.Row then
  begin
    Selected := mHit.Index;
    mHit.Kind := TAtlasTrackerVersionHitKind.Menu;
    Post(mHit, ClientToScreen(MousePos));
    Handled := True;
  end;
end;

procedure TAtlasTrackerVersionRowsView.WMGetDlgCode(var AMessage: TWMGetDlgCode);
begin
  inherited;
  AMessage.Result := AMessage.Result or DLGC_WANTARROWS;
end;

procedure TAtlasTrackerVersionRowsView.WMSetFocus(var AMessage: TWMSetFocus);
begin
  inherited;
  Invalidate;
end;

procedure TAtlasTrackerVersionRowsView.WMKillFocus(var AMessage: TWMKillFocus);
begin
  inherited;
  Invalidate;
end;

procedure TAtlasTrackerVersionRowsView.Paint;
begin
  if FFixedColors then
  begin
    // Die Basis färbt auch alle Flächen darüber; im Board gehören sie dem Frame.
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(FColors.Surface);
    Canvas.FillRect(ClientRect);
    DrawTo(Canvas, ClientWidth, FColors);
  end
  else
  begin
    inherited Paint;
    DrawTo(Canvas, ClientWidth, TAtlasUiTheme.WindowColorsIf(Self, True));
  end;
end;

/// <summary>Zeile ARow in den Flächen ALine zeichnen, ohne den Rahmen der Auswahl.</summary>
procedure DrawRow(ACanvas: TCanvas; const ALine: TAtlasTrackerVersionLine; const ARow: TAtlasTrackerVersionRow;
  const AColors: TAtlasColors);
var
  mAlign: Cardinal;
begin
  DrawLine(ACanvas, ARow.Name, ALine.Name, AColors.Text, DT_LEFT);
  DrawLine(ACanvas, TAtlasTrackerVersionTexts.DateText(ARow.ReleaseDate), ALine.Date, AColors.Muted, DT_RIGHT);
  mAlign := DT_LEFT;
  if not ALine.Bar.IsEmpty then
  begin
    DrawBar(ACanvas, ALine.Bar, ARow.Counts, AColors);
    mAlign := DT_RIGHT;
  end;
  DrawLine(ACanvas, ALine.NumbersText, ALine.Numbers, AColors.Text, mAlign);
end;

/// <summary>Befehle der Zeile AActive, Fortschritt und Stand aus AView in den Flächen ALayout zeichnen.</summary>
procedure DrawCommands(ACanvas: TCanvas; const AView: TAtlasTrackerVersionsView; AActive: Integer;
  const ALayout: TAtlasTrackerVersionLayout; const AColors: TAtlasColors);
var
  mRow: TAtlasTrackerVersionRow;
begin
  if AActive >= 0 then
  begin
    mRow := AView.Rows[AActive];
    DrawLine(ACanvas, mRow.ReleaseText, ALayout.Release, CommandColor(mRow.ReleaseLocked, AColors), DT_LEFT);
    DrawLine(ACanvas, mRow.MoveText, ALayout.Move, CommandColor(mRow.MoveLocked, AColors), DT_LEFT);
  end;
  DrawLine(ACanvas, AView.Progress, ALayout.Progress, AColors.Text, DT_LEFT);
  DrawLine(ACanvas, TAtlasVersionStrings.Text(TAtlasVersionTextId.Cancel), ALayout.Cancel, AColors.Accent, DT_LEFT);
  DrawLine(ACanvas, TAtlasTrackerVersionTexts.StatusText(AView), ALayout.Status, AColors.Muted, DT_LEFT);
end;

procedure TAtlasTrackerVersionRowsView.DrawTo(ACanvas: TCanvas; AWidth: Integer; const AColors: TAtlasColors);
var
  mLayout: TAtlasTrackerVersionLayout;
  mIndex: Integer;
  mText: string;
  mRect: TRect;
begin
  mLayout := LayoutFor(AWidth);
  ACanvas.Font.Assign(Font);
  for mIndex := 0 to High(mLayout.Rows) do
  begin
    DrawRow(ACanvas, mLayout.Rows[mIndex], FShown.Rows[mIndex], AColors);
    if (mIndex = FSelected) or (Focused and (mIndex = ActiveRow)) then
    begin
      mRect := mLayout.Rows[mIndex].Bounds;
      DrawFrame(ACanvas, Rect(mRect.Left + cFrameInset, mRect.Top, mRect.Right - cFrameInset, mRect.Bottom),
        AColors.Text);
    end;
  end;
  DrawLine(ACanvas, TAtlasTrackerVersionTexts.MoreText(FShown.More, FShown.Kind), mLayout.More, AColors.Accent,
    DT_LEFT);
  DrawCommands(ACanvas, FShown, ActiveRow, mLayout, AColors);
  if mLayout.Notice.IsEmpty then
  begin
    Exit;
  end;
  mText := TAtlasTrackerVersionTexts.NoticeText(FShown);
  mRect := mLayout.Notice;
  Inc(mRect.Top, ScaleValue(cNoticePad) div 2);
  ACanvas.Font.Color := ToColor(AColors.Muted);
  if CanClick(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Notice, -1)) then
  begin
    ACanvas.Font.Color := ToColor(AColors.Accent);
    if Focused then
    begin
      DrawFrame(ACanvas, mLayout.Notice, AColors.Text);
    end;
  end;
  ACanvas.Brush.Style := bsClear;
  DrawText(ACanvas.Handle, PChar(mText), Length(mText), mRect, DT_LEFT or DT_WORDBREAK or DT_NOPREFIX or
    DT_END_ELLIPSIS);
end;

end.

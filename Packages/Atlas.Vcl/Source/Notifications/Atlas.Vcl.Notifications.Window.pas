/// <summary>Liste der Benachrichtigungszentrale im Stil der Atlas-Popups, neueste Meldung zuerst.</summary>
/// <remarks>
/// Liste der Benachrichtigungszentrale (#601) im Stil der Atlas-Popups (#411): oben Titel, Zahl der ungelesenen und der
/// Filter nach Quelle, darunter (#3743) der Filter „Alle | Ungelesen | Gelesen“ (TAtlasNotificationReadFilter), bei
/// einer Quelle mit Verlauf ihre Aufbewahrung und „Alle als gelesen markieren“, das nur der gewählten Quelle gilt. Dann
/// die Einträge der Zentrale, neueste zuerst: Symbol nach Schwere, Titel mit Zähler „3 × …“, rechts Quelle und Zeit, in
/// der zweiten Zeile Text und Aktionen; hat der Eintrag ein Bild (IAtlasNotificationPicture), steht es vor beiden
/// Zeilen. Ungelesene haben einen Punkt und fetten Titel, gelesene sind gedämpft. Unten
/// „Liste leeren“, ebenfalls nur für die gewählte Quelle, samt ihrem gespeicherten Verlauf.
/// - Ein Klick auf einen Eintrag markiert ihn als gelesen, ebenso „Als gelesen“ hinter den Aktionen eines
///   ungelesenen; das Fenster bleibt offen. Ein Klick auf eine Aktion schließt es und führt sie danach aus (die
///   Zentrale markiert den Eintrag vorher als gelesen).
/// - Rechtsklick auf einen Eintrag: „Als gelesen markieren“ und das Verhalten seiner Quelle (einblenden und sammeln,
///   nur sammeln, aus); die Wahl meldet OnModeChange, damit die IDE-Schicht sie speichert.
/// - Tastatur: Pfeil auf und ab wählen, links und rechts schalten den Filter nach gelesen um, Eingabe führt die erste
///   Aktion aus (ohne Aktion: gelesen), Entf markiert als gelesen, Esc schließt; Tab führt zu Filtern und Knöpfen, dort
///   gelten deren Tasten. Mausrad blättert.
/// - Aktionen stehen hinter dem Text, der sich dafür kürzt; brauchen sie mehr als die halbe Breite, bekommen sie eine
///   eigene Zeile. Die Höhe des Fensters zählt alle Einträge der Quelle, auch ausgefilterte: Beim Umschalten und Lesen
///   bleibt es stehen.
/// Das Fenster liest nur die Zentrale; neue Quellen brauchen hier keine Änderung (ihr Name ist ohne eigenen Text die
/// Kennung der Quelle). Es nimmt den Fokus (eigene Knöpfe, Filter, Menü) und schließt mit Esc oder einem Klick daneben.
/// Basis ist TAtlasPopupForm: ohne Rahmen, mit Schatten und Dialogschrift, IDE-Thema an Filter und Knöpfen
/// (ThemedControls) und neue Farben bei jedem Themenwechsel.</remarks>
unit Atlas.Vcl.Notifications.Window;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Notifications.Internals.ReadFilter,
  Atlas.Text.TestSeam;

type
  /// <summary>Verhalten AMode für die Quelle ASource gewählt.</summary>
  TAtlasNotificationModeEvent = reference to procedure(const ASource: string; AMode: TAtlasNotificationMode);

  /// <summary>Liste der Benachrichtigungszentrale.</summary>
  TAtlasNotificationsWindow = class(TAtlasPopupForm)
  private type
    /// <summary>Einträge, ihre Lage in der Liste (ohne Blättern), Auswahl und Eintrag unter der Maus.</summary>
    TRows = record
      /// <summary>Gezeigte Einträge nach beiden Filtern, neueste zuerst.</summary>
      Items: TArray<IAtlasNotification>;
      /// <summary>Alle Einträge der gewählten Quelle, auch die nach dem Lesefilter verborgenen.</summary>
      All: TArray<IAtlasNotification>;
      /// <summary>Zahl der ungelesenen in All.</summary>
      Unread: Integer;
      /// <summary>Oberkante je Eintrag aus Items ab dem Anfang der Liste.</summary>
      Tops: TArray<Integer>;
      /// <summary>Höhe je Eintrag aus Items.</summary>
      Heights: TArray<Integer>;
      /// <summary>Höhe von Items zusammen.</summary>
      ContentHeight: Integer;
      /// <summary>So weit ist die Liste geblättert, Pixel.</summary>
      Scroll: Integer;
      /// <summary>Gewählter Eintrag; -1 ohne.</summary>
      Selected: Integer;
      /// <summary>Eintrag unter der Maus; -1 ohne.</summary>
      HotRow: Integer;
      /// <summary>Link unter der Maus im Eintrag HotRow; -1 ohne.</summary>
      HotLink: Integer;
      /// <summary>Übernimmt AItems und zeigt davon, was AFilter durchlässt.</summary>
      procedure Load(const AItems: TArray<IAtlasNotification>; AFilter: TAtlasNotificationReadFilter);
      /// <summary>True, wenn AIndex auf eine Meldung zeigt.</summary>
      function Valid(AIndex: Integer): Boolean;
      /// <summary>Blättern auf AValue, begrenzt auf einen Bereich der Höhe AVisible.</summary>
      procedure ScrollTo(AValue, AVisible: Integer);
      /// <summary>Rollt so, dass die Meldung AIndex in einem Bereich der Höhe AVisible (Pixel) zu sehen ist.</summary>
      procedure EnsureVisible(AIndex, AVisible: Integer);
      /// <summary>Kennung des gewählten Eintrags; -1 ohne Auswahl.</summary>
      function SelectedId: Integer;
      /// <summary>Wählt den Eintrag mit der Kennung AId; -1, wenn es ihn nicht gibt.</summary>
      procedure SelectId(AId: Integer);
    end;

    /// <summary>Steuerelemente des Fensters.</summary>
    TParts = record
      /// <summary>Filter nach Quelle, oben rechts.</summary>
      FilterBox: TComboBox;
      /// <summary>Filter nach gelesen und ungelesen, zweite Kopfzeile links.</summary>
      ReadFilter: TAtlasNotificationReadFilter;
      /// <summary>„Alle als gelesen markieren“, zweite Kopfzeile rechts.</summary>
      AllReadButton: TButton;
      /// <summary>„Liste leeren“ im Fuß.</summary>
      ClearButton: TButton;
      /// <summary>Kontextmenü der Einträge.</summary>
      Menu: TPopupMenu;
    end;

    /// <summary>Filter nach Quelle: gewählte Quelle und Quellen der Auswahlliste ('' = alle).</summary>
    TFilter = record
      /// <summary>Gewählte Quelle; '' = alle.</summary>
      Source: string;
      /// <summary>Quellen der Auswahlliste in deren Reihenfolge.</summary>
      Sources: TArray<string>;
      /// <summary>Aufbewahrung der gewählten Quelle; '' ohne Verlauf.</summary>
      KeepText: string;
      /// <summary>Die Auswahlliste wird gerade gefüllt; ihr OnChange zählt nicht.</summary>
      Updating: Boolean;
    end;

    /// <summary>Kontextmenü und Lage des Fensters.</summary>
    TState = record
      /// <summary>Eintrag des Kontextmenüs; -1 ohne.</summary>
      MenuRow: Integer;
      /// <summary>Das Kontextmenü ist offen.</summary>
      MenuOpen: Boolean;
      /// <summary>Linke untere Ecke beim Zeigen (Bildschirm).</summary>
      Anchor: TPoint;
      /// <summary>Bruchteil einer Raste des Mausrads, der noch nicht geblättert ist (Touchpad).</summary>
      WheelRest: Integer;
    end;
  private
    /// <summary>Zentrale, deren Einträge die Liste zeigt; nil zeigt nichts.</summary>
    FCenter: IAtlasNotificationCenter;
    /// <summary>Einträge und ihre Lage.</summary>
    FRows: TRows;
    /// <summary>Steuerelemente.</summary>
    FParts: TParts;
    /// <summary>Filter nach Quelle.</summary>
    FFilter: TFilter;
    /// <summary>Kontextmenü und Lage des Fensters.</summary>
    FState: TState;
    /// <summary>Handler von OnModeChange.</summary>
    FOnModeChange: TAtlasNotificationModeEvent;
    /// <summary>Höhe und Lage aller Einträge, Größe des Fensters.</summary>
    procedure Layout;
    /// <summary>Filter und Knöpfe an ihren Platz, Knöpfe nach dem Stand der Zentrale frei oder gesperrt.</summary>
    procedure PlaceControls;
    /// <summary>Füllt den Filter mit den Quellen der Zentrale.</summary>
    procedure FillFilter;
    /// <summary>Pfeile, Eingabe und Entf in der Liste; False, wenn die Taste nicht der Liste gilt.</summary>
    function ListKey(AKey: Word): Boolean;
    /// <summary>Fenster verliert den Fokus: schließen, außer das eigene Kontextmenü ist offen.</summary>
    procedure FormDeactivate(Sender: TObject);
    /// <summary>In einem der beiden Filter etwas anderes gewählt: Liste neu, ab dem Anfang.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Markiert alle Meldungen der gewählten Quelle als gelesen.</summary>
    procedure AllReadClick(Sender: TObject);
    /// <summary>Entfernt alle Meldungen der gewählten Quelle, auch aus ihrem gespeicherten Verlauf.</summary>
    procedure ClearClick(Sender: TObject);
    /// <summary>Kontextmenü einer Meldung: als gelesen markieren oder das Verhalten ihrer Quelle ändern.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Schließt die Liste und führt danach AProc aus.</summary>
    procedure CloseAndRun(const AProc: TProc);
    /// <summary>Maus hat die Liste verlassen: keine Zeile und kein Knopf mehr hervorgehoben.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    /// <inheritdoc/>
    procedure Paint; override;
    /// <inheritdoc/>
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <inheritdoc/>
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    /// <summary>Liste der Zentrale ACenter in den Farben AColors.</summary>
    constructor CreateList(AOwner: TComponent; const AColors: TAtlasColors;
      const ACenter: IAtlasNotificationCenter);
    /// <summary>Einträge, Zähler und Filter neu aus der Zentrale lesen (auch bei offenem Fenster).</summary>
    procedure Reload;
    /// <summary>Zeigt das Fenster mit der linken unteren Ecke an AAnchor (Bildschirm, Oberkante des Felds).</summary>
    procedure ShowAbove(const AAnchor: TPoint);
    /// <summary>Wie ein Klick auf den Eintrag ARow (gelesen).</summary>
    procedure ClickRow(ARow: Integer);
    /// <summary>Wie ein Klick auf Aktion AAction des Eintrags ARow: schließen, danach ausführen. Hinter den Aktionen
    /// eines ungelesenen Eintrags steht „Als gelesen“ (AAction = ihre Zahl): nur markieren, offen bleiben.</summary>
    procedure ClickAction(ARow, AAction: Integer);
    /// <summary>Kontextmenü des Eintrags ARow aufbauen (ohne es zu zeigen).</summary>
    function BuildMenu(ARow: Integer): TPopupMenu;
    /// <summary>Nur Einträge dieser Quelle; '' = alle.</summary>
    procedure SetFilter(const ASource: string);
    /// <summary>Angezeigte Einträge, neueste zuerst (für Tests).</summary>
    [TestSeam]
    property Rows: TArray<IAtlasNotification> read FRows.Items;
    /// <summary>Quelle, nach der gefiltert wird (für Tests); leer für alle.</summary>
    [TestSeam]
    property Filter: string read FFilter.Source;
    /// <summary>Filter nach gelesen und ungelesen (für Tests).</summary>
    [TestSeam]
    property ReadFilter: TAtlasNotificationReadFilter read FParts.ReadFilter;
    /// <summary>Angezeigte Aufbewahrung der gewählten Quelle (für Tests); '' ohne Verlauf.</summary>
    [TestSeam]
    property KeepText: string read FFilter.KeepText;
    /// <summary>Gewählte Meldung (für Tests).</summary>
    [TestSeam]
    property Selected: Integer read FRows.Selected;
    /// <summary>Auswahlfeld der Quelle (für Tests).</summary>
    [TestSeam]
    property FilterBox: TComboBox read FParts.FilterBox;
    /// <summary>Knopf, der alle Meldungen der gewählten Quelle als gelesen markiert (für Tests).</summary>
    [TestSeam]
    property AllReadButton: TButton read FParts.AllReadButton;
    /// <summary>Knopf, der alle Meldungen der gewählten Quelle entfernt (für Tests).</summary>
    [TestSeam]
    property ClearButton: TButton read FParts.ClearButton;
    /// <summary>Verhalten einer Quelle im Kontextmenü geändert (schon in der Zentrale gesetzt).</summary>
    property OnModeChange: TAtlasNotificationModeEvent read FOnModeChange write FOnModeChange;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.GridLayout,
  Atlas.Vcl.Popup.Draw,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.StatusDot,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.Plugin.Notifications.Strings,
  Atlas.Plugin.Notifications.Texts;

const
  // Tag der Menüeinträge: gelesen bzw. Verhalten (cModeTag + Ord).
  cMarkReadTag = 1;
  cModeTag = 10;
  /// <summary>Höhe des Fußes mit den Knöpfen und größte Höhe der Liste, logische Pixel.</summary>
  cButtonsHeight = 40;
  cMaxListHeight = 420;
  /// <summary>Weitere Maße in logischen Pixeln.</summary>
  cWidth = 600;
  cHeaderPad = 12;
  cHeaderLeft = 12;
  cHeaderGap = 8;
  cFilterWidth = 170;
  cFilterLinePad = 8;
  cKeepGap = 12;
  cControlGap = 8;
  cButtonLeft = 10;
  cButtonHeight = 25;
  cButtonPad = 24;
  cEntryPad = 6;
  cTextColumn = 34;
  cEntryRight = 10;
  cStampGap = 10;
  cUnreadDot = 8;
  cUnreadGap = 6;
  cFrameInset = 4;
  cSeverityCenter = 18;
  cSeverityRadius = 8;
  cPictureSize = 20;
  cPictureGap = 8;
  cLinkGap = 6;
  cMinThumb = 16;
  cThumbOffset = 5;
  /// <summary>Zeilen je Schritt des Mausrads und kleinste Höhe der Liste in Zeilen.</summary>
  cWheelLines = 3;
  cEmptyLines = 3;
  /// <summary>Zwischen zwei Links eines Eintrags.</summary>
  cLinkSeparator = ' · ';

type
  /// <summary>Maße des Fensters: Zeilenhöhe, Kopf, Bereich der Liste, Einträge und ihre Links.</summary>
  TNotificationsGeometry = record
    /// <summary>Vermessenes Fenster.</summary>
    Window: TAtlasNotificationsWindow;
    /// <summary>Höhe einer Textzeile.</summary>
    Line: Integer;
    /// <summary>Höhe der ersten Kopfzeile (Titel, Quelle).</summary>
    Title: Integer;
    /// <summary>Höhe beider Kopfzeilen.</summary>
    Header: Integer;
    /// <summary>Bereich der Einträge zwischen Kopf und Fuß.</summary>
    List: TRect;
    /// <summary>Maße von AWindow; setzt dessen Schrift auf der Zeichenfläche.</summary>
    class function Create(AWindow: TAtlasNotificationsWindow): TNotificationsGeometry; static;
    /// <summary>Höhe des Bereichs der Einträge.</summary>
    function VisibleHeight: Integer;
    /// <summary>Beginn der Textspalte von AItem ab dem linken Rand der Liste: hinter dem Symbol und, falls es eins
    /// gibt, dem Bild.</summary>
    function ColumnLeft(const AItem: IAtlasNotification): Integer;
    /// <summary>Breite der Textspalte von AItem.</summary>
    function ColumnWidth(const AItem: IAtlasNotification): Integer;
    /// <summary>Breite der Links ACaptions mit ihren Trennzeichen.</summary>
    function LinksWidth(const ACaptions: TArray<string>): Integer;
    /// <summary>Brauchen die Links von AItem eine eigene Zeile? Immer mit „Als gelesen“ gerechnet, damit der Eintrag
    /// beim Lesen seine Höhe behält.</summary>
    function LinksBelow(const AItem: IAtlasNotification): Boolean;
    /// <summary>Höhe des Eintrags AItem.</summary>
    function EntryHeight(const AItem: IAtlasNotification): Integer;
    /// <summary>Lage aller gezeigten Einträge in TRows festhalten.</summary>
    procedure MeasureRows;
    /// <summary>Höhe des Bereichs der Einträge nach allen Einträgen der Quelle.</summary>
    function ListHeight: Integer;
    /// <summary>Eintrag AIndex mit Blättern.</summary>
    function EntryRect(AIndex: Integer): TRect;
    /// <summary>Platz für ein Bild des Eintrags AIndex: hinter dem Symbol, mittig neben Titel und Text.</summary>
    function PictureRect(AIndex: Integer): TRect;
    /// <summary>Text des Eintrags ARow in der zweiten Zeile, vor seinen Links gekürzt.</summary>
    function TextRect(ARow: Integer): TRect;
    /// <summary>Links des Eintrags ARow in der Reihenfolge von LinkCaptions.</summary>
    function LinkRects(ARow: Integer): TArray<TRect>;
    /// <summary>Eintrag unter APoint (-1 ohne), ALink der Link darunter (-1 ohne).</summary>
    function HitTest(const APoint: TPoint; out ALink: Integer): Integer;
  end;

  /// <summary>Zeichnet das Fenster: Einträge, Kopf, Trennlinien und Rahmen.</summary>
  TNotificationsPainter = record
    /// <summary>Gezeichnetes Fenster.</summary>
    Window: TAtlasNotificationsWindow;
    /// <summary>Seine Zeichenfläche.</summary>
    Canvas: TCanvas;
    /// <summary>Seine Farben.</summary>
    Colors: TAtlasColors;
    /// <summary>Seine Maße.</summary>
    Geometry: TNotificationsGeometry;
    /// <summary>Bereit zum Zeichnen von AWindow.</summary>
    class function Create(AWindow: TAtlasNotificationsWindow): TNotificationsPainter; static;
    /// <summary>Logische Pixel in Gerätepixel.</summary>
    function Scale(AValue: Integer): Integer;
    /// <summary>AText einzeilig in APart nach AFlags (DT_…).</summary>
    procedure DrawLine(const AText: string; APart: TRect; AFlags: Cardinal);
    /// <summary>Symbol der Schwere ASeverity um ACenter.</summary>
    procedure DrawSeverity(const ACenter: TPoint; ASeverity: TAtlasNotificationSeverity);
    /// <summary>Hintergrund (Auswahl, unter der Maus), Trennlinie und Symbol der Schwere.</summary>
    procedure DrawEntryBack(AIndex: Integer; const AEntry: TRect);
    /// <summary>Punkt vor dem Titel eines ungelesenen Eintrags in der Zeile APart; rückt deren linken Rand hinter den
    /// Punkt.</summary>
    procedure DrawUnreadDot(var APart: TRect);
    /// <summary>Titel, Quelle und Zeit und Text des Eintrags AIndex.</summary>
    procedure DrawEntryTexts(AIndex: Integer; const AEntry: TRect);
    /// <summary>Aktionen des Eintrags AIndex, dahinter „Als gelesen“, solange er ungelesen ist.</summary>
    procedure DrawLinks(AIndex: Integer);
    /// <summary>Eintrag AIndex.</summary>
    procedure DrawEntry(AIndex: Integer);
    /// <summary>Daumen, wenn die Liste länger ist als ihr Bereich.</summary>
    procedure DrawThumb;
    /// <summary>Einträge im Listenbereich; Kopf und Fuß übermalen, was hinausragt.</summary>
    procedure DrawList;
    /// <summary>Titel mit Zahl der ungelesenen, darunter die Aufbewahrung.</summary>
    procedure DrawHeader;
    /// <summary>Ganzes Fenster.</summary>
    procedure Paint;
  end;

/// <summary>Links von AItem: seine Aktionen, mit AMarkRead dahinter „Als gelesen“.</summary>
function LinkCaptions(const AItem: IAtlasNotification; AMarkRead: Boolean): TArray<string>;
var
  mActions: TArray<TAtlasNotificationAction>;
  mIndex: Integer;
begin
  mActions := AItem.Actions;
  Result := nil;
  SetLength(Result, Length(mActions) + Ord(AMarkRead));
  for mIndex := 0 to High(mActions) do
  begin
    Result[mIndex] := mActions[mIndex].Caption;
  end;
  if AMarkRead then
  begin
    Result[High(Result)] := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsMarkReadLink);
  end;
end;

/// <summary>Bild von AItem, bei jedem Zeichnen neu gefragt; nil = keins.</summary>
function PictureOf(const AItem: IAtlasNotification): TAtlasNotificationPicture;
var
  mSource: IAtlasNotificationPicture;
begin
  Result := nil;
  if Supports(AItem, IAtlasNotificationPicture, mSource) then
  begin
    Result := mSource.Picture();
  end;
end;

{ TAtlasNotificationsWindow.TRows }

function TAtlasNotificationsWindow.TRows.Valid(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(Items));
end;

procedure TAtlasNotificationsWindow.TRows.Load(const AItems: TArray<IAtlasNotification>;
  AFilter: TAtlasNotificationReadFilter);
var
  mItem: IAtlasNotification;
  mCount: Integer;
begin
  All := AItems;
  Unread := 0;
  mCount := 0;
  Items := nil;
  SetLength(Items, Length(AItems));
  for mItem in AItems do
  begin
    if not mItem.Read then
    begin
      Inc(Unread);
    end;
    if AFilter.Shows(mItem) then
    begin
      Items[mCount] := mItem;
      Inc(mCount);
    end;
  end;
  SetLength(Items, mCount);
end;

procedure TAtlasNotificationsWindow.TRows.ScrollTo(AValue, AVisible: Integer);
begin
  Scroll := EnsureRange(AValue, 0, Max(0, ContentHeight - AVisible));
end;

procedure TAtlasNotificationsWindow.TRows.EnsureVisible(AIndex, AVisible: Integer);
begin
  if not Valid(AIndex) then
  begin
    Exit;
  end;
  if Tops[AIndex] < Scroll then
  begin
    ScrollTo(Tops[AIndex], AVisible);
  end
  else if Tops[AIndex] + Heights[AIndex] > Scroll + AVisible then
  begin
    ScrollTo(Tops[AIndex] + Heights[AIndex] - AVisible, AVisible);
  end;
end;

function TAtlasNotificationsWindow.TRows.SelectedId: Integer;
begin
  Result := -1;
  if Valid(Selected) then
  begin
    Result := Items[Selected].Id;
  end;
end;

procedure TAtlasNotificationsWindow.TRows.SelectId(AId: Integer);
var
  mIndex: Integer;
begin
  Selected := -1;
  for mIndex := 0 to High(Items) do
  begin
    if Items[mIndex].Id = AId then
    begin
      Selected := mIndex;
    end;
  end;
end;

{ TNotificationsGeometry }

class function TNotificationsGeometry.Create(AWindow: TAtlasNotificationsWindow): TNotificationsGeometry;
begin
  Result.Window := AWindow;
  AWindow.Canvas.Font := AWindow.Font;
  Result.Line := AWindow.Canvas.TextHeight('Wg');
  Result.Title := Max(Result.Line, AWindow.FParts.FilterBox.Height) + AWindow.ScaleValue(cHeaderPad);
  Result.Header := Result.Title + AWindow.ScaleValue(cButtonHeight + cFilterLinePad);
  Result.List := Rect(1, Result.Header, AWindow.ClientWidth - 1,
    AWindow.ClientHeight - AWindow.ScaleValue(cButtonsHeight));
end;

function TNotificationsGeometry.VisibleHeight: Integer;
begin
  Result := List.Bottom - List.Top;
end;

function TNotificationsGeometry.ColumnLeft(const AItem: IAtlasNotification): Integer;
var
  mPicture: TAtlasNotificationPicture;
begin
  Result := Window.ScaleValue(cTextColumn);
  mPicture := PictureOf(AItem);
  if Assigned(mPicture) then
  begin
    Inc(Result, Window.ScaleValue(cPictureSize + cPictureGap));
  end;
end;

function TNotificationsGeometry.ColumnWidth(const AItem: IAtlasNotification): Integer;
begin
  Result := List.Right - List.Left - ColumnLeft(AItem) - Window.ScaleValue(cEntryRight);
end;

function TNotificationsGeometry.LinksWidth(const ACaptions: TArray<string>): Integer;
begin
  Result := Window.Canvas.TextWidth(string.Join(cLinkSeparator, ACaptions));
end;

function TNotificationsGeometry.LinksBelow(const AItem: IAtlasNotification): Boolean;
begin
  Result := LinksWidth(LinkCaptions(AItem, True)) > ColumnWidth(AItem) div 2;
end;

function TNotificationsGeometry.EntryHeight(const AItem: IAtlasNotification): Integer;
begin
  Result := 2 * (Line + Window.ScaleValue(cEntryPad));
  if LinksBelow(AItem) then
  begin
    Inc(Result, Line);
  end;
end;

procedure TNotificationsGeometry.MeasureRows;
var
  mIndex, mTop: Integer;
begin
  SetLength(Window.FRows.Tops, Length(Window.FRows.Items));
  SetLength(Window.FRows.Heights, Length(Window.FRows.Items));
  mTop := 0;
  for mIndex := 0 to High(Window.FRows.Items) do
  begin
    Window.FRows.Tops[mIndex] := mTop;
    Window.FRows.Heights[mIndex] := EntryHeight(Window.FRows.Items[mIndex]);
    Inc(mTop, Window.FRows.Heights[mIndex]);
  end;
  Window.FRows.ContentHeight := mTop;
end;

function TNotificationsGeometry.ListHeight: Integer;
var
  mItem: IAtlasNotification;
  mMost: Integer;
begin
  mMost := Window.ScaleValue(cMaxListHeight);
  Result := 0;
  for mItem in Window.FRows.All do
  begin
    // Ist der Bereich voll, zählt der Rest nicht mehr; ein Verlauf kann lang sein.
    if Result < mMost then
    begin
      Inc(Result, EntryHeight(mItem));
    end;
  end;
  Result := EnsureRange(Result, cEmptyLines * Line, mMost);
end;

function TNotificationsGeometry.EntryRect(AIndex: Integer): TRect;
var
  mTop: Integer;
begin
  mTop := List.Top + Window.FRows.Tops[AIndex] - Window.FRows.Scroll;
  Result := Rect(List.Left, mTop, List.Right, mTop + Window.FRows.Heights[AIndex]);
end;

function TNotificationsGeometry.PictureRect(AIndex: Integer): TRect;
var
  mEntry: TRect;
  mSize: Integer;
begin
  mEntry := EntryRect(AIndex);
  mSize := Window.ScaleValue(cPictureSize);
  Result := Bounds(mEntry.Left + Window.ScaleValue(cTextColumn),
    mEntry.Top + Window.ScaleValue(cEntryPad) + (2 * Line - mSize) div 2, mSize, mSize);
end;

function TNotificationsGeometry.TextRect(ARow: Integer): TRect;
var
  mItem: IAtlasNotification;
  mEntry: TRect;
  mLinks, mMost: Integer;
begin
  mItem := Window.FRows.Items[ARow];
  mEntry := EntryRect(ARow);
  mMost := ColumnWidth(mItem);
  if not LinksBelow(mItem) then
  begin
    mLinks := LinksWidth(LinkCaptions(mItem, not mItem.Read));
    if mLinks > 0 then
    begin
      Dec(mMost, mLinks + Window.ScaleValue(cLinkGap));
    end;
  end;
  Result.Left := mEntry.Left + ColumnLeft(mItem);
  Result.Right := Result.Left + Min(mMost, Window.Canvas.TextWidth(mItem.Text));
  Result.Top := mEntry.Top + Window.ScaleValue(cEntryPad) + Line;
  Result.Bottom := Result.Top + Line;
end;

function TNotificationsGeometry.LinkRects(ARow: Integer): TArray<TRect>;
var
  mItem: IAtlasNotification;
  mCaptions: TArray<string>;
  mPart: TRect;
  mIndex: Integer;
begin
  mItem := Window.FRows.Items[ARow];
  mCaptions := LinkCaptions(mItem, not mItem.Read);
  mPart := TextRect(ARow);
  if LinksBelow(mItem) then
  begin
    mPart.Right := mPart.Left;
    Inc(mPart.Top, Line);
    Inc(mPart.Bottom, Line);
  end
  else if mPart.Right > mPart.Left then
  begin
    Inc(mPart.Right, Window.ScaleValue(cLinkGap));
  end;
  Result := nil;
  SetLength(Result, Length(mCaptions));
  for mIndex := 0 to High(mCaptions) do
  begin
    mPart.Left := mPart.Right;
    mPart.Right := mPart.Left + Window.Canvas.TextWidth(mCaptions[mIndex]);
    Result[mIndex] := mPart;
    Inc(mPart.Right, Window.Canvas.TextWidth(cLinkSeparator));
  end;
end;

function TNotificationsGeometry.HitTest(const APoint: TPoint; out ALink: Integer): Integer;
var
  mRow, mLink: Integer;
  mLinks: TArray<TRect>;
begin
  ALink := -1;
  Result := -1;
  if not PtInRect(List, APoint) then
  begin
    Exit;
  end;
  for mRow := 0 to High(Window.FRows.Items) do
  begin
    if PtInRect(EntryRect(mRow), APoint) then
    begin
      Result := mRow;
      Break;
    end;
  end;
  if Result < 0 then
  begin
    Exit;
  end;
  mLinks := LinkRects(Result);
  for mLink := 0 to High(mLinks) do
  begin
    if PtInRect(mLinks[mLink], APoint) then
    begin
      ALink := mLink;
    end;
  end;
end;

{ TNotificationsPainter }

class function TNotificationsPainter.Create(AWindow: TAtlasNotificationsWindow): TNotificationsPainter;
begin
  Result.Window := AWindow;
  Result.Canvas := AWindow.Canvas;
  Result.Colors := AWindow.Colors;
  Result.Geometry := TNotificationsGeometry.Create(AWindow);
end;

function TNotificationsPainter.Scale(AValue: Integer): Integer;
begin
  Result := Window.ScaleValue(AValue);
end;

procedure TNotificationsPainter.DrawLine(const AText: string; APart: TRect; AFlags: Cardinal);
begin
  DrawText(Canvas.Handle, PChar(AText), -1, APart, AFlags or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TNotificationsPainter.DrawSeverity(const ACenter: TPoint; ASeverity: TAtlasNotificationSeverity);
var
  mRadius: Integer;
  mGlyph: string;
  mSignal: TAtlasSignal;
begin
  mRadius := Scale(cSeverityRadius);
  mSignal := TAtlasNotificationTexts.SeveritySignal(Colors, ASeverity);
  TAtlasStatusDot.Paint(Canvas, TAtlasStatusDot.AroundCenter(ACenter, mRadius), mSignal);
  case ASeverity of
    TAtlasNotificationSeverity.Warning:
      mGlyph := '!';
    TAtlasNotificationSeverity.Error:
      mGlyph := '×';
  else
    mGlyph := 'i';
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(mSignal.Mark);
  DrawLine(mGlyph, TAtlasStatusDot.AroundCenter(ACenter, mRadius), DT_CENTER or DT_VCENTER);
  Canvas.Font.Style := [];
end;

procedure TNotificationsPainter.DrawEntryBack(AIndex: Integer; const AEntry: TRect);
begin
  if AIndex = Window.FRows.Selected then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(Colors.Selection);
    Canvas.FillRect(AEntry);
  end;
  if (AIndex = Window.FRows.HotRow) and (Window.FRows.HotLink < 0) then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Color := ToColor(Colors.Line);
    Canvas.Rectangle(AEntry.Left + Scale(cFrameInset), AEntry.Top + 1, AEntry.Right - Scale(cFrameInset),
      AEntry.Bottom - Scale(2));
  end;
  TAtlasDraw.Separator(Canvas, AEntry.Left, AEntry.Right, AEntry.Bottom - 1, Colors.Line);
  DrawSeverity(Point(AEntry.Left + Scale(cSeverityCenter), AEntry.Top + Scale(cEntryPad) + Geometry.Line div 2),
    Window.FRows.Items[AIndex].Severity);
end;

procedure TNotificationsPainter.DrawUnreadDot(var APart: TRect);
var
  mSize, mTop: Integer;
begin
  mSize := Scale(cUnreadDot);
  mTop := APart.Top + (Geometry.Line - mSize) div 2;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Accent);
  Canvas.Pen.Color := ToColor(Colors.Accent);
  Canvas.Ellipse(APart.Left, mTop, APart.Left + mSize, mTop + mSize);
  Canvas.Brush.Style := bsClear;
  Inc(APart.Left, mSize + Scale(cUnreadGap));
end;

procedure TNotificationsPainter.DrawEntryTexts(AIndex: Integer; const AEntry: TRect);
var
  mItem: IAtlasNotification;
  mPart, mText: TRect;
  mStamp: string;
begin
  mItem := Window.FRows.Items[AIndex];
  mText := Geometry.TextRect(AIndex);
  Canvas.Brush.Style := bsClear;
  // Ist nach einer Quelle gefiltert, steht sie schon oben.
  mStamp := TAtlasNotificationTexts.StampText(mItem, Now, Window.FFilter.Source = '');
  Canvas.Font.Color := ToColor(Colors.Muted);
  mPart := Rect(mText.Left, mText.Top - Geometry.Line, AEntry.Right - Scale(cEntryRight), mText.Top);
  DrawLine(mStamp, mPart, DT_RIGHT);
  DrawLine(mItem.Text, mText, DT_END_ELLIPSIS);
  Dec(mPart.Right, Canvas.TextWidth(mStamp) + Scale(cStampGap));
  if not mItem.Read then
  begin
    DrawUnreadDot(mPart);
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := ToColor(Colors.Text);
  end;
  DrawLine(mItem.Caption, mPart, DT_END_ELLIPSIS);
  Canvas.Font.Style := [];
end;

procedure TNotificationsPainter.DrawLinks(AIndex: Integer);
var
  mItem: IAtlasNotification;
  mCaptions: TArray<string>;
  mLinks: TArray<TRect>;
  mIndex: Integer;
begin
  mItem := Window.FRows.Items[AIndex];
  mCaptions := LinkCaptions(mItem, not mItem.Read);
  mLinks := Geometry.LinkRects(AIndex);
  for mIndex := 0 to Min(High(mCaptions), High(mLinks)) do
  begin
    if mIndex > 0 then
    begin
      Canvas.Font.Color := ToColor(Colors.Muted);
      Canvas.TextOut(mLinks[mIndex - 1].Right, mLinks[mIndex].Top, cLinkSeparator);
    end;
    if (AIndex = Window.FRows.HotRow) and (mIndex = Window.FRows.HotLink) then
    begin
      Canvas.Font.Style := [fsUnderline];
    end;
    Canvas.Font.Color := ToColor(Colors.Accent);
    Canvas.TextOut(mLinks[mIndex].Left, mLinks[mIndex].Top, mCaptions[mIndex]);
    Canvas.Font.Style := [];
  end;
end;

procedure TNotificationsPainter.DrawEntry(AIndex: Integer);
var
  mEntry: TRect;
begin
  mEntry := Geometry.EntryRect(AIndex);
  DrawEntryBack(AIndex, mEntry);
  TAtlasDraw.Picture(Canvas, PictureOf(Window.FRows.Items[AIndex]), Geometry.PictureRect(AIndex));
  DrawEntryTexts(AIndex, mEntry);
  DrawLinks(AIndex);
end;

procedure TNotificationsPainter.DrawThumb;
var
  mList: TRect;
  mVisible, mThumbHeight, mThumbTop: Integer;
begin
  mList := Geometry.List;
  mVisible := Geometry.VisibleHeight;
  if Window.FRows.ContentHeight <= mVisible then
  begin
    Exit;
  end;
  mThumbHeight := Max(Scale(cMinThumb), MulDiv(mVisible, mVisible, Window.FRows.ContentHeight));
  mThumbTop := mList.Top + MulDiv(Window.FRows.Scroll, mVisible - mThumbHeight,
    Max(1, Window.FRows.ContentHeight - mVisible));
  TAtlasDraw.Thumb(Canvas, Rect(mList.Right - Scale(cThumbOffset), mThumbTop, mList.Right - Scale(1),
    mThumbTop + mThumbHeight), Colors, Scale(2));
end;

procedure TNotificationsPainter.DrawList;
var
  mIndex: Integer;
  mList, mPart: TRect;
begin
  mList := Geometry.List;
  IntersectClipRect(Canvas.Handle, mList.Left, mList.Top, mList.Right, mList.Bottom);
  try
    if Length(Window.FRows.Items) = 0 then
    begin
      Canvas.Brush.Style := bsClear;
      Canvas.Font.Color := ToColor(Colors.Muted);
      DrawLine(Window.FParts.ReadFilter.EmptyText, mList, DT_CENTER or DT_VCENTER);
    end;
    for mIndex := 0 to High(Window.FRows.Items) do
    begin
      mPart := Geometry.EntryRect(mIndex);
      if (mPart.Bottom > mList.Top) and (mPart.Top < mList.Bottom) then
      begin
        DrawEntry(mIndex);
      end;
    end;
    DrawThumb;
  finally
    SelectClipRgn(Canvas.Handle, 0);
  end;
end;

procedure TNotificationsPainter.DrawHeader;
var
  mPart: TRect;
  mText: string;
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(Colors.Text);
  mPart := Rect(Scale(cHeaderLeft), 0, Window.FParts.FilterBox.Left - Scale(cHeaderGap), Geometry.Title);
  mText := TAtlasStrings.Text(TAtlasTextId.NotificationsCommand);
  DrawLine(mText, mPart, DT_VCENTER);
  mPart.Left := mPart.Left + Canvas.TextWidth(mText) + Scale(cHeaderGap);
  Canvas.Font.Style := [];
  Canvas.Font.Color := ToColor(Colors.Muted);
  if Window.FRows.Unread > 0 then
  begin
    DrawLine(TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsUnread, [Window.FRows.Unread]),
      mPart, DT_VCENTER or DT_END_ELLIPSIS);
  end;
  // Zweite Zeile: zwischen Lesefilter und Knopf.
  mPart := Rect(Window.FParts.ReadFilter.Left + Window.FParts.ReadFilter.Width + Scale(cKeepGap), Geometry.Title,
    Window.FParts.AllReadButton.Left - Scale(cControlGap), Geometry.Header - 1);
  DrawLine(Window.FFilter.KeepText, mPart, DT_VCENTER or DT_END_ELLIPSIS);
end;

procedure TNotificationsPainter.Paint;
var
  mFoot: Integer;
begin
  Canvas.Font := Window.Font;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(Window.ClientRect);
  DrawList;
  DrawHeader;
  mFoot := Window.ClientHeight - Scale(cButtonsHeight);
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(0, Geometry.Header - 1);
  Canvas.LineTo(Window.ClientWidth, Geometry.Header - 1);
  Canvas.MoveTo(0, mFoot);
  Canvas.LineTo(Window.ClientWidth, mFoot);
  // Rahmen des Fensters in Akzentfarbe.
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := ToColor(Colors.Accent);
  Canvas.Rectangle(Window.ClientRect);
  Canvas.Brush.Style := bsSolid;
end;

{ TAtlasNotificationsWindow }

constructor TAtlasNotificationsWindow.CreateList(AOwner: TComponent; const AColors: TAtlasColors;
  const ACenter: IAtlasNotificationCenter);
begin
  // Größe setzt Layout nach dem Inhalt, die Lage ShowAbove über dem Feld.
  inherited CreatePopup(AOwner, AColors);
  PaintsAll := True;
  ThemedControls := True;
  FCenter := ACenter;
  FRows.Selected := -1;
  FRows.HotRow := -1;
  FRows.HotLink := -1;
  FState.MenuRow := -1;
  KeyPreview := True;
  OnDeactivate := FormDeactivate;
  FParts.FilterBox := TComboBox.Create(Self);
  FParts.FilterBox.Parent := Self;
  FParts.FilterBox.Style := csDropDownList;
  FParts.FilterBox.OnChange := FilterChange;
  FParts.ReadFilter := TAtlasNotificationReadFilter.CreateFor(Self);
  FParts.ReadFilter.Parent := Self;
  FParts.ReadFilter.OnChange := FilterChange;
  FParts.AllReadButton := TButton.Create(Self);
  FParts.AllReadButton.Parent := Self;
  FParts.AllReadButton.Caption := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsAllRead);
  FParts.AllReadButton.OnClick := AllReadClick;
  FParts.ClearButton := TButton.Create(Self);
  FParts.ClearButton.Parent := Self;
  FParts.ClearButton.Caption := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsClear);
  FParts.ClearButton.OnClick := ClearClick;
  FParts.Menu := TPopupMenu.Create(Self);
  Reload;
end;

procedure TAtlasNotificationsWindow.Paint;
begin
  TNotificationsPainter.Create(Self).Paint;
end;

procedure TAtlasNotificationsWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Dismiss;
    Exit;
  end;
  // Ohne Fokus auf einem Steuerelement gelten Pfeil links und rechts dem Lesefilter, auch bei leerer Liste.
  if ListKey(Key) or ((ActiveControl = nil) and FParts.ReadFilter.MoveKey(Key)) then
  begin
    Key := 0;
    Exit;
  end;
  inherited;
end;

procedure TAtlasNotificationsWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mRow, mLink: Integer;
begin
  inherited;
  mRow := TNotificationsGeometry.Create(Self).HitTest(Point(X, Y), mLink);
  if mLink >= 0 then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
  if (mRow <> FRows.HotRow) or (mLink <> FRows.HotLink) then
  begin
    FRows.HotRow := mRow;
    FRows.HotLink := mLink;
    Invalidate;
  end;
end;

procedure TAtlasNotificationsWindow.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mRow, mLink: Integer;
  mScreen: TPoint;
begin
  inherited;
  mRow := TNotificationsGeometry.Create(Self).HitTest(Point(X, Y), mLink);
  if mRow < 0 then
  begin
    Exit;
  end;
  if Button = mbRight then
  begin
    FRows.Selected := mRow;
    Invalidate;
    BuildMenu(mRow);
    mScreen := ClientToScreen(Point(X, Y));
    FState.MenuOpen := True;
    try
      FParts.Menu.Popup(mScreen.X, mScreen.Y);
    finally
      FState.MenuOpen := False;
    end;
    Exit;
  end;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  if mLink >= 0 then
  begin
    ClickAction(mRow, mLink);
  end
  else
  begin
    ClickRow(mRow);
  end;
end;

function TAtlasNotificationsWindow.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  mGeometry: TNotificationsGeometry;
begin
  mGeometry := TNotificationsGeometry.Create(Self);
  FRows.ScrollTo(FRows.Scroll + TAtlasGridLayout.WheelPixels(FState.WheelRest, WheelDelta, cWheelLines,
    mGeometry.Line, mGeometry.VisibleHeight), mGeometry.VisibleHeight);
  Invalidate;
  Result := True;
end;

procedure TAtlasNotificationsWindow.Layout;
var
  mGeometry: TNotificationsGeometry;
begin
  ClientWidth := ScaleValue(cWidth);
  mGeometry := TNotificationsGeometry.Create(Self);
  mGeometry.MeasureRows;
  ClientHeight := mGeometry.Header + mGeometry.ListHeight + ScaleValue(cButtonsHeight);
  FRows.ScrollTo(FRows.Scroll, TNotificationsGeometry.Create(Self).VisibleHeight);
  PlaceControls;
end;

procedure TAtlasNotificationsWindow.PlaceControls;
var
  mGeometry: TNotificationsGeometry;
  mGap, mHeight, mWidth: Integer;
begin
  mGeometry := TNotificationsGeometry.Create(Self);
  mGap := ScaleValue(cControlGap);
  mHeight := ScaleValue(cButtonHeight);
  FParts.FilterBox.Width := ScaleValue(cFilterWidth);
  FParts.FilterBox.Left := ClientWidth - FParts.FilterBox.Width - mGap;
  FParts.FilterBox.Top := (mGeometry.Title - FParts.FilterBox.Height) div 2;
  // Die Trennlinie unter dem Kopf zeichnet das Fenster.
  FParts.ReadFilter.SetBounds(ScaleValue(cHeaderLeft), mGeometry.Title, FParts.ReadFilter.FitWidth,
    mGeometry.Header - mGeometry.Title - 1);
  mWidth := Canvas.TextWidth(FParts.AllReadButton.Caption) + ScaleValue(cButtonPad);
  FParts.AllReadButton.SetBounds(ClientWidth - mWidth - mGap,
    mGeometry.Title + (mGeometry.Header - mGeometry.Title - mHeight) div 2, mWidth, mHeight);
  FParts.ClearButton.SetBounds(ScaleValue(cButtonLeft), ClientHeight - ScaleValue(cButtonsHeight) + mGap,
    Canvas.TextWidth(FParts.ClearButton.Caption) + ScaleValue(cButtonPad), mHeight);
  FParts.AllReadButton.Enabled := FRows.Unread > 0;
  FParts.ClearButton.Enabled := Length(FRows.All) > 0;
end;

procedure TAtlasNotificationsWindow.FillFilter;
var
  mSource: string;
  mSources: TArray<string>;
  mIndex, mFound: Integer;
begin
  FFilter.Updating := True;
  try
    mSources := nil;
    if FCenter <> nil then
    begin
      mSources := FCenter.Sources;
    end;
    // Gewählte Quelle ohne Einträge (z. B. nach „Liste leeren“) bleibt wählbar.
    mFound := -1;
    for mIndex := 0 to High(mSources) do
    begin
      if SameText(mSources[mIndex], FFilter.Source) then
      begin
        mFound := mIndex;
      end;
    end;
    if (FFilter.Source <> '') and (mFound < 0) then
    begin
      mSources := mSources + [FFilter.Source];
    end;
    FFilter.Sources := [''] + mSources;
    FParts.FilterBox.Items.BeginUpdate;
    try
      FParts.FilterBox.Items.Clear;
      FParts.FilterBox.Items.Add(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsFilterAll));
      for mSource in mSources do
      begin
        FParts.FilterBox.Items.Add(TAtlasNotificationTexts.SourceCaption(mSource));
      end;
    finally
      FParts.FilterBox.Items.EndUpdate;
    end;
    FParts.FilterBox.ItemIndex := 0;
    for mIndex := 1 to High(FFilter.Sources) do
    begin
      if SameText(FFilter.Sources[mIndex], FFilter.Source) then
      begin
        FParts.FilterBox.ItemIndex := mIndex;
      end;
    end;
  finally
    FFilter.Updating := False;
  end;
end;

function TAtlasNotificationsWindow.ListKey(AKey: Word): Boolean;
begin
  // Nur ohne Fokus auf Filter oder Knöpfen; dort gelten deren Tasten.
  Result := (ActiveControl = nil) and (Length(FRows.Items) > 0);
  if not Result then
  begin
    Exit;
  end;
  case AKey of
    VK_UP:
      FRows.Selected := Max(0, FRows.Selected - 1);
    VK_DOWN:
      FRows.Selected := Min(High(FRows.Items), FRows.Selected + 1);
    VK_RETURN, VK_DELETE:
      begin
        Result := FRows.Valid(FRows.Selected);
        // Eingabe führt die erste Aktion aus (ohne Aktion: gelesen), Entf markiert als gelesen.
        if Result and (AKey = VK_RETURN) and (Length(FRows.Items[FRows.Selected].Actions) > 0) then
        begin
          ClickAction(FRows.Selected, 0);
        end
        else if Result then
        begin
          ClickRow(FRows.Selected);
        end;
        Exit;
      end;
  else
    Exit(False);
  end;
  FRows.EnsureVisible(FRows.Selected, TNotificationsGeometry.Create(Self).VisibleHeight);
  Invalidate;
end;

procedure TAtlasNotificationsWindow.FormDeactivate(Sender: TObject);
begin
  // Das eigene Kontextmenü nimmt den Fokus nicht weg; sicherheitshalber offen lassen.
  if not FState.MenuOpen then
  begin
    Dismiss;
  end;
end;

procedure TAtlasNotificationsWindow.FilterChange(Sender: TObject);
begin
  if FFilter.Updating or (FParts.FilterBox.ItemIndex < 0) or
    (FParts.FilterBox.ItemIndex > High(FFilter.Sources)) then
  begin
    Exit;
  end;
  SetFilter(FFilter.Sources[FParts.FilterBox.ItemIndex]);
end;

procedure TAtlasNotificationsWindow.AllReadClick(Sender: TObject);
var
  mHistory: IAtlasNotificationHistory;
begin
  if Supports(FCenter, IAtlasNotificationHistory, mHistory) then
  begin
    mHistory.MarkSourceRead(FFilter.Source);
    Reload;
  end;
end;

procedure TAtlasNotificationsWindow.ClearClick(Sender: TObject);
var
  mHistory: IAtlasNotificationHistory;
begin
  if Supports(FCenter, IAtlasNotificationHistory, mHistory) then
  begin
    mHistory.ClearSource(FFilter.Source);
    FRows.Scroll := 0;
    Reload;
  end;
end;

procedure TAtlasNotificationsWindow.MenuClick(Sender: TObject);
var
  mTag: Integer;
  mSource: string;
  mMode: TAtlasNotificationMode;
  mHandler: TAtlasNotificationModeEvent;
begin
  if not FRows.Valid(FState.MenuRow) or (FCenter = nil) then
  begin
    Exit;
  end;
  mTag := (Sender as TMenuItem).Tag;
  if mTag = cMarkReadTag then
  begin
    ClickRow(FState.MenuRow);
    Exit;
  end;
  if (mTag < cModeTag) or (mTag > cModeTag + Ord(High(TAtlasNotificationMode))) then
  begin
    Exit;
  end;
  mSource := FRows.Items[FState.MenuRow].Source;
  mMode := TAtlasNotificationMode(mTag - cModeTag);
  FCenter.SetMode(mSource, mMode);
  mHandler := FOnModeChange;
  if Assigned(mHandler) then
  begin
    mHandler(mSource, mMode);
  end;
  Reload;
end;

procedure TAtlasNotificationsWindow.CloseAndRun(const AProc: TProc);
begin
  if Closing then
  begin
    Exit;
  end;
  Dismiss;
  // Erst nach dem Schließen ausführen: Die Aktion springt in den Editor oder öffnet ein Fenster.
  if Assigned(AProc) then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.Notifications,
      procedure
      begin
        AProc();
      end);
  end;
end;

procedure TAtlasNotificationsWindow.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  if (FRows.HotRow >= 0) or (FRows.HotLink >= 0) then
  begin
    FRows.HotRow := -1;
    FRows.HotLink := -1;
    Invalidate;
  end;
end;

procedure TAtlasNotificationsWindow.Reload;
var
  mSelectedId: Integer;
  mItems: TArray<IAtlasNotification>;
  mHistory: IAtlasNotificationHistory;
begin
  mSelectedId := FRows.SelectedId;
  mItems := nil;
  if FCenter <> nil then
  begin
    mItems := FCenter.Items(FFilter.Source);
  end;
  FFilter.KeepText := '';
  if Supports(FCenter, IAtlasNotificationHistory, mHistory) then
  begin
    FFilter.KeepText := TAtlasNotificationTexts.KeepText(mHistory.DaysOf(FFilter.Source));
  end;
  FRows.Load(mItems, FParts.ReadFilter);
  FRows.SelectId(mSelectedId);
  FRows.HotRow := -1;
  FRows.HotLink := -1;
  FillFilter;
  Layout;
  if Visible then
  begin
    SetBounds(FState.Anchor.X, FState.Anchor.Y - Height, Width, Height);
  end;
  Invalidate;
end;

procedure TAtlasNotificationsWindow.ShowAbove(const AAnchor: TPoint);
var
  mArea: TRect;
  mLeft, mTop: Integer;
begin
  Layout;
  mArea := Screen.MonitorFromPoint(AAnchor).WorkareaRect;
  mLeft := EnsureRange(AAnchor.X, mArea.Left, Max(mArea.Left, mArea.Right - Width));
  mTop := Max(mArea.Top, AAnchor.Y - Height);
  FState.Anchor := Point(mLeft, mTop + Height);
  SetBounds(mLeft, mTop, Width, Height);
  Show;
  // Die Liste hat die Tastatur (Pfeile, Eingabe); Tab führt zu Filter und Knöpfen.
  ActiveControl := nil;
  SetFocus;
end;

procedure TAtlasNotificationsWindow.ClickRow(ARow: Integer);
begin
  if not FRows.Valid(ARow) or (FCenter = nil) then
  begin
    Exit;
  end;
  FRows.Selected := ARow;
  if not FRows.Items[ARow].Read then
  begin
    FCenter.MarkRead(FRows.Items[ARow].Id);
  end;
  Reload;
  // Im Filter „Ungelesen“ ist der Eintrag jetzt weg: Der nächste rückt nach, so geht Entf die Liste durch.
  if FRows.Selected < 0 then
  begin
    FRows.Selected := Min(ARow, High(FRows.Items));
  end;
end;

procedure TAtlasNotificationsWindow.ClickAction(ARow, AAction: Integer);
var
  mCenter: IAtlasNotificationCenter;
  mId, mCount: Integer;
begin
  if not FRows.Valid(ARow) or (FCenter = nil) then
  begin
    Exit;
  end;
  mCount := Length(FRows.Items[ARow].Actions);
  if (AAction = mCount) and not FRows.Items[ARow].Read then
  begin
    ClickRow(ARow);
    Exit;
  end;
  if (AAction < 0) or (AAction >= mCount) then
  begin
    Exit;
  end;
  mCenter := FCenter;
  mId := FRows.Items[ARow].Id;
  CloseAndRun(
    procedure
    begin
      mCenter.RunAction(mId, AAction);
    end);
end;

function TAtlasNotificationsWindow.BuildMenu(ARow: Integer): TPopupMenu;
var
  mItem: TMenuItem;
  mMode: TAtlasNotificationMode;
  mCurrent: TAtlasNotificationMode;
  mSource: string;
const
  cModeTexts: array[TAtlasNotificationMode] of TAtlasTextId = (TAtlasTextId.NotificationsModeShow,
    TAtlasTextId.NotificationsModeCollect, TAtlasTextId.NotificationsModeOff);
begin
  Result := FParts.Menu;
  FParts.Menu.Items.Clear;
  FState.MenuRow := -1;
  if not FRows.Valid(ARow) or (FCenter = nil) then
  begin
    Exit;
  end;
  FState.MenuRow := ARow;
  mSource := FRows.Items[ARow].Source;
  mItem := TMenuItem.Create(FParts.Menu);
  mItem.Caption := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsMarkRead);
  mItem.Tag := cMarkReadTag;
  mItem.Enabled := not FRows.Items[ARow].Read;
  mItem.OnClick := MenuClick;
  FParts.Menu.Items.Add(mItem);
  FParts.Menu.Items.Add(NewLine);
  mItem := TMenuItem.Create(FParts.Menu);
  mItem.Caption := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsModeMenu,
    [TAtlasNotificationTexts.SourceCaption(mSource)]);
  mItem.Enabled := False;
  FParts.Menu.Items.Add(mItem);
  mCurrent := FCenter.ModeOf(mSource);
  for mMode := Low(TAtlasNotificationMode) to High(TAtlasNotificationMode) do
  begin
    mItem := TMenuItem.Create(FParts.Menu);
    mItem.Caption := TAtlasStrings.Text(cModeTexts[mMode]);
    mItem.Tag := cModeTag + Ord(mMode);
    mItem.RadioItem := True;
    mItem.GroupIndex := 1;
    mItem.Checked := mMode = mCurrent;
    mItem.OnClick := MenuClick;
    FParts.Menu.Items.Add(mItem);
  end;
end;

procedure TAtlasNotificationsWindow.SetFilter(const ASource: string);
begin
  FFilter.Source := Trim(ASource);
  FRows.Scroll := 0;
  Reload;
end;

end.

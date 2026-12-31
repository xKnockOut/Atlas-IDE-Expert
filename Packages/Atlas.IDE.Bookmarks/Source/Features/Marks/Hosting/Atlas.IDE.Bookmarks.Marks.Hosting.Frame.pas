/// <summary>Inhalt des Seitenfensters „Lesezeichen“, reine VCL: Filter, „nur diese Datei“, Liste und
/// Speicherort.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Lesezeichen“ (#622), reine VCL: oben ein
/// Filterfeld (jedes Wort muss in Name, Datei, Methode oder Zeilenvorschau
/// vorkommen, OnFilter) und der Schalter „nur diese Datei“
/// (#1104), darunter die Liste mit den Spalten Nr., Name, Datei (mit Zeile),
/// Methode und Zeilenvorschau in der Reihenfolge der Lesezeichen. „Nr.“ zeigt
/// den Marker der schnellen Lesezeichen (#1104): die Ziffer, bei
/// unnummerierten einen Punkt. Schnelle ohne Namen zeigen die Methode grau als
/// Namen; nicht gefundene stehen grau mit „nicht gefunden“ vor der Vorschau.
/// Die Spalte „Datei“ nennt bei gleichnamigen Dateien den unterscheidenden
/// Ordner (#3337). Unten der Ort des gewählten Lesezeichens mit gekürztem Pfad,
/// bei „nicht gefunden“ mit dem Grund (auch als Tooltip der Zeile), und der
/// Speicherort (lokal bzw. für das Team).
/// Bedienung: Klick, Doppelklick oder Enter springt hin (OnOpen), F2 benennt
/// um (OnRename), Entf löscht (OnDelete), Ziehen mit der Maus oder
/// Strg+↑/↓ sortiert um (OnMove: Kennung vor eine andere stellen, '' = ans
/// Ende), Strg+Umschalt+1…9 vergibt die Nummer (OnNumber; dieselbe Nummer
/// nochmals nimmt sie weg). Im Filterfeld führt ↓ in die Liste, Enter springt zum ersten
/// Treffer. Kontextmenü: Springen, Umbenennen, Löschen.
/// Gruppen (#2557): Gibt es Lesezeichen einer Gruppe, zeigt die Liste Gruppen mit
/// Kopf „Name · 3 von 12 erledigt“ (die übrigen unter „Lesezeichen“); „Nr.“
/// zeigt bei ihnen den Haken (☑/☐). Leertaste, ein Klick in „Nr.“ oder
/// „Erledigt“ im Kontextmenü hakt ab (OnGroups.OnDone); dazu „Nächstes offenes der
/// Gruppe“ (OnNextOpen), „Erledigte entfernen“ (OnRemoveDone) und „Gruppe
/// löschen…“ (OnDeleteGroup). Die IDE-Schicht
/// bettet den Frame in ein andockbares Fenster ein; die Logik hält die
/// Lesezeichen und schickt nach jeder Änderung ihre Ansichten (SetBookmarks). Die DFM ist leer, weil
/// TCustomFrame.Create für abgeleitete Frames eine Ressource verlangt;
/// aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Hosting.GroupView;

const
  /// <summary>Marker unnummerierter schneller Lesezeichen in der Spalte „Nr.“.</summary>
  cAtlasQuickBookmarkDot = '•';

type
  /// <summary>Indizes der Lesezeichen in AMarks, die zum Filtertext APattern passen.</summary>
  TAtlasBookmarkFilter = reference to function(const AMarks: TArray<TAtlasBookmarkView>;
    const APattern: string): TArray<Integer>;

  TAtlasBookmarksFrame = class(TFrame)
  private type
    /// <summary>Steuerelemente des Frames.</summary>
    TParts = record
      Filter: TEdit;
      OnlyFile: TCheckBox;
      List: TListView;
      Empty: TLabel;
      Place: TLabel;
      /// <summary>Ort des gewählten Lesezeichens (#3337).</summary>
      Location: TLabel;
      Menu: TPopupMenu;
      OpenItem: TMenuItem;
      RenameItem: TMenuItem;
      DeleteItem: TMenuItem;
      /// <summary>Einträge der Gruppen (#2557) samt Trennlinie.</summary>
      GroupItems: TArray<TMenuItem>;
      DoneItem: TMenuItem;
    end;

    /// <summary>Rückrufe an die IDE-Schicht.</summary>
    THandlers = record
      OnOpen: TProc<string>;
      OnRename: TProc<string, string>;
      OnDelete: TProc<string>;
      OnMove: TProc<string, string>;
      OnNumber: TProc<string, Integer>;
      OnFilter: TAtlasBookmarkFilter;
      Groups: TAtlasBookmarkGroupHandlers;
    end;

    /// <summary>Zustand von Maus und Namensbearbeitung.</summary>
    TMouse = record
      EditAllowed: Boolean;
      Dropped: Boolean;
      /// <summary>Der letzte Mausklick traf eine Zeile (nicht die freie Fläche).</summary>
      ClickedItem: Boolean;
      /// <summary>Der letzte Mausklick traf den Haken in „Nr.“ (#2557).</summary>
      ClickedCheck: Boolean;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasBookmarksFrame;
    public
      /// <summary>Erzeugt die Ereignisse des Frames AFrame; der Frame ist Besitzer.</summary>
      constructor Create(AFrame: TAtlasBookmarksFrame); reintroduce;
      /// <summary>Filter geändert: füllt die Liste neu und behält die Auswahl.</summary>
      procedure FilterChange(Sender: TObject);
      /// <summary>„nur diese Datei“ umgeschaltet: füllt die Liste neu und behält die Auswahl.</summary>
      procedure OnlyFileClick(Sender: TObject);
      /// <summary>Tasten im Filter: ↓ geht in die Liste, Enter springt zum ersten Lesezeichen der Liste.</summary>
      procedure FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Klick in die Liste: auf den Haken in „Nr.“ schaltet „erledigt“ um; nach Ziehen und Ablegen
      /// nichts.</summary>
      procedure ListClick(Sender: TObject);
      /// <summary>Doppelklick in die Liste: springt zum gewählten Lesezeichen.</summary>
      procedure ListDblClick(Sender: TObject);
      /// <summary>Tasten in der Liste (nicht beim Umbenennen): Enter, F2, Entf, Leertaste, Strg+Umschalt+Zahl und
      /// Strg+↑/↓.</summary>
      procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Merkt beim Drücken der Maustaste, ob eine Zeile und ob der Haken in „Nr.“ getroffen wurde.</summary>
      procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
      /// <summary>Andere Zeile gewählt: Ort in der Statuszeile.</summary>
      procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
      /// <summary>Tooltip einer Zeile: ganzer Ort mit gekürztem Pfad, bei „nicht gefunden“ mit dem Grund.</summary>
      procedure ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
      /// <summary>Umbenennen in der Liste nur, wenn es die Maus bzw. der Befehl erlaubt.</summary>
      procedure ListEditing(Sender: TObject; Item: TListItem; var AllowEdit: Boolean);
      /// <summary>Umbenannt in der Liste: übernimmt den getrimmten Namen über OnRename; leere Namen bleiben beim
      /// alten.</summary>
      procedure ListEdited(Sender: TObject; Item: TListItem; var S: string);
      /// <summary>Ziehen in der Liste: nur innerhalb der Liste und mit Auswahl.</summary>
      procedure ListDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
      /// <summary>Ablegen in der Liste: stellt das gewählte Lesezeichen vor die Zielzeile (bzw. ans Ende) über
      /// OnMove.</summary>
      procedure ListDragDrop(Sender, Source: TObject; X, Y: Integer);
      /// <summary>Zeichnet eine Zeile mit Farben des IDE-Themas; nicht gefundene, erledigte und namenlose
      /// grau.</summary>
      procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
        var DefaultDraw: Boolean);
      /// <summary>Zeichnet eine Spalte mit Farben des IDE-Themas; nicht gefundene und erledigte grau.</summary>
      procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
        State: TCustomDrawState; var DefaultDraw: Boolean);
      /// <summary>Kontextmenü: aktiviert die Einträge passend zur Auswahl und zu ihrer Gruppe.</summary>
      procedure MenuPopup(Sender: TObject);
      /// <summary>Kontextmenü „Öffnen“.</summary>
      procedure OpenClick(Sender: TObject);
      /// <summary>Kontextmenü „Umbenennen“.</summary>
      procedure RenameClick(Sender: TObject);
      /// <summary>Kontextmenü „Löschen“.</summary>
      procedure DeleteClick(Sender: TObject);
      /// <summary>Kontextmenü „Erledigt“: schaltet den Haken des gewählten Lesezeichens um.</summary>
      procedure DoneClick(Sender: TObject);
      /// <summary>Kontextmenü „Nächstes offenes“: ruft OnNextOpen mit der Gruppe der Auswahl.</summary>
      procedure NextOpenClick(Sender: TObject);
      /// <summary>Kontextmenü „Erledigte entfernen“: ruft OnRemoveDone mit der Gruppe der Auswahl.</summary>
      procedure RemoveDoneClick(Sender: TObject);
      /// <summary>Kontextmenü „Gruppe löschen“: ruft OnDeleteGroup mit der Gruppe der Auswahl.</summary>
      procedure DeleteGroupClick(Sender: TObject);
    end;
  private
    FParts: TParts;
    FHandlers: THandlers;
    FMouse: TMouse;
    FCurrentFile: string;
    FBookmarks: TArray<TAtlasBookmarkView>;
    /// <summary>Gezeigte Lesezeichen in der Reihenfolge der Listenzeilen.</summary>
    FShown: TArray<TAtlasBookmarkView>;
    /// <summary>Indizes der Lesezeichen, die zum Filter passen; über OnFilter, sonst alle.</summary>
    function Matches: TArray<Integer>;
    /// <summary>Kennung des Lesezeichens in der Zeile AIndex der Liste; '' ohne.</summary>
    function IdAt(AIndex: Integer): string;
    /// <summary>Ort des Lesezeichens in der Zeile AItem; '' ohne.</summary>
    function LocationOf(AItem: TListItem): string;
    /// <summary>Füllt die Liste nach Filter und „nur diese Datei“; ASelectId wählt ein Lesezeichen.</summary>
    procedure Refill(const ASelectId: string);
    /// <summary>Gruppe des gewählten Lesezeichens; '' ohne.</summary>
    function SelectedGroup: string;
    /// <summary>Spalte „Nr.“ vorn zeigen, sobald die Liste ein Fenster hat.</summary>
    procedure ApplyColumnOrder;
  protected
    procedure CreateWnd; override;
  public const
    /// <summary>Index der Spalte „Nr.“ (hinten angelegt, vorn angezeigt).</summary>
    cNumberColumn = 4;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Datei im oberen Editor für „nur diese Datei“ (#1104).</summary>
    procedure SetCurrentFile(const AFileName: string);
    /// <summary>Strg+Umschalt+ANumber in der Liste: Nummer für das gewählte Lesezeichen.</summary>
    procedure NumberSelected(ANumber: Integer);
    /// <summary>Lesezeichen zeigen (Filter bleibt); APlace ist der Speicherort für die Fußzeile. ASelectId
    /// wählt ein Lesezeichen, sonst bleibt die bisherige Auswahl.</summary>
    procedure SetBookmarks(const AMarks: TArray<TAtlasBookmarkView>; const APlace, ASelectId: string);
    /// <summary>Kennung des gewählten Lesezeichens; '' ohne Auswahl.</summary>
    function SelectedId: string;
    /// <summary>Springt über OnOpen zum gewählten Lesezeichen.</summary>
    procedure OpenSelected;
    /// <summary>F2: Namen in der Liste bearbeiten.</summary>
    procedure BeginRename;
    /// <summary>Löscht das gewählte Lesezeichen über OnDelete.</summary>
    procedure DeleteSelected;
    /// <summary>Haken des gewählten Lesezeichens einer Gruppe umschalten (#2557).</summary>
    procedure ToggleDoneSelected;
    /// <summary>Gewähltes Lesezeichen um eine Zeile nach oben (-1) bzw. unten (+1) in der Anzeige.</summary>
    procedure MoveSelected(ADelta: Integer);
    /// <summary>Ziehen: AId vor ABeforeId stellen ('' = ans Ende).</summary>
    procedure Drop(const AId, ABeforeId: string);
    /// <summary>Text der Spalten einer Zeile: Name (ohne Namen die Methode), Datei mit Zeile, Methode, Vorschau,
    /// Nr. (Ziffer, • bei unnummerierten schnellen, sonst leer).</summary>
    class function Cells(const ABookmark: TAtlasBookmarkView): TArray<string>; static;
    /// <summary>Filterfeld.</summary>
    property Filter: TEdit read FParts.Filter;
    /// <summary>Schalter „nur diese Datei“.</summary>
    property OnlyFileCheck: TCheckBox read FParts.OnlyFile;
    /// <summary>Liste der Lesezeichen.</summary>
    property List: TListView read FParts.List;
    /// <summary>Hinweis bei leerer Liste.</summary>
    property EmptyLabel: TLabel read FParts.Empty;
    /// <summary>Fußzeile mit dem Speicherort.</summary>
    property PlaceLabel: TLabel read FParts.Place;
    /// <summary>Statuszeile mit dem Ort des gewählten Lesezeichens (#3337).</summary>
    property LocationLabel: TLabel read FParts.Location;
    /// <summary>Kontextmenü der Liste.</summary>
    property Menu: TPopupMenu read FParts.Menu;
    /// <summary>Gezeigte Lesezeichen in der Reihenfolge der Liste.</summary>
    property Shown: TArray<TAtlasBookmarkView> read FShown;
    /// <summary>Lesezeichen öffnen (Kennung).</summary>
    property OnOpen: TProc<string> read FHandlers.OnOpen write FHandlers.OnOpen;
    /// <summary>Kennung und neuer Name (ohne Leerraum am Rand, nie leer).</summary>
    property OnRename: TProc<string, string> read FHandlers.OnRename write FHandlers.OnRename;
    /// <summary>Lesezeichen löschen (Kennung).</summary>
    property OnDelete: TProc<string> read FHandlers.OnDelete write FHandlers.OnDelete;
    /// <summary>Kennung und Kennung, vor die es soll ('' = ans Ende).</summary>
    property OnMove: TProc<string, string> read FHandlers.OnMove write FHandlers.OnMove;
    /// <summary>Kennung und Nummer 1–9 (#1104).</summary>
    property OnNumber: TProc<string, Integer> read FHandlers.OnNumber write FHandlers.OnNumber;
    /// <summary>Filter über Name, Datei, Methode und Vorschau; ohne Filter zeigt die Liste alles.</summary>
    property OnFilter: TAtlasBookmarkFilter read FHandlers.OnFilter write FHandlers.OnFilter;
    /// <summary>Rückrufe der Gruppen (#2557).</summary>
    property OnGroups: TAtlasBookmarkGroupHandlers read FHandlers.Groups write FHandlers.Groups;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.StatusLine,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Themes,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.IDE.Bookmarks.Marks.Hosting.TipTexts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Theme.Service;

const
  // Spaltenbreiten bei 96 dpi.
  cNameWidth = 160;
  cFileWidth = 120;
  cMethodWidth = 140;
  cLineWidth = 240;
  cNumberWidth = 36;

{$R *.dfm}

function AddColumn(AList: TListView; const ACaption: string; AWidth, APPI: Integer): TListColumn;
begin
  Result := AList.Columns.Add;
  Result.Caption := ACaption;
  Result.Width := MulDiv(AWidth, APPI, 96);
end;

function BuildFilter(AFrame: TAtlasBookmarksFrame; AEvents: TAtlasBookmarksFrame.TEvents): TEdit;
var
  mBar: TAtlasFilterBar;
begin
  mBar := TAtlasFilterBar.Create(AFrame);
  mBar.Parent := AFrame;
  mBar.Align := alTop;
  mBar.FitToEdit;
  mBar.Delay := 0;
  mBar.OnFilter := AEvents.FilterChange;
  // Pfeil runter in die Liste und Enter zum ersten Treffer bleiben beim Fenster.
  mBar.OnEditKeyDown := AEvents.FilterKeyDown;
  Result := mBar.Edit;
  Result.TextHint := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksFilterHint);
end;

function BuildOnlyFile(AFrame: TAtlasBookmarksFrame; AEvents: TAtlasBookmarksFrame.TEvents;
  AFilter: TEdit): TCheckBox;
begin
  Result := TCheckBox.Create(AFrame);
  Result.Parent := AFrame;
  Result.Align := alTop;
  Result.AlignWithMargins := True;
  Result.Top := AFilter.Parent.Top + AFilter.Parent.Height;
  Result.Caption := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksOnlyFile);
  Result.OnClick := AEvents.OnlyFileClick;
end;

/// <summary>Statuszeile unter der Liste; ATop ordnet mehrere, die größte steht ganz unten.</summary>
function BuildStatusLine(AFrame: TAtlasBookmarksFrame; ATop: Integer): TLabel;
begin
  Result := TAtlasStatusLabel.Create(AFrame);
  Result.Top := ATop;
  Result.Parent := AFrame;
end;

procedure BuildMenu(AFrame: TAtlasBookmarksFrame; AEvents: TAtlasBookmarksFrame.TEvents;
  var AParts: TAtlasBookmarksFrame.TParts);
begin
  AParts.Menu := TPopupMenu.Create(AFrame);
  AParts.Menu.OnPopup := AEvents.MenuPopup;
  AParts.OpenItem := TAtlasMenus.Add(AParts.Menu, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksMenuGoTo),
    AEvents.OpenClick);
  AParts.OpenItem.Default := True;
  AParts.RenameItem := TAtlasMenus.Add(AParts.Menu, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksRename),
    AEvents.RenameClick);
  AParts.DeleteItem := TAtlasMenus.Add(AParts.Menu, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksDelete),
    AEvents.DeleteClick);
  // Gruppen (#2557): nur bei Lesezeichen einer Gruppe sichtbar.
  AParts.GroupItems := [TAtlasMenus.Add(AParts.Menu, '-', TNotifyEvent(nil))];
  AParts.DoneItem := TAtlasMenus.Add(AParts.Menu,
    TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarkGroupsMenuDone), AEvents.DoneClick);
  AParts.GroupItems := AParts.GroupItems + [AParts.DoneItem,
    TAtlasMenus.Add(AParts.Menu, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarkGroupsMenuNextOpen),
      AEvents.NextOpenClick),
    TAtlasMenus.Add(AParts.Menu, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarkGroupsMenuRemoveDone),
      AEvents.RemoveDoneClick),
    TAtlasMenus.Add(AParts.Menu, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarkGroupsMenuDelete),
      AEvents.DeleteGroupClick)];
end;

procedure AddColumns(AList: TListView; APPI: Integer);
begin
  AddColumn(AList, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksColumnName), cNameWidth, APPI);
  AddColumn(AList, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksColumnFile), cFileWidth, APPI);
  AddColumn(AList, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksColumnMethod), cMethodWidth, APPI);
  AddColumn(AList, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksColumnLine), cLineWidth, APPI);
  // „Nr.“ hinten angelegt, damit der Name die bearbeitbare erste Spalte bleibt; CreateWnd zeigt sie vorn.
  AddColumn(AList, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksColumnNumber), cNumberWidth,
    APPI).Alignment := taCenter;
end;

function BuildList(AFrame: TAtlasBookmarksFrame; AEvents: TAtlasBookmarksFrame.TEvents;
  AMenu: TPopupMenu): TListView;
begin
  Result := TAtlasListView.Create(AFrame);
  Result.Parent := AFrame;
  Result.Align := alClient;
  Result.AlignWithMargins := True;
  Result.ViewStyle := vsReport;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.ReadOnly := False;
  Result.MultiSelect := False;
  Result.ColumnClick := False;
  Result.DragMode := dmAutomatic;
  Result.PopupMenu := AMenu;
  Result.ShowHint := True;
  AddColumns(Result, AFrame.CurrentPPI);
  Result.OnClick := AEvents.ListClick;
  Result.OnDblClick := AEvents.ListDblClick;
  Result.OnKeyDown := AEvents.ListKeyDown;
  Result.OnMouseDown := AEvents.ListMouseDown;
  Result.OnSelectItem := AEvents.ListSelectItem;
  Result.OnInfoTip := AEvents.ListInfoTip;
  Result.OnEditing := AEvents.ListEditing;
  Result.OnEdited := AEvents.ListEdited;
  Result.OnDragOver := AEvents.ListDragOver;
  Result.OnDragDrop := AEvents.ListDragDrop;
  Result.OnCustomDrawItem := AEvents.ListCustomDrawItem;
  Result.OnCustomDrawSubItem := AEvents.ListCustomDrawSubItem;
end;

function BuildEmpty(AFrame: TAtlasBookmarksFrame): TLabel;
begin
  // Ohne Lesezeichen: Hinweis statt leerer Liste.
  Result := TAtlasWrapLabel.Create(AFrame);
  Result.Parent := AFrame;
  Result.Align := alClient;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(Result, clGrayText);
  Result.Caption := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksEmpty);
  Result.Visible := False;
end;

{ TAtlasBookmarksFrame.TEvents }

constructor TAtlasBookmarksFrame.TEvents.Create(AFrame: TAtlasBookmarksFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasBookmarksFrame.TEvents.FilterChange(Sender: TObject);
begin
  FFrame.Refill(FFrame.SelectedId);
end;

procedure TAtlasBookmarksFrame.TEvents.OnlyFileClick(Sender: TObject);
begin
  FFrame.Refill(FFrame.SelectedId);
end;

procedure TAtlasBookmarksFrame.TEvents.FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mList: TListView;
begin
  mList := FFrame.FParts.List;
  case Key of
    VK_DOWN:
      if mList.Visible and (mList.Items.Count > 0) then
      begin
        Key := 0;
        if mList.CanFocus and mList.Showing then
        begin
          mList.SetFocus;
        end;
      end;
    VK_RETURN:
      begin
        Key := 0;
        if mList.Items.Count > 0 then
        begin
          mList.Items[0].Selected := True;
          FFrame.OpenSelected;
        end;
      end;
  end;
end;

procedure TAtlasBookmarksFrame.TEvents.ListClick(Sender: TObject);
begin
  // Nach dem Ziehen und auf der freien Fläche kein Sprung.
  if FFrame.FMouse.Dropped or not FFrame.FMouse.ClickedItem then
  begin
    FFrame.FMouse.Dropped := False;
    Exit;
  end;
  // Klick auf den Haken (#2557) hakt ab, statt zu springen.
  if FFrame.FMouse.ClickedCheck then
  begin
    FFrame.ToggleDoneSelected;
    Exit;
  end;
  FFrame.OpenSelected;
end;

procedure TAtlasBookmarksFrame.TEvents.ListDblClick(Sender: TObject);
begin
  FFrame.OpenSelected;
end;

procedure TAtlasBookmarksFrame.TEvents.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // Während der Namensbearbeitung gehören die Tasten dem Eingabefeld.
  if FFrame.FParts.List.IsEditing then
  begin
    Exit;
  end;
  case Key of
    VK_RETURN:
      begin
        Key := 0;
        FFrame.OpenSelected;
      end;
    VK_F2:
      begin
        Key := 0;
        FFrame.BeginRename;
      end;
    VK_DELETE:
      begin
        Key := 0;
        FFrame.DeleteSelected;
      end;
    VK_SPACE:
      // Leertaste hakt Lesezeichen einer Gruppe ab (#2557).
      if FFrame.SelectedGroup <> '' then
      begin
        Key := 0;
        FFrame.ToggleDoneSelected;
      end;
    Ord('1')..Ord('9'):
      // Strg+Umschalt+Zahl vergibt die Nummer (#1104).
      if (ssCtrl in Shift) and (ssShift in Shift) and not (ssAlt in Shift) then
      begin
        FFrame.NumberSelected(Key - Ord('0'));
        Key := 0;
      end;
    VK_UP, VK_DOWN:
      if ssCtrl in Shift then
      begin
        if Key = VK_UP then
        begin
          FFrame.MoveSelected(-1);
        end
        else
        begin
          FFrame.MoveSelected(1);
        end;
        Key := 0;
      end;
  end;
end;

procedure TAtlasBookmarksFrame.TEvents.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  FFrame.FMouse.Dropped := False;
  FFrame.FMouse.ClickedItem := FFrame.FParts.List.GetItemAt(X, Y) <> nil;
  FFrame.FMouse.ClickedCheck := FFrame.FMouse.ClickedItem and
    TAtlasBookmarkGroupView.HitsColumn(FFrame.FParts.List, X, Y, TAtlasBookmarksFrame.cNumberColumn);
end;

procedure TAtlasBookmarksFrame.TEvents.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  FFrame.FParts.Location.Caption := FFrame.LocationOf(FFrame.FParts.List.Selected);
end;

procedure TAtlasBookmarksFrame.TEvents.ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  InfoTip := FFrame.LocationOf(Item);
end;

procedure TAtlasBookmarksFrame.TEvents.ListEditing(Sender: TObject; Item: TListItem; var AllowEdit: Boolean);
begin
  // Nur über F2 bzw. „Umbenennen“, nicht durch einen zweiten Klick (der springt).
  AllowEdit := FFrame.FMouse.EditAllowed;
end;

procedure TAtlasBookmarksFrame.TEvents.ListEdited(Sender: TObject; Item: TListItem; var S: string);
var
  mId, mName: string;
begin
  mId := FFrame.IdAt(Item.Index);
  mName := Trim(S);
  // Leer bleibt beim alten Namen.
  if (mId = '') or (mName = '') then
  begin
    S := Item.Caption;
    Exit;
  end;
  S := mName;
  if Assigned(FFrame.FHandlers.OnRename) then
  begin
    FFrame.FHandlers.OnRename(mId, mName);
  end;
end;

procedure TAtlasBookmarksFrame.TEvents.ListDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState;
  var Accept: Boolean);
begin
  Accept := (Source = FFrame.FParts.List) and (FFrame.FParts.List.Selected <> nil);
end;

procedure TAtlasBookmarksFrame.TEvents.ListDragDrop(Sender, Source: TObject; X, Y: Integer);
var
  mList: TListView;
  mTarget: TListItem;
  mBefore: string;
begin
  mList := FFrame.FParts.List;
  if (Source <> mList) or (mList.Selected = nil) then
  begin
    Exit;
  end;
  FFrame.FMouse.Dropped := True;
  mTarget := mList.GetItemAt(X, Y);
  mBefore := '';
  if mTarget <> nil then
  begin
    // Nach unten gezogen: hinter das Ziel, nach oben: davor.
    if mTarget.Index > mList.Selected.Index then
    begin
      mBefore := FFrame.IdAt(mTarget.Index + 1);
    end
    else
    begin
      mBefore := FFrame.IdAt(mTarget.Index);
    end;
  end;
  FFrame.Drop(FFrame.SelectedId, mBefore);
end;

procedure TAtlasBookmarksFrame.TEvents.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mShown: TArray<TAtlasBookmarkView>;
begin
  DefaultDraw := True;
  mShown := FFrame.FShown;
  // Nicht gefunden: ganze Zeile grau; ohne Namen ist der abgeleitete Name grau (#1104).
  TAtlasUiTheme.RowColors(Sender.Canvas, FFrame.FParts.List, (Item <> nil) and Item.Selected,
    (Item <> nil) and (Item.Index <= High(mShown)) and (mShown[Item.Index].Lost or mShown[Item.Index].Done or
    ((Trim(mShown[Item.Index].Name) = '') and (mShown[Item.Index].Group = ''))));
end;

procedure TAtlasBookmarksFrame.TEvents.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mShown: TArray<TAtlasBookmarkView>;
begin
  DefaultDraw := True;
  mShown := FFrame.FShown;
  TAtlasUiTheme.RowColors(Sender.Canvas, FFrame.FParts.List, (Item <> nil) and Item.Selected,
    (Item <> nil) and (Item.Index <= High(mShown)) and (mShown[Item.Index].Lost or mShown[Item.Index].Done));
end;

procedure TAtlasBookmarksFrame.TEvents.MenuPopup(Sender: TObject);
var
  mHas, mGrouped: Boolean;
  mItem: TMenuItem;
begin
  mHas := FFrame.SelectedId <> '';
  FFrame.FParts.OpenItem.Enabled := mHas;
  FFrame.FParts.RenameItem.Enabled := mHas;
  FFrame.FParts.DeleteItem.Enabled := mHas;
  mGrouped := FFrame.SelectedGroup <> '';
  for mItem in FFrame.FParts.GroupItems do
  begin
    mItem.Visible := mGrouped;
  end;
  FFrame.FParts.DoneItem.Checked := mGrouped and
    TAtlasBookmarkGroupView.DoneOf(FFrame.FShown, FFrame.SelectedId);
end;

procedure TAtlasBookmarksFrame.TEvents.OpenClick(Sender: TObject);
begin
  FFrame.OpenSelected;
end;

procedure TAtlasBookmarksFrame.TEvents.RenameClick(Sender: TObject);
begin
  FFrame.BeginRename;
end;

procedure TAtlasBookmarksFrame.TEvents.DeleteClick(Sender: TObject);
begin
  FFrame.DeleteSelected;
end;

procedure TAtlasBookmarksFrame.TEvents.DoneClick(Sender: TObject);
begin
  FFrame.ToggleDoneSelected;
end;

procedure TAtlasBookmarksFrame.TEvents.NextOpenClick(Sender: TObject);
var
  mGroup: string;
begin
  mGroup := FFrame.SelectedGroup;
  if (mGroup <> '') and Assigned(FFrame.FHandlers.Groups.OnNextOpen) then
  begin
    FFrame.FHandlers.Groups.OnNextOpen(mGroup);
  end;
end;

procedure TAtlasBookmarksFrame.TEvents.RemoveDoneClick(Sender: TObject);
var
  mGroup: string;
begin
  mGroup := FFrame.SelectedGroup;
  if (mGroup <> '') and Assigned(FFrame.FHandlers.Groups.OnRemoveDone) then
  begin
    FFrame.FHandlers.Groups.OnRemoveDone(mGroup);
  end;
end;

procedure TAtlasBookmarksFrame.TEvents.DeleteGroupClick(Sender: TObject);
var
  mGroup: string;
begin
  mGroup := FFrame.SelectedGroup;
  if (mGroup <> '') and Assigned(FFrame.FHandlers.Groups.OnDeleteGroup) then
  begin
    FFrame.FHandlers.Groups.OnDeleteGroup(mGroup);
  end;
end;

{ TAtlasBookmarksFrame }

constructor TAtlasBookmarksFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FBookmarks := nil;
  mEvents := TEvents.Create(Self);
  FParts.Filter := BuildFilter(Self, mEvents);
  FParts.OnlyFile := BuildOnlyFile(Self, mEvents, FParts.Filter);
  FParts.Location := BuildStatusLine(Self, 0);
  FParts.Place := BuildStatusLine(Self, FParts.Location.Height);
  BuildMenu(Self, mEvents, FParts);
  FParts.List := BuildList(Self, mEvents, FParts.Menu);
  FParts.Empty := BuildEmpty(Self);
  Refill('');
end;

procedure TAtlasBookmarksFrame.CreateWnd;
begin
  inherited CreateWnd;
  ApplyColumnOrder;
end;

function TAtlasBookmarksFrame.IdAt(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(FShown)) then
  begin
    Result := FShown[AIndex].Id;
  end;
end;

function TAtlasBookmarksFrame.LocationOf(AItem: TListItem): string;
begin
  Result := '';
  if (AItem <> nil) and (AItem.Index >= 0) and (AItem.Index <= High(FShown)) then
  begin
    Result := TAtlasMarksTipTexts.Place(FShown[AItem.Index]);
  end;
end;

function TAtlasBookmarksFrame.Matches: TArray<Integer>;
var
  mIndex: Integer;
begin
  if Assigned(FHandlers.OnFilter) then
  begin
    Result := FHandlers.OnFilter(FBookmarks, FParts.Filter.Text);
    Exit;
  end;
  Result := nil;
  SetLength(Result, Length(FBookmarks));
  for mIndex := 0 to High(FBookmarks) do
  begin
    Result[mIndex] := mIndex;
  end;
end;

procedure TAtlasBookmarksFrame.Refill(const ASelectId: string);
var
  mIndex: Integer;
  mItem: TListItem;
  mTexts: TArray<string>;
  mPart: Integer;
  mList: TListView;
begin
  mList := FParts.List;
  FShown := nil;
  for mIndex in Matches do
  begin
    // „nur diese Datei“ (#1104): ohne bekannte Datei alle.
    if not FParts.OnlyFile.Checked or (FCurrentFile = '') or
      (SummaryNormalizedPath(FBookmarks[mIndex].FileName) = SummaryNormalizedPath(FCurrentFile)) then
    begin
      FShown := FShown + [FBookmarks[mIndex]];
    end;
  end;
  mList.Items.BeginUpdate;
  try
    mList.Items.Clear;
    for mIndex := 0 to High(FShown) do
    begin
      mTexts := Cells(FShown[mIndex]);
      mItem := mList.Items.Add;
      mItem.Caption := mTexts[0];
      for mPart := 1 to High(mTexts) do
      begin
        mItem.SubItems.Add(mTexts[mPart]);
      end;
      if SameText(FShown[mIndex].Id, ASelectId) then
      begin
        mItem.Selected := True;
        mItem.Focused := True;
      end;
    end;
    TAtlasBookmarkGroupView.Apply(FParts.List, FShown,
      TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarkGroupsUngrouped),
      TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarkGroupsHeader));
  finally
    mList.Items.EndUpdate;
  end;
  if (mList.Selected = nil) and (mList.Items.Count > 0) then
  begin
    mList.Items[0].Selected := True;
    mList.Items[0].Focused := True;
  end;
  if mList.Selected <> nil then
  begin
    mList.Selected.MakeVisible(False);
  end;
  // Ohne Fenster meldet die Liste die Auswahl nicht (OnSelectItem).
  FParts.Location.Caption := LocationOf(mList.Selected);
  ApplyColumnOrder;
  // Hinweis nur ohne jedes Lesezeichen; ein Filter ohne Treffer zeigt die leere Liste.
  FParts.Empty.Visible := Length(FBookmarks) = 0;
  mList.Visible := not FParts.Empty.Visible;
end;

function TAtlasBookmarksFrame.SelectedGroup: string;
var
  mIndex: Integer;
begin
  Result := '';
  if FParts.List.Selected = nil then
  begin
    Exit;
  end;
  mIndex := FParts.List.Selected.Index;
  if (mIndex >= 0) and (mIndex <= High(FShown)) then
  begin
    Result := FShown[mIndex].Group;
  end;
end;

procedure TAtlasBookmarksFrame.ToggleDoneSelected;
var
  mId: string;
begin
  mId := SelectedId;
  if (mId = '') or (SelectedGroup = '') or not Assigned(FHandlers.Groups.OnDone) then
  begin
    Exit;
  end;
  FHandlers.Groups.OnDone(mId, not TAtlasBookmarkGroupView.DoneOf(FShown, mId));
end;

procedure TAtlasBookmarksFrame.ApplyColumnOrder;
var
  mOrder: array[0..cNumberColumn] of Integer;
  mIndex: Integer;
begin
  // Ohne Fenster gibt es keine Reihenfolge; Refill versucht es erneut.
  if (FParts.List = nil) or not FParts.List.HandleAllocated then
  begin
    Exit;
  end;
  mOrder[0] := cNumberColumn;
  for mIndex := 1 to cNumberColumn do
  begin
    mOrder[mIndex] := mIndex - 1;
  end;
  ListView_SetColumnOrderArray(FParts.List.Handle, Length(mOrder), @mOrder[0]);
end;

procedure TAtlasBookmarksFrame.SetCurrentFile(const AFileName: string);
begin
  if TPathKeys.Same(FCurrentFile, AFileName) then
  begin
    Exit;
  end;
  FCurrentFile := AFileName;
  if FParts.OnlyFile.Checked then
  begin
    Refill(SelectedId);
  end;
end;

procedure TAtlasBookmarksFrame.NumberSelected(ANumber: Integer);
var
  mId: string;
begin
  mId := SelectedId;
  if (mId <> '') and (ANumber >= 1) and (ANumber <= cMaxBookmarkNumber) and Assigned(FHandlers.OnNumber) then
  begin
    FHandlers.OnNumber(mId, ANumber);
  end;
end;

procedure TAtlasBookmarksFrame.SetBookmarks(const AMarks: TArray<TAtlasBookmarkView>; const APlace,
  ASelectId: string);
var
  mSelect: string;
begin
  mSelect := ASelectId;
  if mSelect = '' then
  begin
    mSelect := SelectedId;
  end;
  FBookmarks := Copy(AMarks);
  FParts.Place.Caption := APlace;
  Refill(mSelect);
end;

function TAtlasBookmarksFrame.SelectedId: string;
begin
  Result := '';
  if FParts.List.Selected <> nil then
  begin
    Result := IdAt(FParts.List.Selected.Index);
  end;
end;

procedure TAtlasBookmarksFrame.OpenSelected;
var
  mId: string;
begin
  mId := SelectedId;
  if (mId <> '') and Assigned(FHandlers.OnOpen) then
  begin
    FHandlers.OnOpen(mId);
  end;
end;

procedure TAtlasBookmarksFrame.BeginRename;
begin
  if FParts.List.Selected = nil then
  begin
    Exit;
  end;
  FMouse.EditAllowed := True;
  try
    FParts.List.Selected.EditCaption;
  finally
    FMouse.EditAllowed := False;
  end;
end;

procedure TAtlasBookmarksFrame.DeleteSelected;
var
  mId: string;
begin
  mId := SelectedId;
  if (mId <> '') and Assigned(FHandlers.OnDelete) then
  begin
    FHandlers.OnDelete(mId);
  end;
end;

procedure TAtlasBookmarksFrame.MoveSelected(ADelta: Integer);
var
  mIndex: Integer;
  mBefore: string;
begin
  if FParts.List.Selected = nil then
  begin
    Exit;
  end;
  mIndex := FParts.List.Selected.Index;
  if ADelta < 0 then
  begin
    if mIndex <= 0 then
    begin
      Exit;
    end;
    mBefore := IdAt(mIndex - 1);
  end
  else
  begin
    if mIndex >= High(FShown) then
    begin
      Exit;
    end;
    // Hinter den nächsten: vor den übernächsten bzw. ans Ende.
    mBefore := IdAt(mIndex + 2);
  end;
  Drop(IdAt(mIndex), mBefore);
end;

procedure TAtlasBookmarksFrame.Drop(const AId, ABeforeId: string);
begin
  if (AId = '') or SameText(AId, ABeforeId) or not Assigned(FHandlers.OnMove) then
  begin
    Exit;
  end;
  FHandlers.OnMove(AId, ABeforeId);
end;

class function TAtlasBookmarksFrame.Cells(const ABookmark: TAtlasBookmarkView): TArray<string>;
var
  mPreview, mNumber: string;
begin
  mPreview := ABookmark.Preview;
  if ABookmark.Lost then
  begin
    mPreview := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksLost) + ' · ' + mPreview;
  end;
  mNumber := '';
  // Gruppen (#2557): der Haken statt der Nummer.
  if ABookmark.Group <> '' then
  begin
    mNumber := TAtlasBookmarkGroupView.CheckText(ABookmark.Done);
  end
  else if ABookmark.Number > 0 then
  begin
    mNumber := IntToStr(ABookmark.Number);
  end
  else if ABookmark.Kind = TAtlasBookmarkKind.Quick then
  begin
    mNumber := cAtlasQuickBookmarkDot;
  end;
  Result := [ABookmark.DisplayName, ABookmark.FileLabel + ':' + IntToStr(ABookmark.Line + 1),
    ABookmark.Method, mPreview, mNumber];
end;

end.

/// <summary>Alle Atlas-Bereiche in einem Frame: Kopf, Bereiche in Spalten, Scrollen und frei anordnen.</summary>
/// <remarks>
/// Alle Atlas-Bereiche in einem Frame (#753): oben der Kopf (abschaltbar),
/// darunter die Bereiche in Spalten nach TAtlasWelcomeLayout.Cells. Im
/// Atlas-Layout steht dieser Frame als ein Bereich „Atlas“ oben auf der
/// Willkommensseite, im Fenster „Atlas-Start“ mit derselben Anordnung, die
/// bei schmalem Fenster Spalten untereinander faltet (AutoFold). Der Inhalt
/// scrollt, wenn er höher ist als der Platz. Rebuild legt die Bereichs-Frames
/// über TAtlasWelcomeViews an und behält vorhandene, solange ihr Bereich
/// sichtbar bleibt.
/// Frei anordnen (#767), mit Source und welcomePage.customLayout:
/// - Leiste unter dem Kopf: Stift „Seite anpassen“/„Fertig“ und
///   Layout-Umschalter; im Bearbeitungsmodus dazu Spalten, „Bereich
///   hinzufügen“ und „Zurücksetzen“.
/// - Im Bearbeitungsmodus je Bereich Griff (Ziehen, Strg+Pfeiltasten), Breite
///   und Auge; eine Einfügelinie zeigt das Ziel (ohne Ziehen: Ende der Spalte
///   mit dem meisten Platz, ein Klick auf freie Fläche setzt sie); unten die
///   Leiste „Ausgeblendet“ zum Einblenden per Klick oder Ziehen.
/// - Rechtsklick auf einen Bereich: „Ausblenden“ (wie #628, mit
///   „Rückgängig“), „Einstellungen dazu …“ und „Seite anpassen“.
/// Zweispaltige Bereiche und die Reihenfolge rechnet TAtlasWelcomeFlow.
/// Scrollen (#1440): Die VCL-Scrollbox scrollt nicht selbst mit dem Mausrad,
/// und WM_MOUSEWHEEL landet beim Fenster unter dem Zeiger bzw. beim
/// fokussierten Steuerelement des Formulars (in der IDE oft der Editor). Die
/// Tafel nimmt das Rad deshalb an einer Stelle für alle Bereiche ab
/// (Application.OnMessage, solange der Zeiger über ihr steht): Die innerste
/// Fläche, die in die Richtung noch scrollen kann (z. B. „Neu in Atlas“),
/// bekommt es zuerst, danach die Seite. Bild auf/ab und Pos1/Ende scrollen die
/// Seite, solange kein Eingabefeld und keine Liste den Fokus hat; ein Klick auf
/// freie Fläche gibt ihr den Fokus. Beim Ziehen eines Bereichs scrollt sie am
/// oberen und unteren Rand von selbst. Die Schritte rechnen
/// die Regeln (IAtlasWelcomeScrollRules).
/// Teile (#3096): Scroller (Board.Scroller), Menüs (Board.Menus), „Seite
/// anpassen“ (Board.Arranger); den gemeinsamen Stand hält Board.Shared.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Board;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.Board.Shared,
  Atlas.IDE.Welcome.Page.Hosting.Board.Scroller,
  Atlas.IDE.Welcome.Page.Hosting.Board.Menus,
  Atlas.IDE.Welcome.Page.Hosting.Board.Arranger,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type
  /// <summary>Tafel: Kopf, Scrollbox und Bereichs-Frames; verteilt die Bereiche und gibt Aufrufe zwischen
  /// Scroller, Menüs und Arranger weiter.</summary>
  TAtlasWelcomeBoardFrame = class(TAtlasWelcomeBoardBase)
  private
    FAutoFold: Boolean;
    FFactories: IAtlasWelcomeViews;
    FScroller: TAtlasWelcomeBoardScroller;
    FMenus: TAtlasWelcomeBoardMenus;
    FArranger: TAtlasWelcomeBoardArranger;
    /// <summary>Ereignis, nach dem die Bereiche neu verteilt werden.</summary>
    procedure PlaceEvent(Sender: TObject);
    /// <summary>Klick auf die freie Fläche: Fokus auf die Seite, im Bearbeitungsmodus die Einfügelinie
    /// setzen.</summary>
    procedure ScrollMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Verteilt die Bereiche auf Spalten und Zeilen und passt die Leisten an.</summary>
    procedure Place;
    /// <summary>Neuer Frame für den Bereich AId; nil ohne Fabrik.</summary>
    function NewView(const AId: string): TAtlasWelcomeSectionFrame;
    /// <summary>Liest Bearbeitungsmodus, Layouts und Katalog aus der Quelle.</summary>
    procedure ReadSource;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Regeln für Tafel, Kopf und Suchfeld; einmal nach dem Anlegen, vor Rebuild. Die IDE legt die Tafel
    /// des Dockfensters selbst an, deshalb nicht im Konstruktor.</summary>
    procedure UseRules(const ARules: TAtlasWelcomeRuleSet);
    /// <summary>Bereiche neu verteilen: ASections (sichtbare, mit Titel) nach ALayout in AColumns Spalten
    /// (mit AutoFold höchstens so viele, wie nebeneinander passen).</summary>
    procedure Rebuild(const ASections: TArray<TAtlasWelcomeSection>; const ALayout: TAtlasWelcomeLayout;
      AColumns: Integer);
    /// <summary>Inhalt eines Bereichs nachführen; '' = alle.</summary>
    procedure UpdateSection(const AId: string);
    procedure UpdateContent; override;
    procedure Rearranged(const ALayout: TAtlasWelcomeLayout); override;
    procedure TakeInsertTarget(out AColumn: Integer; out ABefore: string); override;
    function DraggedId: string; override;
    procedure DragMove(const AScreen: TPoint); override;
    procedure EdgeScroll(const AScreen: TPoint); override;
    procedure StopEdgeScroll; override;
    procedure AttachSectionMenu(AFrame: TAtlasWelcomeSectionFrame; AOn: Boolean); override;
    procedure PopupBarMenu(ALayoutMenu: Boolean; const AWhere: TPoint); override;
    /// <summary>Fenster „Atlas-Start“: Spalten falten, wenn sie schmaler als FoldWidth würden.</summary>
    property AutoFold: Boolean read FAutoFold write FAutoFold;
    /// <summary>Verzeichnis, aus dem Rebuild die Frames neuer Bereiche holt; vor Rebuild setzen. nil = keine.</summary>
    property Factories: IAtlasWelcomeViews read FFactories write FFactories;
    /// <summary>Mausrad, Tasten und Scrollen am Rand (#1440).</summary>
    property Scroller: TAtlasWelcomeBoardScroller read FScroller;
    /// <summary>Kontextmenü der Bereiche und Menüs der Leiste.</summary>
    property Menus: TAtlasWelcomeBoardMenus read FMenus;
    /// <summary>Leisten, Einfügelinie und Ziehen von „Seite anpassen“.</summary>
    property Arranger: TAtlasWelcomeBoardArranger read FArranger;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.IDE.Welcome.Page.Hosting.Flow,
  Atlas.IDE.Welcome.Page.Hosting.Header,
  Atlas.IDE.Welcome.Page.Contract.Sources;

procedure TAtlasWelcomeBoardFrame.ReadSource;
var
  mSource: IAtlasWelcomeArrangeSource;
begin
  FState := Default(TAtlasWelcomeBoardSourceState);
  mSource := FSource;
  if mSource = nil then
  begin
    Exit;
  end;
  FState.CanCustomize := mSource.CanCustomize;
  FState.Editing := FState.CanCustomize and mSource.Editing;
  FState.Catalog := mSource.Catalog;
  FState.LayoutNames := mSource.LayoutNames;
  FState.ActiveLayout := mSource.ActiveLayout;
end;

/// <summary>Kennungen je Spalte.</summary>
function ColumnIds(const ACells: TAtlasWelcomeCells): TArray<TArray<string>>;
var
  mColumn: Integer;
  mCell: TAtlasWelcomeCell;
begin
  Result := nil;
  SetLength(Result, Length(ACells));
  for mColumn := 0 to High(ACells) do
  begin
    for mCell in ACells[mColumn] do
    begin
      Result[mColumn] := Result[mColumn] + [mCell.Id];
    end;
  end;
end;

{ TAtlasWelcomeBoardFrame }

procedure TAtlasWelcomeBoardFrame.TakeInsertTarget(out AColumn: Integer; out ABefore: string);
begin
  FArranger.Target(AColumn, ABefore);
  FArranger.SetTarget(-1, '');
end;

function TAtlasWelcomeBoardFrame.DraggedId: string;
begin
  Result := FArranger.DraggedId;
end;

procedure TAtlasWelcomeBoardFrame.DragMove(const AScreen: TPoint);
begin
  FArranger.DragMove(AScreen);
end;

procedure TAtlasWelcomeBoardFrame.EdgeScroll(const AScreen: TPoint);
begin
  FScroller.UpdateEdgeScroll(AScreen);
end;

procedure TAtlasWelcomeBoardFrame.StopEdgeScroll;
begin
  FScroller.EdgeTimer.Enabled := False;
end;

procedure TAtlasWelcomeBoardFrame.AttachSectionMenu(AFrame: TAtlasWelcomeSectionFrame; AOn: Boolean);
begin
  FMenus.AttachTo(AFrame, AOn);
end;

procedure TAtlasWelcomeBoardFrame.PopupBarMenu(ALayoutMenu: Boolean; const AWhere: TPoint);
begin
  if ALayoutMenu then
  begin
    FMenus.BuildLayoutMenu;
  end
  else
  begin
    FMenus.BuildAddMenu;
  end;
  FMenus.BarMenu.Popup(AWhere.X, AWhere.Y);
end;

constructor TAtlasWelcomeBoardFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FViews := TObjectDictionary<string, TAtlasWelcomeSectionFrame>.Create([doOwnsValues]);
  FPlacement.Wanted := 2;
  FHeader := TAtlasWelcomeHeaderFrame.Create(Self);
  FHeader.Parent := Self;
  FHeader.Align := alTop;
  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Self;
  FScroll.Align := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.ParentBackground := True;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.OnResize := PlaceEvent;
  FScroll.OnMouseDown := ScrollMouseDown;
  FArranger := TAtlasWelcomeBoardArranger.Create(Self);
  FMenus := TAtlasWelcomeBoardMenus.Create(Self);
  FScroller := TAtlasWelcomeBoardScroller.Create(Self);
end;

procedure TAtlasWelcomeBoardFrame.UseRules(const ARules: TAtlasWelcomeRuleSet);
begin
  FRules := ARules;
  FLayout := FRules.Board.Atlas;
  FHeader.UseRules(FRules.Header, FRules.Search);
end;

destructor TAtlasWelcomeBoardFrame.Destroy;
begin
  // Zuerst: Nach dem Abbau der Bereiche darf keine Nachricht mehr hier ankommen.
  if FScroller <> nil then
  begin
    FScroller.Stop;
  end;
  // Die Bereichs-Frames gehören dem Wörterbuch, nicht dem Frame.
  FreeAndNil(FViews);
  FSource := nil;
  inherited;
end;

procedure TAtlasWelcomeBoardFrame.UpdateContent;
begin
  UpdateSection('');
  inherited;
end;

procedure TAtlasWelcomeBoardFrame.PlaceEvent(Sender: TObject);
begin
  Place;
end;

procedure TAtlasWelcomeBoardFrame.ScrollMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  // Fokus auf die Seite, damit Bild auf/ab und Pos1/Ende sie scrollen (#1440).
  if (Button = mbLeft) and CanTakeFocus(FScroll) then
  begin
    FScroll.SetFocus;
  end;
  // Klick auf freie Fläche setzt die Einfügelinie für „Bereich hinzufügen“ und „Ausgeblendet“.
  if FState.Editing and (Button = mbLeft) then
  begin
    FArranger.ClickAt(X, Y);
  end;
end;

procedure TAtlasWelcomeBoardFrame.Place;
var
  mCount, mPosition: Integer;
  mItem: TAtlasWelcomePlaced;
  mFrame: TAtlasWelcomeSectionFrame;
begin
  // Ohne Regeln gibt es noch nichts zu verteilen (Größenwechsel zwischen Anlegen und UseRules).
  if FPlacement.Placing or (FViews = nil) or (FRules.Board = nil) then
  begin
    Exit;
  end;
  FPlacement.Placing := True;
  try
    FArranger.FitBars;
    mCount := FPlacement.Wanted;
    if FAutoFold and (FScroll.ClientWidth > 0) then
    begin
      mCount := TAtlasWelcomeFlow.FitColumns(FPlacement.Wanted, FScroll.ClientWidth, cGap, cFoldWidth);
    end;
    FPlacement.Cells := FRules.Board.Cells(FLayout, ViewSections, mCount);
    FPlacement.Columns := ColumnIds(FPlacement.Cells);
    // Breite zuerst: Bereiche mit umbrechendem Text (#756) berechnen ihre Höhe danach.
    FPlacement.Placed := TAtlasWelcomeFlow.Place(FPlacement.Cells, FScroll.ClientWidth, cGap, cMinColumnWidth,
      function(const AId: string; AWidth: Integer): Integer
      var
        mView: TAtlasWelcomeSectionFrame;
      begin
        Result := 0;
        mView := View(AId);
        if mView <> nil then
        begin
          mView.Width := AWidth;
          Result := mView.PreferredHeight;
        end;
      end);
    mPosition := FScroll.VertScrollBar.Position;
    for mItem in FPlacement.Placed do
    begin
      mFrame := View(mItem.Id);
      if mFrame <> nil then
      begin
        mFrame.SetBounds(mItem.Left, mItem.Top - mPosition, mItem.Width, mItem.Height);
      end;
    end;
    FArranger.UpdateInsertLine;
  finally
    FPlacement.Placing := False;
  end;
end;

procedure TAtlasWelcomeBoardFrame.Rearranged(const ALayout: TAtlasWelcomeLayout);
var
  mLayout: TAtlasWelcomeLayout;
begin
  if FRules.Board.Same(ALayout, FLayout) then
  begin
    Exit;
  end;
  // Sofort zeigen (mehrere Strg+Pfeiltasten hintereinander), gespeichert wird über die Quelle. Eine andere
  // Spaltenzahl gilt gleich mit: Place verteilt auf Wanted, das sonst erst der nächste Rebuild setzt.
  if ALayout.Columns <> FLayout.Columns then
  begin
    FPlacement.Wanted := ALayout.Columns;
  end;
  FLayout := ALayout;
  mLayout := ALayout;
  FArranger.ApplyEditing;
  FArranger.UpdateBars;
  Place;
  Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.Arrange(mLayout);
    end);
end;

function TAtlasWelcomeBoardFrame.NewView(const AId: string): TAtlasWelcomeSectionFrame;
begin
  Result := nil;
  if FFactories <> nil then
  begin
    // Ohne Besitzer: Das Wörterbuch gibt die Frames frei.
    Result := FFactories.CreateView(AId, nil);
  end;
end;

procedure TAtlasWelcomeBoardFrame.Rebuild(const ASections: TArray<TAtlasWelcomeSection>;
  const ALayout: TAtlasWelcomeLayout; AColumns: Integer);
var
  mWanted: TDictionary<string, Boolean>;
  mSection: TAtlasWelcomeSection;
  mKey: string;
  mFrame: TAtlasWelcomeSectionFrame;
begin
  FPlacement.Sections := ASections;
  FLayout := ALayout;
  FPlacement.Wanted := AColumns;
  ReadSource;
  mWanted := TDictionary<string, Boolean>.Create;
  try
    for mSection in ASections do
    begin
      mKey := LowerCase(mSection.Id);
      mWanted.AddOrSetValue(mKey, True);
      if not FViews.TryGetValue(mKey, mFrame) then
      begin
        mFrame := NewView(mSection.Id);
        if mFrame = nil then
        begin
          Continue;
        end;
        mFrame.Parent := FScroll;
        mFrame.OnHeightChanged := PlaceEvent;
        FViews.Add(mKey, mFrame);
        mFrame.UpdateContent;
      end;
      mFrame.ShowTitle := True;
      mFrame.Title := mSection.Title;
    end;
    for mKey in FViews.Keys.ToArray do
    begin
      if not mWanted.ContainsKey(mKey) then
      begin
        FViews.Remove(mKey);
      end;
    end;
  finally
    mWanted.Free;
  end;
  // Ein Ziel, dessen Bereich verschwunden ist, gilt nicht mehr.
  FArranger.ForgetVanishedTarget;
  FArranger.ApplyEditing;
  FArranger.UpdateBars;
  Place;
end;

procedure TAtlasWelcomeBoardFrame.UpdateSection(const AId: string);
var
  mFrame: TAtlasWelcomeSectionFrame;
begin
  if AId = '' then
  begin
    for mFrame in FViews.Values do
    begin
      mFrame.UpdateContent;
    end;
    Place;
    Exit;
  end;
  mFrame := View(AId);
  if mFrame <> nil then
  begin
    mFrame.UpdateContent;
    Place;
  end;
end;

end.

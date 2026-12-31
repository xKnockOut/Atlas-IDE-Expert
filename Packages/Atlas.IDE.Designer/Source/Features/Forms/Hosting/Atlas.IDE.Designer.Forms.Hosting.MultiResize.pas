/// <summary>Gemeinsame Größengriffe im Designer in der IDE.</summary>
/// <remarks>
/// Gemeinsame Größengriffe im Designer (#737, designer.multiResize) in der
/// IDE: Bei mindestens zwei markierten Steuerelementen zeichnet ein
/// durchsichtiges Fenster über dem Formular (TAtlasDesignerHandles) an jedem
/// eigene Griffe in der Akzentfarbe: rechte und untere Kante (Mitte) und rechte
/// untere Ecke, mit designer.multiResize.leftTopHandles auch linke und obere
/// Kante. Steuerelemente mit AutoSize oder Align sind gestrichelt umrandet und
/// bleiben unverändert.
/// - Ziehen ändert alle markierten Steuerelemente (TAtlasMultiResize): um
///   denselben Betrag (designer.multiResize.mode = delta) oder auf dieselbe
///   Kante wie das gezogene (align). Mindestgröße Constraints.MinWidth/
///   MinHeight, sonst 8 px.
/// - Ohne eigene Griffe links und oben wirkt Alt beim Drücken auf die
///   Gegenkante (rechts → links, unten → oben). Die gezogene Kante rastet am
///   Raster des Designers ein; mit Alt während des Ziehens ohne Raster.
/// - Mit Umschalt rücken Nachbarn im selben Elternelement mit, ihr Abstand
///   bleibt.
/// - Eine Beschriftung zeigt „180 → 260 px (3×)“.
/// - Jeder Zug ist ein Schritt für „Größen rückgängig“ (TAtlasIdeHandleTool).
/// - Auswahl, Elternelemente und Nachbarn sind über den Zug gemerkt
///   (TAtlasDesignerKept); lädt währenddessen etwas das Formular neu oder
///   löscht eine Komponente, bricht der Zug vor dem nächsten Schreiben ab.
///   Nachbarn, die nicht über Components am Formular hängen, rücken nicht mit.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.MultiResize;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.Designer.Forms.Contract.MultiResize,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.Handles,
  Atlas.IDE.Designer.Forms.Hosting.HandleTool,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm;

type
  TAtlasIdeMultiResize = class(TAtlasIdeHandleTool)
  public const
    cId = 'multiResize';
  private
    FRoot: TWinControl;
    FControls: TArray<TControl>;
    FKept: TAtlasDesignerKept;
    FItems: TArray<TAtlasResizeItem>;
    FParents: TArray<TWinControl>;
    FNeighbours: TArray<TControl>;
    FNeighbourItems: TArray<TAtlasResizeNeighbour>;
    FDragged: Integer;
    FEdge: TAtlasResizeEdge;
    FLabel: string;
    FLabelAt: TPoint;
    FCount: Integer;
    /// <summary>Gezeigter Inhalt gilt für FShownOrigin, FShownVisible und FShownLabel; False nach neuer Auswahl
    /// oder einem Zug.</summary>
    FShownValid: Boolean;
    FShownOrigin: TPoint;
    FShownVisible: TRect;
    FShownLabel: string;
    function FindItems: Boolean;
    /// <summary>Index des Parents AParent; -1 ohne.</summary>
    function GroupOf(AParent: TWinControl): Integer;
    procedure CollectNeighbours;
    /// <summary>Griffe aller Steuerelemente; AOrigin rechnet in den Client des Fensters.</summary>
    function HandlesOf(const AOrigin: TPoint): TArray<TAtlasHandle>;
    /// <summary>Rahmen um alle Steuerelemente.</summary>
    function FramesOf(const AOrigin: TPoint): TArray<TAtlasHandleFrame>;
    /// <summary>Zeigt Griffe und Rahmen.</summary>
    procedure ShowItems;
    /// <summary>Beschriftung beim Ziehen: alte und neue Größe und Zahl der Steuerelemente.</summary>
    function SizeText(const AOld, ANew: TRect; ACount: Integer): string;
  protected
    procedure Down(AIndex: Integer; AShift: TShiftState); override;
    procedure Drag(const ADelta: TPoint; AShift: TShiftState); override;
    procedure Up; override;
    function ShowCaption: string; override;
    function UndoCaption: string; override;
    function UndoneText: string; override;
  public
    /// <summary>Ist das Werkzeug eingeschaltet?</summary>
    class function Available(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Knopf der Designer-Leiste: gedrückt, solange die Griffe gezeigt werden.</summary>
    function Button: TAtlasDesignerButton;
    procedure Tick; override;
  end;

implementation

uses
  System.Math,
  System.TypInfo,
  System.UITypes,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.KeptComponents,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.ToolTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.LayoutLogic;

const
  cHandleSize = 7;
  /// <summary>Rand um das Formular, damit Griffe an seiner Kante sichtbar bleiben.</summary>
  cMargin = 8;
  /// <summary>Tag eines Griffs: Steuerelement × cEdgeSlots + Kante.</summary>
  cEdgeSlots = 8;

{ TAtlasIdeMultiResize }

procedure TAtlasIdeMultiResize.Down(AIndex: Integer; AShift: TShiftState);
var
  mTag: Integer;
begin
  if not FindItems or (AIndex < 0) or (AIndex >= Length(Overlay.Handles)) then
  begin
    Overlay.CancelDrag;
    Exit;
  end;
  mTag := Overlay.Handles[AIndex].Tag;
  FDragged := mTag div cEdgeSlots;
  FEdge := TAtlasResizeEdge(mTag mod cEdgeSlots);
  if FDragged > High(FControls) then
  begin
    Overlay.CancelDrag;
    Exit;
  end;
  // Ohne eigene Griffe links und oben: Alt beim Drücken zieht die Gegenkante.
  if (ssAlt in AShift) and not TAtlasDesignerSettings.Current.DesignerMultiResizeLeftTopHandles then
  begin
    FEdge := TAtlasLayoutLogic.MultiResize.Opposite(FEdge);
  end;
  CollectNeighbours;
  BeginStep;
end;

procedure TAtlasIdeMultiResize.Drag(const ADelta: TPoint; AShift: TShiftState);
var
  mResult: TAtlasResizeResult;
  mDrag: TAtlasResizeDrag;
  mIndex: Integer;
  mAt: TRect;
begin
  if not InStep then
  begin
    Exit;
  end;
  if not FKept.Holds then
  begin
    Lost;
    Exit;
  end;
  mDrag.Dragged := FDragged;
  mDrag.Edge := FEdge;
  mDrag.Delta := ADelta;
  mDrag.Mode := TAtlasLayoutLogic.MultiResize.ModeOf(TAtlasDesignerSettings.Current.DesignerMultiResizeMode);
  mDrag.Grid := 0;
  if not (ssAlt in AShift) then
  begin
    mDrag.Grid := TAtlasDesignerAccess.GridSize(not TAtlasLayoutLogic.MultiResize.Horizontal(FEdge));
  end;
  mDrag.Follow := ssShift in AShift;
  mResult := TAtlasLayoutLogic.MultiResize.Apply(FItems, FNeighbourItems, mDrag);
  for mIndex := 0 to High(FControls) do
  begin
    if FControls[mIndex].BoundsRect <> mResult.Items[mIndex] then
    begin
      FControls[mIndex].BoundsRect := mResult.Items[mIndex];
    end;
  end;
  for mIndex := 0 to High(FNeighbours) do
  begin
    if FNeighbours[mIndex].BoundsRect <> mResult.Neighbours[mIndex] then
    begin
      FNeighbours[mIndex].BoundsRect := mResult.Neighbours[mIndex];
    end;
  end;
  Changed := mResult.Changed > 0;
  FCount := mResult.Changed;
  FLabel := SizeText(FItems[FDragged].Bounds, mResult.Items[FDragged], mResult.Changed);
  mAt := TAtlasDesignerAccess.BoundsInRoot(FControls[FDragged], FRoot);
  FLabelAt := Point(mAt.Right + Overlay.ScalePx(cMargin), mAt.Bottom + Overlay.ScalePx(cMargin) div 2);
  FShownValid := False;
  ShowItems;
end;

procedure TAtlasIdeMultiResize.Up;
begin
  if InStep and not FKept.Holds then
  begin
    Lost;
    Exit;
  end;
  CommitStep(TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.ResizeDone, [FCount]), False);
  FLabel := '';
  Tick;
end;

function TAtlasIdeMultiResize.ShowCaption: string;
begin
  Result := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.ResizeShow);
end;

function TAtlasIdeMultiResize.UndoCaption: string;
begin
  Result := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.ResizeUndo);
end;

function TAtlasIdeMultiResize.UndoneText: string;
begin
  Result := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.ResizeUndone);
end;

/// <summary>AutoSize (veröffentlicht) oder Align: Größe legt nicht der Designer fest.</summary>
function IsFixed(AControl: TControl): Boolean;
begin
  Result := AControl.Align <> alNone;
  if not Result and IsPublishedProp(AControl, 'AutoSize') then
  begin
    Result := GetOrdProp(AControl, 'AutoSize') <> 0;
  end;
end;

procedure TAtlasIdeMultiResize.Tick;
begin
  if Dragging then
  begin
    Exit;
  end;
  if not TAtlasDesignerSettings.Current.DesignerMultiResize or not Active or not Application.Active then
  begin
    Hide;
    Exit;
  end;
  // Auswahl nur nach einer Meldung des Designers neu lesen (#3504); sonst nur an die Lage rücken.
  if SelectionChanged then
  begin
    Found := FindItems;
  end;
  if not Found then
  begin
    Hide;
    Exit;
  end;
  FLabel := '';
  ShowItems;
end;

/// <summary>Markierte Steuerelemente des aktiven Formulars (Felder FRoot, FControls, FItems, FParents, FKept).
/// </summary>
function TAtlasIdeMultiResize.FindItems: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mControl: TControl;
  mSelected: TArray<TComponent>;
  mCount: Integer;
begin
  FRoot := nil;
  FControls := nil;
  FItems := nil;
  FParents := nil;
  FKept := Default(TAtlasDesignerKept);
  FShownValid := False;
  if not Application.Active or not TAtlasDesignerAccess.Current(mEditor, mRoot) or not (mRoot is TWinControl) then
  begin
    Exit(False);
  end;
  FRoot := TWinControl(mRoot);
  // Vorab in voller Länge (#3504: Anhängen je Steuerelement war mit Strg+A quadratisch).
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  SetLength(FControls, Length(mSelected));
  SetLength(FItems, Length(mSelected));
  mCount := 0;
  for mComponent in mSelected do
  begin
    if not (mComponent is TControl) or (TControl(mComponent).Parent = nil) then
    begin
      Continue;
    end;
    mControl := TControl(mComponent);
    FControls[mCount] := mControl;
    FItems[mCount] := TAtlasResizeItem.Create(mControl.BoundsRect, mControl.Constraints.MinWidth,
      mControl.Constraints.MinHeight, IsFixed(mControl), GroupOf(mControl.Parent));
    Inc(mCount);
  end;
  SetLength(FControls, mCount);
  SetLength(FItems, mCount);
  Result := mCount >= 2;
  FKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  FKept.Add(FControls);
end;

/// <summary>Mitte des Griffs an der Kante AEdge von ARect; Ecke unten rechts.</summary>
function HandlePoint(const ARect: TRect; AEdge: TAtlasResizeEdge): TPoint;
begin
  case AEdge of
    TAtlasResizeEdge.Right:
      Result := Point(ARect.Right, (ARect.Top + ARect.Bottom) div 2);
    TAtlasResizeEdge.Bottom:
      Result := Point((ARect.Left + ARect.Right) div 2, ARect.Bottom);
    TAtlasResizeEdge.Left:
      Result := Point(ARect.Left, (ARect.Top + ARect.Bottom) div 2);
    TAtlasResizeEdge.Top:
      Result := Point((ARect.Left + ARect.Right) div 2, ARect.Top);
  else
    Result := ARect.BottomRight;
  end;
end;

/// <summary>Mauszeiger über dem Griff an AEdge.</summary>
function HandleCursor(AEdge: TAtlasResizeEdge): TCursor;
begin
  Result := crSizeNWSE;
  if TAtlasLayoutLogic.MultiResize.Horizontal(AEdge) and not TAtlasLayoutLogic.MultiResize.Vertical(AEdge) then
  begin
    Result := crSizeWE;
  end
  else if TAtlasLayoutLogic.MultiResize.Vertical(AEdge) and not TAtlasLayoutLogic.MultiResize.Horizontal(AEdge) then
  begin
    Result := crSizeNS;
  end;
end;

function TAtlasIdeMultiResize.GroupOf(AParent: TWinControl): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FParents) do
  begin
    if FParents[mIndex] = AParent then
    begin
      Exit(mIndex);
    end;
  end;
  FParents := FParents + [AParent];
  Result := High(FParents);
end;

/// <summary>Nicht markierte Steuerelemente in den Elternelementen der Auswahl; sie und die Elternelemente kommen
/// zu FKept.</summary>
procedure TAtlasIdeMultiResize.CollectNeighbours;
var
  mGroup, mIndex: Integer;
  mControl: TControl;
  mSelected: Boolean;
  mItem: TControl;
  mParent: TWinControl;
begin
  FNeighbours := nil;
  FNeighbourItems := nil;
  for mGroup := 0 to High(FParents) do
  begin
    for mIndex := 0 to FParents[mGroup].ControlCount - 1 do
    begin
      mControl := FParents[mGroup].Controls[mIndex];
      mSelected := False;
      for mItem in FControls do
      begin
        mSelected := mSelected or (mItem = mControl);
      end;
      if not mSelected and (mControl.Align = alNone) and TAtlasKeptComponents.Reachable(FRoot, mControl) then
      begin
        FNeighbours := FNeighbours + [mControl];
        FNeighbourItems := FNeighbourItems + [TAtlasResizeNeighbour.Create(mControl.BoundsRect, mGroup)];
      end;
    end;
  end;
  for mParent in FParents do
  begin
    FKept.Add(mParent);
  end;
  FKept.Add(FNeighbours);
end;

function TAtlasIdeMultiResize.HandlesOf(const AOrigin: TPoint): TArray<TAtlasHandle>;
var
  mIndex, mHalf: Integer;
  mRect: TRect;
  mEdge: TAtlasResizeEdge;
  mAt: TPoint;
  mLeftTop: Boolean;
  mCount: Integer;
begin
  // Vorab in voller Länge: Je Steuerelement bis zu acht Griffe; Anhängen war bei großer Auswahl quadratisch und lief
  // in jedem Takt und bei jedem Schritt eines Zugs (#3504).
  Result := nil;
  SetLength(Result, Length(FControls) * (Ord(High(TAtlasResizeEdge)) + 1));
  mCount := 0;
  mLeftTop := TAtlasDesignerSettings.Current.DesignerMultiResizeLeftTopHandles;
  mHalf := Overlay.ScalePx(cHandleSize) div 2;
  for mIndex := 0 to High(FControls) do
  begin
    if FItems[mIndex].Fixed then
    begin
      Continue;
    end;
    mRect := TAtlasDesignerAccess.BoundsInRoot(FControls[mIndex], FRoot);
    mRect.Offset(AOrigin.X, AOrigin.Y);
    for mEdge := Low(TAtlasResizeEdge) to High(TAtlasResizeEdge) do
    begin
      if (mEdge in [TAtlasResizeEdge.Left, TAtlasResizeEdge.Top]) and not mLeftTop then
      begin
        Continue;
      end;
      mAt := HandlePoint(mRect, mEdge);
      Result[mCount] := TAtlasHandle.Create(Rect(mAt.X - mHalf, mAt.Y - mHalf, mAt.X + mHalf + 1, mAt.Y + mHalf + 1),
        TAtlasHandleKind.Square, '', HandleCursor(mEdge), mIndex * cEdgeSlots + Ord(mEdge));
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasIdeMultiResize.FramesOf(const AOrigin: TPoint): TArray<TAtlasHandleFrame>;
var
  mIndex: Integer;
  mRect: TRect;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FControls));
  mCount := 0;
  for mIndex := 0 to High(FControls) do
  begin
    if FItems[mIndex].Fixed then
    begin
      mRect := TAtlasDesignerAccess.BoundsInRoot(FControls[mIndex], FRoot);
      mRect.Offset(AOrigin.X, AOrigin.Y);
      Result[mCount] := TAtlasHandleFrame.Create(mRect, TAtlasHandleFrameKind.Dashed);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

procedure TAtlasIdeMultiResize.ShowItems;
var
  mOrigin, mLabelAt: TPoint;
  mVisible: TRect;
begin
  EnsureOverlay;
  if not TAtlasDesignerAccess.ClientArea(FRoot, Overlay.ScalePx(cMargin), mOrigin, mVisible) then
  begin
    Hide;
    Exit;
  end;
  // Im Takt ohne Änderung: Griffe stehen schon (Inhalt hängt nur an Auswahl, Lage im Fenster und Beschriftung).
  if FShownValid and (mOrigin = FShownOrigin) and (mVisible = FShownVisible) and (FLabel = FShownLabel) then
  begin
    Overlay.ShowAt(mVisible);
    Exit;
  end;
  mLabelAt := Point(FLabelAt.X + mOrigin.X, FLabelAt.Y + mOrigin.Y);
  Overlay.SetContent(HandlesOf(mOrigin), FramesOf(mOrigin), FLabel, mLabelAt);
  Overlay.ShowAt(mVisible);
  FShownValid := True;
  FShownOrigin := mOrigin;
  FShownVisible := mVisible;
  FShownLabel := FLabel;
end;

function TAtlasIdeMultiResize.SizeText(const AOld, ANew: TRect; ACount: Integer): string;
begin
  if FEdge = TAtlasResizeEdge.Corner then
  begin
    Result := TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.ResizeLabelBoth,
      [AOld.Width, AOld.Height, ANew.Width, ANew.Height, ACount]);
  end
  else if TAtlasLayoutLogic.MultiResize.Horizontal(FEdge) then
  begin
    Result := TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.ResizeLabel, [AOld.Width, ANew.Width, ACount]);
  end
  else
  begin
    Result := TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.ResizeLabel, [AOld.Height, ANew.Height, ACount]);
  end;
end;

class function TAtlasIdeMultiResize.Available(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := TAtlasDesignerSettings.From(ASettings).DesignerMultiResize;
end;

function TAtlasIdeMultiResize.Button: TAtlasDesignerButton;
begin
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.MultiResize,
    TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.ResizeHint));
  Result.Pressed := Active;
  Result.Menu := True;
end;

end.

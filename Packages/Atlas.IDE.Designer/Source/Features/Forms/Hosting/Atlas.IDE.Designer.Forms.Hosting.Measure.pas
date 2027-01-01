/// <summary>Knopf „Abstände messen“ der Designer-Leiste (#605) in der IDE.</summary>
/// <remarks>Ein eigener Takt (40 ms, nur bei offenem Formular-Designer) beobachtet den Designer; gerechnet wird mit
/// TAtlasMeasure:
/// - Ziehen (designer.measureDistances): Solange die linke Maustaste über dem
///   Formular gedrückt ist und sich Lage oder Größe der Auswahl ändern,
///   stehen Maßlinien zu den Nachbarn im selben Parent bzw. zum Innenrand des
///   Parents (Padding) über dem Designer, bei Größenänderung zusätzlich
///   Breite × Höhe. Nach dem Loslassen bleiben sie kurz stehen: Zeichnet die
///   IDE erst am Ende um, sieht man die Werte so wenigstens danach.
/// - Alt (designer.measureAltKey): Abstände von der Auswahl (bei
///   Mehrfachauswahl ihr umschließendes Rechteck) zur Komponente unter der
///   Maus, ohne etwas zu verändern.
/// - Werte in Pixeln der DFM: Lagen werden mit PixelsPerInch des Formulars zu
///   seiner aktuellen DPI (CurrentPPI) zurückgerechnet (TAtlasDesignScale).
/// - Der Knopf schaltet die Anzeige aus und wieder an; der Zustand gilt über
///   Neustarts hinweg (TAtlasIdeDesignerButtonStates, #2546).
/// Zeichnen: TAtlasMeasureOverlay. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Measure;

interface

uses
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.MeasureOverlay,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch,
  Atlas.IDE.Designer.Forms.Hosting.Settings;

type
  TAtlasIdeDesignerMeasure = class
  public const
    cId = 'measure';
    cTickMs = 40;
    cHoldMs = 1500;
  private
    FContext: TAtlasDesignerContext;
    FTimer: TTimer;
    FOverlay: TAtlasMeasureOverlay;
    FActive: Boolean;
    FDragging: Boolean;
    FStart: TRect;
    FStartNames: string;
    FHoldUntil: UInt64;
    /// <summary>Offene Formular-Designer: ohne Designer ruht der 40-ms-Takt.</summary>
    FOpen: TAtlasDesignerOpenWatch;
    /// <summary>Takt: aktualisiert die Maßlinien geschützt.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Ein Designer wurde geöffnet oder geschlossen: Takt an oder aus.</summary>
    procedure OpenChanged;
    /// <summary>Zeigt die Maßlinien für die Auswahl.</summary>
    procedure Update;
    /// <summary>Linien beim Ziehen; False, wenn weder gezogen wird noch die Maustaste unten ist.</summary>
    function UpdateDrag(ARoot: TWinControl; const AControls: TArray<TControl>): Boolean;
    /// <summary>Blendet die Maßlinien aus.</summary>
    procedure Hide;
    /// <summary>Zeigt AMarks über ARoot.</summary>
    procedure Show(ARoot: TWinControl; const AMarks: TArray<TAtlasMeasureMark>);
    /// <summary>Linien beim Ziehen: Abstände zu den Nachbarn und zum Innenrand, bei Größenänderung dazu
    /// die Größe.</summary>
    function DragMarks(ARoot: TWinControl; const AControls: TArray<TControl>; ALeftDown: Boolean;
      out AMarks: TArray<TAtlasMeasureMark>): Boolean;
    /// <summary>Linien mit Alt: Abstände zum Steuerelement unter der Maus.</summary>
    function AltMarks(ARoot: TWinControl; const AControls: TArray<TControl>): TArray<TAtlasMeasureMark>;
  public
    /// <summary>Legt den Knopf mit dem gemerkten Zustand und den Takt an.</summary>
    constructor Create(AContext: TAtlasDesignerContext);
    destructor Destroy; override;
    /// <summary>Knopf nach den Einstellungen; Id leer, wenn beide Anzeigen aus sind.</summary>
    function Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
    /// <summary>Klick auf den Knopf: Anzeige an bzw. aus, auch über Neustarts hinweg.</summary>
    procedure Toggle;
    /// <summary>Übernimmt die Farben des IDE-Themas.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Contract.Measure,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Model,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access;

function NamesOf(const AControls: TArray<TControl>): string;
var
  mControl: TControl;
begin
  Result := '';
  for mControl in AControls do
  begin
    Result := Result + mControl.Name + ',';
  end;
end;

/// <summary>Umschließendes Rechteck der Steuerelemente im Client von ARoot.</summary>
function UnionInRoot(const AControls: TArray<TControl>; ARoot: TWinControl): TRect;
var
  mIndex: Integer;
begin
  Result := TAtlasDesignerAccess.BoundsInRoot(AControls[0], ARoot);
  for mIndex := 1 to High(AControls) do
  begin
    Result.Union(TAtlasDesignerAccess.BoundsInRoot(AControls[mIndex], ARoot));
  end;
end;

/// <summary>Client von AParent im Client von ARoot.</summary>
function ClientInRoot(AParent, ARoot: TWinControl): TRect;
var
  mOrigin: TPoint;
begin
  if AParent = ARoot then
  begin
    Exit(Rect(0, 0, ARoot.ClientWidth, ARoot.ClientHeight));
  end;
  mOrigin := ARoot.ScreenToClient(AParent.ClientOrigin);
  Result := Rect(mOrigin.X, mOrigin.Y, mOrigin.X + AParent.ClientWidth, mOrigin.Y + AParent.ClientHeight);
end;

/// <summary>Geschwister der Auswahl im Client von ARoot, ohne die Auswahl selbst.</summary>
function SiblingsOf(const AControls: TArray<TControl>; ARoot: TWinControl;
  const AScale: TAtlasDesignScale): TArray<TAtlasMeasureItem>;
var
  mParent: TWinControl;
  mIndex, mSkip: Integer;
  mControl: TControl;
  mSelected: Boolean;
begin
  Result := nil;
  mParent := AControls[0].Parent;
  for mIndex := 0 to mParent.ControlCount - 1 do
  begin
    mControl := mParent.Controls[mIndex];
    mSelected := False;
    for mSkip := 0 to High(AControls) do
    begin
      mSelected := mSelected or (AControls[mSkip] = mControl);
    end;
    if mSelected or (mControl.Owner <> ARoot) or not mControl.Visible then
    begin
      Continue;
    end;
    Result := Result + [TAtlasMeasureItem.Create(mControl.Name,
      AScale.ToDesign(TAtlasDesignerAccess.BoundsInRoot(mControl, ARoot)))];
  end;
end;

/// <summary>Innenrand des Parents der Auswahl in Pixeln der DFM.</summary>
function InnerOf(AContext: TAtlasDesignerContext; AParent, ARoot: TWinControl; const AScale: TAtlasDesignScale): TRect;
begin
  // Padding ist wie die Lagen in Bildschirmpixeln skaliert: erst abziehen, dann umrechnen.
  Result := AScale.ToDesign(AContext.Tool.Measure.Inner(ClientInRoot(AParent, ARoot), AParent.Padding.Left,
    AParent.Padding.Top, AParent.Padding.Right, AParent.Padding.Bottom));
end;

function PlaceTexts: TArray<string>;
begin
  Result := ['', TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.MeasureAbove),
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.MeasureBelow),
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.MeasureLeftOf),
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.MeasureRightOf)];
end;

function MarksOf(AContext: TAtlasDesignerContext; const ALines: TArray<TAtlasMeasureLine>;
  const AScale: TAtlasDesignScale): TArray<TAtlasMeasureMark>;
var
  mLine: TAtlasMeasureLine;
  mTexts: TArray<string>;
begin
  Result := nil;
  mTexts := PlaceTexts;
  for mLine in ALines do
  begin
    if mLine.Distance <= 0 then
    begin
      Continue;
    end;
    Result := Result + [TAtlasMeasureMark.Line(AScale.ToScreen(mLine.FromPoint), AScale.ToScreen(mLine.ToPoint),
      AContext.Tool.Measure.Caption(mLine, mTexts), mLine.Same <> TAtlasMeasurePlace.None)];
  end;
end;

/// <summary>Marke „B × H“ in der Mitte des Bezugs, mit gleicher Breite bzw. Höhe eines Nachbarn.</summary>
function SizeMark(AContext: TAtlasDesignerContext; const ASubject: TRect; const ASiblings: TArray<TAtlasMeasureItem>;
  const AScale: TAtlasDesignScale): TAtlasMeasureMark;
var
  mSize: TAtlasMeasureSize;
  mText: string;
begin
  mSize := AContext.Tool.Measure.Size(ASubject, ASiblings);
  mText := Format('%d × %d', [mSize.Width, mSize.Height]);
  if mSize.SameWidth <> '' then
  begin
    mText := mText + ' · ' + TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.MeasureSameWidth,
      [mSize.SameWidth]);
  end;
  if mSize.SameHeight <> '' then
  begin
    mText := mText + ' · ' + TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.MeasureSameHeight,
      [mSize.SameHeight]);
  end;
  Result := TAtlasMeasureMark.Badge(AScale.ToScreen(Point((ASubject.Left + ASubject.Right) div 2,
    (ASubject.Top + ASubject.Bottom) div 2)), mText, (mSize.SameWidth <> '') or (mSize.SameHeight <> ''));
end;

/// <summary>Steuerelement des Formulars unter der Maus (das Formular selbst, wenn keins).</summary>
function ControlUnderMouse(ARoot: TWinControl): TControl;
var
  mPoint: TPoint;
begin
  GetCursorPos(mPoint);
  mPoint := ARoot.ScreenToClient(mPoint);
  if not PtInRect(Rect(0, 0, ARoot.ClientWidth, ARoot.ClientHeight), mPoint) then
  begin
    Exit(nil);
  end;
  Result := ARoot.ControlAtPos(mPoint, True, True, True);
  // Teile einer Komponente (das Label von TLabeledEdit) gehören nicht dem Formular: zu ihr hinauf.
  while (Result <> nil) and (Result <> ARoot) and (Result.Owner <> ARoot) do
  begin
    Result := Result.Parent;
  end;
  if Result = nil then
  begin
    Result := ARoot;
  end;
end;

/// <summary>Liegt die Maus über dem Formular (oder einem seiner Fenster)?</summary>
function MouseOverRoot(ARoot: TWinControl): Boolean;
var
  mPoint: TPoint;
  mWindow: HWND;
begin
  GetCursorPos(mPoint);
  mWindow := WindowFromPoint(mPoint);
  Result := (mWindow = ARoot.Handle) or IsChild(ARoot.Handle, mWindow);
end;

/// <summary>Client von ARoot auf dem Bildschirm, beschnitten auf das umgebende Fenster des Designers.</summary>
function VisibleArea(ARoot: TWinControl; out AScreen, AVisible: TRect): Boolean;
var
  mOrigin: TPoint;
  mHost: HWND;
begin
  mOrigin := ARoot.ClientToScreen(Point(0, 0));
  AScreen := Rect(mOrigin.X, mOrigin.Y, mOrigin.X + ARoot.ClientWidth, mOrigin.Y + ARoot.ClientHeight);
  AVisible := AScreen;
  mHost := GetParent(ARoot.Handle);
  if (mHost <> 0) and GetWindowRect(mHost, AVisible) then
  begin
    AVisible.Intersect(AScreen);
  end
  else
  begin
    AVisible := AScreen;
  end;
  Result := not AVisible.IsEmpty;
end;

{ TAtlasIdeDesignerMeasure }

constructor TAtlasIdeDesignerMeasure.Create(AContext: TAtlasDesignerContext);
begin
  inherited Create;
  FContext := AContext;
  FActive := AContext.State.StoredButtons.Pressed(cId, True);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FOpen := TAtlasDesignerOpenWatch.Create(OpenChanged);
  FTimer.Enabled := FOpen.Any;
end;

procedure TAtlasIdeDesignerMeasure.OpenChanged;
begin
  if not FOpen.Any then
  begin
    // Kein Designer mehr: Maßlinien weg, Takt ruht.
    Hide;
  end;
  FTimer.Enabled := FOpen.Any;
end;

destructor TAtlasIdeDesignerMeasure.Destroy;
begin
  FOpen.Free;
  FTimer.Free;
  FOverlay.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDesignerMeasure.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      Update;
    end);
end;

function TAtlasIdeDesignerMeasure.UpdateDrag(ARoot: TWinControl; const AControls: TArray<TControl>): Boolean;
var
  mLeft: Boolean;
  mMarks: TArray<TAtlasMeasureMark>;
begin
  mLeft := GetAsyncKeyState(VK_LBUTTON) < 0;
  Result := mLeft or FDragging;
  if not Result then
  begin
    Exit;
  end;
  if DragMarks(ARoot, AControls, mLeft, mMarks) then
  begin
    Show(ARoot, mMarks);
    FHoldUntil := GetTickCount64 + cHoldMs;
  end;
  // Losgelassen: Die letzten Linien bleiben bis FHoldUntil stehen.
  FDragging := FDragging and mLeft;
end;

procedure TAtlasIdeDesignerMeasure.Hide;
begin
  if FOverlay <> nil then
  begin
    FOverlay.HideMarks;
  end;
end;

procedure TAtlasIdeDesignerMeasure.Show(ARoot: TWinControl; const AMarks: TArray<TAtlasMeasureMark>);
var
  mScreen, mVisible: TRect;
  mMarks: TArray<TAtlasMeasureMark>;
  mIndex: Integer;
  mShift: TPoint;
begin
  if (Length(AMarks) = 0) or not VisibleArea(ARoot, mScreen, mVisible) then
  begin
    Hide;
    Exit;
  end;
  // Marken liegen im Client des Formulars; das Fenster deckt nur den sichtbaren Teil ab.
  mShift := Point(mScreen.Left - mVisible.Left, mScreen.Top - mVisible.Top);
  mMarks := Copy(AMarks);
  for mIndex := 0 to High(mMarks) do
  begin
    mMarks[mIndex].FromPoint.Offset(mShift);
    mMarks[mIndex].ToPoint.Offset(mShift);
  end;
  if FOverlay = nil then
  begin
    FOverlay := TAtlasMeasureOverlay.CreateOverlay(nil, Application.MainFormHandle, TAtlasIdeStyle.Colors);
  end;
  FOverlay.ShowMarks(mVisible, mMarks);
end;

function TAtlasIdeDesignerMeasure.DragMarks(ARoot: TWinControl; const AControls: TArray<TControl>;
  ALeftDown: Boolean; out AMarks: TArray<TAtlasMeasureMark>): Boolean;
var
  mScale: TAtlasDesignScale;
  mNow: TRect;
  mSiblings: TArray<TAtlasMeasureItem>;
  mSubject: TRect;
begin
  AMarks := nil;
  mNow := UnionInRoot(AControls, ARoot);
  // Neue Auswahl beim Drücken: Bezug neu.
  if not FDragging or (FStartNames <> NamesOf(AControls)) then
  begin
    FDragging := ALeftDown and MouseOverRoot(ARoot);
    FStart := mNow;
    FStartNames := NamesOf(AControls);
    Exit(False);
  end;
  if mNow = FStart then
  begin
    Exit(False);
  end;
  mScale := TAtlasDesignScale.ForRoot(ARoot);
  mSubject := mScale.ToDesign(mNow);
  mSiblings := SiblingsOf(AControls, ARoot, mScale);
  AMarks := MarksOf(FContext, FContext.Tool.Measure.Lines(mSubject, mSiblings, InnerOf(FContext, AControls[0].Parent,
    ARoot, mScale)), mScale);
  if (mNow.Width <> FStart.Width) or (mNow.Height <> FStart.Height) then
  begin
    AMarks := AMarks + [SizeMark(FContext, mSubject, mSiblings, mScale)];
  end;
  Result := True;
end;

function TAtlasIdeDesignerMeasure.AltMarks(ARoot: TWinControl;
  const AControls: TArray<TControl>): TArray<TAtlasMeasureMark>;
var
  mScale: TAtlasDesignScale;
  mTarget: TControl;
  mTargetRect: TRect;
  mIndex: Integer;
begin
  Result := nil;
  mTarget := ControlUnderMouse(ARoot);
  if mTarget = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AControls) do
  begin
    if AControls[mIndex] = mTarget then
    begin
      Exit;
    end;
  end;
  mScale := TAtlasDesignScale.ForRoot(ARoot);
  if mTarget = ARoot then
  begin
    mTargetRect := Rect(0, 0, ARoot.ClientWidth, ARoot.ClientHeight);
  end
  else
  begin
    mTargetRect := TAtlasDesignerAccess.BoundsInRoot(mTarget, ARoot);
  end;
  Result := MarksOf(FContext, FContext.Tool.Measure.Between(mScale.ToDesign(UnionInRoot(AControls, ARoot)),
    mScale.ToDesign(mTargetRect), mTarget.Name), mScale);
end;

function TAtlasIdeDesignerMeasure.Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
begin
  if not ASettings.DesignerMeasureDistances and not ASettings.DesignerMeasureAltKey then
  begin
    Exit(Default(TAtlasDesignerButton));
  end;
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.MeasureDistances,
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.MeasureHint));
  Result.Pressed := FActive;
end;

procedure TAtlasIdeDesignerMeasure.Toggle;
begin
  FActive := not FActive;
  FContext.State.StoredButtons.Remember(cId, FActive);
  FDragging := False;
  Hide;
end;

/// <summary>Formular sichtbar auf dem Bildschirm?</summary>
function RootVisible(ARoot: TComponent): Boolean;
begin
  Result := (ARoot is TWinControl) and TWinControl(ARoot).HandleAllocated and
    IsWindowVisible(TWinControl(ARoot).Handle);
end;

procedure TAtlasIdeDesignerMeasure.Update;
var
  mDesigner: TAtlasDesignerValues;
  mSettings: TAtlasPluginSettings;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mControls: TArray<TControl>;
begin
  mSettings := TAtlasSettings.Current;
  mDesigner := TAtlasDesignerSettings.From(mSettings);
  if not FActive or not mSettings.EditorDesignerBar or not Application.Active or
    not TAtlasDesignerAccess.Current(mEditor, mRoot) or not RootVisible(mRoot) then
  begin
    FDragging := False;
    Hide;
    Exit;
  end;
  mControls := TAtlasDesignerAccess.SelectedSiblings(mEditor, mRoot);
  if (Length(mControls) > 0) and mDesigner.DesignerMeasureDistances and
    UpdateDrag(TWinControl(mRoot), mControls) then
  begin
    Exit;
  end;
  if (Length(mControls) > 0) and mDesigner.DesignerMeasureAltKey and (GetAsyncKeyState(VK_MENU) < 0) then
  begin
    Show(TWinControl(mRoot), AltMarks(TWinControl(mRoot), mControls));
    FHoldUntil := 0;
    Exit;
  end;
  if GetTickCount64 >= FHoldUntil then
  begin
    Hide;
  end;
end;

procedure TAtlasIdeDesignerMeasure.ApplyTheme;
begin
  if FOverlay <> nil then
  begin
    FOverlay.ApplyColors(TAtlasIdeStyle.Colors);
  end;
end;

end.

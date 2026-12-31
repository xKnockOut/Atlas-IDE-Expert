/// <summary>Befehl „Als Formularraster anordnen …“ (#731) im Menü „Anordnen“ in der IDE.</summary>
/// <remarks>
/// Angeordnet werden die markierten Steuerelemente im Parent des ersten markierten. Paare, Zeilen und Raster rechnet
/// TAtlasFormGrid; Partner kommen aus FocusControl, Grundlinien aus der Schrift (TAtlasIdeNearAlign.Baseline). Die neue
/// Lage erscheint als Umriss; Enter (OK) übernimmt, Esc verwirft. Mit designer.arrangeForm.setTabOrder bekommen die
/// Felder ihre bisherigen TabOrder-Werte in der neuen Reihenfolge. „Raster rückgängig“ stellt Lage
/// (TAtlasDesignerSnapshot) und TabOrder wieder her, soweit sie seitdem niemand geändert hat. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.FormGrid;

interface

uses
  System.Types,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.IDE.Designer.Forms.Hosting.Snapshot,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeFormGrid = class(TAtlasIdeDesignerTool)
  private
    FSnapshot: TAtlasDesignerSnapshot;
    /// <summary>Alle Steuerelemente im selben Parent, nicht nur die markierten: Jedes Setzen einer TabOrder verschiebt
    /// auch die übrigen.</summary>
    FTabNames: TArray<string>;
    FTabOrders: TArray<Integer>;
    /// <summary>TabOrder nach dem Anordnen; nur wenn sie noch gilt, geht sie zurück.</summary>
    FTabAfter: TArray<Integer>;
    /// <summary>TabOrder der Steuerelemente FTabNames in ARoot; -1 für fehlende.</summary>
    function TabsNow(ARoot: TComponent): TArray<Integer>;
    /// <summary>Hat das Anordnen die TabOrder geändert, und steht sie noch so?</summary>
    function TabsUntouched: Boolean;
    /// <summary>Setzt die TabOrder vor dem Anordnen in ARoot zurück.</summary>
    procedure RestoreTabs(ARoot: TComponent);
    /// <summary>Setzt AControls in ARoot auf ABounds und hält den Stand für „rückgängig“ fest.</summary>
    procedure PutToGrid(ARoot: TComponent; const AControls: TArray<TControl>; const ABounds: TArray<TRect>);
    /// <summary>Setzt die TabOrder von AControls nach AOrder und merkt die alten für Rückgängig.</summary>
    procedure SetTabOrders(ARoot: TComponent; const AControls: TArray<TControl>; const AOrder: TArray<Integer>);
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Ordnet die markierten Steuerelemente als Raster an.</summary>
    procedure Execute;
    /// <summary>Lässt sich der letzte Schritt rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Stellt Lagen und TabOrder vor dem letzten Schritt wieder her.</summary>
    procedure Undo;
    /// <summary>Mindestens zwei markierte Steuerelemente?</summary>
    class function CanArrange: Boolean; static;
  end;

implementation

uses
  System.TypInfo,
  System.UITypes,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Contract.FormGrid,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Surface,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.IDE.Designer.Forms.Hosting.NearAlign,
  Atlas.IDE.Designer.Forms.Hosting.Outlines,
  Atlas.IDE.Designer.Forms.Hosting.LayoutLogic,
  Atlas.IDE.Designer.Forms.Hosting.ToolLogic;

function IsLabel(AControl: TControl): Boolean;
begin
  Result := (AControl is TCustomLabel) or (AControl is TCustomStaticText);
end;

function ItemsOf(const AControls: TArray<TControl>; ACanvas: TCanvas): TArray<TAtlasGridItem>;
var
  mControl: TControl;
  mBaseline: Integer;
begin
  Result := nil;
  for mControl in AControls do
  begin
    mBaseline := TAtlasIdeNearAlign.Baseline(mControl, ACanvas);
    if mBaseline >= 0 then
    begin
      mBaseline := mBaseline - mControl.Top;
    end;
    Result := Result + [TAtlasGridItem.Create(mControl.Name, mControl.BoundsRect, IsLabel(mControl),
      TAtlasDesignerAccess.FocusControlName(mControl), mBaseline)];
  end;
end;

function OptionsOf(const ASettings: TAtlasDesignerValues): TAtlasGridOptions;
begin
  Result.RowGap := ASettings.DesignerArrangeFormRowGap;
  Result.LabelGap := ASettings.DesignerArrangeFormLabelGap;
  Result.LabelAlign := TAtlasGridLabelAlign.Left;
  if SameText(ASettings.DesignerArrangeFormLabelAlign, TAtlasDesignerSettings.cGridLabelRight) then
  begin
    Result.LabelAlign := TAtlasGridLabelAlign.Right;
  end
  else if SameText(ASettings.DesignerArrangeFormLabelAlign, TAtlasDesignerSettings.cGridLabelAbove) then
  begin
    Result.LabelAlign := TAtlasGridLabelAlign.Above;
  end;
  Result.EqualWidth := ASettings.DesignerArrangeFormEqualFieldWidth;
  Result.TwoPerRow := ASettings.DesignerArrangeFormTwoPerRow;
end;

function OutlinesOf(const AControls: TArray<TControl>; const AResult: TAtlasGridResult;
  ARoot: TWinControl): TArray<TAtlasOutline>;
var
  mIndex: Integer;
  mBounds: TRect;
begin
  Result := nil;
  for mIndex := 0 to High(AControls) do
  begin
    // Neue Lage im Parent in die Lage im Formular umrechnen.
    mBounds := AResult.Bounds[mIndex];
    mBounds.Offset(TAtlasDesignerAccess.BoundsInRoot(AControls[mIndex], ARoot).TopLeft -
      AControls[mIndex].BoundsRect.TopLeft);
    Result := Result + [TAtlasOutline.Create(mBounds, AControls[mIndex].Name, False)];
  end;
end;

/// <summary>Fokussierbare Steuerelemente von ARoot im Parent AParent.</summary>
function SiblingNames(ARoot: TComponent; AParent: TWinControl): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    if (AParent.Controls[mIndex] is TWinControl) and (AParent.Controls[mIndex].Owner = ARoot) and
      (AParent.Controls[mIndex].Name <> '') then
    begin
      Result := Result + [AParent.Controls[mIndex].Name];
    end;
  end;
end;

{ TAtlasIdeFormGrid }

constructor TAtlasIdeFormGrid.Create(const AOnMessage: TProc<string>);
begin
  inherited Create(AOnMessage);
  FSnapshot := TAtlasDesignerSnapshot.Create(nil);
end;

destructor TAtlasIdeFormGrid.Destroy;
begin
  FSnapshot.Free;
  inherited Destroy;
end;

procedure TAtlasIdeFormGrid.SetTabOrders(ARoot: TComponent; const AControls: TArray<TControl>;
  const AOrder: TArray<Integer>);
var
  mNames: TArray<string>;
  mOrders: TArray<Integer>;
  mIndex, mOuter, mSwap: Integer;
  mFound: TComponent;
begin
  FTabNames := SiblingNames(ARoot, AControls[0].Parent);
  FTabOrders := TabsNow(ARoot);
  mNames := nil;
  mOrders := nil;
  for mIndex in AOrder do
  begin
    if AControls[mIndex] is TWinControl then
    begin
      mNames := mNames + [AControls[mIndex].Name];
      mOrders := mOrders + [TWinControl(AControls[mIndex]).TabOrder];
    end;
  end;
  // Die bisherigen Werte aufsteigend in der neuen Reihenfolge vergeben.
  for mOuter := 1 to High(mOrders) do
  begin
    mIndex := mOuter;
    while (mIndex > 0) and (mOrders[mIndex] < mOrders[mIndex - 1]) do
    begin
      mSwap := mOrders[mIndex];
      mOrders[mIndex] := mOrders[mIndex - 1];
      mOrders[mIndex - 1] := mSwap;
      Dec(mIndex);
    end;
  end;
  for mIndex := 0 to High(mNames) do
  begin
    mFound := ARoot.FindComponent(mNames[mIndex]);
    if mFound is TWinControl then
    begin
      TWinControl(mFound).TabOrder := mOrders[mIndex];
    end;
  end;
  FTabAfter := TabsNow(ARoot);
end;

function TAtlasIdeFormGrid.TabsNow(ARoot: TComponent): TArray<Integer>;
var
  mIndex: Integer;
  mFound: TComponent;
begin
  Result := nil;
  SetLength(Result, Length(FTabNames));
  for mIndex := 0 to High(FTabNames) do
  begin
    mFound := ARoot.FindComponent(FTabNames[mIndex]);
    Result[mIndex] := -1;
    if mFound is TWinControl then
    begin
      Result[mIndex] := TWinControl(mFound).TabOrder;
    end;
  end;
end;

function TAtlasIdeFormGrid.TabsUntouched: Boolean;
var
  mSurface: IAtlasDesignSurface;
  mNow: TArray<Integer>;
  mIndex: Integer;
  mChanged: Boolean;
begin
  mSurface := TAtlasIdeDesignSurfaces.Active;
  Result := FSnapshot.Matches(mSurface);
  if not Result then
  begin
    Exit;
  end;
  mNow := TabsNow(mSurface.Root);
  mChanged := False;
  for mIndex := 0 to High(mNow) do
  begin
    Result := Result and (mNow[mIndex] = FTabAfter[mIndex]);
    mChanged := mChanged or (FTabOrders[mIndex] <> FTabAfter[mIndex]);
  end;
  Result := Result and mChanged;
end;

procedure TAtlasIdeFormGrid.RestoreTabs(ARoot: TComponent);
var
  mIndex: Integer;
  mFound: TComponent;
begin
  // Aufsteigend nach dem alten Wert: Was schon zurück ist, verschiebt das nächste Setzen nicht mehr.
  for mIndex in TAtlasToolLogic.ContainerWrap.ByTabOrder(FTabOrders) do
  begin
    mFound := ARoot.FindComponent(FTabNames[mIndex]);
    if mFound is TWinControl then
    begin
      TWinControl(mFound).TabOrder := FTabOrders[mIndex];
    end;
  end;
end;

procedure TAtlasIdeFormGrid.PutToGrid(ARoot: TComponent; const AControls: TArray<TControl>;
  const ABounds: TArray<TRect>);
var
  mIndex: Integer;
begin
  FSnapshot.Take(ARoot);
  try
    for mIndex := 0 to High(AControls) do
    begin
      AControls[mIndex].BoundsRect := ABounds[mIndex];
    end;
  finally
    FSnapshot.Keep;
  end;
end;

procedure TAtlasIdeFormGrid.Execute;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mControls: TArray<TControl>;
  mSettings: TAtlasDesignerValues;
  mResult: TAtlasGridResult;
  mBitmap: TBitmap;
  mAccepted: Boolean;
  mKept: TAtlasDesignerKept;
begin
  mSettings := TAtlasDesignerSettings.Current;
  if not mSettings.DesignerArrangeForm or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    not (mRoot is TWinControl) or (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mControls := TAtlasDesignerAccess.SelectedSiblings(mEditor, mRoot);
  if Length(mControls) < 2 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGridNeedTwo));
    Exit;
  end;
  mBitmap := TBitmap.Create;
  try
    mResult := TAtlasLayoutLogic.FormGrid.Arrange(ItemsOf(mControls, mBitmap.Canvas), OptionsOf(mSettings));
  finally
    mBitmap.Free;
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  mKept.Add(mControls);
  ShowOutlinesIn(TWinControl(mRoot), OutlinesOf(mControls, mResult, TWinControl(mRoot)));
  try
    mAccepted := MessageDlg(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerGridConfirm, [Length(mControls)]),
      mtConfirmation, [mbOK, mbCancel], 0) = mrOk;
  finally
    HideOutlines;
  end;
  // Während der Rückfrage kann das Formular neu geladen worden sein.
  if not mAccepted or not mKept.Reported(OnMessage) then
  begin
    Exit;
  end;
  FTabNames := nil;
  FTabOrders := nil;
  FTabAfter := nil;
  PutToGrid(mRoot, mControls, mResult.Bounds);
  if mSettings.DesignerArrangeFormSetTabOrder then
  begin
    SetTabOrders(mRoot, mControls, mResult.TabOrder);
  end;
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerGridDone, [Length(mControls)]));
end;

function TAtlasIdeFormGrid.CanUndo: Boolean;
begin
  Result := FSnapshot.CanRestore(TAtlasIdeDesignSurfaces.Active) or TabsUntouched;
end;

procedure TAtlasIdeFormGrid.Undo;
var
  mSurface: IAtlasDesignSurface;
  mUndone: string;
begin
  if not CanUndo then
  begin
    Exit;
  end;
  mSurface := TAtlasIdeDesignSurfaces.Active;
  if TabsUntouched then
  begin
    RestoreTabs(mSurface.Root);
    mSurface.Modified;
  end;
  FTabNames := nil;
  FTabOrders := nil;
  FTabAfter := nil;
  mUndone := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGridUndone);
  if not UndoBounds(FSnapshot, mUndone) then
  begin
    // Nur die TabOrder ging zurück: Die Felder selbst hat seitdem jemand verschoben.
    Say(mUndone);
    SayLeftAsIs(FSnapshot);
  end;
end;

class function TAtlasIdeFormGrid.CanArrange: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := TAtlasDesignerAccess.Current(mEditor, mRoot) and
    (Length(TAtlasDesignerAccess.SelectedSiblings(mEditor, mRoot)) >= 2);
end;

end.

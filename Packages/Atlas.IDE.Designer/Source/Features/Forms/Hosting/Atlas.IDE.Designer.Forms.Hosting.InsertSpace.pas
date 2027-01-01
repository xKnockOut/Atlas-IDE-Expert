/// <summary>Befehle „Platz einfügen …“ und „Platz entfernen …“ (#740) im Menü „Anordnen“ in der IDE.</summary>
/// <remarks>
/// Die Linie liegt an der Ober- (Zeilen) bzw. linken Kante (Spalten) der Auswahl im Elternelement der ersten Auswahl;
/// die neue Lage rechnet TAtlasInsertSpace Ebene für Ebene:
/// - Wächst bzw. schrumpft der Parent, geht es eine Ebene höher weiter: Linie
///   an seiner alten Unterkante, Betrag = sein Wachstum, bis zum Formular
///   (ClientHeight bzw. ClientWidth). Füllt der Parent seinen Parent entlang
///   der Achse (alClient, quer ausgerichtet), wächst gleich dieser.
/// - Erst wachsen die Parents, dann bekommen alle Steuerelemente ohne Align
///   ihre Lage ausdrücklich: Anker hätten sie beim Wachsen sonst mitgezogen.
/// - Rückgängig: „Platz rückgängig“ setzt Lage und Größe aller
///   Steuerelemente und des Formulars auf den Stand vor dem Befehl
///   (TAtlasDesignerSnapshot).
/// Der Betrag rastet am Raster des Designers ein (Umgebungsoptionen
/// GridSizeX/GridSizeY, sonst cDefaultGrid). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.InsertSpace;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Snapshot,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeInsertSpace = class(TAtlasIdeDesignerTool)
  private
    /// <summary>Stand vor dem letzten Befehl.</summary>
    FSnapshot: TAtlasDesignerSnapshot;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Dialog zeigen und Platz einfügen bzw. (ARemove) entfernen.</summary>
    procedure Execute(ARemove: Boolean);
    /// <summary>Lässt sich der letzte Schritt rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Stellt die Lagen vor dem letzten Schritt wieder her.</summary>
    procedure Undo;
  end;

implementation

uses
  System.Math,
  Vcl.Forms,
  ToolsAPI,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract.InsertSpace,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.SpaceDialog,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm;

const
  cDefaultGrid = 8;
  /// <summary>Vorschlag im Dialog: so viele Rasterschritte Platz.</summary>
  cDefaultSteps = 3;

type
  /// <summary>Ein Lauf: Formular, Achse, Wachsen erlaubt und gesammelte Hinweise.</summary>
  TSpaceRun = record
    Root: TComponent;
    Axis: TAtlasSpaceAxis;
    Grow: Boolean;
    Untouched: TArray<string>;
  end;

function AlignOf(AControl: TControl; AAxis: TAtlasSpaceAxis): TAtlasSpaceAlign;
begin
  case AControl.Align of
    alClient:
      Result := TAtlasSpaceAlign.Fill;
    alTop, alBottom:
      if AAxis = TAtlasSpaceAxis.Rows then
      begin
        Result := TAtlasSpaceAlign.Near;
        if AControl.Align = alBottom then
        begin
          Result := TAtlasSpaceAlign.Far;
        end;
      end
      else
      begin
        Result := TAtlasSpaceAlign.Across;
      end;
    alLeft, alRight:
      if AAxis = TAtlasSpaceAxis.Columns then
      begin
        Result := TAtlasSpaceAlign.Near;
        if AControl.Align = alRight then
        begin
          Result := TAtlasSpaceAlign.Far;
        end;
      end
      else
      begin
        Result := TAtlasSpaceAlign.Across;
      end;
  else
    // alNone, alCustom: frei platziert, Result bleibt None.
    Result := TAtlasSpaceAlign.None;
  end;
end;

function StretchOf(AControl: TControl; AAxis: TAtlasSpaceAxis): Boolean;
begin
  if AAxis = TAtlasSpaceAxis.Rows then
  begin
    Result := [akTop, akBottom] <= AControl.Anchors;
  end
  else
  begin
    Result := [akLeft, akRight] <= AControl.Anchors;
  end;
end;

/// <summary>Kinder von AParent, die zum Formular gehören, ohne AExclude.</summary>
function ChildrenOf(AParent: TWinControl; ARoot: TComponent; AExclude: TControl): TArray<TControl>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    if (AParent.Controls[mIndex] <> AExclude) and (AParent.Controls[mIndex].Owner = ARoot) then
    begin
      Result := Result + [AParent.Controls[mIndex]];
    end;
  end;
end;

/// <summary>Verschiebt in AParent ab der Linie ALine um AAmount; liefert den tatsächlichen Betrag (Entfernen ist auf
/// den freien Platz begrenzt).</summary>
function ApplyLevel(AContext: TAtlasDesignerContext; var ARun: TSpaceRun; AParent: TWinControl;
  ALine, AAmount: Integer; AExclude: TControl): Integer; forward;

/// <summary>AContainer entlang der Achse um AGrow vergrößern; geht nach oben weiter.</summary>
procedure GrowContainer(AContext: TAtlasDesignerContext; var ARun: TSpaceRun; AContainer: TWinControl; AGrow: Integer);
var
  mOldHi: Integer;
begin
  if AContainer = ARun.Root then
  begin
    if (AContainer is TCustomForm) and (ARun.Axis = TAtlasSpaceAxis.Rows) then
    begin
      TCustomForm(AContainer).ClientHeight := TCustomForm(AContainer).ClientHeight + AGrow;
    end
    else if AContainer is TCustomForm then
    begin
      TCustomForm(AContainer).ClientWidth := TCustomForm(AContainer).ClientWidth + AGrow;
    end
    else if ARun.Axis = TAtlasSpaceAxis.Rows then
    begin
      AContainer.Height := AContainer.Height + AGrow;
    end
    else
    begin
      AContainer.Width := AContainer.Width + AGrow;
    end;
    Exit;
  end;
  if AContainer.Parent = nil then
  begin
    Exit;
  end;
  if AlignOf(AContainer, ARun.Axis) in [TAtlasSpaceAlign.Fill, TAtlasSpaceAlign.Across] then
  begin
    // Füllt seinen Parent entlang der Achse: der Parent wächst.
    GrowContainer(AContext, ARun, AContainer.Parent, AGrow);
    Exit;
  end;
  mOldHi := AContext.Layout.InsertSpace.EndOf(AContainer.BoundsRect, ARun.Axis);
  if ARun.Axis = TAtlasSpaceAxis.Rows then
  begin
    AContainer.Height := AContainer.Height + AGrow;
  end
  else
  begin
    AContainer.Width := AContainer.Width + AGrow;
  end;
  ApplyLevel(AContext, ARun, AContainer.Parent, mOldHi, AGrow, AContainer);
end;

function ApplyLevel(AContext: TAtlasDesignerContext; var ARun: TSpaceRun; AParent: TWinControl;
  ALine, AAmount: Integer; AExclude: TControl): Integer;
var
  mControls: TArray<TControl>;
  mItems: TArray<TAtlasSpaceItem>;
  mResult: TAtlasSpaceResult;
  mIndex: Integer;
begin
  mControls := ChildrenOf(AParent, ARun.Root, AExclude);
  mItems := nil;
  for mIndex := 0 to High(mControls) do
  begin
    mItems := mItems + [TAtlasSpaceItem.Create(mControls[mIndex].BoundsRect, AlignOf(mControls[mIndex], ARun.Axis),
      StretchOf(mControls[mIndex], ARun.Axis))];
  end;
  mResult := AContext.Layout.InsertSpace.Apply(mItems, ARun.Axis, ALine, AAmount, AParent.ClientRect, ARun.Grow);
  Result := mResult.Amount;
  if mResult.Grow <> 0 then
  begin
    GrowContainer(AContext, ARun, AParent, mResult.Grow);
  end;
  for mIndex := 0 to High(mControls) do
  begin
    if mItems[mIndex].Align = TAtlasSpaceAlign.None then
    begin
      mControls[mIndex].BoundsRect := mResult.Bounds[mIndex];
    end;
  end;
  for mIndex in mResult.Untouched do
  begin
    ARun.Untouched := ARun.Untouched + [mControls[mIndex].Name];
  end;
end;

/// <summary>Kante der Auswahl entlang der Achse.</summary>
function LineOf(const AControls: TArray<TControl>; AAxis: TAtlasSpaceAxis): Integer;
var
  mControl: TControl;
begin
  Result := MaxInt;
  for mControl in AControls do
  begin
    if AAxis = TAtlasSpaceAxis.Rows then
    begin
      Result := Min(Result, mControl.Top);
    end
    else
    begin
      Result := Min(Result, mControl.Left);
    end;
  end;
end;

/// <summary>Gewünschter Betrag, auf Wunsch am Raster; negativ beim Entfernen.</summary>
function AmountOf(AContext: TAtlasDesignerContext; const AOptions: TAtlasSpaceOptions; ARemove: Boolean): Integer;
begin
  Result := AOptions.Amount;
  if AOptions.Snap then
  begin
    Result := Max(AContext.Layout.GridSnap.Snap(Result,
      TAtlasDesignerAccess.GridSize(AOptions.Axis = TAtlasSpaceAxis.Rows)), 1);
  end;
  if ARemove then
  begin
    Result := -Result;
  end;
end;

{ TAtlasIdeInsertSpace }

constructor TAtlasIdeInsertSpace.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FSnapshot := TAtlasDesignerSnapshot.Create(nil);
end;

destructor TAtlasIdeInsertSpace.Destroy;
begin
  FSnapshot.Free;
  inherited Destroy;
end;

procedure TAtlasIdeInsertSpace.Execute(ARemove: Boolean);
var
  mEditor: IOTAFormEditor;
  mRun: TSpaceRun;
  mControls: TArray<TControl>;
  mOptions: TAtlasSpaceOptions;
  mAmount: Integer;
  mKept: TAtlasDesignerKept;
begin
  if not TAtlasDesignerSettings.Current.DesignerInsertSpace or not TAtlasDesignerAccess.Current(mEditor, mRun.Root) then
  begin
    Exit;
  end;
  mControls := TAtlasDesignerAccess.SelectedSiblings(mEditor, mRun.Root);
  if (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) or (Length(mControls) = 0) then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceNoSelection));
    Exit;
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRun.Root);
  mKept.Add(mControls);
  mOptions.Axis := TAtlasSpaceAxis.Rows;
  mOptions.Amount := cDefaultGrid * cDefaultSteps;
  mOptions.Snap := True;
  if not TAtlasSpaceDialog.Execute(ARemove, mOptions) or (mOptions.Amount = 0) or not mKept.Reported(OnMessage) then
  begin
    Exit;
  end;
  mRun.Axis := mOptions.Axis;
  mRun.Grow := TAtlasDesignerSettings.Current.DesignerInsertSpaceGrowParent;
  mRun.Untouched := nil;
  FSnapshot.Take(mRun.Root);
  try
    mAmount := ApplyLevel(Context, mRun, mControls[0].Parent, LineOf(mControls, mRun.Axis),
      AmountOf(Context, mOptions, ARemove), nil);
  finally
    FSnapshot.Keep;
  end;
  if mAmount = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceNothing));
    Exit;
  end;
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSpaceDone, [mAmount, mControls[0].Parent.Name]));
  if Length(mRun.Untouched) > 0 then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSpaceUntouched, [string.Join(', ', mRun.Untouched)]));
  end;
end;

function TAtlasIdeInsertSpace.CanUndo: Boolean;
begin
  Result := FSnapshot.CanRestore(Context.Surfaces.Active);
end;

procedure TAtlasIdeInsertSpace.Undo;
begin
  UndoBounds(FSnapshot, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceUndone));
end;

end.

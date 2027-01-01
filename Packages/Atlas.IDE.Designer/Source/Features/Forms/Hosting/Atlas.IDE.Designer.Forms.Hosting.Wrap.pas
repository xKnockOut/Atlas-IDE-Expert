/// <summary>Befehle „Einpacken in“ und „Container auflösen“ (#733) im Menü „Anordnen“ in der IDE.</summary>
/// <remarks>
/// Rechteck, Koordinaten, TabOrder, Anchors des Containers und GridPanel-Zellen rechnet TAtlasContainerWrap; hier geht
/// es um den Designer:
/// - Einpacken: alle markierten Steuerelemente im selben Parent; Name (und bei
///   TGroupBox die Beschriftung) wird vorher abgefragt. Der Container entsteht
///   über IAtlasDesignSurface.CreateComponent an der Z-Stelle des obersten markierten,
///   die Kinder wandern mit umgerechneten Koordinaten hinein; TPageControl
///   bekommt eine Seite, TFlowPanel und TGridPanel die Kinder zeilenweise.
/// - Auflösen: Verweise im Quelltext der Unit werden vorher gezeigt, Handler
///   des Containers in der Meldungsansicht genannt; die Kinder kommen an die
///   Z- und TabOrder-Stelle des Containers, der Container wird gelöscht.
/// - Rückgängig: der letzte Schritt im selben Formular. Beim Einpacken merkt
///   TAtlasDesignerCreated den angelegten Container (auch umbenannt, nicht
///   ein neuer unter gleichem Namen); beim Auflösen bleibt eine Kopie der
///   Eigenschaften des Containers (ohne Owner) stehen.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Wrap;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  ToolsAPI,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Created,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasWrapStep = (None, Wrapped, Unwrapped);

  /// <summary>Stand für „Einpacken rückgängig“.</summary>
  TAtlasWrapState = record
    Step: TAtlasWrapStep;
    FileName: string;
    ParentName: string;
    Container: string;
    Sheet: string;
    ContainerClass: TComponentClass;
    ContainerBounds: TRect;
    ContainerTab: Integer;
    Children: TArray<string>;
    /// <summary>Lage vor dem Schritt (Einpacken: im Parent, Auflösen: im Container).</summary>
    ChildBounds: TArray<TRect>;
    ChildTabs: TArray<Integer>;
    /// <summary>Reihenfolge (Z) der Steuerelemente im Parent vor dem Schritt.</summary>
    Stack: TArray<string>;
  end;

  TAtlasIdeWrap = class(TAtlasIdeDesignerTool)
  private
    FState: TAtlasWrapState;
    /// <summary>Beim Einpacken angelegter Container samt Seite.</summary>
    FCreated: TAtlasDesignerCreated;
    FTemplate: TComponent;
    FSheetTemplate: TComponent;
    /// <summary>Auswahl und Klasse prüfen; sonst Hinweis und False.</summary>
    function Ready(const AEditor: IOTAFormEditor; ARoot: TComponent; const AClassName: string;
      out AControls: TArray<TControl>; out AClass: TComponentClass): Boolean;
    /// <summary>Vergisst den letzten Schritt samt Vorlagen.</summary>
    procedure ClearState;
    /// <summary>Merkt den Schritt AStep im Formular AFileName: Parent AParent, Kinder AChildren mit Lage und
    /// TabOrder.</summary>
    procedure Remember(AStep: TAtlasWrapStep; const AFileName: string; AParent: TWinControl; ARoot: TComponent;
      const AChildren: TArray<TControl>);
    /// <summary>Legt unter AParent einen Container der Klasse AClass mit AName und ACaption an.</summary>
    function CreateContainer(const ASurface: IAtlasDesignSurface; AClass: TComponentClass; AParent: TWinControl;
      const AName, ACaption: string): TWinControl;
    /// <summary>Merkt Container AContainer und Seite AInner als Vorlage für das Rückgängigmachen.</summary>
    procedure KeepTemplate(AContainer, AInner: TWinControl);
    /// <summary>Markierter Container, der sich auflösen lässt; sonst Hinweis und nil.</summary>
    function UnwrapTarget(const AEditor: IOTAFormEditor; ARoot: TComponent): TWinControl;
    /// <summary>Kinder aus AInner in den Parent von AContainer hängen und AContainer löschen. False mit Hinweis, wenn
    /// der Designer nicht löscht; die Kinder sind dann wieder in AInner.</summary>
    function Dissolve(const ASurface: IAtlasDesignSurface; ARoot: TComponent;
      AContainer, AInner: TWinControl): Boolean;
    /// <summary>Stellt nach dem Auflösen TabOrder und Reihenfolge der Kinder unter AParent her.</summary>
    procedure FinishUnwrap(ARoot: TComponent; AParent: TWinControl);
    /// <summary>Nimmt das Einpacken zurück.</summary>
    procedure UndoWrap(const ASurface: IAtlasDesignSurface; ARoot: TComponent);
    /// <summary>Nimmt das Auflösen zurück.</summary>
    procedure UndoUnwrap(const ASurface: IAtlasDesignSurface; ARoot: TComponent);
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Containerklassen fürs Menü: eingebaute und designer.wrapInContainer.classes.</summary>
    class function ClassNames(AContext: TAtlasDesignerContext): TArray<string>; static;
    /// <summary>Ist mindestens ein Steuerelement markiert?</summary>
    class function CanWrap: Boolean; static;
    /// <summary>Ist genau ein Container mit Kindern markiert?</summary>
    class function CanUnwrap: Boolean; static;
    /// <summary>Packt die markierten Steuerelemente in einen neuen Container der Klasse AClassName.</summary>
    procedure Wrap(const AClassName: string);
    /// <summary>Löst den markierten Container auf; die Kinder kommen in seinen Parent.</summary>
    procedure Unwrap;
    /// <summary>Lässt sich der letzte Schritt im aktuellen Formular zurücknehmen?</summary>
    function CanUndo: Boolean;
    /// <summary>Nimmt den letzten Schritt zurück.</summary>
    procedure Undo;
  end;

implementation

uses
  System.TypInfo,
  System.UITypes,
  System.Math,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Dialogs,
  Vcl.Forms,
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Contract.Wrap,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.IDE.Designer.Forms.Hosting.Anchors,
  Atlas.IDE.Designer.Forms.Hosting.DuplicateRow,
  Atlas.ToolsApi.Editor.Buffer;

const
  cBuiltIn: array[0..5] of string = ('TPanel', 'TGroupBox', 'TFlowPanel', 'TGridPanel', 'TScrollBox', 'TPageControl');
  cMaxShownReferences = 10;

{ Hilfen }

function ClassOf(const AName: string): TComponentClass;
const
  cClasses: array[0..5] of TComponentClass = (TPanel, TGroupBox, TFlowPanel, TGridPanel, TScrollBox, TPageControl);
var
  mIndex: Integer;
  mClass: TPersistentClass;
begin
  for mIndex := Low(cBuiltIn) to High(cBuiltIn) do
  begin
    if SameText(AName, cBuiltIn[mIndex]) then
    begin
      Exit(cClasses[mIndex]);
    end;
  end;
  Result := nil;
  mClass := GetClass(AName);
  if (mClass <> nil) and mClass.InheritsFrom(TWinControl) then
  begin
    Result := TComponentClass(mClass);
  end;
end;

function UniqueName(AContext: TAtlasDesignerContext; ARoot: TComponent; const AName: string): string;
var
  mRoot: TComponent;
  mExists: TFunc<string, Boolean>;
begin
  mRoot := ARoot;
  mExists :=
    function(ACandidate: string): Boolean
    begin
      Result := mRoot.FindComponent(ACandidate) <> nil;
    end;
  Result := AContext.Tool.WrapOrder.UniqueName(AName, mExists);
end;

function ParentByName(ARoot: TComponent; const AName: string): TWinControl;
var
  mComponent: TComponent;
begin
  Result := nil;
  mComponent := ARoot;
  if not SameText(ARoot.Name, AName) then
  begin
    mComponent := ARoot.FindComponent(AName);
  end;
  if mComponent is TWinControl then
  begin
    Result := TWinControl(mComponent);
  end;
end;

/// <summary>Seite des PageControls, sonst der Container selbst.</summary>
function InnerOf(AContainer: TWinControl): TWinControl;
begin
  Result := AContainer;
  if (AContainer is TPageControl) and (TPageControl(AContainer).PageCount > 0) then
  begin
    Result := TPageControl(AContainer).Pages[0];
  end;
end;

/// <summary>Abstand des Clients von AInner zur Außenkante von AContainer.</summary>
function ClientOffset(AContainer, AInner: TWinControl): TPoint;
begin
  Result := TPoint.Zero;
  if (AContainer.Parent <> nil) and AInner.HandleAllocated and AContainer.Parent.HandleAllocated then
  begin
    Result := AInner.ClientOrigin - AContainer.Parent.ClientToScreen(AContainer.BoundsRect.TopLeft);
  end;
end;

function OwnedControls(AParent: TWinControl; ARoot: TComponent): TArray<TControl>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    if AParent.Controls[mIndex].Owner = ARoot then
    begin
      Result := Result + [AParent.Controls[mIndex]];
    end;
  end;
end;

/// <summary>Z-Reihenfolge im Parent nach ANames: BringToFront in Folge.</summary>
procedure Restack(AParent: TWinControl; ARoot: TComponent; const ANames: TArray<string>);
var
  mName: string;
  mComponent: TComponent;
begin
  for mName in ANames do
  begin
    mComponent := ARoot.FindComponent(mName);
    if (mComponent is TControl) and (TControl(mComponent).Parent = AParent) then
    begin
      TControl(mComponent).BringToFront;
    end;
  end;
end;

/// <summary>TabOrder setzen, aufsteigend nach Wert; -1 bleibt.</summary>
procedure SetTabs(AContext: TAtlasDesignerContext; ARoot: TComponent; const ANames: TArray<string>;
  const ATabs: TArray<Integer>);
var
  mIndex: Integer;
  mComponent: TComponent;
begin
  for mIndex in AContext.Tool.ContainerWrap.ByTabOrder(ATabs) do
  begin
    mComponent := ARoot.FindComponent(ANames[mIndex]);
    if (ATabs[mIndex] >= 0) and (mComponent is TWinControl) then
    begin
      TWinControl(mComponent).TabOrder := ATabs[mIndex];
    end;
  end;
end;

/// <summary>Steuerelemente nach AParent mit den Lagen ABounds.</summary>
procedure MoveTo(ARoot: TComponent; AParent: TWinControl; const ANames: TArray<string>; const ABounds: TArray<TRect>);
var
  mIndex: Integer;
  mComponent: TComponent;
begin
  for mIndex := 0 to High(ANames) do
  begin
    mComponent := ARoot.FindComponent(ANames[mIndex]);
    if mComponent is TControl then
    begin
      TControl(mComponent).Parent := AParent;
      TControl(mComponent).BoundsRect := ABounds[mIndex];
    end;
  end;
end;

/// <summary>Quelltext der Unit zum Formular, auch ungespeichert.</summary>
function SourceOf(const AEditor: IOTAFormEditor): string;
var
  mModule: IOTAModule;
  mIndex: Integer;
  mBuffer: IOTAEditBuffer;
begin
  Result := '';
  mModule := AEditor.Module;
  if mModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mModule.ModuleFileCount - 1 do
  begin
    if Supports(mModule.ModuleFileEditors[mIndex], IOTAEditBuffer, mBuffer) then
    begin
      Exit(TAtlasEditorBuffer.Text(mBuffer));
    end;
  end;
end;

function HandlerNames(const ADesigner: IDesigner; AComponent: TComponent): TArray<string>;
var
  mList: PPropList;
  mCount, mIndex: Integer;
  mName: string;
begin
  Result := nil;
  mCount := GetPropList(AComponent, mList);
  try
    for mIndex := 0 to mCount - 1 do
    begin
      if mList[mIndex].PropType^.Kind = tkMethod then
      begin
        mName := ADesigner.GetMethodName(GetMethodProp(AComponent, mList[mIndex]));
        if mName <> '' then
        begin
          Result := Result + [mName];
        end;
      end;
    end;
  finally
    FreeMem(mList);
  end;
end;

/// <summary>Spalten und Zeilen des GridPanels gleich verteilt.</summary>
procedure SetupGrid(AGrid: TGridPanel; const ACells: TAtlasGridCells);
var
  mIndex: Integer;
  mColumn: TColumnItem;
  mRow: TRowItem;
begin
  AGrid.ColumnCollection.BeginUpdate;
  AGrid.RowCollection.BeginUpdate;
  try
    AGrid.ColumnCollection.Clear;
    AGrid.RowCollection.Clear;
    for mIndex := 1 to Max(ACells.Columns, 1) do
    begin
      mColumn := AGrid.ColumnCollection.Add;
      mColumn.SizeStyle := ssPercent;
      mColumn.Value := 100 / Max(ACells.Columns, 1);
    end;
    for mIndex := 1 to Max(ACells.Rows, 1) do
    begin
      mRow := AGrid.RowCollection.Add;
      mRow.SizeStyle := ssPercent;
      mRow.Value := 100 / Max(ACells.Rows, 1);
    end;
  finally
    AGrid.RowCollection.EndUpdate;
    AGrid.ColumnCollection.EndUpdate;
  end;
end;

/// <summary>Markierte Steuerelemente in Z-Reihenfolge; False bei verschiedenen Parents.</summary>
function Targets(const AEditor: IOTAFormEditor; ARoot: TComponent; out AControls: TArray<TControl>): Boolean;
var
  mComponent: TComponent;
  mSelected: TArray<TComponent>;
  mSorted: TArray<TControl>;
  mControl: TControl;
begin
  AControls := nil;
  mSelected := TAtlasDesignerAccess.Selection(AEditor, ARoot);
  for mComponent in mSelected do
  begin
    if not (mComponent is TControl) or (TControl(mComponent).Parent = nil) then
    begin
      Continue;
    end;
    if (Length(AControls) > 0) and (TControl(mComponent).Parent <> AControls[0].Parent) then
    begin
      Exit(False);
    end;
    AControls := AControls + [TControl(mComponent)];
  end;
  Result := True;
  if Length(AControls) > 0 then
  begin
    mSorted := nil;
    for mControl in OwnedControls(AControls[0].Parent, ARoot) do
    begin
      if TAtlasDesignerAccess.Includes(AControls, mControl) then
      begin
        mSorted := mSorted + [mControl];
      end;
    end;
    AControls := mSorted;
  end;
end;

/// <summary>Auflösbar: Container mit Parent und eigenen Kindern, PageControl mit einer Seite.</summary>
function IsContainer(AComponent: TComponent; ARoot: TComponent): Boolean;
begin
  Result := (AComponent is TWinControl) and (TWinControl(AComponent).Parent <> nil) and not (AComponent is TTabSheet);
  if Result and (AComponent is TPageControl) then
  begin
    Result := TPageControl(AComponent).PageCount = 1;
  end;
  Result := Result and (Length(OwnedControls(InnerOf(TWinControl(AComponent)), ARoot)) > 0);
end;

/// <summary>Markierter Container mit Kindern oder nil.</summary>
function SelectedContainer(const AEditor: IOTAFormEditor; ARoot: TComponent): TWinControl;
var
  mSelected: TArray<TComponent>;
begin
  Result := nil;
  mSelected := TAtlasDesignerAccess.Selection(AEditor, ARoot);
  if (Length(mSelected) = 1) and IsContainer(mSelected[0], ARoot) then
  begin
    Result := TWinControl(mSelected[0]);
  end;
end;

/// <summary>Name und bei Klassen mit Caption die Beschriftung abfragen.</summary>
function AskName(AContext: TAtlasDesignerContext; AClass: TComponentClass; ARoot: TComponent;
  out AName, ACaption: string): Boolean;
var
  mValues: TArray<string>;
  mPrompts: TArray<string>;
begin
  mPrompts := [TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerWrapNamePrompt)];
  mValues := [UniqueName(AContext, ARoot, AContext.Tool.ContainerWrap.PrefixFor(AClass.ClassName))];
  if AClass.InheritsFrom(TCustomGroupBox) then
  begin
    mPrompts := mPrompts + [TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerWrapCaptionPrompt)];
    mValues := mValues + [''];
  end;
  Result := InputQuery(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapTitle, [AClass.ClassName]),
    mPrompts, mValues);
  AName := '';
  ACaption := '';
  if Result then
  begin
    AName := Trim(mValues[0]);
    if Length(mValues) > 1 then
    begin
      ACaption := mValues[1];
    end;
  end;
end;

function CaptionHeight(AContainer: TWinControl): Integer;
var
  mBitmap: TBitmap;
begin
  Result := 0;
  if AContainer is TCustomGroupBox then
  begin
    mBitmap := TBitmap.Create;
    try
      mBitmap.Canvas.Font.Assign(TGroupBox(AContainer).Font);
      Result := mBitmap.Canvas.TextHeight('Wg');
    finally
      mBitmap.Free;
    end;
  end;
end;

/// <summary>Container um ABounds legen: Innenrand, Beschriftung und Rahmen von AInner.</summary>
procedure PlaceContainer(AContext: TAtlasDesignerContext; AContainer, AInner: TWinControl;
  const ABounds: TArray<TRect>; APadding: Integer);
var
  mRect: TRect;
  mOffset: TPoint;
  mExtraX, mExtraY: Integer;
begin
  mRect := AContext.Tool.ContainerWrap.ContainerBounds(ABounds, APadding, CaptionHeight(AContainer));
  AContainer.BoundsRect := mRect;
  mOffset := ClientOffset(AContainer, AInner);
  mExtraX := AContainer.Width - AInner.ClientWidth - mOffset.X;
  mExtraY := AContainer.Height - AInner.ClientHeight - mOffset.Y;
  AContainer.BoundsRect := Rect(mRect.Left - mOffset.X, mRect.Top - mOffset.Y, mRect.Right + mExtraX,
    mRect.Bottom + mExtraY);
end;

{ TAtlasIdeWrap }

constructor TAtlasIdeWrap.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FCreated := TAtlasDesignerCreated.Create(nil);
end;

destructor TAtlasIdeWrap.Destroy;
begin
  ClearState;
  FCreated.Free;
  inherited Destroy;
end;

function TAtlasIdeWrap.Ready(const AEditor: IOTAFormEditor; ARoot: TComponent; const AClassName: string;
  out AControls: TArray<TControl>; out AClass: TComponentClass): Boolean;
begin
  AClass := ClassOf(AClassName);
  Result := False;
  if not Targets(AEditor, ARoot, AControls) then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerWrapParents));
  end
  else if Length(AControls) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerWrapNeedSelection));
  end
  else if AClass = nil then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapUnknownClass, [AClassName]));
  end
  else
  begin
    Result := True;
  end;
end;

procedure TAtlasIdeWrap.ClearState;
begin
  FreeAndNil(FTemplate);
  FreeAndNil(FSheetTemplate);
  FState := Default(TAtlasWrapState);
  FCreated.Clear;
end;

procedure TAtlasIdeWrap.Remember(AStep: TAtlasWrapStep; const AFileName: string; AParent: TWinControl;
  ARoot: TComponent; const AChildren: TArray<TControl>);
var
  mControl: TControl;
begin
  ClearState;
  FState.Step := AStep;
  FState.FileName := AFileName;
  FState.ParentName := AParent.Name;
  FState.Stack := TAtlasDesignerAccess.NamesOf(OwnedControls(AParent, ARoot));
  FState.Children := TAtlasDesignerAccess.NamesOf(AChildren);
  for mControl in AChildren do
  begin
    FState.ChildBounds := FState.ChildBounds + [mControl.BoundsRect];
    FState.ChildTabs := FState.ChildTabs + [TAtlasDesignerAccess.TabOf(mControl)];
  end;
end;

function TAtlasIdeWrap.CreateContainer(const ASurface: IAtlasDesignSurface; AClass: TComponentClass;
  AParent: TWinControl; const AName, ACaption: string): TWinControl;
var
  mSheet: TTabSheet;
begin
  Result := TWinControl(ASurface.CreateComponent(AClass, AParent));
  FCreated.Add(Result);
  Result.Name := AName;
  if IsPublishedProp(Result, 'Caption') then
  begin
    SetStrProp(Result, 'Caption', ACaption);
  end;
  if Result is TPageControl then
  begin
    mSheet := TTabSheet(ASurface.CreateComponent(TTabSheet, Result));
    FCreated.Add(mSheet);
    mSheet.PageControl := TPageControl(Result);
    mSheet.Name := UniqueName(Context, Result.Owner, Context.Tool.WrapOrder.SheetName(AName, AClass.ClassName));
    FState.Sheet := mSheet.Name;
  end;
end;

procedure TAtlasIdeWrap.KeepTemplate(AContainer, AInner: TWinControl);
begin
  FTemplate := TComponentClass(AContainer.ClassType).Create(nil);
  TAtlasIdeDuplicateRow.CopyProperties(Context, AContainer, FTemplate, True);
  if AInner <> AContainer then
  begin
    FSheetTemplate := TComponentClass(AInner.ClassType).Create(nil);
    TAtlasIdeDuplicateRow.CopyProperties(Context, AInner, FSheetTemplate, True);
    FState.Sheet := AInner.Name;
  end;
end;

procedure TAtlasIdeWrap.FinishUnwrap(ARoot: TComponent; AParent: TWinControl);
var
  mNames: TArray<string>;
  mTabs: TArray<Integer>;
begin
  Context.Tool.WrapOrder.TabbedChildren(FState.Children, FState.ChildTabs, mNames, mTabs);
  SetTabs(Context, ARoot, mNames, Context.Tool.ContainerWrap.UnwrapTabOrders(FState.ContainerTab, mTabs));
  Restack(AParent, ARoot, Context.Tool.WrapOrder.UnwrapStack(FState.Stack, FState.Children, FState.Container));
end;

/// <summary>Kinder in den Container: Koordinaten, Reihenfolge (Flow/Grid zeilenweise), TabOrder, Anchors.</summary>
procedure FillContainer(AContext: TAtlasDesignerContext; ARoot: TComponent; AContainer, AInner: TWinControl;
  const AState: TAtlasWrapState);
var
  mOffset: TPoint;
  mOrder: TArray<Integer>;
  mCells: TAtlasGridCells;
  mIndex: Integer;
  mAnchors: TArray<TAtlasAnchorSet>;
  mControl: TControl;
begin
  mOffset := ClientOffset(AContainer, AInner);
  mOrder := nil;
  for mIndex := 0 to High(AState.Children) do
  begin
    mOrder := mOrder + [mIndex];
  end;
  if (AInner is TFlowPanel) or (AInner is TGridPanel) then
  begin
    mCells := AContext.Tool.ContainerWrap.GridCells(AState.ChildBounds);
    mOrder := mCells.Order;
    if AInner is TGridPanel then
    begin
      SetupGrid(TGridPanel(AInner), mCells);
    end;
  end;
  mAnchors := nil;
  for mIndex in mOrder do
  begin
    MoveTo(ARoot, AInner, [AState.Children[mIndex]],
      [AContext.Tool.ContainerWrap.IntoContainer(AState.ChildBounds[mIndex], AContainer.BoundsRect, mOffset)]);
  end;
  for mIndex := 0 to High(AState.Children) do
  begin
    mControl := TControl(ARoot.FindComponent(AState.Children[mIndex]));
    if Assigned(mControl) then
    begin
      mAnchors := mAnchors + [TAtlasIdeAnchors.ToSet(mControl.Anchors)];
    end;
  end;
  SetTabs(AContext, ARoot, AState.Children, AState.ChildTabs);
  AContainer.Anchors := TAtlasIdeAnchors.ToAnchors(AContext.Tool.ContainerWrap.ContainerAnchors(mAnchors));
end;

/// <summary>Container an die TabOrder des ersten Kinds und die Z-Stelle des obersten.</summary>
procedure FinishWrap(AContext: TAtlasDesignerContext; ARoot: TComponent; AParent, AContainer: TWinControl;
  const AState: TAtlasWrapState);
var
  mTab: Integer;
begin
  Restack(AParent, ARoot, AContext.Tool.WrapOrder.WrapStack(AState.Stack, AState.Children, AContainer.Name));
  mTab := AContext.Tool.WrapOrder.ContainerTabOrder(AState.ChildTabs);
  if mTab >= 0 then
  begin
    AContainer.TabOrder := mTab;
  end;
end;

/// <summary>Verweise auf den Container im Code zeigen; True, wenn keine oder trotzdem auflösen.</summary>
function ConfirmReferences(AContext: TAtlasDesignerContext; const AEditor: IOTAFormEditor;
  AContainer, AInner: TWinControl): Boolean;
var
  mSource: string;
  mLines: TArray<Integer>;
begin
  mSource := SourceOf(AEditor);
  mLines := AContext.Tool.ContainerWrap.References(mSource, AContainer.Name);
  if AInner <> AContainer then
  begin
    mLines := mLines + AContext.Tool.ContainerWrap.References(mSource, AInner.Name);
  end;
  Result := (Length(mLines) = 0) or (MessageDlg(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapReferences,
    [AContainer.Name, AContext.Tool.WrapOrder.ReferenceText(mSource, mLines, cMaxShownReferences), sLineBreak
    + sLineBreak]),
    mtWarning, [mbYes, mbNo], 0) = mrYes);
end;

procedure TAtlasIdeWrap.UndoWrap(const ASurface: IAtlasDesignSurface; ARoot: TComponent);
var
  mParent: TWinControl;
begin
  mParent := ParentByName(ARoot, FState.ParentName);
  // Hat der Benutzer den Container inzwischen gelöscht, sind die Kinder mit ihm gegangen.
  if not FCreated.Holds(ASurface) then
  begin
    Exit;
  end;
  MoveTo(ARoot, mParent, FState.Children, FState.ChildBounds);
  FCreated.Undo(ASurface);
  SetTabs(Context, ARoot, FState.Children, FState.ChildTabs);
  Restack(mParent, ARoot, FState.Stack);
end;

procedure TAtlasIdeWrap.UndoUnwrap(const ASurface: IAtlasDesignSurface; ARoot: TComponent);
var
  mParent, mContainer, mInner: TWinControl;
begin
  mParent := ParentByName(ARoot, FState.ParentName);
  if (ARoot.FindComponent(FState.Container) <> nil) or (FTemplate = nil) then
  begin
    Exit;
  end;
  mContainer := TWinControl(ASurface.CreateComponent(FState.ContainerClass, mParent));
  mContainer.Name := FState.Container;
  TAtlasIdeDuplicateRow.CopyProperties(Context, FTemplate, mContainer, True);
  mContainer.BoundsRect := FState.ContainerBounds;
  mInner := mContainer;
  if (FSheetTemplate <> nil) and (mContainer is TPageControl) then
  begin
    mInner := TWinControl(ASurface.CreateComponent(TComponentClass(FSheetTemplate.ClassType), mContainer));
    TTabSheet(mInner).PageControl := TPageControl(mContainer);
    mInner.Name := FState.Sheet;
    TAtlasIdeDuplicateRow.CopyProperties(Context, FSheetTemplate, mInner, True);
  end;
  MoveTo(ARoot, mInner, FState.Children, FState.ChildBounds);
  SetTabs(Context, ARoot, FState.Children, FState.ChildTabs);
  mContainer.TabOrder := FState.ContainerTab;
  Restack(mParent, ARoot, FState.Stack);
end;

class function TAtlasIdeWrap.ClassNames(AContext: TAtlasDesignerContext): TArray<string>;
var
  mSettings: TAtlasDesignerValues;
begin
  mSettings := TAtlasDesignerSettings.Current;
  Result := AContext.Tool.WrapOrder.ClassNames(cBuiltIn, mSettings.DesignerWrapInContainerClasses + ',' +
    mSettings.DesignerWrapInContainerDefaultClass);
end;

class function TAtlasIdeWrap.CanWrap: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mControls: TArray<TControl>;
begin
  Result := TAtlasDesignerAccess.Current(mEditor, mRoot) and Targets(mEditor, mRoot, mControls) and
    (Length(mControls) > 0);
end;

class function TAtlasIdeWrap.CanUnwrap: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := TAtlasDesignerAccess.Current(mEditor, mRoot) and (SelectedContainer(mEditor, mRoot) <> nil);
end;

procedure TAtlasIdeWrap.Wrap(const AClassName: string);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mControls: TArray<TControl>;
  mClass: TComponentClass;
  mName, mCaption: string;
  mContainer: TWinControl;
  mKept: TAtlasDesignerKept;
  mSurface: IAtlasDesignSurface;
begin
  if not TAtlasDesignerSettings.Current.DesignerWrapInContainer or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  if not Ready(mEditor, mRoot, AClassName, mControls, mClass) then
  begin
    Exit;
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  mKept.Add(mControls);
  mKept.Add(mControls[0].Parent);
  // Während der Abfrage kann das Formular neu geladen worden sein.
  if not AskName(Context, mClass, mRoot, mName, mCaption) or not mKept.Reported(OnMessage) then
  begin
    Exit;
  end;
  if not IsValidIdent(mName) or (mRoot.FindComponent(mName) <> nil) then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapInvalidName, [mName]));
    Exit;
  end;
  Remember(TAtlasWrapStep.Wrapped, mEditor.FileName, mControls[0].Parent, mRoot, mControls);
  mSurface := Context.Surfaces.Make(TAtlasDesignerAccess.DesignerOf(mEditor), mEditor);
  mContainer := CreateContainer(mSurface, mClass, mControls[0].Parent, mName, mCaption);
  FState.Container := mContainer.Name;
  PlaceContainer(Context, mContainer, InnerOf(mContainer), FState.ChildBounds,
    TAtlasDesignerSettings.Current.DesignerWrapInContainerPadding);
  FillContainer(Context, mRoot, mContainer, InnerOf(mContainer), FState);
  FinishWrap(Context, mRoot, mContainer.Parent, mContainer, FState);
  TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(mEditor), mRoot, [mContainer]);
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapDone, [Length(mControls), mContainer.Name]));
end;

function TAtlasIdeWrap.UnwrapTarget(const AEditor: IOTAFormEditor; ARoot: TComponent): TWinControl;
begin
  Result := SelectedContainer(AEditor, ARoot);
  if Result = nil then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerWrapNoContainer));
  end
  else if csAncestor in Result.ComponentState then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapLocked, [Result.Name]));
    Result := nil;
  end;
end;

function TAtlasIdeWrap.Dissolve(const ASurface: IAtlasDesignSurface; ARoot: TComponent;
  AContainer, AInner: TWinControl): Boolean;
var
  mIndex: Integer;
  mBounds: TArray<TRect>;
  mOffset: TPoint;
begin
  mOffset := ClientOffset(AContainer, AInner);
  mBounds := nil;
  for mIndex := 0 to High(FState.Children) do
  begin
    mBounds := mBounds + [Context.Tool.ContainerWrap.OutOfContainer(FState.ChildBounds[mIndex],
      FState.ContainerBounds, mOffset)];
  end;
  MoveTo(ARoot, AContainer.Parent, FState.Children, mBounds);
  Result := ASurface.DeleteComponent(FState.Container);
  if not Result then
  begin
    MoveTo(ARoot, AInner, FState.Children, FState.ChildBounds);
    SetTabs(Context, ARoot, FState.Children, FState.ChildTabs);
    Restack(AInner, ARoot, FState.Children);
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapLocked, [FState.Container]));
    ClearState;
  end;
end;

procedure TAtlasIdeWrap.Unwrap;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mContainer, mInner, mParent: TWinControl;
  mHandlers: TArray<string>;
  mKept: TAtlasDesignerKept;
begin
  if not TAtlasDesignerSettings.Current.DesignerWrapInContainer or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mContainer := UnwrapTarget(mEditor, mRoot);
  if mContainer = nil then
  begin
    Exit;
  end;
  mInner := InnerOf(mContainer);
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  mKept.Add(mContainer);
  mKept.Add(mInner);
  mKept.Add(mContainer.Parent);
  if not ConfirmReferences(Context, mEditor, mContainer, mInner) or not mKept.Reported(OnMessage) then
  begin
    Exit;
  end;
  mHandlers := HandlerNames(TAtlasDesignerAccess.DesignerOf(mEditor), mContainer);
  mParent := mContainer.Parent;
  Remember(TAtlasWrapStep.Unwrapped, mEditor.FileName, mParent, mRoot, OwnedControls(mInner, mRoot));
  FState.Container := mContainer.Name;
  FState.ContainerClass := TComponentClass(mContainer.ClassType);
  FState.ContainerBounds := mContainer.BoundsRect;
  FState.ContainerTab := mContainer.TabOrder;
  KeepTemplate(mContainer, mInner);
  if not Dissolve(Context.Surfaces.Make(TAtlasDesignerAccess.DesignerOf(mEditor), mEditor), mRoot, mContainer,
    mInner) then
  begin
    Exit;
  end;
  FinishUnwrap(mRoot, mParent);
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapUnwrapped, [FState.Container,
    Length(FState.Children)]));
  if Length(mHandlers) > 0 then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerWrapHandlers, [FState.Container,
      string.Join(', ', mHandlers)]));
  end;
end;

function TAtlasIdeWrap.CanUndo: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := (FState.Step <> TAtlasWrapStep.None) and TAtlasDesignerAccess.IsCurrentForm(FState.FileName) and
    TAtlasDesignerAccess.Current(mEditor, mRoot) and (ParentByName(mRoot, FState.ParentName) <> nil);
end;

procedure TAtlasIdeWrap.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSurface: IAtlasDesignSurface;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mSurface := Context.Surfaces.Wrap(TAtlasDesignerAccess.DesignerOf(mEditor));
  if mSurface = nil then
  begin
    Exit;
  end;
  if FState.Step = TAtlasWrapStep.Wrapped then
  begin
    UndoWrap(mSurface, mRoot);
  end
  else
  begin
    UndoUnwrap(mSurface, mRoot);
  end;
  ClearState;
  mSurface.Modified;
  Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerWrapUndone));
end;

end.

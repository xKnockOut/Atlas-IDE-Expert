/// <summary>Befehl „Anchors vorschlagen …“ (#727) im Menü „Anordnen“ in der IDE.</summary>
/// <remarks>
/// Für die markierten Steuerelemente, ohne Auswahl für alle des Formulars. Je Parent rechnet TAtlasAnchorSuggest mit
/// allen Geschwistern (für Reihen und Labels mit FocusControl); der Dialog (TAtlasAnchorDialog) zeigt die Vorschläge,
/// solange er offen ist, auch als Umrisse mit „L T R B“ im Designer. „Übernehmen“ setzt die angehakten, „Anchors
/// rückgängig“ stellt die alten Werte her. Füllend sind Steuerelemente, deren Klasse oder eine Vorfahrklasse in
/// designer.suggestAnchors.fillClasses steht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Anchors;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeAnchors = class(TAtlasIdeDesignerTool)
  private
    FUndoFile: string;
    FUndoNames: TArray<string>;
    FUndoAnchors: TArray<TAnchors>;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    /// <summary>Zeigt den Dialog mit den Vorschlägen und setzt die gewählten Anchors.</summary>
    procedure Execute;
    /// <summary>Lässt sich der letzte Schritt im aktuellen Formular rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Setzt die Anchors des letzten Schritts zurück.</summary>
    procedure Undo;
    /// <summary>Anchors der VCL als Menge des Vertrags.</summary>
    class function ToSet(AAnchors: TAnchors): TAtlasAnchorSet; static;
    /// <summary>Menge des Vertrags als Anchors der VCL.</summary>
    class function ToAnchors(ASet: TAtlasAnchorSet): TAnchors; static;
  end;

implementation

uses
  System.Types,
  System.TypInfo,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.AnchorDialog,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.IDE.Designer.Forms.Hosting.Outlines;

type
  /// <summary>Eine Komponente mit Vorschlag.</summary>
  TAnchorPlan = record
    Control: TControl;
    Suggestion: TAtlasAnchorSuggestion;
  end;

{ TAtlasIdeAnchors }

constructor TAtlasIdeAnchors.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
end;

/// <summary>Vorschläge für alle Kinder von AParent, die ARoot gehören.</summary>
function PlanParent(AContext: TAtlasDesignerContext; AParent: TWinControl; ARoot: TComponent;
  const ASettings: TAtlasDesignerValues): TArray<TAnchorPlan>;
var
  mControls: TArray<TControl>;
  mItems: TArray<TAtlasAnchorItem>;
  mSuggestions: TArray<TAtlasAnchorSuggestion>;
  mIndex: Integer;
  mControl: TControl;
  mPlan: TAnchorPlan;
begin
  mControls := nil;
  mItems := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if mControl.Owner <> ARoot then
    begin
      Continue;
    end;
    mControls := mControls + [mControl];
    mItems := mItems + [TAtlasAnchorItem.Create(mControl.Name, mControl.BoundsRect, mControl.Align <> alNone,
      AContext.Layout.AnchorSuggest.IsFill(TAtlasDesignerAccess.ClassChain(mControl),
      ASettings.DesignerSuggestAnchorsFillClasses), TAtlasIdeAnchors.ToSet(mControl.Anchors),
      TAtlasDesignerAccess.FocusControlName(mControl))];
  end;
  mSuggestions := AContext.Layout.AnchorSuggest.Suggest(mItems, TSize.Create(AParent.ClientWidth, AParent.ClientHeight),
    ASettings.DesignerSuggestAnchorsEdgeDistance, ASettings.DesignerSuggestAnchorsKeepExisting);
  Result := nil;
  for mIndex := 0 to High(mControls) do
  begin
    mPlan.Control := mControls[mIndex];
    mPlan.Suggestion := mSuggestions[mIndex];
    Result := Result + [mPlan];
  end;
end;

function Selected(AControl: TControl; const ASelected: TArray<TComponent>): Boolean;
var
  mComponent: TComponent;
begin
  Result := Length(ASelected) = 0;
  for mComponent in ASelected do
  begin
    Result := Result or (mComponent = AControl);
  end;
end;

/// <summary>Vorschläge für die Auswahl, ohne Auswahl für alle Steuerelemente des Formulars.</summary>
function PlanForm(AContext: TAtlasDesignerContext; ARoot: TWinControl;
  const ASelected: TArray<TComponent>): TArray<TAnchorPlan>;
var
  mSettings: TAtlasDesignerValues;
  mParents: TArray<TWinControl>;
  mParent: TWinControl;
  mPlan: TAnchorPlan;
  mIndex: Integer;
begin
  mSettings := TAtlasDesignerSettings.Current;
  mParents := [ARoot];
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    if ARoot.Components[mIndex] is TWinControl then
    begin
      mParents := mParents + [TWinControl(ARoot.Components[mIndex])];
    end;
  end;
  Result := nil;
  for mParent in mParents do
  begin
    for mPlan in PlanParent(AContext, mParent, ARoot, mSettings) do
    begin
      if Selected(mPlan.Control, ASelected) then
      begin
        Result := Result + [mPlan];
      end;
    end;
  end;
end;

function ReasonText(AReason: TAtlasAnchorReason): string;
const
  cIds: array [TAtlasAnchorReason] of TAtlasDesignerTextId = (TAtlasDesignerTextId.AnchorsReasonAligned,
    TAtlasDesignerTextId.AnchorsReasonExisting, TAtlasDesignerTextId.AnchorsReasonFill,
    TAtlasDesignerTextId.AnchorsReasonWideBottom, TAtlasDesignerTextId.AnchorsReasonWide,
    TAtlasDesignerTextId.AnchorsReasonBottomRight, TAtlasDesignerTextId.AnchorsReasonRight,
    TAtlasDesignerTextId.AnchorsReasonBottom, TAtlasDesignerTextId.AnchorsReasonRow,
    TAtlasDesignerTextId.AnchorsReasonField, TAtlasDesignerTextId.AnchorsReasonDefault);
begin
  Result := TAtlasDesignerStrings.Text(cIds[AReason]);
end;

function RowsOf(AContext: TAtlasDesignerContext; const APlans: TArray<TAnchorPlan>): TArray<TAtlasAnchorRow>;
var
  mPlan: TAnchorPlan;
  mRow: TAtlasAnchorRow;
begin
  Result := nil;
  for mPlan in APlans do
  begin
    mRow.Name := mPlan.Control.Name;
    mRow.Anchors := AContext.Layout.AnchorSuggest.Text(mPlan.Suggestion.Anchors);
    mRow.Reason := ReasonText(mPlan.Suggestion.Reason);
    mRow.Offered := mPlan.Suggestion.Changed;
    Result := Result + [mRow];
  end;
end;

function OutlinesOf(AContext: TAtlasDesignerContext; const APlans: TArray<TAnchorPlan>;
  ARoot: TWinControl): TArray<TAtlasOutline>;
var
  mPlan: TAnchorPlan;
begin
  Result := nil;
  for mPlan in APlans do
  begin
    if mPlan.Suggestion.Changed then
    begin
      Result := Result + [TAtlasOutline.Create(TAtlasDesignerAccess.BoundsInRoot(mPlan.Control, ARoot),
        mPlan.Control.Name + ': ' + AContext.Layout.AnchorSuggest.Text(mPlan.Suggestion.Anchors), False)];
    end;
  end;
end;

/// <summary>Die Vorschläge mit Haken in AChecked (gleiche Reihenfolge wie APlans).</summary>
function CheckedPlans(const APlans: TArray<TAnchorPlan>; const AChecked: TArray<Boolean>): TArray<TAnchorPlan>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(APlans) do
  begin
    if (mIndex <= High(AChecked)) and AChecked[mIndex] then
    begin
      Result := Result + [APlans[mIndex]];
    end;
  end;
end;

procedure SelectByName(const AName: string);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
begin
  if TAtlasDesignerAccess.Current(mEditor, mRoot) and (TAtlasDesignerAccess.DesignerOf(mEditor) <> nil) then
  begin
    mComponent := mRoot.FindComponent(AName);
    if mComponent <> nil then
    begin
      TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(mEditor), mRoot, [mComponent]);
    end;
  end;
end;

{ TAtlasIdeAnchors }

procedure TAtlasIdeAnchors.Execute;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mPlans: TArray<TAnchorPlan>;
  mChecked: TArray<Boolean>;
  mIndex: Integer;
  mAccepted: Boolean;
  mSelect: TProc<string>;
  mKept: TAtlasDesignerKept;
begin
  if not TAtlasDesignerSettings.Current.DesignerSuggestAnchors or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    not (mRoot is TWinControl) or (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mPlans := PlanForm(Context, TWinControl(mRoot), TAtlasDesignerAccess.Selection(mEditor, mRoot));
  if Length(mPlans) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAnchorsNone));
    Exit;
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  for mIndex := 0 to High(mPlans) do
  begin
    mKept.Add(mPlans[mIndex].Control);
  end;
  ShowOutlinesIn(TWinControl(mRoot), OutlinesOf(Context, mPlans, TWinControl(mRoot)));
  try
    // TProc<string> hat keinen const-Parameter, SelectByName schon: Delphi weist sie nicht direkt zu (E2010).
    mSelect :=
      procedure(AName: string)
      begin
        SelectByName(AName);
      end;
    mAccepted := TAtlasAnchorDialog.Execute(RowsOf(Context, mPlans), mSelect, mChecked);
  finally
    HideOutlines;
  end;
  // Während des Dialogs kann das Formular neu geladen worden sein: mPlans zeigt dann auf freigegebene Controls.
  if not mAccepted or not mKept.Reported(OnMessage) then
  begin
    Exit;
  end;
  // Ohne Haken ändert sich nichts: Rückgängig behält den vorigen Schritt, das Formular gilt nicht als geändert.
  mPlans := CheckedPlans(mPlans, mChecked);
  if Length(mPlans) = 0 then
  begin
    Exit;
  end;
  FUndoFile := mEditor.FileName;
  FUndoNames := nil;
  FUndoAnchors := nil;
  for mIndex := 0 to High(mPlans) do
  begin
    FUndoNames := FUndoNames + [mPlans[mIndex].Control.Name];
    FUndoAnchors := FUndoAnchors + [mPlans[mIndex].Control.Anchors];
    mPlans[mIndex].Control.Anchors := TAtlasIdeAnchors.ToAnchors(mPlans[mIndex].Suggestion.Anchors);
  end;
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerAnchorsDone, [Length(FUndoNames)]));
end;

function TAtlasIdeAnchors.CanUndo: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := (Length(FUndoNames) > 0) and TAtlasDesignerAccess.Current(mEditor, mRoot) and
    TPathKeys.Same(mEditor.FileName, FUndoFile);
end;

procedure TAtlasIdeAnchors.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mIndex: Integer;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FUndoNames) do
  begin
    mComponent := mRoot.FindComponent(FUndoNames[mIndex]);
    if mComponent is TControl then
    begin
      TControl(mComponent).Anchors := FUndoAnchors[mIndex];
    end;
  end;
  FUndoNames := nil;
  FUndoAnchors := nil;
  if TAtlasDesignerAccess.DesignerOf(mEditor) <> nil then
  begin
    TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  end;
  Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerAnchorsUndone));
end;

class function TAtlasIdeAnchors.ToSet(AAnchors: TAnchors): TAtlasAnchorSet;
begin
  Result := [];
  if akLeft in AAnchors then
  begin
    Include(Result, TAtlasAnchorSide.Left);
  end;
  if akTop in AAnchors then
  begin
    Include(Result, TAtlasAnchorSide.Top);
  end;
  if akRight in AAnchors then
  begin
    Include(Result, TAtlasAnchorSide.Right);
  end;
  if akBottom in AAnchors then
  begin
    Include(Result, TAtlasAnchorSide.Bottom);
  end;
end;

class function TAtlasIdeAnchors.ToAnchors(ASet: TAtlasAnchorSet): TAnchors;
begin
  Result := [];
  if TAtlasAnchorSide.Left in ASet then
  begin
    Include(Result, akLeft);
  end;
  if TAtlasAnchorSide.Top in ASet then
  begin
    Include(Result, akTop);
  end;
  if TAtlasAnchorSide.Right in ASet then
  begin
    Include(Result, akRight);
  end;
  if TAtlasAnchorSide.Bottom in ASet then
  begin
    Include(Result, akBottom);
  end;
end;

end.

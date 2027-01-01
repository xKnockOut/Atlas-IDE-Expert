/// <summary>Steuerelemente in einen vorhandenen Container verschieben in der IDE.</summary>
/// <remarks>
/// Steuerelemente in einen vorhandenen Container verschieben (#2565, designer.structureReparent) in der IDE: per
/// Ziehen im Fenster „Atlas-Struktur“ und über „In Container verschieben …“ im Menü „Anordnen“. Lage, Anker-Befunde,
/// alClient und TabOrder rechnet TAtlasReparent (über IAtlasReparent); hier geht es um den Designer:
/// - Was wandert: Gehört das gezogene Steuerelement zur Auswahl des Designers, die ganze Auswahl im selben Parent,
///   sonst nur es. Geerbte (csAncestor) und solche aus Frame-Instanzen (Owner ist nicht das Formular) sind gesperrt.
/// - Ziel: ein TWinControl des Formulars (oder das Formular), das Steuerelemente aufnimmt (csAcceptsControls), keine
///   Frame-Instanz, nicht geerbt gesperrt, nicht das bisherige Parent, keins der Steuerelemente und keins ihrer Kinder.
///   Ein TPageControl selbst nimmt nichts auf, seine Registerseiten schon.
/// - Umhängen: Parent setzen (nicht Ausschneiden und Einfügen), dann die Lage aus dem Plan; Name, Ereignisse und
///   Verweise (FocusControl, ActiveControl) bleiben damit erhalten. Ein alTop-Steuerelement reiht sich über seine neue
///   Lage ein. Danach die TabOrder im Ziel aufsteigend; die Lücke im alten Parent schließt die VCL.
/// - Ein Designer.Modified am Ende: Das Rückgängig des Designers (#1887) nimmt das Verschieben als einen Schritt.
/// Lagen werden über den Bildschirm verglichen (Client-Ursprung), damit Rahmen und Beschriftung einer GroupBox
/// mitzählen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Reparent;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeReparent = class(TAtlasIdeDesignerTool)
  private
    /// <summary>Steuerelemente zu AStart (Auswahl oder nur AStart); leer, wenn gesperrt.</summary>
    class function Moving(const AEditor: IOTAFormEditor; ARoot: TComponent; const AStart: string): TArray<TControl>;
      static;
    /// <summary>Container AName in ARoot; nil, wenn es keinen gibt.</summary>
    class function TargetOf(ARoot: TComponent; const AName: string): TWinControl; static;
    /// <summary>Dürfen AControls nach ATarget (Container des Formulars, kein eingebetteter Frame, kein
    /// TPageControl)?</summary>
    class function Fits(AContext: TAtlasDesignerContext; ARoot: TComponent; const AControls: TArray<TControl>;
      ATarget: TWinControl): Boolean; static;
    /// <summary>Container des Formulars, die AControls aufnehmen können.</summary>
    class function Targets(AContext: TAtlasDesignerContext; ARoot: TComponent;
      const AControls: TArray<TControl>): TArray<TWinControl>; static;
    /// <summary>Hängt AControls nach dem Plan in den Container um.</summary>
    procedure Apply(const AEditor: IOTAFormEditor; ARoot: TComponent; const AControls: TArray<TControl>;
      ATarget: TWinControl);
  public
    /// <summary>Ist das Umhängen eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Darf AStart (samt Auswahl) nach ATarget?</summary>
    class function CanMove(AContext: TAtlasDesignerContext; const AStart, ATarget: string): Boolean; static;
    /// <summary>Gibt es eine Auswahl, die sich verschieben lässt?</summary>
    class function CanMoveSelection: Boolean; static;
    /// <summary>AStart (samt Auswahl) nach ATarget.</summary>
    procedure Move(const AStart, ATarget: string);
    /// <summary>Auswahl in einen Container, den der Benutzer aus einer Liste wählt.</summary>
    procedure MoveSelection;
    /// <summary>Move mit einem Objekt nur für diesen Aufruf (Ziehen im Fenster „Atlas-Struktur“).</summary>
    class procedure MoveOnce(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
      const AStart, ATarget: string); static;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  Vcl.ComCtrls,
  DesignIntf,
  Atlas.Vcl.Forms.Choice,
  Atlas.IDE.Designer.Forms.Contract.Reparent,
  Atlas.IDE.Designer.Forms.Contract.TabOrder,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Anchors,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

const
  /// <summary>Abstand zum Rand des Ziels, wenn die alte Lage nicht hineinpasst (logische Pixel).</summary>
  cMargin = 8;
  cBasePpi = 96;
  cNoteTexts: array[TAtlasReparentNoteKind] of TAtlasDesignerTextId = (
    TAtlasDesignerTextId.DesignerReparentAnchorRight, TAtlasDesignerTextId.DesignerReparentAnchorBottom,
    TAtlasDesignerTextId.DesignerReparentSecondClient);

{ Hilfen }

/// <summary>Umhängbar: Steuerelement des Formulars mit Parent, nicht geerbt.</summary>
function Movable(AComponent, ARoot: TComponent): Boolean;
begin
  Result := (AComponent is TControl) and (AComponent <> ARoot) and (AComponent.Owner = ARoot) and
    (TControl(AComponent).Parent <> nil) and not (csAncestor in AComponent.ComponentState) and
    not (csInline in AComponent.ComponentState);
end;

/// <summary>Lage auf dem Bildschirm.</summary>
function ScreenBounds(AControl: TControl): TRect;
var
  mTopLeft: TPoint;
begin
  mTopLeft := AControl.Parent.ClientToScreen(AControl.BoundsRect.TopLeft);
  Result := Rect(mTopLeft.X, mTopLeft.Y, mTopLeft.X + AControl.Width, mTopLeft.Y + AControl.Height);
end;

function ClientOnScreen(AControl: TWinControl): TRect;
var
  mTopLeft: TPoint;
begin
  mTopLeft := AControl.ClientToScreen(Point(0, 0));
  Result := Rect(mTopLeft.X, mTopLeft.Y, mTopLeft.X + AControl.ClientWidth, mTopLeft.Y + AControl.ClientHeight);
end;

/// <summary>Align der VCL ohne VCL im Vertrag.</summary>
function AlignOf(AAlign: TAlign): TAtlasReparentAlign;
begin
  case AAlign of
    alTop:
      Result := TAtlasReparentAlign.Top;
    alBottom:
      Result := TAtlasReparentAlign.Bottom;
    alLeft:
      Result := TAtlasReparentAlign.Left;
    alRight:
      Result := TAtlasReparentAlign.Right;
    alClient:
      Result := TAtlasReparentAlign.Client;
    alCustom:
      Result := TAtlasReparentAlign.Custom;
  else
    Result := TAtlasReparentAlign.None;
  end;
end;

function ItemOf(AControl: TControl): TAtlasReparentItem;
begin
  Result := TAtlasReparentItem.Create(AControl.Name, ScreenBounds(AControl),
    TAtlasIdeAnchors.ToSet(AControl.Anchors), AlignOf(AControl.Align),
    TAtlasDesignerAccess.TabOf(AControl));
end;

/// <summary>Ziel und seine Eltern bis zur Wurzel, als Namen.</summary>
function ChainOf(ATarget: TWinControl; ARoot: TComponent): TArray<string>;
var
  mControl: TWinControl;
begin
  Result := nil;
  mControl := ATarget;
  while mControl <> nil do
  begin
    Result := Result + [mControl.Name];
    if mControl = ARoot then
    begin
      Break;
    end;
    mControl := mControl.Parent;
  end;
end;

function DisplayName(AControl: TControl): string;
begin
  Result := AControl.Name + ': ' + AControl.ClassName;
end;

{ TAtlasIdeReparent }

class function TAtlasIdeReparent.Enabled: Boolean;
begin
  Result := TAtlasDesignerSettings.Current.DesignerStructureReparent;
end;

class function TAtlasIdeReparent.Moving(const AEditor: IOTAFormEditor; ARoot: TComponent;
  const AStart: string): TArray<TControl>;
var
  mStart, mComponent: TComponent;
begin
  Result := nil;
  mStart := TAtlasDesignerAccess.ComponentNamed(ARoot, AStart);
  if not Movable(mStart, ARoot) then
  begin
    Exit;
  end;
  Result := [TControl(mStart)];
  for mComponent in TAtlasDesignerAccess.Selection(AEditor, ARoot) do
  begin
    if mComponent = mStart then
    begin
      Result := nil;
      Break;
    end;
  end;
  if Result <> nil then
  begin
    Exit;
  end;
  for mComponent in TAtlasDesignerAccess.Selection(AEditor, ARoot) do
  begin
    if Movable(mComponent, ARoot) and (TControl(mComponent).Parent = TControl(mStart).Parent) then
    begin
      Result := Result + [TControl(mComponent)];
    end;
  end;
end;

class function TAtlasIdeReparent.TargetOf(ARoot: TComponent; const AName: string): TWinControl;
var
  mComponent: TComponent;
begin
  Result := nil;
  mComponent := TAtlasDesignerAccess.ComponentNamed(ARoot, AName);
  if mComponent is TWinControl then
  begin
    Result := TWinControl(mComponent);
  end;
end;

class function TAtlasIdeReparent.Fits(AContext: TAtlasDesignerContext; ARoot: TComponent;
  const AControls: TArray<TControl>; ATarget: TWinControl): Boolean;
begin
  Result := (Length(AControls) > 0) and (ATarget <> nil) and (csAcceptsControls in ATarget.ControlStyle) and
    ((ATarget = ARoot) or ((ATarget.Owner = ARoot) and not (csInline in ATarget.ComponentState) and
    not (csAncestor in ATarget.ComponentState))) and not (ATarget is TPageControl);
  Result := Result and AContext.Layout.Reparent.CanTarget(TAtlasDesignerAccess.NamesOf(AControls),
    ChainOf(ATarget, ARoot), AControls[0].Parent.Name);
end;

class function TAtlasIdeReparent.Targets(AContext: TAtlasDesignerContext; ARoot: TComponent;
  const AControls: TArray<TControl>): TArray<TWinControl>;
var
  mIndex: Integer;
begin
  Result := nil;
  if (ARoot is TWinControl) and Fits(AContext, ARoot, AControls, TWinControl(ARoot)) then
  begin
    Result := [TWinControl(ARoot)];
  end;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    if (ARoot.Components[mIndex] is TWinControl) and Fits(AContext, ARoot, AControls,
      TWinControl(ARoot.Components[mIndex])) then
    begin
      Result := Result + [TWinControl(ARoot.Components[mIndex])];
    end;
  end;
end;

class function TAtlasIdeReparent.CanMove(AContext: TAtlasDesignerContext; const AStart, ATarget: string): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := Enabled and TAtlasDesignerAccess.Current(mEditor, mRoot) and
    Fits(AContext, mRoot, Moving(mEditor, mRoot, AStart), TargetOf(mRoot, ATarget));
end;

class function TAtlasIdeReparent.CanMoveSelection: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
begin
  Result := Enabled and TAtlasDesignerAccess.Current(mEditor, mRoot);
  if Result then
  begin
    mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
    Result := (Length(mSelected) > 0) and Movable(mSelected[0], mRoot);
  end;
end;

procedure TAtlasIdeReparent.Apply(const AEditor: IOTAFormEditor; ARoot: TComponent; const AControls: TArray<TControl>;
  ATarget: TWinControl);
var
  mMoving, mExisting: TArray<TAtlasReparentItem>;
  mPlan: TAtlasReparentPlan;
  mNote: TAtlasReparentNote;
  mIndex: Integer;
  mControl: TControl;
  mAssignment: TAtlasTabAssignment;
  mComponent: TComponent;
  mSelected: TArray<TComponent>;
begin
  mMoving := nil;
  for mControl in AControls do
  begin
    mMoving := mMoving + [ItemOf(mControl)];
  end;
  mExisting := nil;
  for mIndex := 0 to ATarget.ControlCount - 1 do
  begin
    if not TAtlasDesignerAccess.Includes(AControls, ATarget.Controls[mIndex]) then
    begin
      mExisting := mExisting + [ItemOf(ATarget.Controls[mIndex])];
    end;
  end;
  mPlan := Context.Layout.Reparent.Plan(mMoving, mExisting, ClientOnScreen(ATarget),
    MulDiv(cMargin, TAtlasDesignerAccess.PpiOf(ARoot), cBasePpi), ATarget.UseRightToLeftAlignment);
  for mNote in mPlan.Notes do
  begin
    Say(TAtlasDesignerStrings.Fmt(cNoteTexts[mNote.Kind], [mNote.Name, ATarget.Name]));
  end;
  if mPlan.Blocked then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AControls) do
  begin
    AControls[mIndex].Parent := ATarget;
    AControls[mIndex].BoundsRect := mPlan.Bounds[mIndex];
  end;
  for mAssignment in mPlan.TabOrders do
  begin
    mComponent := TAtlasDesignerAccess.ComponentNamed(ARoot, mAssignment.Name);
    if (mComponent is TWinControl) and (TWinControl(mComponent).Parent = ATarget) then
    begin
      TWinControl(mComponent).TabOrder := mAssignment.Order;
    end;
  end;
  mSelected := nil;
  for mControl in AControls do
  begin
    mSelected := mSelected + [mControl];
  end;
  TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(AEditor), ARoot, mSelected);
  TAtlasDesignerAccess.DesignerOf(AEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerReparentDone, [Length(AControls), ATarget.Name]));
end;

procedure TAtlasIdeReparent.Move(const AStart, ATarget: string);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mControls: TArray<TControl>;
  mTarget: TWinControl;
begin
  if not Enabled or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mControls := Moving(mEditor, mRoot, AStart);
  mTarget := TargetOf(mRoot, ATarget);
  if Length(mControls) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerReparentNoSelection));
  end
  else if not Fits(Context, mRoot, mControls, mTarget) then
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerReparentInvalid, [ATarget]));
  end
  else
  begin
    Apply(mEditor, mRoot, mControls, mTarget);
  end;
end;

procedure TAtlasIdeReparent.MoveSelection;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
  mControls: TArray<TControl>;
  mTargets: TArray<TWinControl>;
  mNames: TArray<string>;
  mTarget: TWinControl;
  mIndex: Integer;
  mKept: TAtlasDesignerKept;
begin
  if not Enabled or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  mControls := nil;
  if Length(mSelected) > 0 then
  begin
    mControls := Moving(mEditor, mRoot, mSelected[0].Name);
  end;
  if Length(mControls) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerReparentNoSelection));
    Exit;
  end;
  mTargets := Targets(Context, mRoot, mControls);
  if Length(mTargets) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerReparentNoTarget));
    Exit;
  end;
  mNames := nil;
  for mTarget in mTargets do
  begin
    mNames := mNames + [DisplayName(mTarget)];
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  mKept.Add(mControls);
  mIndex := -1;
  // Während der Auswahl kann das Formular neu geladen worden sein.
  if not TAtlasChoiceDialog.Execute(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerReparentTitle),
    TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerReparentPrompt, [Length(mControls)]), mNames, mIndex) or
    (mIndex < 0) or not mKept.Reported(OnMessage) then
  begin
    Exit;
  end;
  mTarget := TargetOf(mRoot, mTargets[mIndex].Name);
  if Fits(Context, mRoot, mControls, mTarget) then
  begin
    Apply(mEditor, mRoot, mControls, mTarget);
  end;
end;

class procedure TAtlasIdeReparent.MoveOnce(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
  const AStart, ATarget: string);
var
  mReparent: TAtlasIdeReparent;
begin
  mReparent := TAtlasIdeReparent.Create(AContext, AOnMessage);
  try
    mReparent.Move(AStart, ATarget);
  finally
    mReparent.Free;
  end;
end;

end.

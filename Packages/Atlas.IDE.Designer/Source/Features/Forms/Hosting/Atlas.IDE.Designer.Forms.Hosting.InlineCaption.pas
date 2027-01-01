/// <summary>Beschriftung direkt im Designer bearbeiten (#748) in der IDE.</summary>
/// <remarks>
/// - F2 (designer.inlineCaption.key) auf der markierten Komponente oder ein
///   langsamer Doppelklick (designer.inlineCaption.slowDoubleClick: ein Klick
///   auf die schon markierte Komponente, ohne Ziehen, nach dem kein
///   Doppelklick folgt) öffnet das Eingabefeld (TAtlasCaptionEditor) über
///   ihrem Text. Der normale Doppelklick bleibt bei der IDE.
/// - Die Eigenschaft wählt IAtlasInlineCaption.PropertyFor mit
///   designer.inlineCaption.properties; bei DB-Grids der Titel der Spalte
///   unter dem Mauszeiger. Ohne passende Eigenschaft bleibt F2 bei der IDE.
/// - Tab übernimmt und öffnet die nächste Komponente in Tab-Reihenfolge
///   (IAtlasInlineCaption.Order), Umschalt+Tab die vorige; Strg+H tauscht
///   Text und TextHint.
/// - Nach dem Übernehmen: mit designer.inlineCaption.autoWidth die Breite
///   nach #730, doppelte Tastenkürzel im selben Container kurz rot umrandet.
///   Jede Übernahme ist ein Schritt für „Beschriftung rückgängig“.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.InlineCaption;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.AppEvnts,
  Atlas.IDE.Designer.Forms.Contract.InlineCaption,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.LifeMark,
  Atlas.IDE.Designer.Forms.Hosting.CaptionEditor,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeInlineCaption = class;

  /// <summary>F2 (einstellbar), solange der Designer den Fokus hat und eine Komponente mit Text markiert ist.</summary>
  TAtlasCaptionKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdeInlineCaption;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  /// <summary>Die Komponente in Bearbeitung bzw. die zuletzt geklickte.</summary>
  TAtlasCaptionSpot = record
    Component: string;
    Path: string;
    Point: TPoint;
    Armed: Boolean;
  end;

  TAtlasIdeInlineCaption = class(TAtlasIdeDesignerTool)
  private
    /// <summary>Endet mit dem Werkzeug; danach tut Eingereihtes nichts mehr.</summary>
    FLife: IAtlasLifeMark;
    FKeys: TAtlasCaptionKeys;
    FEvents: TApplicationEvents;
    FEditor: TAtlasCaptionEditor;
    FClickTimer: TTimer;
    FHideTimer: TTimer;
    FClick: TAtlasCaptionSpot;
    FEdit: TAtlasCaptionSpot;
    /// <summary>Formular und Komponente beim Öffnen der Eingabe: Bis zur Übernahme kann ein anderes aktiv sein.
    /// </summary>
    FKept: TAtlasDesignerKept;
    /// <summary>Text beim Öffnen der Eingabe.</summary>
    FOpened: string;
    FUndo: TAtlasCaptionHistory;
    /// <summary>Markierte Komponente AComponent und die Eigenschaft APath für ihren Text; False ohne.</summary>
    function Target(out AComponent: TComponent; out APath: string): Boolean;
    /// <summary>Öffnet das Eingabefeld für APath von AComponent an APoint.</summary>
    procedure OpenFor(AComponent: TComponent; const APath: string; const APoint: TPoint);
    /// <summary>Reiht das Ende der Eingabe nach dem laufenden Ereignis ein.</summary>
    procedure Queue(AEnd: TAtlasCaptionEnd; const AText: string);
    /// <summary>Eingabe beendet: übernehmen und je nach AEnd weiter zur nächsten Komponente.</summary>
    procedure Done(AEnd: TAtlasCaptionEnd; const AText: string);
    /// <summary>Schreibt AText in die Komponente.</summary>
    procedure Apply(const AText: string);
    /// <summary>Passt die Breite von AControl an den neuen Text an, wenn eingestellt.</summary>
    procedure FitWidth(AControl: TControl; ARoot: TComponent; var AChange: TAtlasCaptionChange);
    /// <summary>Markiert Komponenten mit demselben Tastenkürzel.</summary>
    procedure ShowDuplicates(AControl: TControl; ARoot: TComponent);
    /// <summary>Wechselt zur nächsten (ABack: vorherigen) Komponente mit Text.</summary>
    procedure Move(ABack: Boolean);
    /// <summary>Langsamer Doppelklick im Designer öffnet die Eingabe, wenn eingestellt.</summary>
    procedure AppMessage(var AMsg: TMsg; var AHandled: Boolean);
    /// <summary>Maustaste gedrückt: Klick vormerken.</summary>
    procedure MouseDown;
    /// <summary>Maustaste losgelassen: zweiter Klick ohne Ziehen öffnet die Eingabe nach der Wartezeit.</summary>
    procedure MouseUp;
    /// <summary>Wartezeit vorbei: Eingabe öffnen, wenn die Komponente noch gewählt ist.</summary>
    procedure ClickTick(Sender: TObject);
    /// <summary>Blendet die Markierungen aus.</summary>
    procedure HideTick(Sender: TObject);
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Beschriftung der markierten Komponente bearbeiten (F2, Menü).</summary>
    procedure Edit;
    /// <summary>Hat die markierte Komponente eine Beschriftung?</summary>
    function CanEdit: Boolean;
    /// <summary>Lässt sich der letzte Schritt im aktuellen Formular rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Letzte Übernahme zurücknehmen.</summary>
    procedure Undo;
    /// <summary>Taste an- oder abmelden (Einstellungen, Designer gezeigt).</summary>
    procedure UpdateKeys(AWanted: Boolean);
  end;

implementation

uses
  Winapi.Messages,
  System.Math,
  System.TypInfo,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.FitText,
  Atlas.IDE.Designer.Forms.Hosting.FormTextProps,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Designer.Forms.Hosting.Outlines;

const
  cKeyPriority = 50;
  cIndicatorWidth = 11;
  cDuplicateMs = 1500;
  cBandExtra = 6;
  cGroupIndent = 8;
  /// <summary>Punkt außerhalb jedes Grids: erste Spalte.</summary>
  cNoPoint: TPoint = (X: -30000; Y: -30000);

type
  /// <summary>Zugriff auf das geschützte TControl.Font (Delphi: E2362, FPC nimmt es an).</summary>
  TControlAccess = class(TControl);

function IsTextProp(AObject: TObject; const AName: string): Boolean;
begin
  Result := IsPublishedProp(AObject, AName) and (PropType(AObject, AName) in [tkString, tkLString, tkWString,
    tkUString]);
end;

function FlagOf(AObject: TObject; const AName: string): Boolean;
begin
  Result := IsPublishedProp(AObject, AName) and (PropType(AObject, AName) = tkEnumeration) and
    (GetOrdProp(AObject, AName) <> 0);
end;

function ObjectOf(AObject: TObject; const AName: string): TObject;
begin
  Result := nil;
  if IsPublishedProp(AObject, AName) and (PropType(AObject, AName) = tkClass) then
  begin
    Result := GetObjectProp(AObject, AName);
  end;
end;

/// <summary>Titel der Spalte unter AScreen (Client des Grids); AIndex 0, wenn keine getroffen ist, -1 ohne
/// Spalten.</summary>
function GridTitle(AContext: TAtlasDesignerContext; AGrid: TControl; const AScreen: TPoint; out AIndex: Integer): TRect;
var
  mColumns: TObject;
  mWidths: TArray<Integer>;
  mItem: TCollectionItem;
  mOptions: string;
  mStart, mLine, mLeft: Integer;
begin
  AIndex := -1;
  Result := TRect.Empty;
  mColumns := ObjectOf(AGrid, 'Columns');
  if not (mColumns is TCollection) or (TCollection(mColumns).Count = 0) then
  begin
    Exit;
  end;
  mWidths := nil;
  for mItem in TCollection(mColumns) do
  begin
    mWidths := mWidths + [GetOrdProp(mItem, 'Width')];
  end;
  mOptions := '';
  if IsPublishedProp(AGrid, 'Options') then
  begin
    mOptions := GetSetProp(AGrid, 'Options');
  end;
  mStart := Ord(mOptions.Contains('dgIndicator')) * MulDiv(cIndicatorWidth, AGrid.CurrentPPI, 96);
  mLine := Ord(mOptions.Contains('dgColLines'));
  AIndex := Max(0, AContext.Tool.InlineCaption.ColumnAt(AGrid.ScreenToClient(AScreen).X, mWidths, mStart, mLine));
  mLeft := AContext.Tool.CaptionLayout.ColumnLeft(mWidths, mStart, mLine, AIndex);
  Result := Rect(mLeft, 0, mLeft + mWidths[AIndex],
    Abs(TControlAccess(AGrid).Font.Height) + MulDiv(cBandExtra, AGrid.CurrentPPI, 96));
end;

function PathAt(AContext: TAtlasDesignerContext; AComponent: TComponent; const AScreen: TPoint): string;
var
  mIndex: Integer;
begin
  Result := '';
  if not (AComponent is TControl) then
  begin
    Exit;
  end;
  Result := AContext.Tool.InlineCaption.PropertyFor(TAtlasDesignerAccess.ClassChain(AComponent),
    IsTextProp(AComponent, 'Caption'), TAtlasDesignerSettings.Current.DesignerInlineCaptionProperties);
  if Pos('*', Result) > 0 then
  begin
    GridTitle(AContext, TControl(AComponent), AScreen, mIndex);
    Result := '';
    if mIndex >= 0 then
    begin
      Result := AContext.Tool.InlineCaption.ColumnPath(mIndex);
    end;
  end;
end;

/// <summary>Steuerelement, das den Text zeigt: EditLabel bei TLabeledEdit, sonst die Komponente.</summary>
function HolderOf(AControl: TControl; const APath: string): TControl;
begin
  Result := AControl;
  if APath.StartsWith('EditLabel.', True) and (ObjectOf(AControl, 'EditLabel') is TControl) then
  begin
    Result := TControl(ObjectOf(AControl, 'EditLabel'));
  end;
end;

function ScreenRect(AControl: TControl): TRect;
begin
  Result := TRect.Empty;
  if AControl.Parent <> nil then
  begin
    Result := AControl.BoundsRect;
    Result.SetLocation(AControl.Parent.ClientToScreen(Result.TopLeft));
  end;
end;

/// <summary>Lage des Eingabefelds auf dem Bildschirm: über dem Text, nicht über der ganzen Komponente.</summary>
function EditorRect(AContext: TAtlasDesignerContext; AHolder: TControl; const APath: string;
  const APoint: TPoint): TRect;
var
  mBand, mIndex: Integer;
  mKind: TAtlasCaptionHolder;
begin
  if AContext.Tool.CaptionLayout.IsColumn(APath) then
  begin
    Result := GridTitle(AContext, AHolder, APoint, mIndex);
    Result.SetLocation(AHolder.ClientToScreen(Result.TopLeft));
    Exit;
  end;
  mBand := Abs(TControlAccess(AHolder).Font.Height) + MulDiv(cBandExtra, AHolder.CurrentPPI, 96);
  mKind := TAtlasCaptionHolder.Other;
  if AHolder is TCustomGroupBox then
  begin
    mKind := TAtlasCaptionHolder.GroupBox;
  end
  else if AHolder is TTabSheet then
  begin
    mKind := TAtlasCaptionHolder.TabSheet;
  end
  else if (AHolder is TCustomLabel) or (AHolder is TCustomEdit) then
  begin
    mKind := TAtlasCaptionHolder.TextControl;
  end;
  Result := AContext.Tool.CaptionLayout.EditorBand(ScreenRect(AHolder), mKind, mBand, cGroupIndent);
end;

function AlignmentOf(AHolder: TControl): TAlignment;
begin
  Result := taLeftJustify;
  if AHolder is TButton then
  begin
    Result := taCenter;
  end
  else if IsPublishedProp(AHolder, 'Alignment') and (PropType(AHolder, 'Alignment') = tkEnumeration) then
  begin
    Result := TAlignment(Min(GetOrdProp(AHolder, 'Alignment'), Ord(High(TAlignment))));
  end;
end;

function FontOf(AContext: TAtlasDesignerContext; AHolder: TControl; const APath: string): TFont;
var
  mObject: TObject;
begin
  Result := TControlAccess(AHolder).Font;
  if AContext.Tool.CaptionLayout.IsColumn(APath) then
  begin
    mObject := ObjectOf(AHolder, 'TitleFont');
    if mObject is TFont then
    begin
      Result := TFont(mObject);
    end;
  end;
end;

function TabPathOf(AControl: TControl; ARoot: TComponent): TArray<Integer>;
var
  mControl: TControl;
begin
  Result := nil;
  if not (AControl is TWinControl) then
  begin
    Exit;
  end;
  mControl := AControl;
  while (mControl <> nil) and (mControl <> ARoot) do
  begin
    if mControl is TWinControl then
    begin
      Insert(TWinControl(mControl).TabOrder, Result, 0);
    end;
    mControl := mControl.Parent;
  end;
end;

function Stops(AContext: TAtlasDesignerContext; ARoot: TComponent): TArray<TAtlasCaptionStop>;
var
  mIndex: Integer;
  mControl: TControl;
  mFocus: TObject;
  mFocusName: string;
  mBounds: TRect;
begin
  Result := nil;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    if not (ARoot.Components[mIndex] is TControl) or (PathAt(AContext, ARoot.Components[mIndex], cNoPoint) = '') then
    begin
      Continue;
    end;
    mControl := TControl(ARoot.Components[mIndex]);
    mFocus := ObjectOf(mControl, 'FocusControl');
    mFocusName := '';
    if mFocus is TComponent then
    begin
      mFocusName := TComponent(mFocus).Name;
    end;
    mBounds := TRect.Empty;
    if ARoot is TWinControl then
    begin
      mBounds := TAtlasDesignerAccess.BoundsInRoot(mControl, TWinControl(ARoot));
    end;
    Result := Result + [TAtlasCaptionStop.Create(mControl.Name, TAtlasDesignerAccess.ParentNameOf(mControl, ARoot),
      TabPathOf(mControl, ARoot), mFocusName, mBounds.Top, mBounds.Left)];
  end;
end;

function Selected(out AEditor: IOTAFormEditor; out ARoot: TComponent; out AComponent: TComponent): Boolean;
var
  mSelection: TArray<TComponent>;
begin
  AComponent := nil;
  Result := TAtlasDesignerAccess.Current(AEditor, ARoot);
  if Result then
  begin
    mSelection := TAtlasDesignerAccess.Selection(AEditor, ARoot);
    Result := Length(mSelection) = 1;
    if Result then
    begin
      AComponent := mSelection[0];
    end;
  end;
end;

{ TAtlasCaptionKeys }

function TAtlasCaptionKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mShortCut: Integer;
begin
  mShortCut := TAtlasSettings.Current.DesignerInlineCaptionKey;
  Result := TAtlasSettings.Current.DesignerInlineCaption and (mShortCut <> 0) and
    (ShortCut(AKey, AShift) = TShortCut(mShortCut)) and TAtlasDesignerAccess.Focused and
    FOwner.CanEdit;
end;

procedure TAtlasCaptionKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mOwner: TAtlasIdeInlineCaption;
begin
  mOwner := FOwner;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      mOwner.Edit;
    end);
end;

{ TAtlasIdeInlineCaption }

constructor TAtlasIdeInlineCaption.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FLife := TAtlasLifeMark.Create;
  FKeys := TAtlasCaptionKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
  FClickTimer := TTimer.Create(nil);
  FClickTimer.Enabled := False;
  FClickTimer.OnTimer := ClickTick;
  FHideTimer := TTimer.Create(nil);
  FHideTimer.Enabled := False;
  FHideTimer.Interval := cDuplicateMs;
  FHideTimer.OnTimer := HideTick;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnMessage := AppMessage;
end;

destructor TAtlasIdeInlineCaption.Destroy;
begin
  if FLife <> nil then
  begin
    FLife.Finish;
  end;
  if FEvents <> nil then
  begin
    FEvents.OnMessage := nil;
  end;
  if FKeys <> nil then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  FEvents.Free;
  FHideTimer.Free;
  FClickTimer.Free;
  FEditor.Free;
  FKeys.Free;
  inherited Destroy;
end;

function TAtlasIdeInlineCaption.Target(out AComponent: TComponent; out APath: string): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  APath := '';
  Result := TAtlasSettings.Current.DesignerInlineCaption and Selected(mEditor, mRoot, AComponent);
  if Result then
  begin
    APath := PathAt(Context, AComponent, Mouse.CursorPos);
    Result := APath <> '';
  end;
end;

procedure TAtlasIdeInlineCaption.OpenFor(AComponent: TComponent; const APath: string; const APoint: TPoint);
var
  mText: string;
  mHolder: TControl;
  mSelf: TAtlasIdeInlineCaption;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  if not (AComponent is TControl) or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    not TAtlasFormTextProps.Read(AComponent, APath, mText) then
  begin
    Exit;
  end;
  FKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  FKept.Add(AComponent);
  FOpened := mText;
  FEdit.Component := AComponent.Name;
  FEdit.Path := APath;
  FEdit.Point := APoint;
  mHolder := HolderOf(TControl(AComponent), APath);
  if FEditor = nil then
  begin
    FEditor := TAtlasCaptionEditor.CreateEditor(nil, OwnerWindow, IdeColors, Context);
  end;
  mSelf := Self;
  FEditor.Open(EditorRect(Context, mHolder, APath, APoint), FontOf(Context, mHolder, APath), AlignmentOf(mHolder),
    mText, Context.Tool.InlineCaption.CanBreak(FlagOf(mHolder, 'WordWrap'), mText),
    procedure(AEnd: TAtlasCaptionEnd; const AText: string)
    begin
      mSelf.Queue(AEnd, AText);
    end);
end;

procedure TAtlasIdeInlineCaption.Queue(AEnd: TAtlasCaptionEnd; const AText: string);
var
  mText: string;
begin
  // Erst nach dem Tastendruck im Eingabefeld: dann darf es sich neu öffnen.
  mText := AText;
  TAtlasLifeMark.Later(FLife,
    procedure
    begin
      Done(AEnd, mText);
    end);
end;

procedure TAtlasIdeInlineCaption.Done(AEnd: TAtlasCaptionEnd; const AText: string);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mComponent: TComponent;
begin
  if AEnd = TAtlasCaptionEnd.Cancel then
  begin
    Exit;
  end;
  if not FKept.Holds then
  begin
    // Eine gleichnamige Komponente im jetzt aktiven Formular ist nicht gemeint.
    if AText <> FOpened then
    begin
      Say(TAtlasDesignerKept.LostText);
    end;
    Exit;
  end;
  Apply(AText);
  if AEnd in [TAtlasCaptionEnd.CommitNext, TAtlasCaptionEnd.CommitBack] then
  begin
    Move(AEnd = TAtlasCaptionEnd.CommitBack);
  end
  else if (AEnd = TAtlasCaptionEnd.Toggle) and TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    mComponent := mRoot.FindComponent(FEdit.Component);
    if mComponent <> nil then
    begin
      OpenFor(mComponent, Context.Tool.InlineCaption.Toggled(FEdit.Path), FEdit.Point);
    end;
  end;
end;

procedure TAtlasIdeInlineCaption.Apply(const AText: string);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mChange: TAtlasCaptionChange;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mComponent := mRoot.FindComponent(FEdit.Component);
  if (mComponent = nil) or not TAtlasFormTextProps.Read(mComponent, FEdit.Path, mChange.OldText) or
    (mChange.OldText = AText) or not TAtlasFormTextProps.Write(mComponent, FEdit.Path, AText) then
  begin
    Exit;
  end;
  mChange.FormFile := mEditor.FileName;
  mChange.Component := FEdit.Component;
  mChange.Path := FEdit.Path;
  mChange.Resized := False;
  FitWidth(TControl(mComponent), mRoot, mChange);
  FUndo.Push(mChange);
  if TAtlasDesignerAccess.DesignerOf(mEditor) <> nil then
  begin
    TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  end;
  ShowDuplicates(TControl(mComponent), mRoot);
end;

procedure TAtlasIdeInlineCaption.FitWidth(AControl: TControl; ARoot: TComponent; var AChange: TAtlasCaptionChange);
var
  mWidth: Integer;
begin
  if not TAtlasDesignerSettings.Current.DesignerInlineCaptionAutoWidth or FlagOf(AControl, 'AutoSize') or
    Context.Tool.CaptionLayout.IsColumn(AChange.Path) then
  begin
    Exit;
  end;
  mWidth := TAtlasIdeFitText.CommonWidth(Context, [AControl], ARoot);
  if mWidth <= AControl.Width then
  begin
    Exit;
  end;
  AChange.Resized := True;
  AChange.OldBounds := AControl.BoundsRect;
  AControl.BoundsRect := Context.Tool.CaptionLayout.Fitted(AControl.BoundsRect, mWidth,
    (akRight in AControl.Anchors) and not (akLeft in AControl.Anchors));
end;

procedure TAtlasIdeInlineCaption.ShowDuplicates(AControl: TControl; ARoot: TComponent);
var
  mTexts: TArray<string>;
  mControls: TArray<TControl>;
  mIndex, mSelf: Integer;
  mText: string;
  mOutlines: TArray<TAtlasOutline>;
  mArea: TRect;
begin
  if AControl.Parent = nil then
  begin
    Exit;
  end;
  mSelf := -1;
  for mIndex := 0 to AControl.Parent.ControlCount - 1 do
  begin
    if (AControl.Parent.Controls[mIndex].Owner = ARoot) and TAtlasFormTextProps.Read(AControl.Parent.Controls[mIndex],
      PathAt(Context, AControl.Parent.Controls[mIndex], cNoPoint), mText) then
    begin
      if AControl.Parent.Controls[mIndex] = AControl then
      begin
        mSelf := Length(mControls);
      end;
      mControls := mControls + [AControl.Parent.Controls[mIndex]];
      mTexts := mTexts + [mText];
    end;
  end;
  if mSelf < 0 then
  begin
    // Ohne eigenen Text (Spaltentitel eines Grids): keine Tastenkürzel im Container.
    Exit;
  end;
  mOutlines := nil;
  mArea := AControl.Parent.ClientRect;
  for mIndex in Context.Tool.InlineCaption.Duplicates(mTexts, mSelf) + [mSelf] do
  begin
    mOutlines := mOutlines + [TAtlasOutline.Create(mControls[mIndex].BoundsRect, mControls[mIndex].Name, True)];
    mArea.Union(mControls[mIndex].BoundsRect);
  end;
  if Length(mOutlines) < 2 then
  begin
    Exit;
  end;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerCaptionDuplicate, [AControl.Name]));
  for mIndex := 0 to High(mOutlines) do
  begin
    mOutlines[mIndex].Bounds.Offset(-mArea.Left, -mArea.Top);
  end;
  mArea.SetLocation(AControl.Parent.ClientToScreen(mArea.TopLeft));
  Outlines.ShowOutlines(mArea, mOutlines);
  FHideTimer.Enabled := False;
  FHideTimer.Enabled := True;
end;

procedure TAtlasIdeInlineCaption.Move(ABack: Boolean);
var
  mEditor: IOTAFormEditor;
  mRoot, mNext: TComponent;
  mName: string;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mName := Context.Tool.InlineCaption.Next(Context.Tool.InlineCaption.Order(Stops(Context, mRoot)), FEdit.Component,
    ABack);
  mNext := nil;
  if mName <> '' then
  begin
    mNext := mRoot.FindComponent(mName);
  end;
  if mNext = nil then
  begin
    Exit;
  end;
  if TAtlasDesignerAccess.DesignerOf(mEditor) <> nil then
  begin
    TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(mEditor), mRoot, [mNext]);
  end;
  OpenFor(mNext, PathAt(Context, mNext, cNoPoint), cNoPoint);
end;

procedure TAtlasIdeInlineCaption.AppMessage(var AMsg: TMsg; var AHandled: Boolean);
begin
  if not TAtlasSettings.Current.DesignerInlineCaption or
    not TAtlasDesignerSettings.Current.DesignerInlineCaptionSlowDoubleClick then
  begin
    Exit;
  end;
  case AMsg.message of
    WM_LBUTTONDOWN:
      TAtlasGuard.Run(TAtlasFeature.DesignerBar, MouseDown);
    WM_LBUTTONUP:
      MouseUp;
    WM_LBUTTONDBLCLK, WM_RBUTTONDOWN:
      begin
        FClickTimer.Enabled := False;
        FClick.Armed := False;
      end;
  end;
end;

procedure TAtlasIdeInlineCaption.MouseDown;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent, mHit: TComponent;
begin
  FClickTimer.Enabled := False;
  FClick.Armed := False;
  if ((FEditor <> nil) and FEditor.Visible) or not Selected(mEditor, mRoot, mComponent) then
  begin
    Exit;
  end;
  // Nur ein Klick auf die schon markierte Komponente (vor dem Klick, die IDE wählt erst danach).
  mHit := FindDragTarget(Mouse.CursorPos, True);
  if (mHit <> nil) and (mHit.Owner <> mRoot) and (mHit.Owner <> nil) and (mHit.Owner.Owner = mRoot) then
  begin
    mHit := mHit.Owner;
  end;
  if (mHit = mComponent) and (PathAt(Context, mComponent, Mouse.CursorPos) <> '') then
  begin
    FClick.Component := mComponent.Name;
    FClick.Point := Mouse.CursorPos;
    FClick.Armed := True;
  end;
end;

procedure TAtlasIdeInlineCaption.MouseUp;
var
  mPoint: TPoint;
begin
  mPoint := Mouse.CursorPos;
  if FClick.Armed and Context.Tool.CaptionLayout.WithinDrag(FClick.Point, mPoint, GetSystemMetrics(SM_CXDRAG),
    GetSystemMetrics(SM_CYDRAG)) then
  begin
    // Folgt kein Doppelklick, war es der langsame zweite Klick.
    FClickTimer.Interval := GetDoubleClickTime;
    FClickTimer.Enabled := True;
  end;
  FClick.Armed := False;
end;

procedure TAtlasIdeInlineCaption.ClickTick(Sender: TObject);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
begin
  FClickTimer.Enabled := False;
  if Selected(mEditor, mRoot, mComponent) and SameText(mComponent.Name, FClick.Component) then
  begin
    TAtlasGuard.Run(TAtlasFeature.DesignerBar,
      procedure
      begin
        OpenFor(mComponent, PathAt(Context, mComponent, FClick.Point), FClick.Point);
      end);
  end;
end;

procedure TAtlasIdeInlineCaption.HideTick(Sender: TObject);
begin
  FHideTimer.Enabled := False;
  if HasOutlines then
  begin
    Outlines.HideOutlines;
  end;
end;

procedure TAtlasIdeInlineCaption.Edit;
var
  mComponent: TComponent;
  mPath: string;
begin
  if Target(mComponent, mPath) then
  begin
    OpenFor(mComponent, mPath, Mouse.CursorPos);
  end
  else
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerCaptionNone));
  end;
end;

function TAtlasIdeInlineCaption.CanEdit: Boolean;
var
  mComponent: TComponent;
  mPath: string;
begin
  Result := Target(mComponent, mPath);
end;

function TAtlasIdeInlineCaption.CanUndo: Boolean;
begin
  Result := (FUndo.LastFile <> '') and TAtlasDesignerAccess.IsCurrentForm(FUndo.LastFile);
end;

procedure TAtlasIdeInlineCaption.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mChange: TAtlasCaptionChange;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) or not FUndo.Pop(mChange) then
  begin
    Exit;
  end;
  mComponent := mRoot.FindComponent(mChange.Component);
  if (mComponent = nil) or not TAtlasFormTextProps.Write(mComponent, mChange.Path, mChange.OldText) then
  begin
    Exit;
  end;
  if mChange.Resized and (mComponent is TControl) then
  begin
    TControl(mComponent).BoundsRect := mChange.OldBounds;
  end;
  if TAtlasDesignerAccess.DesignerOf(mEditor) <> nil then
  begin
    TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  end;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerCaptionUndone, [mChange.Component + '.' + mChange.Path]));
end;

procedure TAtlasIdeInlineCaption.UpdateKeys(AWanted: Boolean);
begin
  if AWanted and TAtlasSettings.Current.DesignerInlineCaption then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
end;

end.

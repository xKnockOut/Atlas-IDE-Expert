/// <summary>Zugriff des Moduls Designer auf den Formular-Designer der IDE: aktiver Designer, Formular und
/// Auswahl.</summary>
/// <remarks>
/// Zugriff des Moduls Designer auf den Formular-Designer der IDE (#1442,
/// #738): aktiver Designer und sein Formular, Auswahl lesen und setzen, Lage
/// und Elternelement von Steuerelementen, Eigenschaften als Text und der
/// Formulartext samt Handlernamen (TAtlasFormText), sichtbarer Client für
/// Fenster über dem Designer, Units des Projekts bzw. der Projektgruppe.
/// Gemeinsam für Leiste, Suche, Auswahl- und Anordnen-Befehle und die Griffe.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Access;

interface

uses
  System.Types,
  System.Classes,
  Vcl.Controls,
  ToolsAPI,
  DesignIntf;

type
  TAtlasDesignerAccess = class
  public const
    cDefaultGrid = 8;
  public
    /// <summary>Designer zum Formular-Editor AEditor; nil ohne.</summary>
    class function DesignerOf(const AEditor: IOTAFormEditor): IDesigner; static;
    /// <summary>Formular-Editor des Moduls zur Datei AFileName (Unit oder Formular); nil ohne Formular.</summary>
    class function FormEditorOf(const AFileName: string): IOTAFormEditor; static;
    /// <summary>AComponent im Designer von AEditor zeigen (Register „Design“, Registerseiten auf dem Weg) und als
    /// einzige auswählen; False ohne Designer.</summary>
    class function Show(const AEditor: IOTAFormEditor; AComponent: TComponent): Boolean; static;
    /// <summary>Units (.pas) des aktiven Projekts, mit AWholeGroup aller Projekte der Gruppe; AFormsOnly nur die
    /// mit Formular (#524, #750).</summary>
    class function ProjectUnits(AWholeGroup, AFormsOnly: Boolean): TArray<string>; static;
    /// <summary>Zeigt das aktive Editorfenster einen Formular-Designer?</summary>
    class function Shown: Boolean; static;
    /// <summary>Hat der Formular-Designer den Fokus (ein Steuerelement im Entwurf oder das Formular selbst)?</summary>
    class function Focused: Boolean; static;
    /// <summary>Formular im Designer des aktiven Editorfensters.</summary>
    class function Current(out AEditor: IOTAFormEditor; out ARoot: TComponent): Boolean; static;
    /// <summary>Zeigt der Designer des aktiven Editorfensters das Formular der Datei AFileName? Für „Rückgängig“ der
    /// Werkzeuge, das nur im selben Formular gilt.</summary>
    class function IsCurrentForm(const AFileName: string): Boolean; static;
    /// <summary>ARoot selbst, wenn es AName heißt, sonst seine Komponente AName; nil ohne sie.</summary>
    class function ComponentNamed(ARoot: TComponent; const AName: string): TComponent; static;
    /// <summary>Name der Komponente in der Eigenschaft FocusControl (Label); '' ohne sie.</summary>
    class function FocusControlName(AControl: TControl): string; static;
    /// <summary>PixelsPerInch des Formulars ARoot; ohne Formular bzw. ohne Wert 96.</summary>
    class function PpiOf(ARoot: TComponent): Integer; static;
    /// <summary>Ausgewählte Komponenten des Formulars ARoot ohne das Formular selbst.</summary>
    class function Selection(const AEditor: IOTAFormEditor; ARoot: TComponent): TArray<TComponent>; static;
    /// <summary>Steht AControl in AControls?</summary>
    class function Includes(const AControls: TArray<TControl>; AControl: TControl): Boolean; static;
    /// <summary>Namen von AControls in ihrer Reihenfolge.</summary>
    class function NamesOf(const AControls: TArray<TControl>): TArray<string>; static;
    /// <summary>TabOrder eines TWinControl, sonst -1.</summary>
    class function TabOf(AControl: TControl): Integer; static;
    /// <summary>Steuerelemente aus ASelected mit demselben Elternelement wie das erste; Komponenten ohne
    /// Elternelement fallen weg.</summary>
    class function Siblings(const ASelected: TArray<TComponent>): TArray<TControl>; static;
    /// <summary>Siblings der Auswahl im Formular ARoot.</summary>
    class function SelectedSiblings(const AEditor: IOTAFormEditor; ARoot: TComponent): TArray<TControl>; static;
    /// <summary>Setzt die Auswahl im Designer; leer wählt das Formular.</summary>
    class procedure Select(const ADesigner: IDesigner; ARoot: TComponent;
      const AComponents: TArray<TComponent>); static;
    /// <summary>Lage von AControl im Client von ARoot; leer, wenn ARoot kein Vorfahr ist.</summary>
    class function BoundsInRoot(AControl: TControl; ARoot: TWinControl): TRect; static;
    /// <summary>Client von AControl auf dem Bildschirm, um AMargin erweitert und auf das Fenster des Designers
    /// beschnitten (AVisible), dazu der Versatz vom Client von AControl in den von AVisible (AOrigin). False, wenn
    /// nichts sichtbar ist. Für Fenster über dem Designer (#734, #737).</summary>
    class function ClientArea(AControl: TWinControl; AMargin: Integer; out AOrigin: TPoint;
      out AVisible: TRect): Boolean; static;
    /// <summary>Raster des Designers aus den Umgebungsoptionen (GridSizeX bzw. bei AVertical GridSizeY);
    /// cDefaultGrid, wenn die IDE keins nennt.</summary>
    class function GridSize(AVertical: Boolean): Integer; static;
    /// <summary>Name des Elternelements; '' direkt auf dem Formular.</summary>
    class function ParentNameOf(AControl: TControl; ARoot: TComponent): string; static;
    /// <summary>Wert der Eigenschaft als Text; False ohne sie oder ohne Wert.</summary>
    class function PropText(AComponent: TComponent; const AName: string; out AText: string): Boolean; static;
    /// <summary>Klasse von AComponent und ihre Vorfahren bis TComponent.</summary>
    class function ClassChain(AComponent: TComponent): TArray<string>; static;
    /// <summary>Formulartext wie beim Speichern, mit den Handlernamen des Designers.</summary>
    class function FormText(ARoot: TComponent; const ADesigner: IDesigner): string; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.TypInfo,
  System.Variants,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Forms.Text,
  Atlas.IDE.Designer.Forms.Hosting.ClassProps,
  Atlas.IDE.Designer.Forms.Hosting.Reveal,
  Atlas.ToolsApi.Designer.View;

const
  /// <summary>Eigenschaft eines Labels mit dem zugehörigen Eingabefeld.</summary>
  cFocusControl = 'FocusControl';
  /// <summary>Auflösung, in der ein Formular ohne PixelsPerInch entworfen ist.</summary>
  cDefaultPpi = 96;

{ TAtlasDesignerAccess }

class function TAtlasDesignerAccess.DesignerOf(const AEditor: IOTAFormEditor): IDesigner;
begin
  Result := TAtlasIdeDesignerView.DesignerOf(AEditor);
end;

class function TAtlasDesignerAccess.Show(const AEditor: IOTAFormEditor; AComponent: TComponent): Boolean;
var
  mDesigner: IDesigner;
  mRoot: TComponent;
begin
  Result := False;
  if (AEditor = nil) or (AComponent = nil) then
  begin
    Exit;
  end;
  // Register „Design“; der Designer entsteht erst dabei.
  AEditor.Show;
  mDesigner := DesignerOf(AEditor);
  mRoot := TAtlasIdeDesignerView.RootOf(AEditor);
  if (mDesigner = nil) or (mRoot = nil) then
  begin
    Exit;
  end;
  if TAtlasDesignerReveal.Reveal(AComponent) then
  begin
    mDesigner.Modified;
  end;
  mDesigner.SelectComponent(AComponent);
  Result := True;
end;

class function TAtlasDesignerAccess.FormEditorOf(const AFileName: string): IOTAFormEditor;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mIndex: Integer;
begin
  Result := nil;
  if (AFileName = '') or not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mModule := mModules.FindModule(AFileName);
  if mModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mModule.ModuleFileCount - 1 do
  begin
    if Supports(mModule.ModuleFileEditors[mIndex], IOTAFormEditor, Result) then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

/// <summary>Units (.pas) von AProject, mit AFormsOnly nur die mit Formular.</summary>
function UnitsOf(const AProject: IOTAProject; AFormsOnly: Boolean): TArray<string>;
var
  mIndex: Integer;
  mInfo: IOTAModuleInfo;
begin
  Result := nil;
  if AProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AProject.GetModuleCount - 1 do
  begin
    mInfo := AProject.GetModule(mIndex);
    if (mInfo <> nil) and ((mInfo.FormName <> '') or not AFormsOnly) and
      SameText(ExtractFileExt(mInfo.FileName), '.pas') then
    begin
      Result := Result + [mInfo.FileName];
    end;
  end;
end;

class function TAtlasDesignerAccess.ProjectUnits(AWholeGroup, AFormsOnly: Boolean): TArray<string>;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if not AWholeGroup or (mGroup = nil) then
  begin
    Exit(UnitsOf(mServices.GetActiveProject, AFormsOnly));
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    Result := Result + UnitsOf(mGroup.Projects[mIndex], AFormsOnly);
  end;
end;

class function TAtlasDesignerAccess.Shown: Boolean;
begin
  Result := TAtlasIdeDesignerView.CurrentFormEditor <> nil;
end;

class function TAtlasDesignerAccess.Focused: Boolean;
var
  mControl: TControl;
begin
  mControl := FindControl(GetFocus);
  while mControl <> nil do
  begin
    if csDesigning in mControl.ComponentState then
    begin
      Exit(True);
    end;
    mControl := mControl.Parent;
  end;
  Result := False;
end;

class function TAtlasDesignerAccess.Current(out AEditor: IOTAFormEditor; out ARoot: TComponent): Boolean;
begin
  AEditor := TAtlasIdeDesignerView.CurrentFormEditor;
  ARoot := TAtlasIdeDesignerView.RootOf(AEditor);
  Result := (AEditor <> nil) and (ARoot <> nil);
end;

class function TAtlasDesignerAccess.IsCurrentForm(const AFileName: string): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := Current(mEditor, mRoot) and TPathKeys.Same(mEditor.FileName, AFileName);
end;

class function TAtlasDesignerAccess.ComponentNamed(ARoot: TComponent; const AName: string): TComponent;
begin
  Result := ARoot;
  if not SameText(ARoot.Name, AName) then
  begin
    Result := ARoot.FindComponent(AName);
  end;
end;

class function TAtlasDesignerAccess.FocusControlName(AControl: TControl): string;
var
  mField: TObject;
begin
  Result := '';
  if IsPublishedProp(AControl, cFocusControl) and (PropType(AControl, cFocusControl) = tkClass) then
  begin
    mField := GetObjectProp(AControl, cFocusControl);
    if mField is TComponent then
    begin
      Result := TComponent(mField).Name;
    end;
  end;
end;

class function TAtlasDesignerAccess.PpiOf(ARoot: TComponent): Integer;
begin
  Result := cDefaultPpi;
  if (ARoot is TCustomForm) and (TCustomForm(ARoot).PixelsPerInch > 0) then
  begin
    Result := TCustomForm(ARoot).PixelsPerInch;
  end;
end;

class function TAtlasDesignerAccess.Selection(const AEditor: IOTAFormEditor;
  ARoot: TComponent): TArray<TComponent>;
var
  mDesigner: IDesigner;
  mList: IDesignerSelections;
  mIndex, mCount: Integer;
  mItem: TPersistent;
begin
  Result := nil;
  mDesigner := DesignerOf(AEditor);
  if mDesigner = nil then
  begin
    Exit;
  end;
  mList := CreateSelectionList;
  mDesigner.GetSelections(mList);
  // Vorab in voller Länge: Mit allem gewählt (Strg+A) kopierte das Anhängen je Komponente alle vorigen, und das
  // in mehreren Takten der Designer-Leiste.
  SetLength(Result, mList.Count);
  mCount := 0;
  for mIndex := 0 to mList.Count - 1 do
  begin
    mItem := mList[mIndex];
    if (mItem is TComponent) and (mItem <> ARoot) and (TComponent(mItem).Owner = ARoot) then
    begin
      Result[mCount] := TComponent(mItem);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasDesignerAccess.Siblings(const ASelected: TArray<TComponent>): TArray<TControl>;
var
  mComponent: TComponent;
  mParent: TWinControl;
begin
  Result := nil;
  mParent := nil;
  for mComponent in ASelected do
  begin
    if not (mComponent is TControl) or (TControl(mComponent).Parent = nil) then
    begin
      Continue;
    end;
    if mParent = nil then
    begin
      mParent := TControl(mComponent).Parent;
    end;
    if TControl(mComponent).Parent = mParent then
    begin
      Result := Result + [TControl(mComponent)];
    end;
  end;
end;

class function TAtlasDesignerAccess.SelectedSiblings(const AEditor: IOTAFormEditor;
  ARoot: TComponent): TArray<TControl>;
begin
  Result := Siblings(Selection(AEditor, ARoot));
end;

class procedure TAtlasDesignerAccess.Select(const ADesigner: IDesigner; ARoot: TComponent;
  const AComponents: TArray<TComponent>);
var
  mList: IDesignerSelections;
  mComponent: TComponent;
begin
  if Length(AComponents) = 0 then
  begin
    ADesigner.SelectComponent(ARoot);
    Exit;
  end;
  mList := CreateSelectionList;
  for mComponent in AComponents do
  begin
    mList.Add(mComponent);
  end;
  ADesigner.SetSelections(mList);
end;

class function TAtlasDesignerAccess.BoundsInRoot(AControl: TControl; ARoot: TWinControl): TRect;
var
  mParent: TWinControl;
  mTopLeft: TPoint;
begin
  Result := TRect.Empty;
  mParent := AControl.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  mTopLeft := AControl.BoundsRect.TopLeft;
  if mParent <> ARoot then
  begin
    if not ARoot.ContainsControl(mParent) then
    begin
      Exit;
    end;
    mTopLeft := mParent.ClientToParent(mTopLeft, ARoot);
  end;
  Result := Rect(mTopLeft.X, mTopLeft.Y, mTopLeft.X + AControl.Width, mTopLeft.Y + AControl.Height);
end;

class function TAtlasDesignerAccess.ClientArea(AControl: TWinControl; AMargin: Integer; out AOrigin: TPoint;
  out AVisible: TRect): Boolean;
var
  mScreen, mHostRect: TRect;
  mTop: TWinControl;
  mHost: HWND;
begin
  AOrigin := Point(0, 0);
  AVisible := TRect.Empty;
  if not AControl.HandleAllocated or not IsWindowVisible(AControl.Handle) then
  begin
    Exit(False);
  end;
  mScreen.TopLeft := AControl.ClientToScreen(Point(0, 0));
  mScreen.Right := mScreen.Left + AControl.ClientWidth;
  mScreen.Bottom := mScreen.Top + AControl.ClientHeight;
  AVisible := Rect(mScreen.Left - AMargin, mScreen.Top - AMargin, mScreen.Right + AMargin, mScreen.Bottom + AMargin);
  // Das Formular im Designer liegt in einem Fenster der IDE, das es abschneiden oder rollen kann.
  mTop := AControl;
  while mTop.Parent <> nil do
  begin
    mTop := mTop.Parent;
  end;
  mHost := 0;
  if mTop.HandleAllocated then
  begin
    mHost := GetParent(mTop.Handle);
  end;
  if (mHost <> 0) and GetWindowRect(mHost, mHostRect) then
  begin
    AVisible.Intersect(mHostRect);
  end;
  Result := not AVisible.IsEmpty;
  AOrigin := Point(mScreen.Left - AVisible.Left, mScreen.Top - AVisible.Top);
end;

class function TAtlasDesignerAccess.GridSize(AVertical: Boolean): Integer;
var
  mServices: IOTAServices;
  mOptions: IOTAEnvironmentOptions;
  mName: string;
  mOption: TOTAOptionName;
begin
  Result := cDefaultGrid;
  if not Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Exit;
  end;
  mOptions := mServices.GetEnvironmentOptions;
  if mOptions = nil then
  begin
    Exit;
  end;
  mName := 'GridSizeX';
  if AVertical then
  begin
    mName := 'GridSizeY';
  end;
  for mOption in mOptions.GetOptionNames do
  begin
    if SameText(mOption.Name, mName) and (mOption.Kind in [tkInteger, tkInt64]) then
    begin
      Result := StrToIntDef(VarToStr(mOptions.Values[mName]), cDefaultGrid);
      Exit;
    end;
  end;
end;

class function TAtlasDesignerAccess.ParentNameOf(AControl: TControl; ARoot: TComponent): string;
begin
  Result := '';
  if (AControl.Parent <> nil) and (AControl.Parent <> ARoot) then
  begin
    Result := AControl.Parent.Name;
  end;
end;

class function TAtlasDesignerAccess.PropText(AComponent: TComponent; const AName: string;
  out AText: string): Boolean;
var
  mInfo: PPropInfo;
  mObject: TObject;
begin
  AText := '';
  mInfo := GetPropInfo(AComponent, AName);
  if mInfo = nil then
  begin
    Exit(False);
  end;
  case mInfo^.PropType^.Kind of
    tkClass:
      begin
        mObject := GetObjectProp(AComponent, mInfo);
        if mObject is TComponent then
        begin
          AText := TComponent(mObject).Name;
        end;
      end;
    tkInteger, tkInt64, tkEnumeration, tkFloat, tkSet, tkChar, tkWChar, tkString, tkLString, tkUString, tkWString:
      AText := VarToStr(GetPropValue(AComponent, mInfo, True));
  end;
  Result := AText <> '';
end;

class function TAtlasDesignerAccess.ClassChain(AComponent: TComponent): TArray<string>;
begin
  Result := TAtlasDesignerClassProps.ChainOf(AComponent.ClassType);
end;

class function TAtlasDesignerAccess.FormText(ARoot: TComponent; const ADesigner: IDesigner): string;
var
  mDesigner: IDesigner;
begin
  mDesigner := ADesigner;
  Result := TAtlasFormText.Write(ARoot,
    function(AMethod: TMethod): string
    begin
      Result := '';
      if mDesigner <> nil then
      begin
        Result := mDesigner.GetMethodName(AMethod);
      end;
    end);
end;

class function TAtlasDesignerAccess.Includes(const AControls: TArray<TControl>; AControl: TControl): Boolean;
var
  mControl: TControl;
begin
  Result := False;
  for mControl in AControls do
  begin
    if mControl = AControl then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasDesignerAccess.NamesOf(const AControls: TArray<TControl>): TArray<string>;
var
  mControl: TControl;
begin
  Result := nil;
  for mControl in AControls do
  begin
    Result := Result + [mControl.Name];
  end;
end;

class function TAtlasDesignerAccess.TabOf(AControl: TControl): Integer;
begin
  Result := -1;
  if AControl is TWinControl then
  begin
    Result := TWinControl(AControl).TabOrder;
  end;
end;

end.

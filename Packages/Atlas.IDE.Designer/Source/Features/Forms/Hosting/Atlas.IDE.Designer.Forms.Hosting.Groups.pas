/// <summary>Gruppen ohne Container im Designer (#744) in der IDE.</summary>
/// <remarks>
/// - Gruppieren (Strg+G, Menü „Anordnen“) für mindestens zwei markierte
///   Steuerelemente im selben Parent; Name mit Vorschlag aus dem ersten Label
///   oder dem gemeinsamen Wortteil. Gruppe auflösen (Strg+Umschalt+G).
/// - Ein Klick auf ein Mitglied wählt die ganze Gruppe (nach dem Klick über
///   IDesignNotification.SelectionChanged ergänzt). Ein einzelnes Mitglied
///   wählt Alt+Klick oder, mit designer.groups.memberClick = doubleClick, ein
///   zweiter Klick darauf. Verschieben mit Maus und Strg+Pfeil macht die IDE
///   dann für alle markierten. Ist eine Gruppe markiert, zeigt ein
///   gestrichelter Rahmen sie mit ihrem Namen.
/// - Gelöschte Mitglieder fallen heraus, Umbenennungen ziehen mit; eingefügte
///   Kopien einer Gruppe werden wieder eine Gruppe.
/// - Ablage wie die Auswahlsätze (#739): lokal in %LOCALAPPDATA%\Atlas\
///   designer-groups.json oder geteilt in .atlas-groups.json neben dem
///   Formular (designer.groups.storage). Die DFM bleibt unberührt.
/// - „Gruppen rückgängig“ nimmt das letzte Gruppieren oder Auflösen zurück.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Groups;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  DesignIntf,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets,
  Atlas.IDE.Designer.Forms.Contract.Groups,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.LifeMark,
  Atlas.IDE.Designer.Forms.Hosting.Outlines,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeDesignerGroups = class;

  /// <summary>Strg+G und Strg+Umschalt+G, solange der Designer den Fokus hat.</summary>
  TAtlasGroupKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdeDesignerGroups;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  /// <summary>Stand vor dem letzten Gruppieren oder Auflösen.</summary>
  TAtlasGroupUndo = record
    FormFile: string;
    Groups: TArray<TAtlasSelectionSet>;
    Has: Boolean;
  end;

  /// <summary>Auswahl nach dem letzten Abgleich und zuletzt zur Gruppe ergänztes Mitglied.</summary>
  TAtlasGroupClick = record
    Selected: TArray<string>;
    Single: string;
    Tick: UInt64;
  end;

  TAtlasIdeDesignerGroups = class(TAtlasIdeDesignerTool)
  private type
    TNotification = class(TInterfacedObject, IDesignNotification)
    private
      FOwner: TAtlasIdeDesignerGroups;
    public
      /// <summary>Komponente gelöscht: an den Besitzer melden.</summary>
      procedure ItemDeleted(const ADesigner: IDesigner; AItem: TPersistent);
      /// <summary>Komponente eingefügt: an den Besitzer melden.</summary>
      procedure ItemInserted(const ADesigner: IDesigner; AItem: TPersistent);
      /// <summary>Werte geändert: Abgleich einreihen.</summary>
      procedure ItemsModified(const ADesigner: IDesigner);
      /// <summary>Auswahl geändert: Abgleich einreihen.</summary>
      procedure SelectionChanged(const ADesigner: IDesigner; const ASelection: IDesignerSelections);
      /// <summary>Ohne Wirkung.</summary>
      procedure DesignerOpened(const ADesigner: IDesigner; AResurrecting: Boolean);
      /// <summary>Designer schließt: gemerkte Komponenten vergessen, dann Abgleich einreihen.</summary>
      procedure DesignerClosed(const ADesigner: IDesigner; AGoingDormant: Boolean);
    end;
  private
    /// <summary>Endet mit dem Werkzeug; danach tut Eingereihtes nichts mehr.</summary>
    FLife: IAtlasLifeMark;
    FStores: TDictionary<string, IAtlasDesignerGroups>;
    FKept: TDictionary<string, Boolean>;
    /// <summary>Gesehene Komponenten mit ihrem letzten Namen (Umbenennen erkennen).</summary>
    FSeen: TDictionary<TComponent, string>;
    FInserted: TList<TComponent>;
    FNotification: TNotification;
    FNotificationRef: IDesignNotification;
    FKeys: TAtlasGroupKeys;
    FBusy: Boolean;
    FQueued: Boolean;
    FClick: TAtlasGroupClick;
    FUndo: TAtlasGroupUndo;
    /// <summary>Ablage der Gruppen zur Formulardatei AFormFile (gemerkt je Datei).</summary>
    function Store(const AFormFile: string): IAtlasDesignerGroups;
    /// <summary>Speichert die Gruppen von AFormFile, wenn sie geändert sind.</summary>
    procedure Save(const AFormFile: string);
    /// <summary>Heutiger Stand der Gruppen von AFormFile für Rückgängig.</summary>
    function UndoOf(const AFormFile: string): TAtlasGroupUndo;
    /// <summary>Reiht den Abgleich nach dem laufenden Ereignis ein.</summary>
    procedure Queue;
    /// <summary>Abgleich mit dem aktuellen Designer: Umbenennungen, Kopien, Auswahl und Rahmen.</summary>
    procedure Follow;
    /// <summary>Zieht umbenannte Mitglieder in den Gruppen von AFormFile nach.</summary>
    procedure Reconcile(ARoot: TComponent; const AFormFile: string);
    /// <summary>Neu eingefügte Kopien einer Gruppe werden selbst eine Gruppe.</summary>
    procedure TakeCopies(ARoot: TComponent; const AFormFile: string);
    /// <summary>Erweitert die Auswahl um alle Mitglieder der berührten Gruppen (nicht mit Alt und nicht beim zweiten
    /// Klick).</summary>
    procedure ExpandSelection(const AEditor: IOTAFormEditor; ARoot: TComponent; const AFormFile: string);
    /// <summary>Gilt der Klick auf ANames als zweiter Klick auf dasselbe Mitglied?</summary>
    function SecondClick(const ANames: TArray<string>): Boolean;
    /// <summary>Rahmen um die Gruppen des Formulars.</summary>
    function Frames(ARoot: TWinControl; const AFormFile: string): TArray<TAtlasOutline>;
    /// <summary>Zeigt die Rahmen um die Gruppen.</summary>
    procedure ShowFrames(ARoot: TComponent; const AFormFile: string);
    /// <summary>Liest die Auswahl und zeigt die Rahmen neu.</summary>
    procedure Refresh(ARoot: TComponent; const AEditor: IOTAFormEditor);
    /// <summary>Komponente AComponent gelöscht: aus den Gruppen nehmen.</summary>
    procedure Deleted(AComponent: TComponent);
    /// <summary>Komponente AComponent eingefügt: als mögliche Kopie merken.</summary>
    procedure Inserted(AComponent: TComponent);
    /// <summary>Ein Designer schließt: Rahmen ausblenden und die gemerkten Komponenten vergessen.</summary>
    procedure Closed;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Markierte Steuerelemente gruppieren (fragt nach dem Namen).</summary>
    procedure Group;
    /// <summary>Gruppe der markierten Steuerelemente auflösen.</summary>
    procedure Ungroup;
    /// <summary>Lässt sich der letzte Schritt rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Stellt die Gruppen vor dem letzten Schritt wieder her.</summary>
    procedure Undo;
    /// <summary>Tasten an- oder abmelden (Einstellungen, Designer gezeigt).</summary>
    procedure UpdateKeys(AWanted: Boolean);
    /// <summary>Gehört ein markiertes Steuerelement zu einer Gruppe?</summary>
    function HasGroup: Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.Types,
  Vcl.StdCtrls,
  Vcl.Dialogs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

const
  cKeyPriority = 50;
  cFrameGap = 4;

function Shared: Boolean;
begin
  Result := SameText(TAtlasDesignerSettings.Current.DesignerGroupsStorage, TAtlasDesignerSettings.cDesignerSetsShared);
end;

function StoreFile(AContext: TAtlasDesignerContext; const AFormFile: string): string;
begin
  Result := AContext.State.GroupRules.StorePath(AFormFile, Shared, TAppData.Local, TPath.GetTempPath);
end;

function FormKey(AContext: TAtlasDesignerContext; const AFormFile: string): string;
begin
  Result := AContext.State.GroupRules.FormKey(AFormFile, Shared);
end;

function ParentNames(const AComponents: TArray<TComponent>): TArray<string>;
var
  mComponent: TComponent;
begin
  Result := nil;
  for mComponent in AComponents do
  begin
    if not (mComponent is TControl) or (TControl(mComponent).Parent = nil) then
    begin
      Exit(nil);
    end;
    Result := Result + [TControl(mComponent).Parent.Name];
  end;
end;

/// <summary>Text des ersten Labels der Auswahl (oben links zuerst).</summary>
function FirstLabel(AContext: TAtlasDesignerContext; const AComponents: TArray<TComponent>): string;
var
  mComponent: TComponent;
  mLabels: TArray<TCustomLabel>;
  mBounds: TArray<TRect>;
  mIndex: Integer;
begin
  mLabels := nil;
  mBounds := nil;
  for mComponent in AComponents do
  begin
    if mComponent is TCustomLabel then
    begin
      mLabels := mLabels + [TCustomLabel(mComponent)];
      mBounds := mBounds + [TCustomLabel(mComponent).BoundsRect];
    end;
  end;
  Result := '';
  mIndex := AContext.State.GroupRules.TopLeft(mBounds);
  if mIndex >= 0 then
  begin
    Result := TLabel(mLabels[mIndex]).Caption;
  end;
end;

function ShapeOf(AControl: TControl): TAtlasGroupShape;
begin
  Result := TAtlasGroupShape.Create(AControl.Name, AControl.ClassName, AControl.BoundsRect);
end;

function Found(ARoot: TComponent; const ANames: TArray<string>): TArray<TComponent>;
var
  mName: string;
begin
  Result := nil;
  for mName in ANames do
  begin
    if ARoot.FindComponent(mName) <> nil then
    begin
      Result := Result + [ARoot.FindComponent(mName)];
    end;
  end;
end;

{ TAtlasGroupKeys }

function TAtlasGroupKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := TAtlasDesignerSettings.Current.DesignerGroups and TAtlasDesignerAccess.Focused and (AKey = Ord('G')) and
    ((AShift = [ssCtrl]) or (AShift = [ssCtrl, ssShift]));
end;

procedure TAtlasGroupKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mOwner: TAtlasIdeDesignerGroups;
  mUngroup: Boolean;
begin
  mOwner := FOwner;
  mUngroup := ssShift in AShift;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      if mUngroup then
      begin
        mOwner.Ungroup;
      end
      else
      begin
        mOwner.Group;
      end;
    end);
end;

{ TAtlasIdeDesignerGroups.TNotification }

procedure TAtlasIdeDesignerGroups.TNotification.ItemDeleted(const ADesigner: IDesigner; AItem: TPersistent);
begin
  if (FOwner <> nil) and (AItem is TComponent) then
  begin
    FOwner.Deleted(TComponent(AItem));
  end;
end;

procedure TAtlasIdeDesignerGroups.TNotification.ItemInserted(const ADesigner: IDesigner; AItem: TPersistent);
begin
  if (FOwner <> nil) and (AItem is TComponent) then
  begin
    FOwner.Inserted(TComponent(AItem));
  end;
end;

procedure TAtlasIdeDesignerGroups.TNotification.ItemsModified(const ADesigner: IDesigner);
begin
  if FOwner <> nil then
  begin
    FOwner.Queue;
  end;
end;

procedure TAtlasIdeDesignerGroups.TNotification.SelectionChanged(const ADesigner: IDesigner;
  const ASelection: IDesignerSelections);
begin
  if FOwner <> nil then
  begin
    FOwner.Queue;
  end;
end;

procedure TAtlasIdeDesignerGroups.TNotification.DesignerOpened(const ADesigner: IDesigner; AResurrecting: Boolean);
begin
end;

procedure TAtlasIdeDesignerGroups.TNotification.DesignerClosed(const ADesigner: IDesigner; AGoingDormant: Boolean);
begin
  if FOwner <> nil then
  begin
    FOwner.Closed;
    FOwner.Queue;
  end;
end;

{ TAtlasIdeDesignerGroups }

constructor TAtlasIdeDesignerGroups.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FLife := TAtlasLifeMark.Create;
  FStores := TDictionary<string, IAtlasDesignerGroups>.Create;
  FKept := TDictionary<string, Boolean>.Create;
  FSeen := TDictionary<TComponent, string>.Create;
  FInserted := TList<TComponent>.Create;
  FKeys := TAtlasGroupKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
  FNotification := TNotification.Create;
  FNotification.FOwner := Self;
  FNotificationRef := FNotification;
  RegisterDesignNotification(FNotificationRef);
end;

destructor TAtlasIdeDesignerGroups.Destroy;
begin
  if FLife <> nil then
  begin
    FLife.Finish;
  end;
  if FNotification <> nil then
  begin
    FNotification.FOwner := nil;
    UnregisterDesignNotification(FNotificationRef);
    FNotificationRef := nil;
  end;
  TAtlasKeyHook.Remove(FKeys);
  FKeys.Free;
  FInserted.Free;
  FSeen.Free;
  FKept.Free;
  FStores.Free;
  inherited Destroy;
end;

function TAtlasIdeDesignerGroups.Store(const AFormFile: string): IAtlasDesignerGroups;
var
  mFile: string;
  mGroups: IAtlasDesignerGroups;
begin
  mFile := TPathKeys.KeyOf(StoreFile(Context, AFormFile));
  if FStores.TryGetValue(mFile, Result) then
  begin
    Exit;
  end;
  mGroups := Context.State.GroupStores.New;
  FStores.Add(mFile, mGroups);
  if not TAtlasDataFile.Writable(TAtlasDataFile.Load(StoreFile(Context, AFormFile),
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsKind),
    function(const AText: string): Boolean
    begin
      Result := mGroups.LoadJson(AText);
    end)) then
  begin
    FKept.AddOrSetValue(mFile, True);
  end;
  Result := mGroups;
end;

procedure TAtlasIdeDesignerGroups.Save(const AFormFile: string);
var
  mGroups: IAtlasDesignerGroups;
begin
  mGroups := Store(AFormFile);
  if not mGroups.Changed or FKept.ContainsKey(TPathKeys.KeyOf(StoreFile(Context, AFormFile))) then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(StoreFile(Context, AFormFile), mGroups.ToJson);
    mGroups.Changed := False;
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsKind), E);
    end;
  end;
end;

function TAtlasIdeDesignerGroups.UndoOf(const AFormFile: string): TAtlasGroupUndo;
begin
  Result.FormFile := AFormFile;
  Result.Groups := Store(AFormFile).GroupsOf(FormKey(Context, AFormFile));
  Result.Has := True;
end;

procedure TAtlasIdeDesignerGroups.Queue;
begin
  if FBusy or FQueued or not TAtlasDesignerSettings.Current.DesignerGroups then
  begin
    Exit;
  end;
  // Erst nach dem Klick bzw. Einfügen: dann steht die Auswahl der IDE fest.
  FQueued := True;
  TAtlasLifeMark.Later(FLife,
    procedure
    begin
      FQueued := False;
      Follow;
    end);
end;

procedure TAtlasIdeDesignerGroups.Follow;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    FInserted.Clear;
    Exit;
  end;
  Reconcile(mRoot, mEditor.FileName);
  TakeCopies(mRoot, mEditor.FileName);
  ExpandSelection(mEditor, mRoot, mEditor.FileName);
  Refresh(mRoot, mEditor);
end;

procedure TAtlasIdeDesignerGroups.Reconcile(ARoot: TComponent; const AFormFile: string);
var
  mIndex: Integer;
  mComponent: TComponent;
  mOld: string;
  mGroups: IAtlasDesignerGroups;
begin
  mGroups := Store(AFormFile);
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    mComponent := ARoot.Components[mIndex];
    if FSeen.TryGetValue(mComponent, mOld) and not SameText(mOld, mComponent.Name) then
    begin
      mGroups.ComponentRenamed(FormKey(Context, AFormFile), mOld, mComponent.Name);
    end;
    FSeen.AddOrSetValue(mComponent, mComponent.Name);
  end;
  Save(AFormFile);
end;

procedure TAtlasIdeDesignerGroups.TakeCopies(ARoot: TComponent; const AFormFile: string);
var
  mNew: TArray<TAtlasGroupShape>;
  mShapes: TArray<TArray<TAtlasGroupShape>>;
  mGroup: TAtlasSelectionSet;
  mOne: TArray<TAtlasGroupShape>;
  mComponent: TComponent;
  mGroups: IAtlasDesignerGroups;
begin
  if FInserted.Count < TAtlasDesignerGroupsConsts.cMinMembers then
  begin
    FInserted.Clear;
    Exit;
  end;
  mNew := nil;
  for mComponent in FInserted do
  begin
    mNew := mNew + [ShapeOf(TControl(mComponent))];
  end;
  FInserted.Clear;
  mGroups := Store(AFormFile);
  mShapes := nil;
  for mGroup in mGroups.GroupsOf(FormKey(Context, AFormFile)) do
  begin
    mOne := nil;
    for mComponent in Found(ARoot, mGroup.Members) do
    begin
      if mComponent is TControl then
      begin
        mOne := mOne + [ShapeOf(TControl(mComponent))];
      end;
    end;
    mShapes := mShapes + [mOne];
  end;
  if mGroups.AddCopy(FormKey(Context, AFormFile), mShapes, mNew) >= 0 then
  begin
    Save(AFormFile);
  end;
end;

procedure TAtlasIdeDesignerGroups.ExpandSelection(const AEditor: IOTAFormEditor; ARoot: TComponent;
  const AFormFile: string);
var
  mNames: TArray<string>;
  mExpanded: TArray<string>;
  mDesigner: IDesigner;
begin
  mNames := Context.Model.DesignerNames.NamesOf(TAtlasDesignerAccess.Selection(AEditor, ARoot));
  if (Length(mNames) = 0) or (GetKeyState(VK_MENU) < 0) or SecondClick(mNames) then
  begin
    Exit;
  end;
  mExpanded := Store(AFormFile).Expand(FormKey(Context, AFormFile), mNames);
  mDesigner := TAtlasDesignerAccess.DesignerOf(AEditor);
  if (Length(mExpanded) <= Length(mNames)) or (mDesigner = nil) then
  begin
    Exit;
  end;
  if Length(mNames) = 1 then
  begin
    FClick.Single := mNames[0];
    FClick.Tick := TAtlasTicks.Now;
  end;
  FBusy := True;
  try
    TAtlasDesignerAccess.Select(mDesigner, ARoot, Found(ARoot, mExpanded));
  finally
    FBusy := False;
  end;
end;

function TAtlasIdeDesignerGroups.SecondClick(const ANames: TArray<string>): Boolean;
begin
  // designer.groups.memberClick = doubleClick: das zuletzt zur Gruppe ergänzte
  // Mitglied noch einmal angeklickt wählt es allein.
  Result := Context.State.GroupRules.SecondClick(SameText(TAtlasDesignerSettings.Current.DesignerGroupsMemberClick,
    TAtlasDesignerSettings.cDesignerGroupsDoubleClick), ANames, FClick.Single, TAtlasTicks.Since(FClick.Tick),
    GetDoubleClickTime);
  if Result then
  begin
    FClick.Single := '';
  end;
end;

function TAtlasIdeDesignerGroups.Frames(ARoot: TWinControl; const AFormFile: string): TArray<TAtlasOutline>;
var
  mGroups: TArray<TAtlasSelectionSet>;
  mSelected: TArray<string>;
  mIndex: Integer;
  mArea: TRect;
  mBounds: TArray<TRect>;
  mComponent: TComponent;
begin
  Result := nil;
  mSelected := FClick.Selected;
  mGroups := Store(AFormFile).GroupsOf(FormKey(Context, AFormFile));
  for mIndex := 0 to High(mGroups) do
  begin
    if not Context.State.GroupRules.Touches(mGroups[mIndex].Members, mSelected) then
    begin
      Continue;
    end;
    mBounds := nil;
    for mComponent in Found(ARoot, mGroups[mIndex].Members) do
    begin
      if mComponent is TControl then
      begin
        mBounds := mBounds + [TAtlasDesignerAccess.BoundsInRoot(TControl(mComponent), ARoot)];
      end;
    end;
    mArea := Context.State.GroupRules.Frame(mBounds, cFrameGap);
    if not mArea.IsEmpty then
    begin
      Result := Result + [TAtlasOutline.Create(mArea, mGroups[mIndex].Name, False)];
    end;
  end;
end;

procedure TAtlasIdeDesignerGroups.ShowFrames(ARoot: TComponent; const AFormFile: string);
var
  mOutlines: TArray<TAtlasOutline>;
  mShifted: TArray<TAtlasOutline>;
  mOutline: TAtlasOutline;
  mArea: TRect;
begin
  mOutlines := nil;
  if ARoot is TWinControl then
  begin
    mOutlines := Frames(TWinControl(ARoot), AFormFile);
  end;
  if Length(mOutlines) = 0 then
  begin
    HideOutlines;
    Exit;
  end;
  mArea := mOutlines[0].Bounds;
  for mOutline in mOutlines do
  begin
    mArea.Union(mOutline.Bounds);
  end;
  mShifted := nil;
  for mOutline in mOutlines do
  begin
    mShifted := mShifted + [TAtlasOutline.Create(Rect(mOutline.Bounds.Left - mArea.Left,
      mOutline.Bounds.Top - mArea.Top, mOutline.Bounds.Right - mArea.Left, mOutline.Bounds.Bottom - mArea.Top),
      mOutline.Name, False)];
  end;
  mArea.Offset(TWinControl(ARoot).ClientOrigin);
  Outlines.ShowOutlines(mArea, mShifted);
end;

procedure TAtlasIdeDesignerGroups.Refresh(ARoot: TComponent; const AEditor: IOTAFormEditor);
begin
  FClick.Selected := Context.Model.DesignerNames.NamesOf(TAtlasDesignerAccess.Selection(AEditor, ARoot));
  ShowFrames(ARoot, AEditor.FileName);
end;

procedure TAtlasIdeDesignerGroups.Deleted(AComponent: TComponent);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  FSeen.Remove(AComponent);
  FInserted.Remove(AComponent);
  if TAtlasDesignerSettings.Current.DesignerGroups and TAtlasDesignerAccess.Current(mEditor, mRoot) and
    (AComponent.Owner = mRoot) then
  begin
    Store(mEditor.FileName).ComponentDeleted(FormKey(Context, mEditor.FileName), AComponent.Name);
    Save(mEditor.FileName);
  end;
end;

procedure TAtlasIdeDesignerGroups.Inserted(AComponent: TComponent);
begin
  if not FBusy and TAtlasDesignerSettings.Current.DesignerGroups and (AComponent is TControl) then
  begin
    FInserted.Add(AComponent);
  end;
end;

procedure TAtlasIdeDesignerGroups.Closed;
begin
  if HasOutlines then
  begin
    Outlines.HideOutlines;
  end;
  // Nicht jede Komponente meldet beim Schließen ihr Löschen. Eine neue an derselben Adresse gälte sonst als umbenannt.
  // Das Formular, das offen bleibt, trägt der Abgleich gleich danach wieder ein.
  FSeen.Clear;
  FInserted.Clear;
end;

procedure TAtlasIdeDesignerGroups.Group;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
  mName: string;
  mKept: TAtlasDesignerKept;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  mKept.Add(mSelected);
  if (Length(mSelected) < TAtlasDesignerGroupsConsts.cMinMembers) or
    not Context.State.GroupStores.SameParent(ParentNames(mSelected)) then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsNeedTwo));
    Exit;
  end;
  mName := Context.State.GroupStores.SuggestName(Context.Model.DesignerNames.NamesOf(mSelected),
    FirstLabel(Context, mSelected));
  if not InputQuery(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsTitle),
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsPrompt), mName) or (Trim(mName) = '') then
  begin
    Exit;
  end;
  if not mKept.Holds then
  begin
    Say(TAtlasDesignerKept.LostText);
    Exit;
  end;
  FUndo := UndoOf(mEditor.FileName);
  Store(mEditor.FileName).Add(FormKey(Context, mEditor.FileName), Trim(mName),
    Context.Model.DesignerNames.NamesOf(mSelected));
  Save(mEditor.FileName);
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerGroupsMade, [Trim(mName), Length(mSelected)]));
  Refresh(mRoot, mEditor);
end;

procedure TAtlasIdeDesignerGroups.Ungroup;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mName: string;
  mGroups: IAtlasDesignerGroups;
  mBefore: TAtlasGroupUndo;
  mDone: Boolean;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mBefore := UndoOf(mEditor.FileName);
  mGroups := Store(mEditor.FileName);
  mDone := False;
  for mName in Context.Model.DesignerNames.NamesOf(TAtlasDesignerAccess.Selection(mEditor, mRoot)) do
  begin
    mDone := mGroups.Ungroup(FormKey(Context, mEditor.FileName), mName) or mDone;
  end;
  if not mDone then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsNone));
    Exit;
  end;
  FUndo := mBefore;
  Save(mEditor.FileName);
  Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsUngrouped));
  Refresh(mRoot, mEditor);
end;

function TAtlasIdeDesignerGroups.CanUndo: Boolean;
begin
  Result := FUndo.Has;
end;

procedure TAtlasIdeDesignerGroups.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  if not FUndo.Has then
  begin
    Exit;
  end;
  FUndo.Has := False;
  Store(FUndo.FormFile).Restore(FormKey(Context, FUndo.FormFile), FUndo.Groups);
  Save(FUndo.FormFile);
  Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerGroupsUndone));
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Refresh(mRoot, mEditor);
  end;
end;

procedure TAtlasIdeDesignerGroups.UpdateKeys(AWanted: Boolean);
begin
  if AWanted and TAtlasDesignerSettings.Current.DesignerGroups then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
    HideOutlines;
  end;
end;

function TAtlasIdeDesignerGroups.HasGroup: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mName: string;
begin
  Result := False;
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    for mName in Context.Model.DesignerNames.NamesOf(TAtlasDesignerAccess.Selection(mEditor, mRoot)) do
    begin
      Result := Result or (Store(mEditor.FileName).IndexOf(FormKey(Context, mEditor.FileName), mName) >= 0);
    end;
  end;
end;

end.

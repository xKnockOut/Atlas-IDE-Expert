/// <summary>Untermenü „Atlas“ im Kontextmenü der Projektverwaltung.</summary>
/// <remarks>
/// Untermenü „Atlas“ im Kontextmenü der Projektverwaltung (#1817,
/// commands.projectContextMenu). Die IDE fragt bei jedem Rechtsklick die
/// angemeldeten IOTAProjectMenuItemCreatorNotifier nach Einträgen
/// (IOTAProjectManagerMenu) und gibt sie nach dem Menü wieder frei; anders als
/// im Editor gibt es deshalb keinen Vorrat fester Plätze.
/// - Beim Aufbau kennt die IDE nur die Art der gewählten Knoten (IdentList:
///   Datei, Ordner, Projekt) und das Projekt; Atlas legt daraus eine ungeklärte
///   Auswahl in TAtlasProjectMenuContext (Atlas.Plugin.Commands.ProjectSelection),
///   fragt Text und Sichtbarkeit der Befehle und lässt Einträge, die nicht
///   passen, weg (statt sie grau zu zeigen).
/// - Beim Ausführen nennt MenuContextList je Knoten Kennung und Projekt; daraus
///   wird die Auswahl geklärt (Units der Dateien, Ordner und Projekte) und liegt
///   während des Befehls in TAtlasProjectMenuContext.
/// - Einträge: „Mit Atlas prüfen“ von Base, danach die Einträge der Module mit
///   TAtlasMenuPlace.ProjectContext (Section = Untermenü, Trennlinien „-“, wie
///   im Kontextmenü des Editors verteilt von Atlas.Plugin.Commands.MenuSlots). Der
///   Befehl wird beim Klick über seine Id neu gesucht: Ein abgemeldetes Modul
///   erreicht er nicht mehr (Regel 3).
/// - Name und Verb jedes Eintrags sind gültige Komponentennamen
///   (TAtlasMenuSlots.MenuName): Die IDE übernimmt Name als TMenuItem.Name, ein
///   Punkt darin ließ jeden Rechtsklick in der Projektverwaltung scheitern.
/// - Die Freigabe meldet den Notifier ab; danach baut die IDE kein Atlas-Menü
///   mehr, und ein noch offenes Menü ruft nichts mehr auf.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.ProjectMenu;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread;

type
  /// <summary>Anmeldung des Untermenüs bei der Projektverwaltung, vom Anlegen bis zur Freigabe.</summary>
  TAtlasIdeProjectMenu = class
  private
    /// <summary>Nummer des Notifiers; -1 ohne Projektverwaltung.</summary>
    FNotifier: Integer;
    /// <summary>Marke für Notifier und Einträge eines offenen Menüs; gilt bis zur Freigabe.</summary>
    FAlive: IAtlasRequestAlive;
  public
    /// <summary>Beim Projektmanager anmelden. ACheck prüft die Units der Auswahl („Mit Atlas prüfen“),
    /// ACheckVisible sagt, ob es den Eintrag gibt.</summary>
    constructor Create(const ACheck: TProc<TArray<string>>; const ACheckVisible: TFunc<Boolean>);
    /// <summary>Meldet den Menü-Notifier bei der IDE ab.</summary>
    destructor Destroy; override;
    /// <summary>True, wenn die IDE den Menü-Notifier angenommen hat.</summary>
    function Installed: Boolean;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Commands.MenuSlots,
  Atlas.Plugin.Commands.ProjectSelection,
  Atlas.IDE.Base.Commands.Hosting.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Commands.Hosting.Services;

const
  // Name und Verb: nur Buchstaben und Ziffern (Komponentenname, siehe oben).
  cRootVerb = 'AtlasProjectMenu';
  cItemVerb = 'AtlasProjectMenuItem';
  cGroupVerb = 'AtlasProjectMenuGroup';
  cCheckId = 'Atlas.ProjectCheck';
  // Weit unten im Menü, nach den Einträgen der IDE; die Abstände lassen Platz für Einträge darunter.
  cRootPosition = 9000000;
  cPositionStep = 10;

type
  /// <summary>„Mit Atlas prüfen“, wie der Konstruktor es bekommen hat.</summary>
  TProjectCheck = record
    /// <summary>Prüft die gewählten Units.</summary>
    Run: TProc<TArray<string>>;
    /// <summary>Ist der Eintrag zu zeigen?</summary>
    Visible: TFunc<Boolean>;
    /// <summary>Marke der Anmeldung.</summary>
    Alive: IAtlasRequestAlive;
  end;

  /// <summary>Ein Eintrag des Untermenüs vor der Verteilung: Befehl mit Text und Sichtbarkeit, Section.</summary>
  TProjectEntry = record
    Id: string;
    Caption: string;
    Section: string;
    Visible: Boolean;
    /// <summary>Prüfung hinter cCheckId; sonst leer.</summary>
    Check: TProc<TArray<string>>;
    /// <summary>Marke der Anmeldung; nil bei einem Untermenü.</summary>
    Alive: IAtlasRequestAlive;
  end;

  /// <summary>Ein Eintrag; die IDE gibt ihn nach dem Menü frei. Ohne CommandId: Untermenü.</summary>
  TProjectMenuItem = class(TNotifierObject, IOTALocalMenu, IOTAProjectManagerMenu)
  private
    FCheck: TProc<TArray<string>>;
    FCaption: string;
    FName: string;
    FParent: string;
    FVerb: string;
    FPosition: Integer;
    FHelpContext: Integer;
    FChecked: Boolean;
    FEnabled: Boolean;
    FMultiSelectable: Boolean;
    FCommandId: string;
    FAlive: IAtlasRequestAlive;
  public
    /// <summary>Text, Befehl und Prüfung aus AEntry; ohne Id ein Untermenü.</summary>
    constructor Create(const AEntry: TProjectEntry; const AVerb, AParent: string; APosition: Integer);
    function GetCaption: string;
    function GetChecked: Boolean;
    function GetEnabled: Boolean;
    function GetHelpContext: Integer;
    function GetName: string;
    function GetParent: string;
    function GetPosition: Integer;
    function GetVerb: string;
    procedure SetCaption(const Value: string);
    procedure SetChecked(Value: Boolean);
    procedure SetEnabled(Value: Boolean);
    procedure SetHelpContext(Value: Integer);
    procedure SetName(const Value: string);
    procedure SetParent(const Value: string);
    procedure SetPosition(Value: Integer);
    procedure SetVerb(const Value: string);
    function GetIsMultiSelectable: Boolean;
    procedure SetIsMultiSelectable(Value: Boolean);
    procedure Execute(const MenuContextList: IInterfaceList); overload;
    function PreExecute(const MenuContextList: IInterfaceList): Boolean;
    function PostExecute(const MenuContextList: IInterfaceList): Boolean;
  end;

  TProjectMenuCreator = class(TNotifierObject, IOTANotifier, IOTAProjectMenuItemCreatorNotifier)
  private
    FCheck: TProjectCheck;
  public
    /// <summary>ACheck ist der Eintrag „Mit Atlas prüfen“.</summary>
    constructor Create(const ACheck: TProjectCheck);
    procedure AddMenu(const Project: IOTAProject; const IdentList: TStrings;
      const ProjectManagerMenuList: IInterfaceList; IsMultiSelect: Boolean);
  end;

function Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.Enabled and TAtlasSettings.Current.ProjectContextMenu and
    not TAtlasGuard.Disabled(TAtlasFeature.EditorCommands);
end;

/// <summary>Dateien des Projekts (Units, Formulare, Ressourcen) aus der Projektverwaltung.</summary>
function FilesOf(const AProject: IOTAProject): TArray<string>;
var
  mIndex, mCount: Integer;
  mInfo: IOTAModuleInfo;
  mFileName: string;
begin
  Result := nil;
  if AProject = nil then
  begin
    Exit;
  end;
  // Einmal in voller Größe anlegen: Projekte mit über 2000 Dateien, Anhängen je Datei kopierte jedes Mal alles.
  SetLength(Result, AProject.GetModuleCount);
  mCount := 0;
  for mIndex := 0 to High(Result) do
  begin
    mInfo := AProject.GetModule(mIndex);
    if mInfo = nil then
    begin
      Continue;
    end;
    mFileName := mInfo.FileName;
    if mFileName <> '' then
    begin
      Result[mCount] := mFileName;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function ProjectFileOf(const AProject: IOTAProject): string;
begin
  Result := '';
  if AProject <> nil then
  begin
    Result := AProject.FileName;
  end;
end;

/// <summary>Auswahl beim Aufbau: Arten aus den Kennungen der IDE; stehen dort schon Dateinamen, gleich geklärt.
/// </summary>
function MenuSelection(const AProject: IOTAProject; const AIdents: TStrings; AMultiple: Boolean):
  TAtlasProjectSelection;
var
  mIdent: string;
  mKinds: TAtlasProjectNodeKinds;
  mPaths: TArray<string>;
begin
  mKinds := [];
  mPaths := nil;
  for mIdent in AIdents do
  begin
    if mIdent = sFileContainer then
    begin
      // Datei unbekannter Art: kann eine Unit sein.
      Include(mKinds, TAtlasProjectNodeKind.SourceFile);
    end
    else if mIdent = sDirectoryContainer then
    begin
      Include(mKinds, TAtlasProjectNodeKind.Folder);
    end
    else if mIdent = sProjectContainer then
    begin
      Include(mKinds, TAtlasProjectNodeKind.Project);
    end
    else if mIdent.Contains(PathDelim) then
    begin
      mPaths := mPaths + [mIdent];
    end;
  end;
  if Length(mPaths) > 0 then
  begin
    Exit(TAtlasProjectSelection.Resolve(mPaths, ProjectFileOf(AProject), FilesOf(AProject)));
  end;
  Result := TAtlasProjectSelection.OfKinds(mKinds, AMultiple, ProjectFileOf(AProject), FilesOf(AProject));
end;

/// <summary>Geklärte Auswahl aus den Knoten beim Ausführen; Knoten verschiedener Projekte zusammen.</summary>
function ExecuteSelection(const AContexts: IInterfaceList): TAtlasProjectSelection;
var
  mIndex: Integer;
  mContext: IOTAProjectMenuContext;
  mPart: TAtlasProjectSelection;
  mProject: IOTAProject;
  mFiles: TArray<string>;
begin
  mProject := nil;
  mFiles := nil;
  Result := Default(TAtlasProjectSelection);
  Result.Resolved := True;
  if AContexts = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AContexts.Count - 1 do
  begin
    if Supports(AContexts[mIndex], IOTAProjectMenuContext, mContext) then
    begin
      // Dateien je Projekt nur einmal lesen, auch wenn viele Knoten desselben Projekts gewählt sind.
      if (mFiles = nil) or (mContext.GetProject <> mProject) then
      begin
        mProject := mContext.GetProject;
        mFiles := FilesOf(mProject);
      end;
      mPart := TAtlasProjectSelection.Resolve([mContext.GetIdent], ProjectFileOf(mProject), mFiles);
      Result := TAtlasProjectSelection.Merge(Result, mPart);
    end;
  end;
end;

/// <summary>Einträge in Reihenfolge: „Mit Atlas prüfen“, dann die der Module. Läuft im Kontext der Auswahl.
/// </summary>
function Entries(const ACheck: TProjectCheck): TArray<TProjectEntry>;
var
  mEntry: TAtlasMenuEntry;
  mCommand: TAtlasModuleCommand;
  mItem: TProjectEntry;
begin
  mItem := Default(TProjectEntry);
  mItem.Id := cCheckId;
  mItem.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ProjectMenuCheck);
  mItem.Check := ACheck.Run;
  mItem.Alive := ACheck.Alive;
  mItem.Visible := Assigned(ACheck.Run) and Assigned(ACheck.Visible) and ACheck.Visible() and
    TAtlasProjectMenuContext.Current.HasUnits;
  Result := [mItem];
  for mEntry in TAtlasCommandsServices.MenuEntries(TAtlasMenuPlace.ProjectContext) do
  begin
    mItem := Default(TProjectEntry);
    mItem.Id := '-';
    mItem.Section := mEntry.Section;
    mItem.Alive := ACheck.Alive;
    if mEntry.CommandId <> '-' then
    begin
      if not TAtlasCommandsServices.FindCommand(mEntry.CommandId, mCommand) then
      begin
        Continue;
      end;
      mItem.Id := mCommand.Id;
      mItem.Caption := mCommand.Caption;
      mItem.Visible := TAtlasCommandsServices.IsVisible(mCommand);
    end;
    Result := Result + [mItem];
  end;
end;

/// <summary>Einträge auf das Untermenü verteilen; AParent ist das Verb von Atlas bzw. einer Gruppe.</summary>
procedure AddList(const AList: TAtlasSlotList; const AEntries: TArray<TProjectEntry>; const AParent: string;
  const AMenus: IInterfaceList; var APosition: Integer);
var
  mSlot, mItem: Integer;
  mEntry: TProjectEntry;
begin
  for mSlot := 0 to High(AList.Items) do
  begin
    mItem := AList.Items[mSlot];
    if (mItem < 0) or not AList.Visible[mSlot] then
    begin
      Continue;
    end;
    Inc(APosition, cPositionStep);
    mEntry := AEntries[mItem];
    if mEntry.Id = '-' then
    begin
      mEntry.Caption := '-';
    end;
    AMenus.Add(TProjectMenuItem.Create(mEntry, TAtlasMenuSlots.MenuName(cItemVerb, APosition), AParent, APosition));
  end;
end;

/// <summary>Eintrag ohne Befehl: Untermenü mit dem Text ACaption.</summary>
function Submenu(const ACaption: string): TProjectEntry;
begin
  Result := Default(TProjectEntry);
  Result.Caption := ACaption;
end;

function AnyShown(const ALayout: TAtlasSlotLayout): Boolean;
var
  mGroup: TAtlasSlotList;
begin
  Result := ALayout.Top.Shown;
  for mGroup in ALayout.Groups do
  begin
    Result := Result or mGroup.Shown;
  end;
end;

procedure AddEntries(const AMenus: IInterfaceList; const ACheck: TProjectCheck);
var
  mEntries: TArray<TProjectEntry>;
  mItems: TArray<TAtlasSlotItem>;
  mLayout: TAtlasSlotLayout;
  mIndex, mPosition: Integer;
  mVerb: string;
begin
  mEntries := Entries(ACheck);
  SetLength(mItems, Length(mEntries));
  for mIndex := 0 to High(mEntries) do
  begin
    mItems[mIndex].Id := mEntries[mIndex].Id;
    mItems[mIndex].Section := mEntries[mIndex].Section;
    mItems[mIndex].Visible := mEntries[mIndex].Visible;
  end;
  // Die IDE baut das Menü jedes Mal neu: so viele Plätze wie Einträge.
  mLayout := TAtlasMenuSlots.Layout(mItems, Length(mItems), Length(mItems), Length(mItems));
  if not AnyShown(mLayout) then
  begin
    Exit;
  end;
  mPosition := cRootPosition;
  AMenus.Add(TProjectMenuItem.Create(Submenu('Atlas'), cRootVerb, '', mPosition));
  AddList(mLayout.Top, mEntries, cRootVerb, AMenus, mPosition);
  for mIndex := 0 to High(mLayout.Groups) do
  begin
    if not mLayout.Groups[mIndex].Shown then
    begin
      Continue;
    end;
    Inc(mPosition, cPositionStep);
    mVerb := TAtlasMenuSlots.MenuName(cGroupVerb, mIndex);
    AMenus.Add(TProjectMenuItem.Create(Submenu(mLayout.Groups[mIndex].Caption), mVerb, cRootVerb, mPosition));
    AddList(mLayout.Groups[mIndex], mEntries, mVerb, AMenus, mPosition);
  end;
end;

procedure RunCommand(const AId: string; const ACheck: TProc<TArray<string>>;
  const ASelection: TAtlasProjectSelection);
var
  mCommand: TAtlasModuleCommand;
begin
  if AId = cCheckId then
  begin
    if Assigned(ACheck) and ASelection.HasUnits then
    begin
      ACheck(ASelection.Units);
    end;
    Exit;
  end;
  // Neu suchen: Seit dem Aufbau des Menüs kann sich das Modul abgemeldet haben (Regel 3).
  if not TAtlasCommandsServices.FindCommand(AId, mCommand) or not Assigned(mCommand.Run) then
  begin
    TAtlasGuard.Log('Project manager: command ' + AId + ' is gone');
    Exit;
  end;
  TAtlasCommandScope.Run(TAtlasFeature.EditorCommands, mCommand.Caption, mCommand.Run);
end;

{ TProjectMenuItem }

constructor TProjectMenuItem.Create(const AEntry: TProjectEntry; const AVerb, AParent: string; APosition: Integer);
begin
  inherited Create;
  FCaption := AEntry.Caption;
  FName := AVerb;
  FVerb := AVerb;
  FParent := AParent;
  FCommandId := AEntry.Id;
  FCheck := AEntry.Check;
  FAlive := AEntry.Alive;
  FPosition := APosition;
  FEnabled := True;
  FMultiSelectable := True;
end;

function TProjectMenuItem.GetCaption: string;
begin
  Result := FCaption;
end;

function TProjectMenuItem.GetChecked: Boolean;
begin
  Result := FChecked;
end;

function TProjectMenuItem.GetEnabled: Boolean;
begin
  Result := FEnabled;
end;

function TProjectMenuItem.GetHelpContext: Integer;
begin
  Result := FHelpContext;
end;

function TProjectMenuItem.GetName: string;
begin
  Result := FName;
end;

function TProjectMenuItem.GetParent: string;
begin
  Result := FParent;
end;

function TProjectMenuItem.GetPosition: Integer;
begin
  Result := FPosition;
end;

function TProjectMenuItem.GetVerb: string;
begin
  Result := FVerb;
end;

procedure TProjectMenuItem.SetCaption(const Value: string);
begin
  FCaption := Value;
end;

procedure TProjectMenuItem.SetChecked(Value: Boolean);
begin
  FChecked := Value;
end;

procedure TProjectMenuItem.SetEnabled(Value: Boolean);
begin
  FEnabled := Value;
end;

procedure TProjectMenuItem.SetHelpContext(Value: Integer);
begin
  FHelpContext := Value;
end;

procedure TProjectMenuItem.SetName(const Value: string);
begin
  FName := Value;
end;

procedure TProjectMenuItem.SetParent(const Value: string);
begin
  FParent := Value;
end;

procedure TProjectMenuItem.SetPosition(Value: Integer);
begin
  FPosition := Value;
end;

procedure TProjectMenuItem.SetVerb(const Value: string);
begin
  FVerb := Value;
end;

function TProjectMenuItem.GetIsMultiSelectable: Boolean;
begin
  Result := FMultiSelectable;
end;

procedure TProjectMenuItem.SetIsMultiSelectable(Value: Boolean);
begin
  FMultiSelectable := Value;
end;

procedure TProjectMenuItem.Execute(const MenuContextList: IInterfaceList);
var
  mSelection: TAtlasProjectSelection;
begin
  // Untermenü, Trennlinie oder schon abgemeldet: nichts.
  if (FCommandId = '') or (FCommandId = '-') or not FAlive.Alive then
  begin
    Exit;
  end;
  try
    mSelection := ExecuteSelection(MenuContextList);
    TAtlasProjectMenuContext.Enter(mSelection);
    try
      RunCommand(FCommandId, FCheck, mSelection);
    finally
      TAtlasProjectMenuContext.Leave;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.EditorCommands, E);
  end;
end;

function TProjectMenuItem.PreExecute(const MenuContextList: IInterfaceList): Boolean;
begin
  Result := True;
end;

function TProjectMenuItem.PostExecute(const MenuContextList: IInterfaceList): Boolean;
begin
  Result := True;
end;

{ TProjectMenuCreator }

constructor TProjectMenuCreator.Create(const ACheck: TProjectCheck);
begin
  inherited Create;
  FCheck := ACheck;
end;

procedure TProjectMenuCreator.AddMenu(const Project: IOTAProject; const IdentList: TStrings;
  const ProjectManagerMenuList: IInterfaceList; IsMultiSelect: Boolean);
begin
  if not FCheck.Alive.Alive or (ProjectManagerMenuList = nil) or (IdentList = nil) or not Wanted then
  begin
    Exit;
  end;
  try
    TAtlasProjectMenuContext.Enter(MenuSelection(Project, IdentList, IsMultiSelect));
    try
      AddEntries(ProjectManagerMenuList, FCheck);
    finally
      TAtlasProjectMenuContext.Leave;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.EditorCommands, E);
  end;
end;

{ TAtlasIdeProjectMenu }

constructor TAtlasIdeProjectMenu.Create(const ACheck: TProc<TArray<string>>; const ACheckVisible: TFunc<Boolean>);
var
  mManager: IOTAProjectManager;
  mCheck: TProjectCheck;
begin
  inherited Create;
  FNotifier := -1;
  FAlive := TAtlasRequestAlive.Create;
  mCheck.Run := ACheck;
  mCheck.Visible := ACheckVisible;
  mCheck.Alive := FAlive;
  if Supports(BorlandIDEServices, IOTAProjectManager, mManager) then
  begin
    FNotifier := mManager.AddMenuItemCreatorNotifier(TProjectMenuCreator.Create(mCheck));
  end;
end;

destructor TAtlasIdeProjectMenu.Destroy;
var
  mManager: IOTAProjectManager;
begin
  // Zuerst die Marke: Ein noch offenes Menü ruft ab hier nichts mehr auf.
  FAlive.Kill;
  if (FNotifier >= 0) and Supports(BorlandIDEServices, IOTAProjectManager, mManager) then
  begin
    mManager.RemoveMenuItemCreatorNotifier(FNotifier);
  end;
  inherited Destroy;
end;

function TAtlasIdeProjectMenu.Installed: Boolean;
begin
  Result := FNotifier >= 0;
end;

end.

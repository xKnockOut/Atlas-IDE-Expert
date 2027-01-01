/// <summary>Auswahlsätze im Designer (#739) in der IDE.</summary>
/// <remarks>
/// - Ablage: lokal in %LOCALAPPDATA%\Atlas\designer-selection-sets.json je
///   Formulardatei (Pfad) oder, mit designer.selectionSets.storage = shared,
///   in .atlas-selection-sets.json im Ordner des Formulars je Dateiname (für
///   die Versionsverwaltung). Die DFM bleibt unberührt.
/// - Menü im Knopf „Gleiche auswählen“: „Auswahl speichern …“ (Name mit
///   Vorschlag aus dem gemeinsamen Wortteil) und je Satz ein Untermenü
///   (wiederherstellen, hinzufügen, entfernen, überschreiben, umbenennen,
///   verschieben, löschen). Leere Sätze sind grau, fehlende Mitglieder stehen
///   in der Beschriftung.
/// - Tasten, solange der Designer den Fokus hat: designer.selectionSets.saveKey
///   (Vorgabe Strg+Umschalt+S, dort statt „Alles speichern“ der IDE) und, mit
///   designer.selectionSets.shortcuts, Strg+Umschalt+1…9 für die ersten neun
///   Sätze. Beim Klick auf einen Satz fügt Umschalt hinzu, Strg entfernt.
/// - Umbenennen und Löschen: Atlas merkt sich die Mitglieder als Komponenten
///   (FreeNotification). Hat eine den Namen gewechselt, zieht der Satz mit;
///   wird sie gelöscht, fällt sie heraus. Schließt das Formular, bleibt alles.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.SelectionSets;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Menus,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeSelectionSets = class;

  /// <summary>Tasten der Auswahlsätze, solange der Designer den Fokus hat.</summary>
  TAtlasSelectionSetKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdeSelectionSets;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  /// <summary>Merkt Mitglieder als Komponenten: gelöscht oder umbenannt.</summary>
  TAtlasSelectionSetWatch = class(TComponent)
  private
    FOwner: TAtlasIdeSelectionSets;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

  TAtlasIdeSelectionSets = class(TAtlasIdeDesignerTool)
  private
    /// <summary>Ablagedatei → Sätze.</summary>
    FStores: TDictionary<string, IAtlasSelectionSets>;
    /// <summary>Ablagedateien, die nicht lesbar waren und nicht überschrieben werden.</summary>
    FKept: TDictionary<string, Boolean>;
    /// <summary>Gemerkte Mitglieder: Komponente → Formulardatei und letzter Name.</summary>
    FSeen: TDictionary<TComponent, TPair<string, string>>;
    FWatch: TAtlasSelectionSetWatch;
    FKeys: TAtlasSelectionSetKeys;
    /// <summary>Ablage der Sätze zur Formulardatei AFormFile (gemerkt je Datei).</summary>
    function Store(const AFormFile: string): IAtlasSelectionSets;
    /// <summary>Speichert die Sätze von AFormFile, wenn sie geändert sind.</summary>
    procedure Save(const AFormFile: string);
    procedure Watch(ARoot: TComponent; const AFormFile: string);
    procedure Reconcile(ARoot: TComponent; const AFormFile: string);
    /// <summary>Komponente AComponent gelöscht: aus den Sätzen nehmen.</summary>
    procedure Deleted(AComponent: TComponent);
    /// <summary>Text des Eintrags für den Satz ASet mit Zahl der Mitglieder und Taste.</summary>
    function SetCaption(const ASet: TAtlasSelectionSet; AIndex: Integer; ARoot: TComponent): string;
    /// <summary>Untermenü für den Satz ASet unter AParent.</summary>
    procedure AddSetMenu(AParent: TMenuItem; const ASet: TAtlasSelectionSet; AIndex: Integer; ARoot: TComponent);
    /// <summary>Klick im Menü: führt die Aktion geschützt aus.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Führt die Aktion AAction mit dem Satz AIndex aus.</summary>
    procedure Run(AAction: TAtlasSetAction; AIndex: Integer);
  public
    /// <summary>Legt das Werkzeug an; AOnMessage bekommt die Meldungen.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Einträge der Sätze für das aktive Formular an AParent anhängen.</summary>
    procedure FillMenu(AParent: TMenuItem);
    /// <summary>Aktuelle Auswahl als neuen Satz speichern (fragt nach dem Namen).</summary>
    procedure SaveSelection;
    /// <summary>Satz AIndex des aktiven Formulars wiederherstellen.</summary>
    procedure Restore(AIndex: Integer);
    /// <summary>Tasten an- oder abmelden (Einstellungen, Designer gezeigt).</summary>
    procedure UpdateKeys(AWanted: Boolean);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Vcl.Dialogs,
  ToolsAPI,
  DesignIntf,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.KeptForm,
  Atlas.Plugin.Settings.Access,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

const
  cKeyPriority = 50;

function Kind: string;
begin
  Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSetsKind);
end;

function Shared: Boolean;
begin
  Result := SameText(TAtlasDesignerSettings.Current.DesignerSelectionSetsStorage,
    TAtlasDesignerSettings.cDesignerSetsShared);
end;

function StoreFile(AContext: TAtlasDesignerContext; const AFormFile: string): string;
begin
  Result := AContext.State.SelectionSetStores.StorePath(AFormFile, Shared, TAppData.Local, TPath.GetTempPath);
end;

function FormKey(AContext: TAtlasDesignerContext; const AFormFile: string): string;
begin
  Result := AContext.State.SelectionSetStores.FormKey(AFormFile, Shared);
end;

/// <summary>Umschalt beim Klick fügt hinzu, Strg entfernt; sonst AAction.</summary>
function ClickAction(AContext: TAtlasDesignerContext; AAction: TAtlasSetAction): TAtlasSetAction;
begin
  Result := AContext.State.SetMenu.ClickAction(AAction, GetKeyState(VK_SHIFT) < 0, GetKeyState(VK_CONTROL) < 0);
end;

/// <summary>„ (Strg+Umschalt+n)“ für Satz AIndex; leer ohne Kürzel.</summary>
function ShortcutText(AContext: TAtlasDesignerContext; AIndex: Integer): string;
begin
  Result := '';
  if TAtlasDesignerSettings.Current.DesignerSelectionSetsShortcuts
    and (AContext.State.SelectionSetStores.ShortcutOf(AIndex) > 0) then
  begin
    Result := ' (' + TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSetsShortcut,
      [AContext.State.SelectionSetStores.ShortcutOf(AIndex)]) + ')';
  end;
end;

{ TAtlasSelectionSetKeys }

function TAtlasSelectionSetKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := False;
  if not mSettings.DesignerSelectionSets or not TAtlasDesignerAccess.Focused then
  begin
    Exit;
  end;
  if (mSettings.DesignerSelectionSetsSaveKey <> 0) and
    (ShortCut(AKey, AShift) = TShortCut(mSettings.DesignerSelectionSetsSaveKey)) then
  begin
    Exit(True);
  end;
  Result := TAtlasDesignerSettings.From(mSettings).DesignerSelectionSetsShortcuts and
    (FOwner.Context.State.SetMenu.ShortcutIndex(AKey, AShift = [ssCtrl, ssShift]) >= 0);
end;

procedure TAtlasSelectionSetKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mOwner: TAtlasIdeSelectionSets;
  mIndex: Integer;
begin
  mOwner := FOwner;
  mIndex := FOwner.Context.State.SetMenu.ShortcutIndex(AKey, AShift = [ssCtrl, ssShift]);
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      if mIndex >= 0 then
      begin
        mOwner.Restore(mIndex);
      end
      else
      begin
        mOwner.SaveSelection;
      end;
    end);
end;

{ TAtlasSelectionSetWatch }

procedure TAtlasSelectionSetWatch.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (FOwner <> nil) then
  begin
    FOwner.Deleted(AComponent);
  end;
end;

{ TAtlasIdeSelectionSets }

constructor TAtlasIdeSelectionSets.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FStores := TDictionary<string, IAtlasSelectionSets>.Create;
  FKept := TDictionary<string, Boolean>.Create;
  FSeen := TDictionary<TComponent, TPair<string, string>>.Create;
  FWatch := TAtlasSelectionSetWatch.Create(nil);
  FWatch.FOwner := Self;
  FKeys := TAtlasSelectionSetKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
end;

destructor TAtlasIdeSelectionSets.Destroy;
var
  mComponent: TComponent;
begin
  TAtlasKeyHook.Remove(FKeys);
  FKeys.Free;
  if (FWatch <> nil) and (FSeen <> nil) then
  begin
    FWatch.FOwner := nil;
    for mComponent in FSeen.Keys do
    begin
      mComponent.RemoveFreeNotification(FWatch);
    end;
  end;
  FWatch.Free;
  FSeen.Free;
  FKept.Free;
  FStores.Free;
  inherited Destroy;
end;

function TAtlasIdeSelectionSets.Store(const AFormFile: string): IAtlasSelectionSets;
var
  mFile: string;
  mSets: IAtlasSelectionSets;
begin
  mFile := TPathKeys.KeyOf(StoreFile(Context, AFormFile));
  if FStores.TryGetValue(mFile, Result) then
  begin
    Exit;
  end;
  mSets := Context.State.SelectionSetStores.New;
  FStores.Add(mFile, mSets);
  if not TAtlasDataFile.Writable(TAtlasDataFile.Load(StoreFile(Context, AFormFile), Kind,
    function(const AText: string): Boolean
    begin
      Result := mSets.LoadJson(AText);
    end)) then
  begin
    FKept.AddOrSetValue(mFile, True);
  end;
  Result := mSets;
end;

procedure TAtlasIdeSelectionSets.Save(const AFormFile: string);
var
  mSets: IAtlasSelectionSets;
begin
  mSets := Store(AFormFile);
  if not mSets.Changed or FKept.ContainsKey(TPathKeys.KeyOf(StoreFile(Context, AFormFile))) then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(StoreFile(Context, AFormFile), mSets.ToJson);
    mSets.Changed := False;
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(Kind, E);
    end;
  end;
end;

/// <summary>Mitglieder aller Sätze des Formulars als Komponenten merken.</summary>
procedure TAtlasIdeSelectionSets.Watch(ARoot: TComponent; const AFormFile: string);
var
  mSet: TAtlasSelectionSet;
  mName: string;
  mComponent: TComponent;
begin
  for mSet in Store(AFormFile).SetsOf(FormKey(Context, AFormFile)) do
  begin
    for mName in mSet.Members do
    begin
      mComponent := ARoot.FindComponent(mName);
      if (mComponent <> nil) and not FSeen.ContainsKey(mComponent) then
      begin
        FSeen.Add(mComponent, TPair<string, string>.Create(AFormFile, mComponent.Name));
        mComponent.FreeNotification(FWatch);
      end;
    end;
  end;
end;

/// <summary>Umbenennungen seit dem letzten Blick nachziehen.</summary>
procedure TAtlasIdeSelectionSets.Reconcile(ARoot: TComponent; const AFormFile: string);
var
  mPair: TPair<TComponent, TPair<string, string>>;
  mRenamed: TArray<TPair<TComponent, string>>;
  mItem: TPair<TComponent, string>;
  mSets: IAtlasSelectionSets;
begin
  mRenamed := nil;
  for mPair in FSeen do
  begin
    if (mPair.Key.Owner = ARoot) and TPathKeys.Same(mPair.Value.Key, AFormFile) and
      not SameText(mPair.Key.Name, mPair.Value.Value) then
    begin
      mRenamed := mRenamed + [TPair<TComponent, string>.Create(mPair.Key, mPair.Value.Value)];
    end;
  end;
  mSets := Store(AFormFile);
  for mItem in mRenamed do
  begin
    mSets.ComponentRenamed(FormKey(Context, AFormFile), mItem.Value, mItem.Key.Name);
    FSeen[mItem.Key] := TPair<string, string>.Create(AFormFile, mItem.Key.Name);
  end;
  Watch(ARoot, AFormFile);
  Save(AFormFile);
end;

procedure TAtlasIdeSelectionSets.Deleted(AComponent: TComponent);
var
  mSeen: TPair<string, string>;
begin
  if not FSeen.TryGetValue(AComponent, mSeen) then
  begin
    Exit;
  end;
  FSeen.Remove(AComponent);
  // Schließt das Formular, gehen alle Komponenten mit: kein Löschen.
  if (AComponent.Owner <> nil) and (csDestroying in AComponent.Owner.ComponentState) then
  begin
    Exit;
  end;
  Store(mSeen.Key).ComponentDeleted(FormKey(Context, mSeen.Key), mSeen.Value);
  Save(mSeen.Key);
end;

function TAtlasIdeSelectionSets.SetCaption(const ASet: TAtlasSelectionSet; AIndex: Integer;
  ARoot: TComponent): string;
var
  mExisting, mMissing: TArray<string>;
  mIndex: Integer;
begin
  Result := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSelectCount, [ASet.Name,
    Length(ASet.Members)]);
  Result := Result + ShortcutText(Context, AIndex);
  mExisting := nil;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    mExisting := mExisting + [ARoot.Components[mIndex].Name];
  end;
  mMissing := Context.State.SelectionSetStores.Missing(ASet, mExisting);
  if Length(mMissing) > 0 then
  begin
    Result := Result + ' ' + TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSetsMissing,
      [string.Join(', ', mMissing)]);
  end;
end;

procedure TAtlasIdeSelectionSets.AddSetMenu(AParent: TMenuItem; const ASet: TAtlasSelectionSet; AIndex: Integer;
  ARoot: TComponent);
const
  cTexts: array[TAtlasSetAction] of TAtlasDesignerTextId = (TAtlasDesignerTextId.DesignerSetsRestore,
    TAtlasDesignerTextId.DesignerSetsAdd, TAtlasDesignerTextId.DesignerSetsRemove,
    TAtlasDesignerTextId.DesignerSetsOverwrite, TAtlasDesignerTextId.DesignerSetsExtend,
    TAtlasDesignerTextId.DesignerSetsRename, TAtlasDesignerTextId.DesignerSetsUp,
    TAtlasDesignerTextId.DesignerSetsDown, TAtlasDesignerTextId.DesignerSetsDelete);
var
  mItem, mAction: TMenuItem;
  mKind: TAtlasSetAction;
begin
  mItem := TMenuItem.Create(AParent.Owner);
  mItem.Caption := SetCaption(ASet, AIndex, ARoot);
  AParent.Add(mItem);
  for mKind := Low(TAtlasSetAction) to High(TAtlasSetAction) do
  begin
    if Context.State.SetMenu.BreakBefore(mKind) then
    begin
      mItem.Add(NewLine);
    end;
    mAction := TMenuItem.Create(AParent.Owner);
    mAction.Caption := TAtlasDesignerStrings.Text(cTexts[mKind]);
    mAction.Tag := Context.State.SetMenu.TagOf(AIndex, mKind);
    mAction.OnClick := MenuClick;
    mAction.Enabled := Context.State.SetMenu.Enabled(mKind, Length(ASet.Members));
    mItem.Add(mAction);
  end;
end;

procedure TAtlasIdeSelectionSets.MenuClick(Sender: TObject);
var
  mTag: Integer;
begin
  mTag := TMenuItem(Sender).Tag;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    var
      mIndex: Integer;
      mAction: TAtlasSetAction;
    begin
      if Context.State.SetMenu.TryDecode(mTag, mIndex, mAction) then
      begin
        Run(ClickAction(Context, mAction), mIndex);
      end
      else
      begin
        SaveSelection;
      end;
    end);
end;

procedure TAtlasIdeSelectionSets.FillMenu(AParent: TMenuItem);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSets: TArray<TAtlasSelectionSet>;
  mItem: TMenuItem;
  mIndex: Integer;
begin
  if not TAtlasSettings.Current.DesignerSelectionSets or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  Reconcile(mRoot, mEditor.FileName);
  mItem := TMenuItem.Create(AParent.Owner);
  mItem.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSetsSave);
  mItem.Tag := TAtlasSetMenuConsts.cSaveTag;
  mItem.OnClick := MenuClick;
  AParent.Add(mItem);
  mSets := Store(mEditor.FileName).SetsOf(FormKey(Context, mEditor.FileName));
  if Length(mSets) = 0 then
  begin
    mItem := TMenuItem.Create(AParent.Owner);
    mItem.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSetsEmpty);
    mItem.Enabled := False;
    AParent.Add(mItem);
  end;
  for mIndex := 0 to High(mSets) do
  begin
    AddSetMenu(AParent, mSets[mIndex], mIndex, mRoot);
  end;
end;

procedure TAtlasIdeSelectionSets.SaveSelection;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
  mName: string;
  mSets: IAtlasSelectionSets;
  mIndex: Integer;
  mKept: TAtlasDesignerKept;
begin
  if not TAtlasSettings.Current.DesignerSelectionSets or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  mKept.Add(mSelected);
  if Length(mSelected) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarNoSelection));
    Exit;
  end;
  mSets := Store(mEditor.FileName);
  mName := Context.State.SelectionSetStores.SuggestName(Context.Model.DesignerNames.NamesOf(mSelected));
  if mName = '' then
  begin
    mName := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSetsDefaultName,
      [Length(mSets.SetsOf(FormKey(Context, mEditor.FileName))) + 1]);
  end;
  if not InputQuery(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSetsSaveTitle),
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSetsSavePrompt), mName) or (Trim(mName) = '') then
  begin
    Exit;
  end;
  if not mKept.Holds then
  begin
    Say(TAtlasDesignerKept.LostText);
    Exit;
  end;
  mIndex := mSets.Add(FormKey(Context, mEditor.FileName), mName, Context.Model.DesignerNames.NamesOf(mSelected));
  Watch(mRoot, mEditor.FileName);
  Save(mEditor.FileName);
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerSetsSaved, [Trim(mName), ShortcutText(Context, mIndex)]));
end;

procedure TAtlasIdeSelectionSets.Restore(AIndex: Integer);
begin
  Run(TAtlasSetAction.Restore, AIndex);
end;

procedure TAtlasIdeSelectionSets.UpdateKeys(AWanted: Boolean);
begin
  if AWanted and TAtlasSettings.Current.DesignerSelectionSets then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
end;

/// <summary>Komponenten zu ANames im Formular ARoot; fehlende fallen weg.</summary>
function ComponentsOf(ARoot: TComponent; const ANames: TArray<string>): TArray<TComponent>;
var
  mName: string;
  mComponent: TComponent;
begin
  Result := nil;
  for mName in ANames do
  begin
    mComponent := ARoot.FindComponent(mName);
    if mComponent <> nil then
    begin
      Result := Result + [mComponent];
    end;
  end;
end;

/// <summary>Satz pflegen: überschreiben, erweitern, umbenennen, verschieben, löschen.</summary>
procedure Maintain(ASets: IAtlasSelectionSets; const AKey: string; AIndex: Integer; AAction: TAtlasSetAction;
  const ASelected: TArray<string>);
var
  mName: string;
begin
  case AAction of
    TAtlasSetAction.Restore, TAtlasSetAction.Add, TAtlasSetAction.Remove:
      // Ändern die Auswahl, nicht den Satz (Run).
      Exit;
    TAtlasSetAction.Overwrite:
      ASets.Replace(AKey, AIndex, ASelected);
    TAtlasSetAction.Extend:
      ASets.Extend(AKey, AIndex, ASelected);
    TAtlasSetAction.Rename:
      begin
        mName := ASets.SetsOf(AKey)[AIndex].Name;
        if InputQuery(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSetsSaveTitle),
          TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSetsSavePrompt), mName) then
        begin
          ASets.Rename(AKey, AIndex, mName);
        end;
      end;
    TAtlasSetAction.Up:
      ASets.Move(AKey, AIndex, -1);
    TAtlasSetAction.Down:
      ASets.Move(AKey, AIndex, 1);
    TAtlasSetAction.Delete:
      ASets.Delete(AKey, AIndex);
  end;
end;

procedure TAtlasIdeSelectionSets.Run(AAction: TAtlasSetAction; AIndex: Integer);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
  mSets: IAtlasSelectionSets;
  mList: TArray<TAtlasSelectionSet>;
  mSelected: TArray<TComponent>;
  mKept: TAtlasDesignerKept;
begin
  if not TAtlasSettings.Current.DesignerSelectionSets or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  mSets := Store(mEditor.FileName);
  mList := mSets.SetsOf(FormKey(Context, mEditor.FileName));
  if (mDesigner = nil) or (AIndex < 0) or (AIndex > High(mList)) then
  begin
    Exit;
  end;
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  if Context.State.SetMenu.Selects(AAction) then
  begin
    TAtlasDesignerAccess.Select(mDesigner, mRoot, Context.State.SetMenu.Combined(mSelected,
      ComponentsOf(mRoot, mList[AIndex].Members), AAction));
    Exit;
  end;
  mKept := TAtlasDesignerKept.Take(mEditor, mRoot);
  Maintain(mSets, FormKey(Context, mEditor.FileName), AIndex, AAction, Context.Model.DesignerNames.NamesOf(mSelected));
  // Umbenennen fragt über einen Dialog; danach kann das Formular neu geladen sein: dann nicht mehr hineinsehen.
  if mKept.Holds then
  begin
    Watch(mRoot, mEditor.FileName);
  end;
  Save(mKept.FileName);
end;

end.

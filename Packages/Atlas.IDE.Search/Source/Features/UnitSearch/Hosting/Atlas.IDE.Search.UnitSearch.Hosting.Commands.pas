/// <summary>Fenster „Units suchen“ in der IDE: zeigen und die Aktionen der IDE übernehmen.</summary>
/// <remarks>
/// Fenster „Units suchen“ (#777) in der IDE:
/// - Zeigen: Lage und Wahl aus %LOCALAPPDATA%\Atlas\unitsearch.json; Einträge,
///   Vorschau und Aktionen (Öffnen, In uses aufnehmen, Testunits …) laufen
///   über Atlas.IDE.Search.UnitSearch.Hosting.Actions.
/// - Strg+F12: Die IDE-Aktion „Units“ (ViewUnitCommand, ersatzweise die Aktion
///   mit Strg+F12) ruft das Atlas-Fenster auf, solange unitSearch.enabled und
///   unitSearch.replaceIdeDialog an sind. Mit gedrückter Umschalttaste, ohne
///   Server und über den Befehl „IDE-Dialog Units suchen“ kommt der IDE-Dialog.
///   Die Einstellungen gelten ohne Neustart; die Freigabe stellt die Aktion zurück.
///   Die Tastenkürzel-Übersicht (#520) fragt die übernommene Aktion über
///   HookedAction ab und zeigt Strg+F12 dann als Atlas-Taste.
/// - Alt+F11 und Umschalt+F12 (#786): Derselbe Baustein übernimmt die
///   IDE-Aktionen „Unit verwenden“ (FileUseUnitCommand) und „Formulare“
///   (ViewFormCommand, ersatzweise die Aktion mit der Taste) nach
///   unitSearch.replaceUseUnitDialog bzw. unitSearch.replaceFormsDialog. Das
///   Fenster öffnet dann im Modus „Unit verwenden in &lt;Unit&gt;“ (Kreise und
///   „schon in uses“ über atlas.useUnitInfo, Einfügen in den gewählten
///   Abschnitt über atlas.server.addUses mit {"section"}, ein
///   Rückgängig-Schritt) bzw. „Formulare suchen“ (Filter t:form|frame|dm,
///   Enter öffnet den Designer). Umschalt, ohne Server und die Befehle
///   „IDE-Dialog Unit verwenden“ / „IDE-Dialog Formulare“ holen die Dialoge
///   der IDE.
/// TAtlasIdeUnitSearch gehört der Shell; nach der Freigabe erreichen weder Antworten des Servers noch Eingereihtes noch
/// ein geschlossenes, aber noch nicht freigegebenes Fenster etwas (IAtlasRequestAlive).
/// Meldungen nur als Zeile in der Meldungsansicht, nie als Dialog.</remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.Commands;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Actions,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Commands.ActionHook,
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Hosting.Actions,
  Atlas.IDE.Search.UnitSearch.Hosting.Data,
  Atlas.IDE.Search.UnitSearch.Hosting.Window;

type
  /// <summary>Fenster „Units suchen“, „Unit verwenden“ und „Formulare“ samt übernommenen IDE-Aktionen.</summary>
  TAtlasIdeUnitSearch = class
  private type
    /// <summary>Hängt sich an OnExecute der IDE-Aktion „Units“, „Unit verwenden“ oder „Formulare“ und gibt sie
    /// beim Freigeben zurück.</summary>
    TUnitDialogHook = class(TAtlasIdeActionHook)
    private
      FOwner: TAtlasIdeUnitSearch;
      FMode: TAtlasUnitSearchMode;
    protected
      /// <summary>Zeigt das Atlas-Fenster oder den Dialog der IDE.</summary>
      procedure Intercept; override;
    public
      /// <summary>Haken an AAction für den Modus AMode; zeigt das Fenster von AOwner.</summary>
      constructor Create(AOwner: TAtlasIdeUnitSearch; AAction: TContainedAction;
        AMode: TAtlasUnitSearchMode); reintroduce;
    end;

    /// <summary>Ein offenes Fenster samt Zustand und Ziel für „In uses aufnehmen“.</summary>
    TOpenSearch = class(TAtlasAliveObject)
    private
      FWindow: TAtlasUnitSearchWindow;
      FState: IAtlasUnitSearchState;
      FTarget: string;
      FMode: TAtlasUnitSearchMode;
    public
      /// <summary>Gilt, solange das Fenster offen ist; Antworten und Eingereihtes prüfen sie zuerst. Der Zeiger
      /// genügt nicht: Das nächste Fenster kann dieselbe Adresse bekommen.</summary>
      property Alive;
      /// <summary>Das Fenster; gehört der Anwendung.</summary>
      property Window: TAtlasUnitSearchWindow read FWindow write FWindow;
      /// <summary>Lage und Wahl, beim Schließen gespeichert.</summary>
      property State: IAtlasUnitSearchState read FState write FState;
      /// <summary>Datei des obersten Editors beim Öffnen; '' ohne.</summary>
      property Target: string read FTarget write FTarget;
      /// <summary>Units, Unit verwenden oder Formulare.</summary>
      property Mode: TAtlasUnitSearchMode read FMode write FMode;
    end;
  private
    // Gilt bis zur Freigabe; Ereignisse des Fensters prüfen sie zuerst.
    FAlive: IAtlasRequestAlive;
    FActions: TAtlasIdeUnitSearchActions;
    // Haken an den Aktionen der IDE; nil, wenn es die Aktion nicht gibt.
    FHooks: array[TAtlasUnitSearchMode] of TUnitDialogHook;
    // Offenes Fenster; nil ohne.
    FCurrent: TOpenSearch;
    /// <summary>Aktion der IDE für AMode; nil, wenn es sie nicht gibt.</summary>
    function FindIdeAction(AMode: TAtlasUnitSearchMode): TContainedAction;
    /// <summary>Übernimmt Atlas die IDE-Aktion des Modus (unitSearch.replace…)?</summary>
    function Replaces(const APlugin: TAtlasPluginSettings; AMode: TAtlasUnitSearchMode): Boolean;
    /// <summary>Projektgruppe, aktives Projekt und gemeinsamer Ordner.</summary>
    procedure GroupInfo(out AGroupFile, AActiveProject, ARoot: string);
    /// <summary>Nimmt AFileName aus dem Verlauf zuletzt geöffneter Dateien (#2288).</summary>
    procedure ForgetRecentFile(AFileName: string);
    /// <summary>Einstellungen des neuen Fensters im Modus AMode; ATargetFile ist die Unit für „Unit verwenden“.
    /// </summary>
    function OptionsFor(AMode: TAtlasUnitSearchMode; const ATargetFile: string): TAtlasUnitSearchOptions;
    /// <summary>Derselbe Modus für dieselbe Unit: offenes Fenster nach vorn holen (True); ein anderes offenes Fenster
    /// wird geschlossen.</summary>
    function BringCurrentToFront(AMode: TAtlasUnitSearchMode; const ATargetFile: string): Boolean;
    /// <summary>Zustand beim Schließen speichern und das Fenster vergessen.</summary>
    procedure ForgetCurrent;
    /// <summary>Verbindet die Ereignisse des Fensters von ASearch.</summary>
    procedure WireEvents(ASearch: TOpenSearch);
    /// <summary>Verbindet „Unit verwenden“ des Fensters mit der Zielunit von ASearch.</summary>
    procedure WireUse(ASearch: TOpenSearch);
    /// <summary>Rückruf für „schon in uses“ (#786); eigene Routine, damit die anonyme Methode nur ihren Parameter
    /// festhält.</summary>
    class function UseInfoArrived(ASearch: TOpenSearch): TProc<TAtlasUseUnitInfo>; static;
    /// <summary>Rückruf für die Einträge; danach im Modus „Unit verwenden“ Kreise und „schon in uses“ der Zielunit
    /// (#786), ohne Antwort ohne Kennzeichen.</summary>
    function EntriesArrived(ASearch: TOpenSearch; ALive: TLspSession): TProc<TAtlasUnitEntries>;
    /// <summary>Einträge erst nach dem Zeichnen und im Hintergrund laden: Das Fenster zeigt so lange „Units werden
    /// geladen …“ und bleibt bedienbar (atlas.server.units braucht bei großen Gruppen Sekunden).</summary>
    procedure LoadLater(ASearch: TOpenSearch; const AActiveProject: string);
    /// <summary>Öffnet ein neues Fenster im Modus AMode und lädt die Einträge.</summary>
    procedure OpenSearch(AMode: TAtlasUnitSearchMode; const ATargetFile: string);
    /// <summary>Sitzung des Servers.</summary>
    function Session: TLspSession;
    /// <summary>Gibt AText in der Meldungszeile aus.</summary>
    procedure Say(const AText: string);
  public
    /// <summary>Units suchen über AServices; hängt sich an die IDE-Aktionen für Strg+F12, Alt+F11 und Umschalt+F12.
    /// </summary>
    constructor Create(const AServices: TAtlasUnitSearchServices);
    /// <summary>Schließt das Fenster und stellt die Aktionen der IDE wieder her.</summary>
    destructor Destroy; override;
    /// <summary>Atlas-Fenster zeigen; abgeschaltet den IDE-Dialog, ohne Server mit AFallback ebenso.</summary>
    procedure Show(AFallback: Boolean); overload;
    /// <summary>Zeigt das Atlas-Fenster ohne Rückfall auf den Dialog der IDE.</summary>
    procedure Show; overload;
    /// <summary>Fenster im Modus AMode (#786); abgeschaltet oder ohne Server mit AFallback der IDE-Dialog.</summary>
    procedure Show(AMode: TAtlasUnitSearchMode; AFallback: Boolean); overload;
    /// <summary>„Unit verwenden“ in die Unit des obersten Editors (#786).</summary>
    procedure ShowUseUnit;
    /// <summary>„Formulare suchen“ (#786).</summary>
    procedure ShowForms;
    /// <summary>Den Dialog der IDE (Ansicht › Units) ohne Umweg über Atlas.</summary>
    procedure ShowIdeDialog; overload;
    /// <summary>Dialog der IDE für den Modus AMode, ohne Umweg über Atlas.</summary>
    procedure ShowIdeDialog(AMode: TAtlasUnitSearchMode); overload;
    /// <summary>Datei › Unit verwenden der IDE (#786).</summary>
    procedure ShowUseUnitIdeDialog;
    /// <summary>Ansicht › Formulare der IDE (#786).</summary>
    procedure ShowFormsIdeDialog;
    /// <summary>Die Aktion der IDE, an die sich Atlas für Strg+F12 gehängt hat; nil ohne (#520).</summary>
    function HookedAction: TBasicAction;
    /// <summary>Datei für Lage und Wahl des Fensters.</summary>
    class function StateFile: string; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.IOUtils,
  Vcl.Forms,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings,
  Atlas.IDE.Search.UnitSearch.Hosting.Texts,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Commands.IdeActions,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Text.AppData;

function Settings: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Current;
end;

{ TAtlasIdeUnitSearch.TUnitDialogHook }

constructor TAtlasIdeUnitSearch.TUnitDialogHook.Create(AOwner: TAtlasIdeUnitSearch; AAction: TContainedAction;
  AMode: TAtlasUnitSearchMode);
begin
  FOwner := AOwner;
  FMode := AMode;
  inherited Create(AAction);
end;

procedure TAtlasIdeUnitSearch.TUnitDialogHook.Intercept;
var
  mPlugin: TAtlasPluginSettings;
begin
  mPlugin := Settings;
  // Umschalttaste (etwa beim Klick ins Menü Ansicht) holt den IDE-Dialog; abgeschaltet nach Fehlern (#493) oder
  // Fehler beim Öffnen ebenso: Die Taste darf nie ins Leere gehen.
  if not FOwner.FActions.Logic.TakesAction(mPlugin.UnitSearchEnabled, FOwner.Replaces(mPlugin, FMode),
    GetKeyState(VK_SHIFT) < 0, TAtlasGuard.Disabled(TAtlasFeature.UnitSearch)) then
  begin
    RunOriginal;
    Exit;
  end;
  if not TAtlasGuard.Run(TAtlasFeature.UnitSearch,
    procedure
    begin
      FOwner.Show(FMode, True);
    end) then
  begin
    RunOriginal;
  end;
end;

{ TAtlasIdeUnitSearch }

constructor TAtlasIdeUnitSearch.Create(const AServices: TAtlasUnitSearchServices);
var
  mAction: TContainedAction;
  mMode: TAtlasUnitSearchMode;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FActions := TAtlasIdeUnitSearchActions.Create(AServices);
  for mMode := Low(TAtlasUnitSearchMode) to High(TAtlasUnitSearchMode) do
  begin
    mAction := FindIdeAction(mMode);
    if mAction <> nil then
    begin
      FHooks[mMode] := TUnitDialogHook.Create(Self, mAction, mMode);
    end
    else
    begin
      TAtlasGuard.Log('Units suchen: IDE-Aktion für ' + FActions.Logic.IdeActionKey(mMode) + ' nicht gefunden');
    end;
  end;
end;

destructor TAtlasIdeUnitSearch.Destroy;
var
  mMode: TAtlasUnitSearchMode;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  if FCurrent <> nil then
  begin
    FCurrent.Window.OnClosed := nil;
    FCurrent.Window.Free;
    FreeAndNil(FCurrent);
  end;
  for mMode := Low(TAtlasUnitSearchMode) to High(TAtlasUnitSearchMode) do
  begin
    FreeAndNil(FHooks[mMode]);
  end;
  FreeAndNil(FActions);
  inherited Destroy;
end;

function TAtlasIdeUnitSearch.FindIdeAction(AMode: TAtlasUnitSearchMode): TContainedAction;
begin
  // Ersatz ohne Treffer beim Namen: die Aktion mit der Standardtaste.
  Result := TAtlasIdeActions.Find(FActions.Logic.IdeActionName(AMode),
    TextToShortCut(FActions.Logic.IdeActionKey(AMode)));
end;

function TAtlasIdeUnitSearch.Replaces(const APlugin: TAtlasPluginSettings; AMode: TAtlasUnitSearchMode): Boolean;
var
  mUnitSearch: TAtlasUnitSearchValues;
begin
  mUnitSearch := TAtlasUnitSearchSettings.From(APlugin);
  Result := FActions.Logic.Replaces(AMode, APlugin.UnitSearchReplaceIdeDialog,
    mUnitSearch.UnitSearchReplaceUseUnitDialog, mUnitSearch.UnitSearchReplaceFormsDialog);
end;

procedure TAtlasIdeUnitSearch.GroupInfo(out AGroupFile, AActiveProject, ARoot: string);
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
  mGroupFile, mProjectFile: string;
begin
  mGroupFile := '';
  mProjectFile := '';
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    mGroup := mServices.MainProjectGroup;
    if mGroup <> nil then
    begin
      mGroupFile := mGroup.FileName;
    end;
    mProject := mServices.GetActiveProject;
    if mProject <> nil then
    begin
      mProjectFile := mProject.FileName;
    end;
  end;
  FActions.Logic.GroupInfo(mGroupFile, mProjectFile, AGroupFile, AActiveProject, ARoot);
end;

function TAtlasIdeUnitSearch.Session: TLspSession;
begin
  Result := FActions.Session;
end;

procedure TAtlasIdeUnitSearch.Say(const AText: string);
begin
  FActions.Say(AText);
end;

procedure TAtlasIdeUnitSearch.Show(AFallback: Boolean);
begin
  Show(TAtlasUnitSearchMode.Search, AFallback);
end;

procedure TAtlasIdeUnitSearch.Show;
begin
  Show(False);
end;

procedure TAtlasIdeUnitSearch.ShowUseUnit;
begin
  Show(TAtlasUnitSearchMode.UseUnit, False);
end;

procedure TAtlasIdeUnitSearch.ShowForms;
begin
  Show(TAtlasUnitSearchMode.Forms, False);
end;

procedure TAtlasIdeUnitSearch.ShowIdeDialog;
begin
  ShowIdeDialog(TAtlasUnitSearchMode.Search);
end;

procedure TAtlasIdeUnitSearch.ShowIdeDialog(AMode: TAtlasUnitSearchMode);
begin
  if FHooks[AMode] <> nil then
  begin
    FHooks[AMode].RunOriginal;
  end
  else
  begin
    TAtlasIdeUnitSearchActions.RunNamedAction(FActions.Logic.IdeActionName(AMode));
  end;
end;

procedure TAtlasIdeUnitSearch.ShowUseUnitIdeDialog;
begin
  ShowIdeDialog(TAtlasUnitSearchMode.UseUnit);
end;

procedure TAtlasIdeUnitSearch.ShowFormsIdeDialog;
begin
  ShowIdeDialog(TAtlasUnitSearchMode.Forms);
end;

function TAtlasIdeUnitSearch.HookedAction: TBasicAction;
begin
  Result := nil;
  if FHooks[TAtlasUnitSearchMode.Search] <> nil then
  begin
    Result := FHooks[TAtlasUnitSearchMode.Search].Action;
  end;
end;

class function TAtlasIdeUnitSearch.StateFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'unitsearch.json');
end;

procedure TAtlasIdeUnitSearch.ForgetRecentFile(AFileName: string);
begin
  FActions.ForgetRecent(AFileName);
end;

function TAtlasIdeUnitSearch.OptionsFor(AMode: TAtlasUnitSearchMode;
  const ATargetFile: string): TAtlasUnitSearchOptions;
var
  mUnitSearch: TAtlasUnitSearchValues;
  mPlugin: TAtlasPluginSettings;
  mLogic: IAtlasUnitSearchLogic;
begin
  mPlugin := Settings;
  mUnitSearch := TAtlasUnitSearchSettings.From(mPlugin);
  mLogic := FActions.Logic;
  Result := Default(TAtlasUnitSearchOptions);
  Result.Logic := mLogic;
  Result.Filters := mUnitSearch.UnitSearchFilters;
  Result.FilterSyntax := mUnitSearch.UnitSearchFilterSyntax;
  Result.Preview := mUnitSearch.UnitSearchPreview;
  Result.PreviewForm := mUnitSearch.UnitSearchPreviewForm;
  Result.PreviewUsedBy := mUnitSearch.UnitSearchPreviewUsedBy;
  Result.PreviewAutoCollapse := mUnitSearch.UnitSearchPreviewAutoCollapse;
  Result.MultiSelect := mUnitSearch.UnitSearchMultiSelect;
  Result.Actions := mUnitSearch.UnitSearchActions;
  Result.AddUses := mUnitSearch.UnitSearchActionsAddUses;
  Result.RememberCollapsed := mUnitSearch.UnitSearchRememberCollapsed;
  Result.PathStyle := mLogic.PathStyleFromText(mUnitSearch.UnitSearchPathStyle);
  Result.Grouping := mLogic.GroupingFromText(mUnitSearch.UnitSearchGroupBy);
  Result.DefaultOrigins := mLogic.OriginsForScope(mUnitSearch.UnitSearchDefaultScope);
  Result.Recent := mUnitSearch.UnitSearchRecent;
  // Entf in „Zuletzt“ (#2288): auch aus dem Verlauf von „Schnell öffnen“.
  Result.ForgetRecent := ForgetRecentFile;
  GroupInfo(Result.GroupFile, Result.ActiveProject, Result.Root);
  Result.Mode := AMode;
  Result.TargetUnit := mLogic.TargetUnit(AMode, ATargetFile);
end;

function TAtlasIdeUnitSearch.BringCurrentToFront(AMode: TAtlasUnitSearchMode; const ATargetFile: string): Boolean;
begin
  Result := False;
  if FCurrent = nil then
  begin
    Exit;
  end;
  Result := FActions.Logic.KeepsWindow(FCurrent.Mode, AMode, FCurrent.Target, ATargetFile);
  if Result then
  begin
    FCurrent.Window.Show;
    FCurrent.Window.SetFocus;
    Exit;
  end;
  FCurrent.Window.Close;
  if FCurrent <> nil then
  begin
    FCurrent.Window.OnClosed := nil;
    FreeAndNil(FCurrent);
  end;
end;

procedure TAtlasIdeUnitSearch.ForgetCurrent;
begin
  if FCurrent = nil then
  begin
    Exit;
  end;
  try
    FCurrent.State.Save(TAtlasIdeUnitSearch.StateFile);
  except
    // Die Meldung kann den Pfad enthalten; ReportNotWritten nennt nur die Klasse.
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cUnitSearchStateKind, E);
    end;
  end;
  FreeAndNil(FCurrent);
end;

procedure TAtlasIdeUnitSearch.WireUse(ASearch: TOpenSearch);
var
  mTargetFile: string;
  mAlive: IAtlasRequestAlive;
begin
  // Läuft OnUse nach dem Schließen, ist ASearch frei: nur die Datei von oben.
  mTargetFile := ASearch.Target;
  mAlive := FAlive;
  ASearch.Window.OnUse :=
    procedure(const AEntries: TArray<TAtlasUnitEntry>; ASection: TAtlasUseUnitSection)
    var
      mChosen: TArray<TAtlasUnitEntry>;
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      mChosen := AEntries;
      TAtlasGuard.Run(TAtlasFeature.UnitSearch,
        procedure
        begin
          FActions.UseUnits(mChosen, mTargetFile, ASection);
        end);
    end;
end;

procedure TAtlasIdeUnitSearch.WireEvents(ASearch: TOpenSearch);
var
  mAlive, mOpen: IAtlasRequestAlive;
begin
  // Ein geschlossenes Fenster gibt die VCL erst später frei, auch nach diesem Objekt.
  mAlive := FAlive;
  mOpen := ASearch.Alive;
  ASearch.Window.OnClosed :=
    procedure
    begin
      if mOpen.Alive then
      begin
        ForgetCurrent;
      end;
    end;
  ASearch.Window.OnPreview :=
    function(const AEntry: TAtlasUnitEntry): TAtlasUnitPreview
    begin
      if mAlive.Alive then
      begin
        Result := FActions.Preview(AEntry);
      end
      else
      begin
        Result := Default(TAtlasUnitPreview);
      end;
    end;
  ASearch.Window.OnAction :=
    procedure(AAction: TAtlasUnitSearchAction; const AEntries: TArray<TAtlasUnitEntry>)
    var
      mTarget: string;
      mChosen: TArray<TAtlasUnitEntry>;
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      mTarget := '';
      if mOpen.Alive then
      begin
        mTarget := FCurrent.Target;
      end;
      mChosen := AEntries;
      TAtlasGuard.Run(TAtlasFeature.UnitSearch,
        procedure
        begin
          FActions.Run(AAction, mChosen, mTarget);
        end);
    end;
  WireUse(ASearch);
end;

class function TAtlasIdeUnitSearch.UseInfoArrived(ASearch: TOpenSearch): TProc<TAtlasUseUnitInfo>;
var
  mSearch: TOpenSearch;
  mAlive: IAtlasRequestAlive;
begin
  mSearch := ASearch;
  mAlive := ASearch.Alive;
  Result :=
    procedure(AInfo: TAtlasUseUnitInfo)
    begin
      if mAlive.Alive then
      begin
        mSearch.Window.SetUseInfo(AInfo);
      end;
    end;
end;

function TAtlasIdeUnitSearch.EntriesArrived(ASearch: TOpenSearch; ALive: TLspSession): TProc<TAtlasUnitEntries>;
var
  mSearch: TOpenSearch;
  mLive: TLspSession;
  mAlive: IAtlasRequestAlive;
begin
  mSearch := ASearch;
  mLive := ALive;
  mAlive := ASearch.Alive;
  Result :=
    procedure(AEntries: TAtlasUnitEntries)
    begin
      // Inzwischen geschlossen oder neu geöffnet: Die Antwort gehört keinem Fenster mehr.
      if not mAlive.Alive then
      begin
        Exit;
      end;
      mSearch.Window.SetEntries(AEntries);
      if (mSearch.Mode = TAtlasUnitSearchMode.UseUnit) and (FActions.Session = mLive) then
      begin
        FActions.LoadUseInfo(mLive, mSearch.Target, UseInfoArrived(mSearch));
      end;
    end;
end;

procedure TAtlasIdeUnitSearch.LoadLater(ASearch: TOpenSearch; const AActiveProject: string);
var
  mSearch: TOpenSearch;
  mActive: string;
  mAlive: IAtlasRequestAlive;
begin
  mSearch := ASearch;
  mActive := AActiveProject;
  mAlive := ASearch.Alive;
  TAtlasMainThread.ForceQueue(TAtlasFeature.UnitSearch,
    procedure
    var
      mLive: TLspSession;
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      // Startet den Server bei Bedarf; der Befehl selbst läuft dann im Hintergrund.
      mLive := FActions.Session;
      if (mLive = nil) or not FActions.LoadEntries(mActive, EntriesArrived(mSearch, mLive)) then
      begin
        FActions.Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchNoServer));
      end;
    end);
end;

procedure TAtlasIdeUnitSearch.OpenSearch(AMode: TAtlasUnitSearchMode; const ATargetFile: string);
var
  mOptions: TAtlasUnitSearchOptions;
  mSearch: TOpenSearch;
begin
  mOptions := OptionsFor(AMode, ATargetFile);
  mSearch := TOpenSearch.Create;
  mSearch.Mode := AMode;
  mSearch.State := mOptions.Logic.NewState;
  // Fehlt, unbrauchbar oder gesperrt: Vorgaben; TAtlasDataFile legt Unbrauchbares beiseite und protokolliert
  // ohne Pfad, eine gesperrte Datei schreibt Save nicht.
  mSearch.State.Load(TAtlasIdeUnitSearch.StateFile);
  mSearch.Target := ATargetFile;
  mSearch.Window := TAtlasUnitSearchWindow.CreateSearch(Application, mOptions, mSearch.State,
    TAtlasIdeStyle.Colors);
  FCurrent := mSearch;
  WireEvents(mSearch);
  mSearch.Window.ShowOver(Screen.MonitorFromWindow(GetForegroundWindow).WorkareaRect);
  LoadLater(mSearch, mOptions.ActiveProject);
end;

procedure TAtlasIdeUnitSearch.Show(AMode: TAtlasUnitSearchMode; AFallback: Boolean);
var
  mTargetFile: string;
begin
  // Abgeschaltet: der Dialog der IDE übernimmt.
  if not Settings.UnitSearchEnabled then
  begin
    ShowIdeDialog(AMode);
    Exit;
  end;
  if Session = nil then
  begin
    Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchNoServer));
    if AFallback then
    begin
      ShowIdeDialog(AMode);
    end;
    Exit;
  end;
  mTargetFile := TAtlasEditorBuffer.TopFileName;
  if (AMode = TAtlasUnitSearchMode.UseUnit) and not FActions.UsesTarget(mTargetFile) then
  begin
    Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchUsesNone));
    Exit;
  end;
  if not BringCurrentToFront(AMode, mTargetFile) then
  begin
    OpenSearch(AMode, mTargetFile);
  end;
end;

end.

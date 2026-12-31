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
///   Die Einstellungen gelten ohne Neustart; Uninstall stellt die Aktion zurück.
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
/// Meldungen nur als Zeile in der Meldungsansicht, nie als Dialog.</remarks>
unit Atlas.IDE.Search.UnitSearch.Hosting.Commands;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Hosting.Actions;

type
  TAtlasIdeUnitSearch = class
  private class var
    FHooks: array[TAtlasUnitSearchMode] of TComponent;
  private
    /// <summary>Sitzung des Servers.</summary>
    class function Session: TLspSession; static;
    /// <summary>Gibt AText in der Meldungszeile aus.</summary>
    class procedure Say(const AText: string); static;
  public
    /// <summary>Dienste und Logik von der Komposition. Hängt sich an die IDE-Aktion für Strg+F12.</summary>
    class procedure Install(const AServices: TAtlasUnitSearchServices); static;
    /// <summary>Schließt das Fenster und stellt die Aktionen der IDE wieder her.</summary>
    class procedure Uninstall; static;
    /// <summary>Atlas-Fenster zeigen; abgeschaltet den IDE-Dialog, ohne Server mit AFallback ebenso.</summary>
    class procedure Show(AFallback: Boolean); overload; static;
    /// <summary>Zeigt das Atlas-Fenster ohne Rückfall auf den Dialog der IDE.</summary>
    class procedure Show; overload; static;
    /// <summary>Fenster im Modus AMode (#786); abgeschaltet oder ohne Server mit AFallback der IDE-Dialog.</summary>
    class procedure Show(AMode: TAtlasUnitSearchMode; AFallback: Boolean); overload; static;
    /// <summary>„Unit verwenden“ in die Unit des obersten Editors (#786).</summary>
    class procedure ShowUseUnit; static;
    /// <summary>„Formulare suchen“ (#786).</summary>
    class procedure ShowForms; static;
    /// <summary>Den Dialog der IDE (Ansicht › Units) ohne Umweg über Atlas.</summary>
    class procedure ShowIdeDialog; overload; static;
    /// <summary>Dialog der IDE für den Modus AMode, ohne Umweg über Atlas.</summary>
    class procedure ShowIdeDialog(AMode: TAtlasUnitSearchMode); overload; static;
    /// <summary>Datei › Unit verwenden der IDE (#786).</summary>
    class procedure ShowUseUnitIdeDialog; static;
    /// <summary>Ansicht › Formulare der IDE (#786).</summary>
    class procedure ShowFormsIdeDialog; static;
    /// <summary>Die Aktion der IDE, an die sich Atlas für Strg+F12 gehängt hat; nil ohne (#520).</summary>
    class function HookedAction: TBasicAction; static;
    /// <summary>Datei für Lage und Wahl des Fensters.</summary>
    class function StateFile: string; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Winapi.Windows,
  System.Types,
  System.IOUtils,
  System.Actions,
  Vcl.ActnList,
  Vcl.Forms,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings,
  Atlas.IDE.Search.UnitSearch.Hosting.Texts,
  Atlas.IDE.Search.UnitSearch.Hosting.Data,
  Atlas.IDE.Search.UnitSearch.Hosting.Window,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Commands.ActionHook,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Text.AppData;

type
  /// <summary>Hängt sich an OnExecute der IDE-Aktion „Units“, „Unit verwenden“ oder „Formulare“ und gibt sie
  /// beim Freigeben zurück.</summary>
  TUnitDialogHook = class(TAtlasIdeActionHook)
  private
    FMode: TAtlasUnitSearchMode;
  protected
    procedure Intercept; override;
  public
    constructor Create(AAction: TContainedAction; AMode: TAtlasUnitSearchMode); reintroduce;
  end;

  /// <summary>Ein offenes Fenster samt Zustand und Ziel für „In uses aufnehmen“.</summary>
  TOpenSearch = class
  private
    FWindow: TAtlasUnitSearchWindow;
    FState: IAtlasUnitSearchState;
    FTarget: string;
    FMode: TAtlasUnitSearchMode;
  public
    property Window: TAtlasUnitSearchWindow read FWindow write FWindow;
    property State: IAtlasUnitSearchState read FState write FState;
    /// <summary>Datei des obersten Editors beim Öffnen; '' ohne.</summary>
    property Target: string read FTarget write FTarget;
    property Mode: TAtlasUnitSearchMode read FMode write FMode;
  end;

var
  Current: TOpenSearch;

function FindIdeAction(AMode: TAtlasUnitSearchMode): TContainedAction;
var
  mServices: INTAServices;
  mIndex: Integer;
  mAction: TContainedAction;
  mKey: TShortCut;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    mAction := mServices.ActionList.Actions[mIndex];
    if SameText(mAction.Name, TAtlasIdeUnitSearchActions.Logic.IdeActionName(AMode)) then
    begin
      Exit(mAction);
    end;
  end;
  // Ersatz: die Aktion mit der Standardtaste.
  mKey := TextToShortCut(TAtlasIdeUnitSearchActions.Logic.IdeActionKey(AMode));
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    mAction := mServices.ActionList.Actions[mIndex];
    if (mAction is TCustomAction) and (TCustomAction(mAction).ShortCut = mKey) then
    begin
      Exit(mAction);
    end;
  end;
end;

/// <summary>Übernimmt Atlas die IDE-Aktion des Modus (unitSearch.replace…)?</summary>
function Replaces(const APlugin: TAtlasPluginSettings; AMode: TAtlasUnitSearchMode): Boolean;
var
  mUnitSearch: TAtlasUnitSearchValues;
begin
  mUnitSearch := TAtlasUnitSearchSettings.From(APlugin);
  Result := TAtlasIdeUnitSearchActions.Logic.Replaces(AMode, APlugin.UnitSearchReplaceIdeDialog,
    mUnitSearch.UnitSearchReplaceUseUnitDialog, mUnitSearch.UnitSearchReplaceFormsDialog);
end;

function Settings: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Current;
end;

{ TUnitDialogHook }

constructor TUnitDialogHook.Create(AAction: TContainedAction; AMode: TAtlasUnitSearchMode);
begin
  FMode := AMode;
  inherited Create(AAction);
end;

procedure TUnitDialogHook.Intercept;
var
  mPlugin: TAtlasPluginSettings;
begin
  mPlugin := Settings;
  // Umschalttaste (etwa beim Klick ins Menü Ansicht) holt den IDE-Dialog; abgeschaltet nach Fehlern (#493) oder
  // Fehler beim Öffnen ebenso: Die Taste darf nie ins Leere gehen.
  if not TAtlasIdeUnitSearchActions.Logic.TakesAction(mPlugin.UnitSearchEnabled, Replaces(mPlugin, FMode),
    GetKeyState(VK_SHIFT) < 0, TAtlasGuard.Disabled(TAtlasFeature.UnitSearch)) then
  begin
    RunOriginal;
    Exit;
  end;
  if not TAtlasGuard.Run(TAtlasFeature.UnitSearch,
    procedure
    begin
      TAtlasIdeUnitSearch.Show(FMode, True);
    end) then
  begin
    RunOriginal;
  end;
end;

{ Hilfen }

procedure GroupInfo(out AGroupFile, AActiveProject, ARoot: string);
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
  TAtlasIdeUnitSearchActions.Logic.GroupInfo(mGroupFile, mProjectFile, AGroupFile, AActiveProject, ARoot);
end;

{ TAtlasIdeUnitSearch }

class function TAtlasIdeUnitSearch.Session: TLspSession;
begin
  Result := TAtlasIdeUnitSearchActions.Session;
end;

class procedure TAtlasIdeUnitSearch.Say(const AText: string);
begin
  TAtlasIdeUnitSearchActions.Say(AText);
end;

class procedure TAtlasIdeUnitSearch.Install(const AServices: TAtlasUnitSearchServices);
var
  mAction: TContainedAction;
  mMode: TAtlasUnitSearchMode;
begin
  TAtlasIdeUnitSearchActions.Install(AServices);
  for mMode := Low(TAtlasUnitSearchMode) to High(TAtlasUnitSearchMode) do
  begin
    FHooks[mMode] := nil;
    mAction := FindIdeAction(mMode);
    if mAction <> nil then
    begin
      FHooks[mMode] := TUnitDialogHook.Create(mAction, mMode);
    end
    else
    begin
      TAtlasGuard.Log('Units suchen: IDE-Aktion für ' + TAtlasIdeUnitSearchActions.Logic.IdeActionKey(mMode) +
        ' nicht gefunden');
    end;
  end;
end;

class procedure TAtlasIdeUnitSearch.Uninstall;
var
  mMode: TAtlasUnitSearchMode;
begin
  if Current <> nil then
  begin
    Current.Window.OnClosed := nil;
    Current.Window.Free;
    FreeAndNil(Current);
  end;
  for mMode := Low(TAtlasUnitSearchMode) to High(TAtlasUnitSearchMode) do
  begin
    FreeAndNil(FHooks[mMode]);
  end;
  TAtlasIdeUnitSearchActions.Uninstall;
end;

class procedure TAtlasIdeUnitSearch.Show(AFallback: Boolean);
begin
  Show(TAtlasUnitSearchMode.Search, AFallback);
end;

class procedure TAtlasIdeUnitSearch.Show;
begin
  Show(False);
end;

class procedure TAtlasIdeUnitSearch.ShowUseUnit;
begin
  Show(TAtlasUnitSearchMode.UseUnit, False);
end;

class procedure TAtlasIdeUnitSearch.ShowForms;
begin
  Show(TAtlasUnitSearchMode.Forms, False);
end;

class procedure TAtlasIdeUnitSearch.ShowIdeDialog;
begin
  ShowIdeDialog(TAtlasUnitSearchMode.Search);
end;

class procedure TAtlasIdeUnitSearch.ShowIdeDialog(AMode: TAtlasUnitSearchMode);
begin
  if FHooks[AMode] <> nil then
  begin
    TUnitDialogHook(FHooks[AMode]).RunOriginal;
  end
  else
  begin
    TAtlasIdeUnitSearchActions.RunNamedAction(TAtlasIdeUnitSearchActions.Logic.IdeActionName(AMode));
  end;
end;

class procedure TAtlasIdeUnitSearch.ShowUseUnitIdeDialog;
begin
  ShowIdeDialog(TAtlasUnitSearchMode.UseUnit);
end;

class procedure TAtlasIdeUnitSearch.ShowFormsIdeDialog;
begin
  ShowIdeDialog(TAtlasUnitSearchMode.Forms);
end;

class function TAtlasIdeUnitSearch.HookedAction: TBasicAction;
begin
  Result := nil;
  if FHooks[TAtlasUnitSearchMode.Search] <> nil then
  begin
    Result := TUnitDialogHook(FHooks[TAtlasUnitSearchMode.Search]).Action;
  end;
end;

class function TAtlasIdeUnitSearch.StateFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'unitsearch.json');
end;

/// <summary>Nimmt AFileName aus dem Verlauf zuletzt geöffneter Dateien (#2288).</summary>
procedure ForgetRecentFile(AFileName: string);
begin
  TAtlasIdeUnitSearchActions.ForgetRecent(AFileName);
end;

/// <summary>Einstellungen des neuen Fensters im Modus AMode; ATargetFile ist die Unit für „Unit verwenden“.
/// </summary>
function OptionsFor(AMode: TAtlasUnitSearchMode; const ATargetFile: string): TAtlasUnitSearchOptions;
var
  mUnitSearch: TAtlasUnitSearchValues;
  mPlugin: TAtlasPluginSettings;
  mLogic: IAtlasUnitSearchLogic;
begin
  mPlugin := Settings;
  mUnitSearch := TAtlasUnitSearchSettings.From(mPlugin);
  mLogic := TAtlasIdeUnitSearchActions.Logic;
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

/// <summary>Derselbe Modus für dieselbe Unit: offenes Fenster nach vorn holen (True); ein anderes offenes
/// Fenster wird geschlossen.</summary>
function BringCurrentToFront(AMode: TAtlasUnitSearchMode; const ATargetFile: string): Boolean;
begin
  Result := False;
  if Current = nil then
  begin
    Exit;
  end;
  Result := TAtlasIdeUnitSearchActions.Logic.KeepsWindow(Current.Mode, AMode, Current.Target, ATargetFile);
  if Result then
  begin
    Current.Window.Show;
    Current.Window.SetFocus;
    Exit;
  end;
  Current.Window.Close;
  if Current <> nil then
  begin
    Current.Window.OnClosed := nil;
    FreeAndNil(Current);
  end;
end;

/// <summary>Zustand beim Schließen speichern und das Fenster vergessen.</summary>
procedure ForgetCurrent;
begin
  if Current = nil then
  begin
    Exit;
  end;
  try
    Current.State.Save(TAtlasIdeUnitSearch.StateFile);
  except
    // Die Meldung kann den Pfad enthalten; ReportNotWritten nennt nur die Klasse.
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cUnitSearchStateKind, E);
    end;
  end;
  FreeAndNil(Current);
end;

procedure WireEvents(ASearch: TOpenSearch);
var
  mTargetFile: string;
begin
  // Läuft OnUse nach dem Schließen, ist ASearch frei: nur die Datei von oben.
  mTargetFile := ASearch.Target;
  ASearch.Window.OnClosed :=
    procedure
    begin
      ForgetCurrent;
    end;
  ASearch.Window.OnPreview :=
    function(const AEntry: TAtlasUnitEntry): TAtlasUnitPreview
    begin
      Result := TAtlasIdeUnitSearchActions.Preview(AEntry);
    end;
  ASearch.Window.OnAction :=
    procedure(AAction: TAtlasUnitSearchAction; const AEntries: TArray<TAtlasUnitEntry>)
    var
      mTarget: string;
      mChosen: TArray<TAtlasUnitEntry>;
    begin
      mTarget := '';
      if Current <> nil then
      begin
        mTarget := Current.Target;
      end;
      mChosen := AEntries;
      TAtlasGuard.Run(TAtlasFeature.UnitSearch,
        procedure
        begin
          TAtlasIdeUnitSearchActions.Run(AAction, mChosen, mTarget);
        end);
    end;
  ASearch.Window.OnUse :=
    procedure(const AEntries: TArray<TAtlasUnitEntry>; ASection: TAtlasUseUnitSection)
    var
      mChosen: TArray<TAtlasUnitEntry>;
    begin
      mChosen := AEntries;
      TAtlasGuard.Run(TAtlasFeature.UnitSearch,
        procedure
        begin
          TAtlasIdeUnitSearchActions.UseUnits(mChosen, mTargetFile, ASection);
        end);
    end;
end;

/// <summary>Rückruf für „schon in uses“ (#786); eigene Routine, damit die anonyme Methode nur ihren Parameter
/// festhält.</summary>
function UseInfoArrived(ASearch: TOpenSearch): TProc<TAtlasUseUnitInfo>;
var
  mSearch: TOpenSearch;
begin
  mSearch := ASearch;
  Result :=
    procedure(AInfo: TAtlasUseUnitInfo)
    begin
      if Current = mSearch then
      begin
        mSearch.Window.SetUseInfo(AInfo);
      end;
    end;
end;

/// <summary>Rückruf für die Einträge; danach im Modus „Unit verwenden“ Kreise und „schon in uses“ der Zielunit
/// (#786), ohne Antwort ohne Kennzeichen.</summary>
function EntriesArrived(ASearch: TOpenSearch; ALive: TLspSession): TProc<TAtlasUnitEntries>;
var
  mSearch: TOpenSearch;
  mLive: TLspSession;
begin
  mSearch := ASearch;
  mLive := ALive;
  Result :=
    procedure(AEntries: TAtlasUnitEntries)
    begin
      // Inzwischen geschlossen oder neu geöffnet: Die Antwort gehört keinem Fenster mehr.
      if Current <> mSearch then
      begin
        Exit;
      end;
      mSearch.Window.SetEntries(AEntries);
      if (mSearch.Mode = TAtlasUnitSearchMode.UseUnit) and (TAtlasIdeUnitSearchActions.Session = mLive) then
      begin
        TAtlasIdeUnitSearchActions.LoadUseInfo(mLive, mSearch.Target, UseInfoArrived(mSearch));
      end;
    end;
end;

/// <summary>Einträge erst nach dem Zeichnen und im Hintergrund laden: Das Fenster zeigt so lange „Units werden
/// geladen …“ und bleibt bedienbar (atlas.server.units braucht bei großen Gruppen Sekunden).</summary>
procedure LoadLater(ASearch: TOpenSearch; const AActiveProject: string);
var
  mSearch: TOpenSearch;
  mActive: string;
begin
  mSearch := ASearch;
  mActive := AActiveProject;
  TAtlasMainThread.ForceQueue(TAtlasFeature.UnitSearch,
    procedure
    var
      mLive: TLspSession;
    begin
      if Current <> mSearch then
      begin
        Exit;
      end;
      // Startet den Server bei Bedarf; der Befehl selbst läuft dann im Hintergrund.
      mLive := TAtlasIdeUnitSearchActions.Session;
      if (mLive = nil) or not TAtlasIdeUnitSearchActions.LoadEntries(mActive, EntriesArrived(mSearch, mLive)) then
      begin
        TAtlasIdeUnitSearchActions.Say(TAtlasUnitSearchStrings.Text(TAtlasUnitSearchTextId.UnitSearchNoServer));
      end;
    end);
end;

procedure OpenSearch(AMode: TAtlasUnitSearchMode; const ATargetFile: string);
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
  Current := mSearch;
  WireEvents(mSearch);
  mSearch.Window.ShowOver(Screen.MonitorFromWindow(GetForegroundWindow).WorkareaRect);
  LoadLater(mSearch, mOptions.ActiveProject);
end;

class procedure TAtlasIdeUnitSearch.Show(AMode: TAtlasUnitSearchMode; AFallback: Boolean);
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
  if (AMode = TAtlasUnitSearchMode.UseUnit) and not TAtlasIdeUnitSearchActions.UsesTarget(mTargetFile) then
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

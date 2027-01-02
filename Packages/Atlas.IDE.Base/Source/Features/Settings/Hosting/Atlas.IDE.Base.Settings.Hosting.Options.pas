/// <summary>Meldet die Seite „Atlas“ unter Tools › Optionen an und verbindet sie mit den Einstellungen.</summary>
/// <remarks>
/// Meldet die Seite „Atlas“ unter Tools › Optionen › Drittanbieter an
/// (INTAAddInOptions, #227) und verbindet sie mit den Einstellungen in der
/// Registry. Vervollständigung und Favoriten (#418, #458) bringt das Modul Editor als Abschnitt mit.
/// Die Unterseiten „Snippets“ (#51), „Tastenkonflikte“ (#494) und „Server“
/// (#227) stehen in Atlas.IDE.Base.Settings.Hosting.SubPages.
/// Abschnitt Symbolindex (#492): Kennzahlen aus atlas.server.status, „Index neu
/// aufbauen“ und „Index löschen“ über die Befehle des Servers, im Hintergrund
/// (#874): Die Antwort kommt im Hauptthread und geht nur an die Seite, für die
/// sie bestellt wurde (FGeneration), solange der Dialog offen ist.
/// Den Index-Cache leert die Seite „Atlas.Server“ über AtlasServer.exe als
/// Prozess (TAtlasIdeServerActions); Baseline und Unterdrückungen gehören dem
/// Modul Prüfregeln (#1755).
/// ShowSetting (#628, „Einstellungen dazu …“): öffnet Tools › Optionen, wählt
/// die Seite „Atlas“ in der Baumansicht des Dialogs (soweit sie sich finden
/// lässt) und zeigt dort die Einstellung mit markierter Zeile (Reveal).
/// Seite Issue-Tracker: Den Abschnitt mit Verbindungen, Projekten, Abfragen
/// und Prüfungen baut das Modul Tracker (#1455, Atlas.IDE.Tracker.Shell.SettingsProvider).
/// ShowSetting mit Vorgabe („zuordnen …“ aus „Meine Issues“, #1261) reicht die
/// Vorgabe nach dem Laden an den Abschnitt, dem die Einstellung gehört.
/// Seite Versionsverwaltung: baut und verdrahtet das Modul Versionsverwaltung
/// als Abschnitt (#1905); nach OK liest es settings.json über ApplySettings neu.
/// ShowVcsServer reicht den Ordner als Vorgabe an dessen Abschnitt.
/// Speichern (#2372): Jeder Knoten (Base, je Modul, Tastenkonflikte) trägt beim
/// Schließen nur seine Änderungen in einen gemeinsamen Stapel ein. Gespeichert
/// und gemeldet (OnChanged: Tasten, Module, Startseite …) wird einmal, nachdem
/// die IDE den Dialog geschlossen hat; ohne Änderung gar nicht. So entsteht je
/// Dialog nur ein Einstellungsstand.
/// Öffnen (#3502): Die IDE legt beim Öffnen des Dialogs den Frame jedes Knotens
/// an, auch ungesehener. Base und jedes Modul bekommen deshalb einen leeren
/// Rahmen (TAtlasSettingsNodeFrame); die Seite entsteht und lädt erst, wenn der
/// Knoten zum ersten Mal gezeigt wird. Ein nie gezeigter Knoten ändert nichts.
/// Jede Seite misst ihren Aufbau in den Plugin-Zeiten (Funktion Einstellungen,
/// Aktion „Options page: &lt;Knoten&gt;“).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Options;

interface

uses
  System.SysUtils,
  System.JSON;

type
  /// <summary>Befehl an den Server im Hintergrund (#874); ADone im Hauptthread mit der Antwort, nil ohne Server
  /// oder bei Fehler. Den Wert gibt der Aufrufer von ADone frei.</summary>
  TAtlasServerCommand = reference to procedure(ACommand: string; ADone: TProc<TJSONValue>);

  /// <summary>Was die Optionsseiten von anderen Features brauchen; setzt die Composition (die Seiten
  /// importieren Befehlszählung, Tipps, Code Insight-Manager und Vervollständigung nicht). Nicht gesetzte Haken
  /// bleiben ohne Wirkung bzw. liefern ''.</summary>
  TAtlasOptionsHooks = record
    /// <summary>Befehl an den Server (#492).</summary>
    Command: TAtlasServerCommand;
    /// <summary>Pfad der mitgelieferten AtlasServer.exe.</summary>
    DefaultServerPath: TFunc<string>;
    /// <summary>Ordner der Live Templates der IDE (#487).</summary>
    IdeTemplateFolder: TFunc<string>;
    /// <summary>Ordner der eigenen Code-Vorlagen (#51).</summary>
    SnippetFolder: TFunc<string>;
  end;

  TAtlasOptionsRegistration = class
  public
    /// <summary>Meldet die Seiten mit den Haken AHooks bei der IDE an.</summary>
    class procedure Register(const AHooks: TAtlasOptionsHooks); static;
    /// <summary>Meldet die Seiten ab; speichert vorher noch ausstehende Änderungen.</summary>
    class procedure Unregister; static;
    /// <summary>Tools › Optionen öffnen und auf der Seite „Atlas“ die Einstellung AKey (Name der
    /// Plugin-Einstellung) zeigen und markieren (#628).</summary>
    class procedure ShowSetting(const AKey: string); overload; static;
    /// <summary>Wie ShowSetting; danach bekommt der Abschnitt des Moduls, dem AKey gehört, die Vorgabe AArgument
    /// (z. B. „zuordnen …“ mit dem Projekt, #1261).</summary>
    class procedure ShowSetting(const AKey, AArgument: string); overload; static;
    /// <summary>„Anmeldung am Server nötig – prüfen …“ (#1287): Tools › Optionen auf der Seite Versionsverwaltung
    /// öffnen und den Serverzugang für AFolder prüfen.</summary>
    class procedure ShowVcsServer(const AFolder: string); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Vcl.Forms,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.NodeScope,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.NodeFrame,
  Atlas.IDE.Base.Settings.Hosting.Overview,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Groups,
  Atlas.Plugin.Settings.ModuleSwitches,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Base.Settings.Hosting.SubPages,
  Atlas.IDE.Base.Settings.Hosting.OptionsDialog,
  Atlas.IDE.Base.Settings.Hosting.OptionsTree,
  Atlas.IDE.Base.Settings.Hosting.ModuleNodes,
  Atlas.IDE.Base.Settings.Hosting.PageOptions,
  Atlas.IDE.Base.Settings.Hosting.Page.General,
  Atlas.IDE.Base.Settings.Hosting.Page.Index,
  Atlas.IDE.Base.Settings.Hosting.Page.Sections,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Settings.Hosting.Services;

type
  TAtlasAddInOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasSettingsPage;
    /// <summary>Knoten je Package (#1903): Besitzer, Überschrift im Baum ('Atlas.Module.Tests') und im Kopf.
    /// </summary>
    FScope: TAtlasSettingsNodeScope;
    FCaption: string;
    FTitle: string;
    /// <summary>Stand beim Laden; gespeichert wird nur, was der Knoten daran geändert hat.</summary>
    FLoaded: TAtlasPluginSettings;
    /// <summary>Zählt die angelegten Seiten; eine späte Antwort für eine geschlossene Seite verfällt (#874).</summary>
    FGeneration: Integer;
    /// <summary>Sagt, ob die Seite noch offen und dieselbe ist wie beim Aufruf; hält das Objekt bis dahin.</summary>
    function Alive: TFunc<Boolean>;
    /// <summary>Führt ACommand im Hintergrund aus; AText macht aus der Antwort (nil ohne Server) den Text für
    /// die Seite.</summary>
    procedure Run(const ACommand: string; const AText: TFunc<TJSONValue, string>);
    /// <summary>Seite im Rahmen AHost anlegen, verbinden und laden (#3502: erst beim ersten Zeigen).</summary>
    procedure BuildPage(AHost: TAtlasSettingsNodeFrame);
    /// <summary>Verbindet und lädt die neue Seite APage.</summary>
    procedure LoadPage(APage: TAtlasSettingsPage);
  public
    constructor Create(const AScope: TAtlasSettingsNodeScope; const ACaption, ATitle: string);
    function GetArea: string;
    function GetCaption: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    procedure DialogClosed(Accepted: Boolean);
    function ValidateContents: Boolean;
    function GetHelpContext: Integer;
    function IncludeInIDEInsight: Boolean;
  end;

  /// <summary>Übersicht „Atlas“ (#1903): Stand der Packages und Suche.</summary>
  TAtlasOverviewOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasSettingsOverview;
    procedure LoadPage(APage: TAtlasSettingsOverview);
  public
    function GetArea: string;
    function GetCaption: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    procedure DialogClosed(Accepted: Boolean);
    function ValidateContents: Boolean;
    function GetHelpContext: Integer;
    function IncludeInIDEInsight: Boolean;
  end;

var
  Options: INTAAddInOptions;
  /// <summary>Knoten „Base“ unter „Module“ (#1903).</summary>
  BaseOptions: INTAAddInOptions;
  ServerOptions: INTAAddInOptions;
  SnippetOptions: INTAAddInOptions;
  KeysOptions: INTAAddInOptions;
  /// <summary>Gesetzt von Register, geleert von Unregister.</summary>
  Hooks: TAtlasOptionsHooks;
  /// <summary>Änderungen der Knoten seit dem letzten Speichern (#2372).</summary>
  Batch: TAtlasSettingsBatch;
  /// <summary>Speichern nach dem Dialog ist eingereiht.</summary>
  CommitQueued: Boolean;
  /// <summary>Einstellung, die die Seite „Atlas“ beim nächsten Anlegen zeigen soll (#628); '' ohne.</summary>
  PendingReveal: string;
  /// <summary>Vorgabe zu PendingReveal für den Abschnitt eines Moduls (#1455); '' ohne.</summary>
  PendingArgument: string;
  /// <summary>Rückfall, solange der modale Dialog offen ist: wählt die Seite „Atlas“ im Baum.</summary>
  Selector: TAtlasOptionsSelector;

/// <summary>Im offenen Dialog zum Knoten der Einstellung springen (Übersicht und Suchfeld der Knoten, #1903, #1884).
/// </summary>
procedure OpenFromOverview(ASetting, ASwitch: string); forward;

function NodeOfSetting(const AKey: string): INTAAddInOptions; forward;

/// <summary>Treffer der Suche unter den globalen Server-Einstellungen: Dialog „Weitere globale Einstellungen“ an
/// der Einstellung APath öffnen (smartIndent.afterEnter u. a. stehen nur dort).</summary>
procedure OpenGlobalSetting(APath: string);
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasProjectSettings.ShowGlobalSetting(APath);
    end);
end;

/// <summary>Ist das Package mit dem Modulschalter ASwitch installiert (hat es einen Knoten)? '' = Base.</summary>
function ModuleInstalled(const ASwitch: string): Boolean;
begin
  Result := (ASwitch = '') or (TAtlasModuleNodes.NodeOfSwitch(ASwitch) <> nil);
end;

/// <summary>Name des Packages zum Modulschalter ASwitch.</summary>
function ModuleNameOf(ASwitch: string): string;
begin
  Result := TAtlasModuleNodes.NameOfSwitch(ASwitch);
end;

/// <summary>Eingetragene Änderungen einmal speichern; danach meldet die Quelle von TAtlasSettings sie einmal
/// (#2372).</summary>
procedure CommitBatch;
var
  mSettings: TAtlasPluginSettings;
begin
  CommitQueued := False;
  if not Batch.HasChanges then
  begin
    Exit;
  end;
  // Auf den jetzigen Stand: Was seit dem Öffnen anderswo gespeichert wurde, bleibt.
  mSettings := Batch.ApplyTo(TAtlasSettings.Stored);
  Batch.Clear;
  TAtlasSettings.Update(mSettings);
end;

/// <summary>Speichern und Abgleich mit der IDE einmal nach dem Dialog einreihen: Die IDE ruft DialogClosed für jeden
/// Knoten, erst danach läuft die Warteschlange.</summary>
procedure QueueCommit;
begin
  if CommitQueued then
  begin
    Exit;
  end;
  CommitQueued := True;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          CommitBatch;
          // Strukturhervorhebung und Help Insight der IDE erst nach dem Dialog abgleichen: Mit OK
          // schreibt die IDE danach ihre Editoroptionen aus dem Speicher zurück, auch die Schalter,
          // die Atlas abgeschaltet hatte. Sonst zeigt sie ab dem nächsten Start wieder beide Tooltips.
          TAtlasSettings.SyncIde;
        end);
    end);
end;

/// <summary>Ein Knoten ist geschlossen: mit OK seine Änderungen eintragen und das Speichern einreihen.</summary>
procedure NodeClosed(AAccepted: Boolean; const ABefore, AAfter: TAtlasPluginSettings);
begin
  if AAccepted then
  begin
    Batch.Add(ABefore, AAfter);
    QueueCommit;
  end;
end;

{ TAtlasAddInOptions }

constructor TAtlasAddInOptions.Create(const AScope: TAtlasSettingsNodeScope; const ACaption, ATitle: string);
begin
  inherited Create;
  FScope := AScope;
  FCaption := ACaption;
  FTitle := ATitle;
end;

function TAtlasAddInOptions.Alive: TFunc<Boolean>;
var
  mKeep: INTAAddInOptions;
  mOwner: TAtlasAddInOptions;
  mGeneration: Integer;
begin
  // mKeep hält das Objekt, bis die Antwort da ist; ob die Seite noch dieselbe ist, sagt FGeneration.
  mKeep := Self;
  mOwner := Self;
  mGeneration := FGeneration;
  Result :=
    function: Boolean
    begin
      Result := (mKeep <> nil) and (mOwner.FPage <> nil) and (mOwner.FGeneration = mGeneration);
    end;
end;

procedure TAtlasAddInOptions.Run(const ACommand: string; const AText: TFunc<TJSONValue, string>);
var
  mAlive: TFunc<Boolean>;
  mPage: TAtlasSettingsPage;
  mText: TFunc<TJSONValue, string>;
begin
  mText := AText;
  if not Assigned(Hooks.Command) then
  begin
    if FPage <> nil then
    begin
      FPage.Part<TAtlasSettingsIndexPart>.IndexAnswered(mText(nil));
    end;
    Exit;
  end;
  mAlive := Alive();
  mPage := FPage;
  Hooks.Command(ACommand,
    procedure(AAnswer: TJSONValue)
    begin
      if mAlive() then
      begin
        TAtlasGuard.Run(TAtlasFeature.Settings,
          procedure
          begin
            mPage.Part<TAtlasSettingsIndexPart>.IndexAnswered(mText(AAnswer));
          end);
      end;
    end);
end;

function TAtlasAddInOptions.GetArea: string;
begin
  // Leer: unter „Drittanbieter“, wie die Open Tools API empfiehlt.
  Result := '';
end;

function TAtlasAddInOptions.GetCaption: string;
begin
  Result := FCaption;
end;

function TAtlasAddInOptions.GetFrameClass: TCustomFrameClass;
begin
  // Leerer Rahmen (#3502): Die Seite folgt beim ersten Zeigen.
  Result := TAtlasSettingsNodeFrame;
end;

procedure TAtlasAddInOptions.FrameCreated(AFrame: TCustomFrame);
var
  mKeep: INTAAddInOptions;
begin
  // Die IDE legt beim Öffnen den Frame jedes Knotens an (#3502). Die ganze Seite je Knoten kostete mit allen
  // Modulen Sekunden; gebaut wird sie erst, wenn der Knoten gezeigt wird. mKeep hält den Knoten so lange wie den
  // Rahmen, auch wenn sein Modul währenddessen geht.
  FPage := nil;
  mKeep := Self;
  (AFrame as TAtlasSettingsNodeFrame).OnBuild :=
    procedure(AHost: TAtlasSettingsNodeFrame)
    begin
      (mKeep as TAtlasAddInOptions).BuildPage(AHost);
    end;
end;

procedure TAtlasAddInOptions.BuildPage(AHost: TAtlasSettingsNodeFrame);
var
  mPage: TAtlasSettingsPage;
begin
  mPage := nil;
  if not TAtlasSettingsNodeFrame.Measure(FTitle,
    procedure
    begin
      mPage := TAtlasSettingsPage.Create(AHost);
      LoadPage(mPage);
      // Erst geladen einhängen: Das Fenster (CreateWnd) entsteht dann mit den Werten.
      AHost.Attach(mPage);
    end) then
  begin
    // Halb geladen: Beim Schließen nichts von dieser Seite übernehmen.
    FPage := nil;
  end;
end;

procedure TAtlasAddInOptions.LoadPage(APage: TAtlasSettingsPage);
var
  mReveal: Boolean;
begin
  Inc(FGeneration);
  FPage := APage;
  FPage.Part<TAtlasSettingsGeneralPart>.DefaultServerPath := HookText(Hooks.DefaultServerPath);
  TAtlasPageOptions.ConnectServerVersion(FPage);
  // „Einstellungen dazu …“ (#628): gewünschte Zeile zeigen, nur in ihrem Knoten. Der Dialog kann zuerst einen anderen
  // anlegen; dessen Seite spränge auf einen verborgenen Unterpunkt.
  mReveal := (PendingReveal <> '') and ((NodeOfSetting(PendingReveal) as TObject) = Self);
  if mReveal then
  begin
    FPage.Reveal(PendingReveal);
  end;
  // Symbolindex (#492): vor LoadFrom, das die Kennzahlen gleich anzeigt.
  TAtlasPageOptions.ConnectIndex(FPage, Run);
  TAtlasPageOptions.ConnectTransfer(FPage);
  TAtlasPageOptions.ConnectHelp(FPage);
  // Suchfeld über dem Baum (#1884): nur installierte Packages; Treffer anderer Knoten im offenen Dialog öffnen.
  FPage.Search.OnInstalled := ModuleInstalled;
  FPage.Search.OnModuleName := ModuleNameOf;
  FPage.OnOpenSetting := OpenFromOverview;
  FPage.OnOpenGlobalSetting := OpenGlobalSetting;
  // Knoten je Package (#1903): nur, was diesem Knoten gehört.
  FPage.SetTitle(FTitle);
  FPage.ApplyScope(FScope);
  FLoaded := TAtlasSettings.Stored;
  FPage.LoadFrom(FLoaded);
  // Vorgabe für den Abschnitt eines Moduls (#1455), z. B. „zuordnen …“ aus „Meine Issues“: nach dem Laden.
  if mReveal and (PendingArgument <> '') then
  begin
    FPage.Part<TAtlasSettingsSectionsPart>.ShowSettingArgument(PendingReveal, PendingArgument);
  end;
  if mReveal then
  begin
    PendingReveal := '';
    PendingArgument := '';
  end;
end;

procedure TAtlasAddInOptions.DialogClosed(Accepted: Boolean);
begin
  PendingReveal := '';
  PendingArgument := '';
  try
    // Nur die Änderungen dieses Knotens: Ein anderer Knoten hat vielleicht dieselbe Einstellung (#1903).
    if FPage <> nil then
    begin
      NodeClosed(Accepted, FLoaded, FPage.CurrentSettings);
    end
    else if Accepted then
    begin
      QueueCommit;
    end;
    FPage := nil;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
  end;
end;

function TAtlasAddInOptions.ValidateContents: Boolean;
begin
  Result := True;
end;

function TAtlasAddInOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasAddInOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

/// <summary>Seite eines Moduls unter „Module“ (#1903): die Optionsseite, gefiltert auf das Modul.</summary>
function ModuleOptions(const AInfo: TAtlasModuleInfo): INTAAddInOptions;
begin
  Result := TAtlasAddInOptions.Create(TAtlasSettingsNodeScope.Module(AInfo.Id, AInfo.Switch),
    TAtlasModuleNodes.CaptionOf(AInfo.Name), AInfo.Name);
end;

{ TAtlasOverviewOptions }

function TAtlasOverviewOptions.GetArea: string;
begin
  Result := '';
end;

function TAtlasOverviewOptions.GetCaption: string;
begin
  Result := 'Atlas';
end;

function TAtlasOverviewOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasSettingsOverview;
end;

/// <summary>Klick in der Übersicht: Einstellung ASetting im Knoten des Modulschalters ASwitch ('' = Base) zeigen;
/// ASetting '' = Knoten „Module“.</summary>
procedure OpenFromOverview(ASetting, ASwitch: string);
var
  mName: string;
  mNode: INTAAddInOptions;
begin
  if ASetting = '' then
  begin
    TAtlasIdeOptionsDialog.SelectNode([TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsModulesNode)]);
    Exit;
  end;
  mName := 'Base';
  if ASwitch <> '' then
  begin
    mName := TAtlasModuleNodes.NameOfSwitch(ASwitch);
  end;
  PendingReveal := ASetting;
  if not TAtlasIdeOptionsDialog.SelectNode([TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsModulesNode),
    mName]) then
  begin
    PendingReveal := '';
    Exit;
  end;
  // Schon einmal gezeigter Knoten (#1884): Die IDE legt seine Seite nicht neu an, also selbst zeigen.
  mNode := TAtlasModuleNodes.NodeOfSwitch(ASwitch);
  if (mNode <> nil) and ((mNode as TObject) is TAtlasAddInOptions) and
    (TAtlasAddInOptions(mNode as TObject).FPage <> nil) then
  begin
    TAtlasAddInOptions(mNode as TObject).FPage.Reveal(ASetting);
    PendingReveal := '';
  end;
end;

procedure TAtlasOverviewOptions.FrameCreated(AFrame: TCustomFrame);
var
  mPage: TAtlasSettingsOverview;
begin
  // Gemessen wie jede Optionsseite (#3502); Exceptions meldet die Sicherung.
  mPage := AFrame as TAtlasSettingsOverview;
  TAtlasSettingsNodeFrame.Measure(GetCaption,
    procedure
    begin
      LoadPage(mPage);
    end);
end;

procedure TAtlasOverviewOptions.LoadPage(APage: TAtlasSettingsOverview);
var
  mKnown: TArray<TAtlasKnownModule>;
  mModule: TAtlasKnownModule;
  mInstalled, mOn: Integer;
  mCatalog: TAtlasSettingsCatalog;
  mSwitches: TArray<TAtlasModuleSwitch>;
  mSettings: TAtlasPluginSettings;
begin
  FPage := APage;
  mKnown := TAtlasSettingsHost.Known;
  mSettings := TAtlasSettings.Stored;
  mCatalog := TAtlasSettingsCatalog.CreateDefault;
  try
    mSwitches := TAtlasModuleSwitches.Read(mCatalog);
  finally
    mCatalog.Free;
  end;
  mInstalled := 0;
  mOn := 0;
  for mModule in mKnown do
  begin
    if mModule.Installed then
    begin
      Inc(mInstalled);
      // Ohne Modulschalter immer an.
      if (mModule.Info.Switch = '') or TAtlasModuleSwitches.IsOn(mSettings, mSwitches, mModule.Info.Switch) then
      begin
        Inc(mOn);
      end;
    end;
  end;
  FPage.OnModuleName :=
    function(ASwitch: string): string
    begin
      Result := TAtlasModuleNodes.NameOfSwitch(ASwitch);
    end;
  // Klick auf einen Treffer bzw. die Zeile der Packages (#1903): im offenen Dialog zum Knoten springen; die Seite
  // dort zeigt die Einstellung beim Anlegen (PendingReveal).
  FPage.OnOpen := OpenFromOverview;
  FPage.OnOpenGlobal := OpenGlobalSetting;
  // Suche (#1884): nur installierte Packages, Zustand nach den gespeicherten Werten, abschaltbar.
  FPage.OnInstalled := ModuleInstalled;
  FPage.OnSettings :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasSettings.Stored;
    end;
  FPage.SetSearchAvailable(mSettings.SettingsSearch);
  FPage.Load(mInstalled, Length(mKnown), mOn);
end;

procedure TAtlasOverviewOptions.DialogClosed(Accepted: Boolean);
begin
  // Nur Anzeige und Suche: Die Knoten speichern ihre Werte selbst.
  FPage := nil;
end;

function TAtlasOverviewOptions.ValidateContents: Boolean;
begin
  Result := True;
end;

function TAtlasOverviewOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasOverviewOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

{ TAtlasOptionsRegistration }

class procedure TAtlasOptionsRegistration.Register(const AHooks: TAtlasOptionsHooks);
var
  mServices: INTAEnvironmentOptionsServices;
begin
  if (Options = nil) and Supports(BorlandIDEServices, INTAEnvironmentOptionsServices, mServices) then
  begin
    Hooks := AHooks;
    Options := TAtlasOverviewOptions.Create;
    mServices.RegisterAddInOptions(Options);
    // Zuerst „Module“ mit Base und je Modul einem Knoten, dann Snippets, Tastenkonflikte, Server (#1903).
    BaseOptions := TAtlasAddInOptions.Create(TAtlasSettingsNodeScope.Base, TAtlasModuleNodes.CaptionOf('Base'),
      'Base');
    TAtlasModuleNodes.Start(BaseOptions, ModuleOptions);
    SnippetOptions := TAtlasSnippetOptions.Create(AHooks.IdeTemplateFolder, AHooks.SnippetFolder);
    mServices.RegisterAddInOptions(SnippetOptions);
    KeysOptions := TAtlasKeysOptions.Create(NodeClosed);
    mServices.RegisterAddInOptions(KeysOptions);
    ServerOptions := TAtlasServerOptions.Create;
    mServices.RegisterAddInOptions(ServerOptions);
  end;
end;

class procedure TAtlasOptionsRegistration.Unregister;
var
  mServices: INTAEnvironmentOptionsServices;
begin
  TAtlasModuleNodes.Stop;
  // Mit OK geschlossen, aber noch nicht gespeichert: Die Warteschlange erreicht nach dem Abmelden nichts mehr.
  if CommitQueued then
  begin
    TAtlasGuard.Run(TAtlasFeature.Settings, CommitBatch);
  end;
  Batch.Clear;
  if Supports(BorlandIDEServices, INTAEnvironmentOptionsServices, mServices) then
  begin
    if SnippetOptions <> nil then
    begin
      mServices.UnregisterAddInOptions(SnippetOptions);
    end;
    if KeysOptions <> nil then
    begin
      mServices.UnregisterAddInOptions(KeysOptions);
    end;
    if ServerOptions <> nil then
    begin
      mServices.UnregisterAddInOptions(ServerOptions);
    end;
    if Options <> nil then
    begin
      mServices.UnregisterAddInOptions(Options);
    end;
  end;
  BaseOptions := nil;
  SnippetOptions := nil;
  KeysOptions := nil;
  ServerOptions := nil;
  Options := nil;
  Hooks := Default(TAtlasOptionsHooks);
  PendingReveal := '';
  PendingArgument := '';
  FreeAndNil(Selector);
end;

/// <summary>Knoten, in dem die Einstellung AKey steht (#1903): der des Moduls, dem sie gehört, sonst Base.
/// Schlüssel, die nur die Seite kennt (Zeilen der Versionsverwaltung wie „VcsProjects“), nach ihrer Vorsilbe.
/// </summary>
function NodeOfSetting(const AKey: string): INTAAddInOptions;
var
  mCatalog: TAtlasSettingsCatalog;
  mGroups: TAtlasSettingsGroups;
  mSwitch: string;
begin
  mCatalog := TAtlasSettingsCatalog.CreateDefault;
  mGroups := TAtlasSettingsGroups.Create(mCatalog);
  try
    mSwitch := TAtlasSettingsNodeScope.SwitchOfKey(mCatalog, mGroups, AKey);
  finally
    mGroups.Free;
    mCatalog.Free;
  end;
  Result := TAtlasModuleNodes.NodeOfSwitch(mSwitch);
  if Result = nil then
  begin
    Result := BaseOptions;
  end;
end;

class procedure TAtlasOptionsRegistration.ShowSetting(const AKey: string);
var
  mCaption: string;
begin
  if Options = nil then
  begin
    Exit;
  end;
  mCaption := NodeOfSetting(AKey).GetCaption;
  PendingReveal := AKey;
  if Selector = nil then
  begin
    Selector := TAtlasOptionsSelector.Create(
      function: Boolean
      begin
        Result := PendingReveal <> '';
      end);
  end;
  try
    // Offizieller Weg: Dialog gleich auf der Seite „Atlas“ unter „Fremdhersteller“ (leere Area). Die Seite zeigt
    // beim Anlegen PendingReveal. Der Baum von Delphi 13 ist kein TTreeView mehr; die Suche darin fand nichts.
    // Rückfall über den Menüpunkt: Der Dialog ist modal, der Zeitgeber wählt darin denselben Knoten.
    TAtlasIdeOptionsDialog.Open(mCaption,
      procedure
      begin
        Selector.Start(TAtlasOptionsTree.PathOf(mCaption));
      end);
  finally
    // Modal: Hier ist der Dialog wieder zu. Nicht gefunden oder geschlossen: nichts mehr vormerken.
    if Selector <> nil then
    begin
      Selector.Stop;
    end;
    PendingReveal := '';
    // Der Aufrufer liest danach vielleicht die Einstellungen: mit OK gleich speichern, nicht erst eingereiht.
    if CommitQueued then
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings, CommitBatch);
    end;
  end;
end;

class procedure TAtlasOptionsRegistration.ShowSetting(const AKey, AArgument: string);
begin
  PendingArgument := AArgument;
  try
    ShowSetting(AKey);
  finally
    PendingArgument := '';
  end;
end;

class procedure TAtlasOptionsRegistration.ShowVcsServer(const AFolder: string);
begin
  // Der Abschnitt der Versionsverwaltung nimmt den Ordner als Vorgabe zu vcs.projects (#1905).
  ShowSetting('VcsProjects', AFolder);
end;

end.

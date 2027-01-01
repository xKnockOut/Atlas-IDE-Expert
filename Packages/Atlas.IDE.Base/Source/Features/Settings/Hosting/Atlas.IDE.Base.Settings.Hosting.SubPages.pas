/// <summary>Unterseiten von Tools › Optionen › Atlas: Snippets, Tastenkonflikte und Server.</summary>
/// <remarks>
/// Unterseiten von Tools › Optionen › Atlas (INTAAddInOptions, #227): Der Punkt
/// in der Überschrift („Atlas.Snippets“) hängt die Seite unter „Atlas“.
/// „Snippets“ (#51): Code-Vorlagen ansehen, eigene anlegen, bearbeiten und
/// löschen; gespeichert wird beim Schließen mit OK. Die Ordner mit den Vorlagen
/// (IDE-Live-Templates, eigene Vorlagen) liest ein Arbeiter-Thread, nicht der
/// Hauptthread (#3635): Die Liste füllt sich kurz nach dem Öffnen der Seite.
/// „Tastenkonflikte“ (#494): Wer welche Taste belegt, fragt die Seite über
/// IAtlasKeyBindings.Owner ab (Vertrag von Base); nach dem Speichern belegt die Komposition die Tasten
/// über Settings.OnChanged neu. Gespeichert wird nicht hier, sondern gesammelt
/// mit den übrigen Knoten des Dialogs (OnClosed, #2372).
/// „Server“ (#227): globale und Projekt-Einstellungen des Servers im Dialog,
/// Index-Cache über TAtlasIdeServerActions (Baseline und Unterdrückungen: Modul Prüfregeln, #1755).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.SubPages;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.SnippetsPage,
  Atlas.IDE.Base.Settings.Hosting.Keys,
  Atlas.IDE.Base.Settings.Hosting.ServerPage;

type
  /// <summary>Ein Knoten des Optionsdialogs ist geschlossen (#2372): ABefore ist der Stand beim Öffnen, AAfter der
  /// mit den Werten der Seite. Gespeichert wird danach einmal für alle Knoten.</summary>
  TAtlasSettingsClosed = reference to procedure(AAccepted: Boolean; const ABefore, AAfter: TAtlasPluginSettings);

  /// <summary>Gelesene Vorlagen der IDE und eigene; läuft im Hauptthread.</summary>
  TAtlasSnippetsAnswer = reference to procedure(const AIde, AOwn: TAtlasSnippetList);

  /// <summary>Liest die Vorlagen der Seite „Snippets“ im Hintergrund (#3635): Die Ordner der IDE und die eigenen
  /// Vorlagen sind Dateien (Platte, Netzlaufwerk) und gehören nicht in den Hauptthread. Gehört der Seite; die Freigabe
  /// wartet den Arbeiter ab (TAtlasWorkerSlot), danach kommt keine Antwort mehr an.</summary>
  TAtlasSnippetsLoad = class
  private
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Nummer des jüngsten Ladens; Antworten älterer werden verworfen.</summary>
    FRequest: Integer;
    FPage: TAtlasSnippetsPage;
    /// <summary>Marke für eingereihte Antworten; gilt bis zur Freigabe.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Antwort des Ladens ARequest; nach der Freigabe ohne Wirkung.</summary>
    function NewAnswer(ARequest: Integer): TAtlasSnippetsAnswer;
    /// <summary>Arbeiter, der die Ordner liest und AAnswer im Hauptthread ruft.</summary>
    class function NewWorker(AImportIde: Boolean; const AIdeFolder, AOwnFolder: string;
      const AAnswer: TAtlasSnippetsAnswer): TThread; static;
    /// <summary>Gibt der Seite den Katalog, wenn ARequest noch gilt.</summary>
    procedure Deliver(ARequest: Integer; const AIde, AOwn: TAtlasSnippetList);
  public
    /// <summary>Noch ohne Arbeiter.</summary>
    constructor Create;
    /// <summary>Verwirft ausstehende Antworten und wartet den Arbeiter ab.</summary>
    destructor Destroy; override;
    /// <summary>Ordner AIdeFolder (nur mit AImportIde) und AOwnFolder lesen; die Seite bekommt den Katalog danach im
    /// Hauptthread. Scheitert das Lesen, bleibt sie ohne Katalog (nichts wird gespeichert).</summary>
    procedure Start(APage: TAtlasSnippetsPage; AImportIde: Boolean; const AIdeFolder, AOwnFolder: string);
    /// <summary>Seite geschlossen: spätere Antworten verwerfen.</summary>
    procedure Cancel;
  end;

  /// <summary>Seite „Snippets“ (#51).</summary>
  TAtlasSnippetOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasSnippetsPage;
    FIdeTemplateFolder: TFunc<string>;
    FSnippetFolder: TFunc<string>;
    FLoad: TAtlasSnippetsLoad;
    /// <summary>Lädt die Vorlagen in die Seite APage im Hintergrund.</summary>
    procedure LoadPage(APage: TAtlasSnippetsPage);
  public
    /// <summary>AIdeTemplateFolder: Ordner der Live Templates der IDE (#487); ASnippetFolder: Ordner der eigenen
    /// Code-Vorlagen. Nicht gesetzt: ''.</summary>
    constructor Create(const AIdeTemplateFolder, ASnippetFolder: TFunc<string>);
    /// <summary>Beendet das Laden der Vorlagen.</summary>
    destructor Destroy; override;
    /// <summary>INTAAddInOptions: kein eigener Bereich.</summary>
    function GetArea: string;
    /// <summary>INTAAddInOptions: Überschrift „Atlas.Snippets“; der Punkt hängt die Seite unter „Atlas“.</summary>
    function GetCaption: string;
    /// <summary>INTAAddInOptions: Klasse der Seite.</summary>
    function GetFrameClass: TCustomFrameClass;
    /// <summary>INTAAddInOptions: Seite angelegt; lädt sie und misst die Zeit.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
    /// <summary>INTAAddInOptions: Dialog geschlossen; speichert geänderte Vorlagen, wenn bestätigt.</summary>
    procedure DialogClosed(Accepted: Boolean);
    /// <summary>INTAAddInOptions: prüft die Eingaben der Seite.</summary>
    function ValidateContents: Boolean;
    /// <summary>INTAAddInOptions: keine Hilfe.</summary>
    function GetHelpContext: Integer;
    /// <summary>INTAAddInOptions: Seite erscheint in IDE Insight.</summary>
    function IncludeInIDEInsight: Boolean;
  end;

  /// <summary>Seite „Tastenkonflikte“ (#494).</summary>
  TAtlasKeysOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasKeysPage;
    FOnClosed: TAtlasSettingsClosed;
    /// <summary>Stand beim Anlegen der Seite.</summary>
    FLoaded: TAtlasPluginSettings;
    /// <summary>Lädt die Tasten in die Seite APage.</summary>
    procedure LoadPage(APage: TAtlasKeysPage);
  public
    /// <summary>AOnClosed bekommt beim Schließen beide Stände; nicht gesetzt: nichts wird gespeichert.</summary>
    constructor Create(const AOnClosed: TAtlasSettingsClosed);
    /// <summary>INTAAddInOptions: kein eigener Bereich.</summary>
    function GetArea: string;
    /// <summary>INTAAddInOptions: Überschrift als Unterseite von „Atlas“.</summary>
    function GetCaption: string;
    /// <summary>INTAAddInOptions: Klasse der Seite.</summary>
    function GetFrameClass: TCustomFrameClass;
    /// <summary>INTAAddInOptions: Seite angelegt; lädt sie und misst die Zeit.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
    /// <summary>INTAAddInOptions: Dialog geschlossen; gibt den Stand der Seite an OnClosed.</summary>
    procedure DialogClosed(Accepted: Boolean);
    /// <summary>INTAAddInOptions: keine Prüfung.</summary>
    function ValidateContents: Boolean;
    /// <summary>INTAAddInOptions: keine Hilfe.</summary>
    function GetHelpContext: Integer;
    /// <summary>INTAAddInOptions: Seite erscheint in IDE Insight.</summary>
    function IncludeInIDEInsight: Boolean;
  end;

  /// <summary>Seite „Server“ (#227).</summary>
  TAtlasServerOptions = class(TInterfacedObject, INTAAddInOptions)
  private
    FPage: TAtlasServerPage;
    /// <summary>Verbindet die Knöpfe der Seite APage.</summary>
    procedure LoadPage(APage: TAtlasServerPage);
  public
    /// <summary>INTAAddInOptions: kein eigener Bereich.</summary>
    function GetArea: string;
    /// <summary>INTAAddInOptions: Überschrift als Unterseite von „Atlas“.</summary>
    function GetCaption: string;
    /// <summary>INTAAddInOptions: Klasse der Seite.</summary>
    function GetFrameClass: TCustomFrameClass;
    /// <summary>INTAAddInOptions: Seite angelegt; lädt sie und misst die Zeit.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
    /// <summary>INTAAddInOptions: Dialog geschlossen; vergisst die Seite.</summary>
    procedure DialogClosed(Accepted: Boolean);
    /// <summary>INTAAddInOptions: keine Prüfung.</summary>
    function ValidateContents: Boolean;
    /// <summary>INTAAddInOptions: keine Hilfe.</summary>
    function GetHelpContext: Integer;
    /// <summary>INTAAddInOptions: Seite erscheint in IDE Insight.</summary>
    function IncludeInIDEInsight: Boolean;
  end;

/// <summary>Ergebnis eines Hakens; '' ohne Haken.</summary>
function HookText(const AHook: TFunc<string>): string;

implementation

uses
  Vcl.Dialogs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Settings.Hosting.NodeFrame,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.LiveTemplates,
  Atlas.IDE.Base.Settings.Hosting.SnippetCatalog,
  Atlas.IDE.Base.Foundation.KeyBindings,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Base.Settings.Hosting.ServerActions,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts;

function HookText(const AHook: TFunc<string>): string;
begin
  Result := '';
  if Assigned(AHook) then
  begin
    Result := AHook();
  end;
end;

{ TAtlasSnippetsLoad }

constructor TAtlasSnippetsLoad.Create;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasSnippetsLoad.Destroy;
begin
  FAlive.Kill;
  FreeAndNil(FWorkers);
  inherited Destroy;
end;

procedure TAtlasSnippetsLoad.Start(APage: TAtlasSnippetsPage; AImportIde: Boolean;
  const AIdeFolder, AOwnFolder: string);
begin
  Inc(FRequest);
  FPage := APage;
  FWorkers.Start(NewWorker(AImportIde, AIdeFolder, AOwnFolder, NewAnswer(FRequest)));
end;

function TAtlasSnippetsLoad.NewAnswer(ARequest: Integer): TAtlasSnippetsAnswer;
var
  mOwner: TAtlasSnippetsLoad;
  mAlive: IAtlasRequestAlive;
begin
  mOwner := Self;
  mAlive := FAlive;
  Result :=
    procedure(const AIde, AOwn: TAtlasSnippetList)
    begin
      if mAlive.Alive then
      begin
        mOwner.Deliver(ARequest, AIde, AOwn);
      end;
    end;
end;

class function TAtlasSnippetsLoad.NewWorker(AImportIde: Boolean; const AIdeFolder, AOwnFolder: string;
  const AAnswer: TAtlasSnippetsAnswer): TThread;
begin
  // Nur Werte und die Antwort mit ihrer Marke: Der Arbeiter erreicht kein freigegebenes Objekt.
  Result := TThread.CreateAnonymousThread(
    procedure
    var
      mIde, mOwn: TAtlasSnippetList;
      mStats: TAtlasLiveTemplateStats;
      mErrors: TArray<string>;
    begin
      mIde := nil;
      try
        if AImportIde then
        begin
          mIde := TAtlasLiveTemplates.LoadFolder(AIdeFolder, mStats);
        end;
        mOwn := TAtlasSnippets.LoadFolder(AOwnFolder, mErrors);
      except
        on E: Exception do
        begin
          TAtlasGuard.Report(TAtlasFeature.Settings, E);
          Exit;
        end;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Settings,
        procedure
        begin
          AAnswer(mIde, mOwn);
        end);
    end);
end;

procedure TAtlasSnippetsLoad.Deliver(ARequest: Integer; const AIde, AOwn: TAtlasSnippetList);
begin
  // Ein neueres Laden läuft schon oder die Seite ist geschlossen.
  if (ARequest = FRequest) and (FPage <> nil) then
  begin
    FPage.Load(TAtlasSnippetCatalog.Create(TAtlasSnippets.BuiltIn, AIde, AOwn));
  end;
end;

procedure TAtlasSnippetsLoad.Cancel;
begin
  Inc(FRequest);
  FPage := nil;
end;

{ TAtlasSnippetOptions }

constructor TAtlasSnippetOptions.Create(const AIdeTemplateFolder, ASnippetFolder: TFunc<string>);
begin
  inherited Create;
  FIdeTemplateFolder := AIdeTemplateFolder;
  FSnippetFolder := ASnippetFolder;
  FLoad := TAtlasSnippetsLoad.Create;
end;

destructor TAtlasSnippetOptions.Destroy;
begin
  FreeAndNil(FLoad);
  inherited Destroy;
end;

function TAtlasSnippetOptions.GetArea: string;
begin
  Result := '';
end;

function TAtlasSnippetOptions.GetCaption: string;
begin
  Result := 'Atlas.Snippets';
end;

function TAtlasSnippetOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasSnippetsPage;
end;

procedure TAtlasSnippetOptions.LoadPage(APage: TAtlasSnippetsPage);
begin
  FPage := APage;
  // Die Haken und die Einstellung hier im Hauptthread auswerten, die Ordner liest der Arbeiter (#3635).
  FLoad.Start(APage, TAtlasSettings.Current.ImportIdeTemplates, HookText(FIdeTemplateFolder),
    HookText(FSnippetFolder));
end;

procedure TAtlasSnippetOptions.FrameCreated(AFrame: TCustomFrame);
var
  mPage: TAtlasSnippetsPage;
begin
  // Gemessen wie jede Optionsseite (#3502); Exceptions meldet die Sicherung.
  mPage := AFrame as TAtlasSnippetsPage;
  TAtlasSettingsNodeFrame.Measure(GetCaption,
    procedure
    begin
      LoadPage(mPage);
    end);
end;

procedure TAtlasSnippetOptions.DialogClosed(Accepted: Boolean);
begin
  FLoad.Cancel;
  try
    if Accepted and (FPage <> nil) and (FPage.Catalog <> nil) and FPage.Catalog.Modified then
    begin
      FPage.Catalog.Save(HookText(FSnippetFolder));
    end;
    FPage := nil;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
  end;
end;

function TAtlasSnippetOptions.ValidateContents: Boolean;
var
  mMessage: string;
begin
  Result := True;
  if FPage = nil then
  begin
    Exit;
  end;
  mMessage := FPage.Validate;
  if mMessage <> '' then
  begin
    ShowMessage(mMessage);
    Result := False;
  end;
end;

function TAtlasSnippetOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasSnippetOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

{ TAtlasKeysOptions }

constructor TAtlasKeysOptions.Create(const AOnClosed: TAtlasSettingsClosed);
begin
  inherited Create;
  FOnClosed := AOnClosed;
end;

function TAtlasKeysOptions.GetArea: string;
begin
  Result := '';
end;

function TAtlasKeysOptions.GetCaption: string;
begin
  // Punkt: Unterseite von „Atlas“.
  Result := 'Atlas.' + TAtlasStrings.Text(TAtlasTextId.KeysTitle);
end;

function TAtlasKeysOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasKeysPage;
end;

procedure TAtlasKeysOptions.LoadPage(APage: TAtlasKeysPage);
var
  mBindings: IAtlasKeyBindings;
begin
  FPage := APage;
  FLoaded := TAtlasSettings.Stored;
  FPage.LoadFrom(FLoaded);
  if TAtlasSettingsHost.First(IAtlasKeyBindings, mBindings) then
  begin
    FPage.OwnerOf :=
      function(AShortCut: Word): string
      begin
        Result := mBindings.Owner(AShortCut);
      end;
    FPage.ShowForeignCompletions(mBindings.ForeignCompletions);
  end;
end;

procedure TAtlasKeysOptions.FrameCreated(AFrame: TCustomFrame);
var
  mPage: TAtlasKeysPage;
begin
  // Gemessen wie jede Optionsseite (#3502); Exceptions meldet die Sicherung.
  mPage := AFrame as TAtlasKeysPage;
  TAtlasSettingsNodeFrame.Measure(GetCaption,
    procedure
    begin
      LoadPage(mPage);
    end);
end;

procedure TAtlasKeysOptions.DialogClosed(Accepted: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  try
    if (FPage <> nil) and Assigned(FOnClosed) then
    begin
      mSettings := FLoaded;
      FPage.SaveTo(mSettings);
      FOnClosed(Accepted, FLoaded, mSettings);
    end;
    FPage := nil;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
  end;
end;

function TAtlasKeysOptions.ValidateContents: Boolean;
begin
  Result := True;
end;

function TAtlasKeysOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasKeysOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

{ TAtlasServerOptions }

function TAtlasServerOptions.GetArea: string;
begin
  Result := '';
end;

function TAtlasServerOptions.GetCaption: string;
begin
  // Punkt: Unterseite von „Atlas“.
  Result := 'Atlas.' + TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageTitle);
end;

function TAtlasServerOptions.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasServerPage;
end;

procedure TAtlasServerOptions.LoadPage(APage: TAtlasServerPage);
begin
  FPage := APage;
  FPage.OnEditGlobal :=
    procedure
    begin
      TAtlasProjectSettings.ExecuteGlobal;
    end;
  FPage.OnEditProject :=
    procedure
    begin
      TAtlasProjectSettings.Execute;
    end;
  FPage.OnClearCache :=
    function: string
    begin
      Result := TAtlasIdeServerActions.ClearCache;
    end;
  FPage.Reload;
end;

procedure TAtlasServerOptions.FrameCreated(AFrame: TCustomFrame);
var
  mPage: TAtlasServerPage;
begin
  // Gemessen wie jede Optionsseite (#3502); Exceptions meldet die Sicherung.
  mPage := AFrame as TAtlasServerPage;
  TAtlasSettingsNodeFrame.Measure(GetCaption,
    procedure
    begin
      LoadPage(mPage);
    end);
end;

procedure TAtlasServerOptions.DialogClosed(Accepted: Boolean);
begin
  FPage := nil;
end;

function TAtlasServerOptions.ValidateContents: Boolean;
begin
  Result := True;
end;

function TAtlasServerOptions.GetHelpContext: Integer;
begin
  Result := 0;
end;

function TAtlasServerOptions.IncludeInIDEInsight: Boolean;
begin
  Result := True;
end;

end.

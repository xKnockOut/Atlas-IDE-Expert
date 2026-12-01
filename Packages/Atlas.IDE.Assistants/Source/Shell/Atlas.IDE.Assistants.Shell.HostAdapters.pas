unit Atlas.IDE.Assistants.Shell.HostAdapters;

// Teil der Komposition des Moduls KI-Assistenten, der Adapter erzeugt: HTTP für
// die KI-Anbieter und den Anmeldespeicher von Windows für ihre Schlüssel (#1922),
// die Anbieter der IDE über ToolsAPI.AI als Quelle für einfache Aufgaben (#2744) und
// den Eintrag „Atlas (…)“ bei Smart CodeInsight der IDE (#2745).
// Nur Atlas.IDE.Assistants.Shell.Composition bindet diese Unit ein.

interface

uses
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Assistants.Shell.SettingsSection;

/// <summary>Haken der Einstellungsseite für die Schlüssel der KI-Anbieter.</summary>
function AiKeyHooks: TAtlasAssistantsKeyHooks;
/// <summary>„Verbindung testen“ und „Modelle abrufen“ der Einstellungsseite (#2056); ab der Anmeldung.</summary>
procedure StartAiProbe;
/// <summary>Bricht laufende Proben ab und wartet ihre Threads ab (Regel 3).</summary>
procedure StopAiProbe;
/// <summary>Teil „AiGhostText“ (#1922): Schattentext-Anbieter anlegen und bei Base anmelden.</summary>
procedure StartAiGhost;
/// <summary>Bricht die laufende Anfrage ab und meldet den Anbieter bei Base ab (Regel 3).</summary>
procedure StopAiGhost;
/// <summary>Teil „AiGhostText“ läuft.</summary>
function AiGhostStarted: Boolean;
/// <summary>Text vom KI-Anbieter für andere Module (#2462); ab der Anmeldung, die Komposition stellt ihn bereit.
/// </summary>
function StartAiText: IAtlasAiText;
/// <summary>Bricht offene Anfragen ab, wartet die Threads ab und meldet den Fragenden Cancelled (Regel 3).</summary>
procedure StopAiText;
/// <summary>Teil „AiIdePlugin“ (#2745) soll laufen: Schalter an und eigener Anbieter eingerichtet.</summary>
function AiIdePluginWanted: Boolean;
/// <summary>Eigenen Anbieter als „Atlas (…)“ bei der IDE anmelden; ASwitch: Modulschalter für „In Atlas einrichten“.
/// </summary>
procedure StartAiIdePlugin(const ASwitch: string);
/// <summary>Bei der IDE abmelden, laufende Anfragen abbrechen (Regel 3).</summary>
procedure StopAiIdePlugin;
function AiIdePluginStarted: Boolean;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.ComCtrls,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Providers.Http,
  Atlas.Core.Credentials.Contract,
  Atlas.Core.Credentials.Providers.Windows,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.Base.Core.GhostSuggestions,
  Atlas.IDE.Assistants.Ai.Adapters.Ghost,
  Atlas.IDE.Assistants.Ai.Probe,
  Atlas.IDE.Assistants.Ai.Adapters.Text,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values.Assistants,
  Atlas.IDE.Assistants.Ai.Contract.IdeAi,
  Atlas.IDE.Assistants.Ai.Adapters.TextRequests,
  Atlas.IDE.Assistants.Ai.Adapters.TextSource,
  Atlas.IDE.Assistants.Ai.IdeBridge,
  Atlas.IDE.Assistants.Ai.IdeProviders,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Settings.OptionsDialog,
  Atlas.IDE.Settings.ModuleNodes,
  Atlas.UI.Settings.Strings,
  Atlas.IDE.Assistants.Ai.Hosting.Texts,
  Atlas.IDE.Assistants.Shell.Texts,
  Atlas.IDE.Assistants.Ai.Hosting.IdePluginFrame,
  Atlas.IDE.Assistants.Ai.DailyCount,
  Atlas.IDE.Assistants.Ai.Hosting.IdeProviders,
  Atlas.IDE.Assistants.Ai.Hosting.IdePlugin;

var
  GAiGhost: TAtlasIdeAiGhost;
  GAiProbe: TAtlasIdeAiProbe;
  /// <summary>GAiTextRef hält den Dienst, GAiText stoppt ihn.</summary>
  GAiText: TAtlasIdeAiText;
  GAiTextRef: IAtlasAiText;
  /// <summary>Anbieter der IDE (#2744) und die Quelle, die andere Module bekommen; jeweils Objekt und Referenz.
  /// </summary>
  GIdeEngine: TAtlasIdeAiEngine;
  GIdeEngineRef: IAtlasIdeAiEngine;
  GIdeText: TAtlasIdeAiTextRequests;
  GIdeTextRef: IAtlasAiText;
  GSource: TAtlasAiTextSource;
  GSourceRef: IAtlasAiText;
  /// <summary>Eintrag „Atlas (…)“ bei Smart CodeInsight (#2745).</summary>
  GIdePlugin: TAtlasIdeAiPluginHost;

/// <summary>Schlüssel des KI-Anbieters AProviderId aus dem Anmeldespeicher; '' ohne Eintrag. Auch im
/// Hintergrund-Thread.</summary>
function ReadAiKey(const AProviderId: string): string;
var
  mStore: IAtlasCredentialStore;
  mUser: string;
begin
  mStore := TAtlasWindowsCredentials.Create;
  if not mStore.Read(TAtlasAiKeys.Target(AProviderId), mUser, Result) then
  begin
    Result := '';
  end;
end;

function HasAiKey(AProviderId: string): Boolean;
begin
  Result := ReadAiKey(AProviderId) <> '';
end;

function StoreAiKey(AProviderId, AKey: string): Boolean;
var
  mStore: IAtlasCredentialStore;
begin
  mStore := TAtlasWindowsCredentials.Create;
  Result := mStore.Write(TAtlasAiKeys.Target(AProviderId), cAiKeyUser, AKey, cAiKeyComment);
end;

procedure DeleteAiKey(AProviderId: string);
var
  mStore: IAtlasCredentialStore;
begin
  mStore := TAtlasWindowsCredentials.Create;
  mStore.Delete(TAtlasAiKeys.Target(AProviderId));
end;

procedure ProbeAi(const AInput: TAtlasAssistantsProbeInput; const ADone: TAtlasAssistantsProbeDone);
begin
  if GAiProbe <> nil then
  begin
    GAiProbe.Probe(AInput, ADone);
  end;
end;

procedure ListAiModels(const AInput: TAtlasAssistantsProbeInput; const ADone: TAtlasAssistantsModelsDone);
begin
  if GAiProbe <> nil then
  begin
    GAiProbe.Models(AInput, ADone);
  end;
end;

const
  /// <summary>Beschriftung der Seite der KI-Anbieter in Tools › Optionen.</summary>
  cIdeAiOptionsPage = 'Smart CodeInsight';

type
  /// <summary>Zugriff auf Items des Baums im Optionsdialog (protected in TCustomTreeView).</summary>
  TTreeAccess = class(TCustomTreeView);

/// <summary>Im offenen Optionsdialog den Knoten ACaption wählen, gleich in welcher Tiefe.</summary>
function SelectInOpenDialog(const ACaption: string): Boolean;
var
  mForm: TCustomForm;
  mTree: TCustomTreeView;
  mIndex: Integer;
  mNode: TTreeNode;
begin
  Result := False;
  mForm := Screen.ActiveCustomForm;
  if mForm = nil then
  begin
    Exit;
  end;
  mTree := TAtlasOptionsSelector.FindTree(mForm);
  if mTree = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to TTreeAccess(mTree).Items.Count - 1 do
  begin
    mNode := TTreeAccess(mTree).Items[mIndex];
    if SameText(mNode.Text, ACaption) then
    begin
      mNode.MakeVisible;
      mNode.Selected := True;
      Exit(True);
    end;
  end;
end;

/// <summary>Seite „Smart CodeInsight“ der IDE-Optionen zeigen; False, wenn es nicht ging.</summary>
function OpenIdeAiOptions: Boolean;
var
  mForm: TCustomForm;
begin
  // Aus dem offenen Optionsdialog (Seite Atlas) nur den Knoten wählen: ein zweiter Dialog darüber ginge nicht.
  mForm := Screen.ActiveCustomForm;
  if (mForm <> nil) and (TAtlasOptionsSelector.FindTree(mForm) <> nil) then
  begin
    Exit(SelectInOpenDialog(cIdeAiOptionsPage));
  end;
  Result := TAtlasIdeOptionsDialog.Open(cIdeAiOptionsPage);
end;

function AiKeyHooks: TAtlasAssistantsKeyHooks;
begin
  Result := Default(TAtlasAssistantsKeyHooks);
  Result.Has := HasAiKey;
  Result.Store := StoreAiKey;
  Result.Delete := DeleteAiKey;
  Result.Probe := ProbeAi;
  Result.Models := ListAiModels;
  Result.IdeProviders := TAtlasIdeAiEngine.List;
  Result.OpenIdeOptions := OpenIdeAiOptions;
end;

procedure StartAiProbe;
begin
  GAiProbe := TAtlasIdeAiProbe.Create(TAtlasAiHttpClient.Create, ReadAiKey);
end;

procedure StopAiProbe;
begin
  FreeAndNil(GAiProbe);
end;

procedure StartAiGhost;
begin
  GAiGhost := TAtlasIdeAiGhost.Create(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasAiHttpClient.Create, ReadAiKey,
    TAtlasIdeHost.Warnings());
  TAtlasGhostProviders.Add(GAiGhost.Provider);
end;

procedure StopAiGhost;
begin
  if GAiGhost <> nil then
  begin
    // Erst die laufende Anfrage abbrechen, dann abmelden: Base wartet die Arbeit ab (Regel 3).
    GAiGhost.Cancel;
    TAtlasGhostProviders.Remove(GAiGhost.Provider);
  end;
  FreeAndNil(GAiGhost);
end;

function AiGhostStarted: Boolean;
begin
  Result := GAiGhost <> nil;
end;

/// <summary>Eigener Transport je Anfrage: Cancel trifft nur sie.</summary>
function NewAiHttp: IAtlasAiHttp;
begin
  Result := TAtlasAiHttpClient.Create;
end;

/// <summary>Antwort der IDE an die offenen Anfragen (Hauptthread).</summary>
procedure IdeReplied(const AId, AText: string; AIsError: Boolean);
begin
  if GIdeText = nil then
  begin
    Exit;
  end;
  if AIsError then
  begin
    GIdeText.Failed(AId, AText);
  end
  else
  begin
    GIdeText.Answered(AId, AText);
  end;
end;

function IdeTextOptions: TAtlasIdeAiTextOptions;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := Default(TAtlasIdeAiTextOptions);
  Result.Enabled := mSettings.AssistantsIdeProvider;
  Result.Wanted := mSettings.AssistantsIdeProviderName;
end;

function SourceOptions: TAtlasAiTextSourceOptions;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := Default(TAtlasAiTextSourceOptions);
  Result.Source := mSettings.AssistantsTextSource;
  Result.Exclude := mSettings.AssistantsExclude;
end;

function StartAiText: IAtlasAiText;
begin
  GAiText := TAtlasIdeAiText.Create(NewAiHttp, ReadAiKey, HasAiKey);
  GAiTextRef := GAiText;
  GIdeEngine := TAtlasIdeAiEngine.Create(IdeReplied);
  GIdeEngineRef := GIdeEngine;
  GIdeText := TAtlasIdeAiTextRequests.Create(GIdeEngineRef, IdeTextOptions,
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.IdeRefused));
  GIdeTextRef := GIdeText;
  GSource := TAtlasAiTextSource.Create(GAiTextRef, GIdeTextRef, SourceOptions,
    TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.TextExcluded));
  GSourceRef := GSource;
  Result := GSourceRef;
end;

procedure StopAiText;
begin
  // Rückwärts zum Aufbau: Quelle, Anfragen an die IDE samt Notifiern, eigener Anbieter.
  if GSource <> nil then
  begin
    GSource.Stop;
  end;
  if GIdeText <> nil then
  begin
    GIdeText.Stop;
  end;
  if GIdeEngine <> nil then
  begin
    GIdeEngine.Stop;
  end;
  if GAiText <> nil then
  begin
    GAiText.Stop;
  end;
  GSource := nil;
  GSourceRef := nil;
  GIdeText := nil;
  GIdeTextRef := nil;
  GIdeEngine := nil;
  GIdeEngineRef := nil;
  GAiText := nil;
  GAiTextRef := nil;
end;

{ Eintrag „Atlas (…)“ bei Smart CodeInsight (#2745) }

function AiIdePluginWanted: Boolean;
begin
  Result := TAtlasSettings.Current.AssistantsRegisterInIde and (GAiText <> nil) and GAiText.Ready;
end;

/// <summary>Anfrage der IDE zur Tagesgrenze zählen; '' wenn sie zählt.</summary>
function TakeIdeRequest: string;
var
  mLimit: Integer;
begin
  Result := '';
  mLimit := TAtlasSettings.Current.AssistantsDailyLimit;
  if not TAtlasIdeAiDailyCount.TryTake(mLimit) then
  begin
    Result := TAtlasAssistantsShellStrings.Fmt(TAtlasAssistantsShellTextId.BridgeLimit, [mLimit]);
  end;
end;

/// <summary>Modelle des OpenAI-kompatiblen Anbieters nach den gespeicherten Einstellungen.</summary>
procedure ListOwnModels(const ADone: TAtlasIdeAiModelsDone);
var
  mSettings: TAtlasPluginSettings;
  mInput: TAtlasAssistantsProbeInput;
begin
  mSettings := TAtlasSettings.Current;
  mInput := Default(TAtlasAssistantsProbeInput);
  mInput.ProviderId := cAssistantsProviderNames[2];
  mInput.Model := mSettings.AssistantsOpenAiModel;
  mInput.Url := mSettings.AssistantsOpenAiUrl;
  mInput.TimeoutMs := mSettings.AssistantsOpenAiTimeoutMs;
  ListAiModels(mInput,
    procedure(const AModels: TArray<string>; const AText: string)
    begin
      if Length(AModels) = 0 then
      begin
        ADone(AModels, AText);
      end
      else
      begin
        ADone(AModels, '');
      end;
    end);
end;

/// <summary>Modellliste nur beim OpenAI-kompatiblen Anbieter (/models).</summary>
function ModelLister: TAtlasIdeAiModelLister;
begin
  Result := nil;
  if SameText(TAtlasSettings.Current.AssistantsProvider, cAssistantsProviderNames[2]) then
  begin
    Result := ListOwnModels;
  end;
end;

procedure PostToMainThread(const AWork: TThreadProcedure);
begin
  TAtlasMainThread.Queue(TAtlasFeature.Settings, AWork);
end;

function PluginView: TAtlasIdePluginFrameView;
begin
  Result := Default(TAtlasIdePluginFrameView);
  if (GAiText <> nil) and GAiText.Ready then
  begin
    Result.Provider := GAiText.ProviderName;
  end;
  Result.Today := TAtlasIdeAiDailyCount.Today;
  Result.Limit := TAtlasSettings.Current.AssistantsDailyLimit;
end;

/// <summary>Im offenen Optionsdialog zum Knoten des Moduls springen.</summary>
function OpenAtlasPage(const ASwitch: string): TProc;
begin
  Result :=
    procedure
    begin
      if not TAtlasIdeOptionsDialog.SelectNode([TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsModulesNode),
        TAtlasModuleNodes.NameOfSwitch(ASwitch)]) then
      begin
        TAtlasGuard.Log('Smart CodeInsight: Seite des Moduls KI-Assistenten nicht gefunden'); // german-ok Protokoll
      end;
    end;
end;

procedure StartAiIdePlugin(const ASwitch: string);
var
  mTexts: TAtlasIdeAiBridgeTexts;
  mHooks: TAtlasIdeAiPluginHooks;
begin
  mTexts := Default(TAtlasIdeAiBridgeTexts);
  mTexts.NotReady := TAtlasAiViewStrings.Text(TAtlasAiViewTextId.BridgeNotReady);
  mTexts.NoModels := TAtlasAssistantsShellStrings.Text(TAtlasAssistantsShellTextId.BridgeNoModels);
  mHooks := Default(TAtlasIdeAiPluginHooks);
  mHooks.View := PluginView;
  mHooks.OpenAtlas := OpenAtlasPage(ASwitch);
  mHooks.DefaultName := TAtlasIdeAiProviders.OwnName('');
  GIdePlugin := TAtlasIdeAiPluginHost.Create(TAtlasIdeAiBridge.Create(GAiTextRef, TakeIdeRequest, ModelLister(),
    PostToMainThread, mTexts, nil), mHooks);
end;

procedure StopAiIdePlugin;
begin
  FreeAndNil(GIdePlugin);
end;

function AiIdePluginStarted: Boolean;
begin
  Result := GIdePlugin <> nil;
end;

end.

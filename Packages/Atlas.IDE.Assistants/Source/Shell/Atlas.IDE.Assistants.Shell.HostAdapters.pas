/// <summary>Teil der Komposition, der Adapter erzeugt: HTTP für die KI-Anbieter, Anbieter der IDE und Eintrag bei Smart
/// CodeInsight.</summary>
/// <remarks>
/// Teil der Komposition des Moduls KI-Assistenten, der Adapter erzeugt: HTTP für
/// die KI-Anbieter (#1922; Schlüssel und Proben in Atlas.IDE.Assistants.Shell.AiKeys),
/// die Anbieter der IDE über ToolsAPI.AI als Quelle für einfache Aufgaben (#2744) und
/// den Eintrag „Atlas (…)“ bei Smart CodeInsight der IDE (#2745).</remarks>
unit Atlas.IDE.Assistants.Shell.HostAdapters;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Assistants.Ai.Contract.Services;

/// <summary>Teil „AiGhostText“ (#1922): Schattentext-Anbieter anlegen und über AScope bei Base anmelden.</summary>
procedure StartAiGhost(const AScope: IAtlasModuleScope);
/// <summary>Bricht die laufende Anfrage ab und meldet den Anbieter bei Base ab (Regel 3).</summary>
procedure StopAiGhost;
/// <summary>Teil „AiGhostText“ läuft.</summary>
function AiGhostStarted: Boolean;
/// <summary>Ist der Schattentext vom KI-Anbieter eingeschaltet (assistants.inlineSuggestions)?</summary>
function AiGhostWanted: Boolean;
/// <summary>Text vom KI-Anbieter für andere Module (#2462); ab der Anmeldung, die Komposition stellt ihn bereit.
/// AAi: Dienste des Features, auch für die übrigen Teile dieser Unit bis StopAiText.</summary>
function StartAiText(const AAi: IAtlasAiServices): IAtlasAiText;
/// <summary>Bricht offene Anfragen ab, wartet die Threads ab und meldet den Fragenden Cancelled (Regel 3).</summary>
procedure StopAiText;
/// <summary>Teil „AiIdePlugin“ (#2745) soll laufen: Schalter an und eigener Anbieter eingerichtet.</summary>
function AiIdePluginWanted: Boolean;
/// <summary>Eigenen Anbieter als „Atlas (…)“ bei der IDE anmelden; ASwitch: Modulschalter für „In Atlas einrichten“.
/// </summary>
procedure StartAiIdePlugin(const ASwitch: string);
/// <summary>Bei der IDE abmelden, laufende Anfragen abbrechen (Regel 3).</summary>
procedure StopAiIdePlugin;
/// <summary>Ist der Eintrag bei Smart CodeInsight angelegt?</summary>
function AiIdePluginStarted: Boolean;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Providers.Http,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.GhostSuggestions,
  Atlas.IDE.Assistants.Ai.Adapters.Ghost,
  Atlas.IDE.Assistants.Ai.Adapters.Text,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Assistants.Ai.Contract.IdeAi,
  Atlas.IDE.Assistants.Ai.Contract.Settings,
  Atlas.IDE.Assistants.Ai.Adapters.TextRequests,
  Atlas.IDE.Assistants.Ai.Adapters.TextSource,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Base.Core.Modules.Hook,
  Atlas.IDE.Assistants.Ai.Hosting.Texts,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Assistants.Shell.Texts,
  Atlas.IDE.Assistants.Ai.Hosting.IdePluginView,
  Atlas.IDE.Assistants.Ai.Hosting.IdeProviders,
  Atlas.IDE.Assistants.Ai.Hosting.IdePlugin,
  Atlas.IDE.Assistants.Shell.AiKeys;

var
  /// <summary>Dienste des Features von StartAiText bis StopAiText.</summary>
  GAi: IAtlasAiServices;
  GAiGhost: TAtlasIdeAiGhost;
  /// <summary>Anmeldung des Schattentext-Anbieters bei Base.</summary>
  GAiGhostHook: IAtlasRegistration;
  /// <summary>Abbruch der laufenden Anfrage; nach GAiGhostHook angemeldet, der Scope löst ihn also zuerst.</summary>
  GAiGhostCancel: IAtlasRegistration;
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

procedure StartAiGhost(const AScope: IAtlasModuleScope);
begin
  GAiGhost := TAtlasIdeAiGhost.Create(
    function: TLspSession
    begin
      Result := TAtlasIdeHost.RunningSession;
    end, TAtlasAiHttpClient.Create, ReadAiKey,
    TAtlasIdeHost.Warnings());
  GAiGhostHook := TAtlasGhostProviders.Provide(AScope, GAiGhost.Provider);
  // Das Abmelden wartet auf die laufende Anfrage (Regel 3). Der Scope löst rückwärts: erst abbrechen, dann abmelden.
  GAiGhostCancel := TAtlasModuleHook.Own(AScope,
    procedure
    begin
      if GAiGhost <> nil then
      begin
        GAiGhost.Cancel;
      end;
    end);
end;

procedure StopAiGhost;
begin
  if GAiGhost <> nil then
  begin
    // Erst die laufende Anfrage abbrechen, dann abmelden: Base wartet die Arbeit ab (Regel 3).
    GAiGhostCancel.Revoke;
    GAiGhostCancel := nil;
    GAiGhostHook.Revoke;
    GAiGhostHook := nil;
  end;
  FreeAndNil(GAiGhost);
end;

function AiGhostStarted: Boolean;
begin
  Result := GAiGhost <> nil;
end;

function AiGhostWanted: Boolean;
begin
  Result := (GAi <> nil) and GAi.Settings.AssistantsInlineSuggestions;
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
  mSettings: TAtlasAssistantsShellValues;
begin
  mSettings := TAtlasAssistantsShellSettings.Current;
  Result := Default(TAtlasIdeAiTextOptions);
  Result.Enabled := mSettings.AssistantsIdeProvider;
  Result.Wanted := mSettings.AssistantsIdeProviderName;
end;

function SourceOptions: TAtlasAiTextSourceOptions;
begin
  Result := Default(TAtlasAiTextSourceOptions);
  Result.Source := TAtlasAssistantsShellSettings.Current.AssistantsTextSource;
  Result.Exclude := GAi.Settings.AssistantsExclude;
end;

function StartAiText(const AAi: IAtlasAiServices): IAtlasAiText;
begin
  GAi := AAi;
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
  GAi := nil;
end;

{ Eintrag „Atlas (…)“ bei Smart CodeInsight (#2745) }

function AiIdePluginWanted: Boolean;
begin
  Result := TAtlasAssistantsShellSettings.Current.AssistantsRegisterInIde and (GAiText <> nil) and GAiText.Ready;
end;

/// <summary>Anfrage der IDE zur Tagesgrenze zählen; '' wenn sie zählt.</summary>
function TakeIdeRequest: string;
var
  mLimit: Integer;
begin
  Result := '';
  mLimit := GAi.Settings.AssistantsDailyLimit;
  if not GAi.TakeRequest(mLimit) then
  begin
    Result := TAtlasAssistantsShellStrings.Fmt(TAtlasAssistantsShellTextId.BridgeLimit, [mLimit]);
  end;
end;

/// <summary>Modelle des OpenAI-kompatiblen Anbieters nach den gespeicherten Einstellungen.</summary>
procedure ListOwnModels(const ADone: TAtlasIdeAiModelsDone);
var
  mSettings: TAtlasAiValues;
  mInput: TAtlasAssistantsProbeInput;
begin
  mSettings := GAi.Settings;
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
  if SameText(GAi.Settings.AssistantsProvider, cAssistantsProviderNames[2]) then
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
  // Eine noch offene Seite kann nach dem Stoppen fragen (Regel 3).
  if GAi = nil then
  begin
    Exit;
  end;
  if (GAiText <> nil) and GAiText.Ready then
  begin
    Result.Provider := GAiText.ProviderName;
  end;
  Result.Today := GAi.RequestsToday;
  Result.Limit := GAi.Settings.AssistantsDailyLimit;
end;

/// <summary>Im offenen Optionsdialog zum Knoten des Moduls springen.</summary>
function OpenAtlasPage(const ASwitch: string): TProc;
begin
  Result :=
    procedure
    begin
      if not TAtlasBaseServices.SettingsPages.ShowModulePage(ASwitch) then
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
  mHooks.DefaultName := TAtlasIdeAiProvider.OwnName('');
  GIdePlugin := TAtlasIdeAiPluginHost.Create(GAi.NewBridge(GAiTextRef, TakeIdeRequest, ModelLister(),
    PostToMainThread, mTexts), mHooks);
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

/// <summary>Schlüssel der KI-Anbieter im Anmeldespeicher von Windows und die Proben der Einstellungsseite.</summary>
/// <remarks>
/// Schlüssel der KI-Anbieter im Anmeldespeicher von Windows (#1922) und die Proben „Verbindung testen“ und
/// „Modelle abrufen“ der Einstellungsseite (#2056), aus Atlas.IDE.Assistants.Shell.HostAdapters gelöst; dazu der Sprung
/// auf die Seite „Smart CodeInsight“ der IDE-Optionen. Nur die Shell bindet diese Unit ein.</remarks>
unit Atlas.IDE.Assistants.Shell.AiKeys;

interface

uses
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Contract.Services,
  Atlas.IDE.Assistants.Ai.Hosting.SettingsSection;

/// <summary>Schlüssel des KI-Anbieters AProviderId aus dem Anmeldespeicher; '' ohne Eintrag. Auch im
/// Hintergrund-Thread.</summary>
function ReadAiKey(const AProviderId: string): string;
/// <summary>Es gibt einen Schlüssel für AProviderId.</summary>
function HasAiKey(AProviderId: string): Boolean;
/// <summary>Modelle des Anbieters nach AInput abrufen, solange die Probe läuft.</summary>
procedure ListAiModels(const AInput: TAtlasAssistantsProbeInput; const ADone: TAtlasAssistantsModelsDone);
/// <summary>Haken der Einstellungsseite für die Schlüssel der KI-Anbieter.</summary>
function AiKeyHooks: TAtlasAssistantsKeyHooks;
/// <summary>„Verbindung testen“ und „Modelle abrufen“ der Einstellungsseite (#2056); ab der Anmeldung.</summary>
procedure StartAiProbe(const AAi: IAtlasAiServices);
/// <summary>Bricht laufende Proben ab und wartet ihre Threads ab (Regel 3).</summary>
procedure StopAiProbe;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Credentials.Contract,
  Atlas.Plugin.Credentials.Providers.Windows,
  Atlas.IDE.Assistants.Ai.Providers.Http,
  Atlas.IDE.Assistants.Ai.Hosting.IdeProviders,
  Atlas.IDE.Base.Core.Modules.BaseServices;

var
  GAiProbe: IAtlasAiProbe;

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

/// <summary>Seite „Smart CodeInsight“ der IDE-Optionen zeigen; False, wenn es nicht ging.</summary>
function OpenIdeAiOptions: Boolean;
begin
  Result := TAtlasBaseServices.SettingsPages.ShowIdePage(cIdeAiOptionsPage);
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

procedure StartAiProbe(const AAi: IAtlasAiServices);
begin
  GAiProbe := AAi.NewProbe(TAtlasAiHttpClient.Create, ReadAiKey);
end;

procedure StopAiProbe;
begin
  GAiProbe := nil;
end;

end.

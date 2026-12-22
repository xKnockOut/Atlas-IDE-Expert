/// <summary>Abgesicherter Start nach einem Absturz (#722) und die Sprache der IDE (#446).</summary>
/// <remarks>
/// Abgesicherter Start nach einem Absturz (#722) mit Stufe und Startmarke, Startanteile bis zur freien
/// Nachrichtenschleife und die Sprache der IDE (#446).</remarks>
unit Atlas.IDE.Base.Shell.Composition.Startup;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Diagnostics.StartTimes,
  Atlas.IDE.Base.Core.Diagnostics.SafeMode;

/// <summary>Hinweis des abgesicherten Starts; nil vor StartSafeMode.</summary>
function SafeMode: TAtlasIdeSafeMode;
/// <summary>Stufe des abgesicherten Starts (#722); ohne Sicherung normal.</summary>
function Level: TAtlasSafeLevel;
/// <summary>Hinweis des abgesicherten Starts (#722) samt Statuszeile; die Stufe bestimmt RegisterFeatures.</summary>
procedure StartSafeMode;
/// <summary>Sauberes Ende: Startmarke löschen, Absturzzähler zurück (#722).</summary>
procedure StopSafeMode;
/// <summary>Startanteile von Atlas bis zur freien Nachrichtenschleife; nil davor und danach.</summary>
function StartTimes: TAtlasStartTimes;
/// <summary>Startanteile ab dem Laden zählen; Zeitpunkt des Ladens merken.</summary>
procedure StartStartTimes;
/// <summary>Startanteile freigeben (TAtlasActivity und Feature-Tabelle zählen dann schon nicht mehr mit).</summary>
procedure FreeStartTimes;
/// <summary>Ladezeit der Packages (#516) auswerten, wenn die Nachrichtenschleife frei ist (ALoadMs nach dem Laden).
/// </summary>
procedure FinishPackageLoads(ALoadMs: Int64);
/// <summary>Zeitpunkt des Ladens (TAtlasWatchdog.Timestamp) für Ladezeit und Startanteile.</summary>
function LoadedAt: Int64;
/// <summary>Sprache der Oberfläche nach der IDE (#446); sie geht auch als locale an den Server (#1458). Die Zeile
/// in atlas.log nennt Quelle und Wert, damit eine falsch erkannte Sprache nachvollziehbar ist.</summary>
procedure InstallLanguage;

implementation

uses
  Winapi.Windows,
  Winapi.PsAPI,
  System.SysUtils,
  System.Classes,
  System.Win.Registry,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Platform.Diagnostics.Watchdog,
  Atlas.IDE.Base.Platform.Diagnostics.PackageLoadService,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.Diagnostics.Export,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Stability,
  Atlas.IDE.Base.Shell.Composition.DiagnosticsAccess;

var
  // Abgesicherter Start nach einem Absturz (#722).
  SafeModeInstance: TAtlasIdeSafeMode;
  LoadedAtStamp: Int64;
  // Startanteile von Atlas bis zur freien Nachrichtenschleife; danach nil.
  StartTimesInstance: TAtlasStartTimes;

function SafeMode: TAtlasIdeSafeMode;
begin
  Result := SafeModeInstance;
end;

function Level: TAtlasSafeLevel;
begin
  Result := TAtlasSafeLevel.Normal;
  if SafeModeInstance <> nil then
  begin
    Result := SafeModeInstance.Level;
  end;
end;

/// <summary>Fehler je Feature (#493) in die Startmarke.</summary>
procedure RecordFailure(AFeature: TAtlasFeature);
begin
  if SafeModeInstance <> nil then
  begin
    SafeModeInstance.RecordFailure(AFeature);
  end;
end;

procedure ShowToggles;
begin
  if QuickToggles <> nil then
  begin
    QuickToggles.Show;
  end;
end;

procedure ExportLog;
begin
  TAtlasIdeDiagnosticExport.Execute(Warnings());
end;

procedure StartSafeMode;
begin
  SafeModeInstance := TAtlasIdeSafeMode.Create(nil);
  SafeModeInstance.OnShowToggles := ShowToggles;
  SafeModeInstance.OnExportLog := ExportLog;
  SafeModeInstance.OnBugReport := CreateBugReport;
  SafeModeInstance.Settings := SafeModeSettings;
  SafeModeInstance.Start(TAtlasIdeSafeMode.DefaultFolder, TAtlasStatusRegistry.Default);
  RecordCrashes(SafeModeInstance.Crashes);
  TAtlasGuard.OnFailure := RecordFailure;
end;

procedure StopSafeMode;
begin
  if SafeModeInstance <> nil then
  begin
    SafeModeInstance.Stop;
  end;
  FreeAndNil(SafeModeInstance);
end;

function StartTimes: TAtlasStartTimes;
begin
  Result := StartTimesInstance;
end;

procedure StartStartTimes;
begin
  LoadedAtStamp := TAtlasWatchdog.Timestamp;
  StartTimesInstance := TAtlasStartTimes.Create;
  // Ladezeit der Packages (#516): ab jetzt auf das Laden hören.
  TAtlasPackageLoadService.Start(TAtlasIdeSettings.Current.DiagnosticsPackageLoadTimes);
end;

procedure FreeStartTimes;
begin
  TAtlasPackageLoadService.Stop;
  FreeAndNil(StartTimesInstance);
end;

procedure FinishPackageLoads(ALoadMs: Int64);
begin
  TAtlasPackageLoadService.Finish(LoadedAtStamp + ALoadMs);
end;

function LoadedAt: Int64;
begin
  Result := LoadedAtStamp;
end;

/// <summary>Sprache für bds.exe unter ARoot\Software\Embarcadero\Locales; '' ohne Eintrag.</summary>
function LocaleUnder(ARegistry: TRegistry; ARoot: HKEY): string;
var
  mNames: TStringList;
  mName: string;
begin
  Result := '';
  ARegistry.RootKey := ARoot;
  if not ARegistry.OpenKeyReadOnly('Software\Embarcadero\Locales') then
  begin
    Exit;
  end;
  mNames := TStringList.Create;
  try
    ARegistry.GetValueNames(mNames);
    for mName in mNames do
    begin
      if SameText(mName, ParamStr(0)) and (ARegistry.GetDataType(mName) = rdString) then
      begin
        Result := ARegistry.ReadString(mName);
      end;
    end;
  finally
    mNames.Free;
    ARegistry.CloseKey;
  end;
end;

/// <summary>Sprachkennung für bds.exe unter Software\Embarcadero\Locales; '' ohne Eintrag. Wie die RTL beim
/// Laden der Ressourcen: zuerst HKCU, dann HKLM.</summary>
function RegisteredLanguage: string;
const
  cRoots: array[0..1] of HKEY = (HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE);
var
  mRegistry: TRegistry;
  mRoot: HKEY;
begin
  Result := '';
  mRegistry := TRegistry.Create(KEY_READ);
  try
    for mRoot in cRoots do
    begin
      Result := LocaleUnder(mRegistry, mRoot);
      if Result <> '' then
      begin
        Exit;
      end;
    end;
  finally
    mRegistry.Free;
  end;
end;

/// <summary>Datei einer Ressourcen-DLL. Die RTL lädt sie als Datendatei (LOAD_LIBRARY_AS_DATAFILE); für solche
/// Handles liefert GetModuleFileName nichts, der Name der eingeblendeten Datei steht dann bei GetMappedFileName.
/// </summary>
function ResourceFileName(AInstance: HINST): string;
const
  // HINSTANCE eines Datendatei-Mappings trägt Flags in den unteren zwei Bit
  cMappedFlags = 3;
var
  mBuffer: array[0..MAX_PATH] of Char;
  mLength: DWORD;
begin
  Result := GetModuleName(AInstance);
  if Result = '' then
  begin
    mLength := GetMappedFileName(GetCurrentProcess, Pointer(AInstance and not HINST(cMappedFlags)), @mBuffer[0],
      MAX_PATH);
    SetString(Result, mBuffer, mLength);
  end;
end;

/// <summary>Endungen der Ressourcen-DLLs, die die RTL für die geladenen Module der IDE gewählt hat
/// (coreide370.de → „de“): Das ist die Sprache, die die IDE tatsächlich zeigt. Leer, wenn kein Modul eine
/// eigene Ressourcen-DLL hat (englische IDE).</summary>
function ResourceCodes: TArray<string>;
var
  mModule: PLibModule;
  mCode: string;
begin
  Result := nil;
  mModule := LibModuleList;
  while mModule <> nil do
  begin
    if (mModule.ResInstance <> 0) and (mModule.ResInstance <> mModule.Instance) then
    begin
      mCode := Copy(ExtractFileExt(ResourceFileName(mModule.ResInstance)), 2, MaxInt);
      if mCode <> '' then
      begin
        Result := Result + [mCode];
      end;
    end;
    mModule := mModule.Next;
  end;
end;

/// <summary>Sprache der IDE wie TAtlasIdeLanguage.Decide: geladene Ressourcen-DLLs der IDE, Eintrag für bds.exe
/// unter Software\Embarcadero\Locales, Sprache der Windows-Oberfläche; Rückfall Englisch.</summary>
function IdeLanguage: TAtlasIdeLanguage;
const
  // PRIMARYLANGID: die unteren zehn Bit der Sprachkennung.
  cPrimaryLanguageMask = $3FF;
begin
  Result := TAtlasIdeLanguage.Decide(ResourceCodes, RegisteredLanguage,
    (GetUserDefaultUILanguage and cPrimaryLanguageMask) = LANG_GERMAN);
end;

procedure InstallLanguage;
var
  mLanguage: TAtlasIdeLanguage;
begin
  mLanguage := IdeLanguage;
  TAtlasStrings.Language := mLanguage.Language;
  TAtlasGuard.Log('Sprache der Oberfläche: ' + mLanguage.Describe);
end;

end.

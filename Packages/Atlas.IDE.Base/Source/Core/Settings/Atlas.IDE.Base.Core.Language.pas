/// <summary>Sprache, die die IDE gerade zeigt (#446).</summary>
/// <remarks>
/// Liest, woraus TAtlasIdeLanguage.Decide entscheidet: die Ressourcen-DLLs der geladenen Module, den Eintrag für
/// bds.exe unter Software\Embarcadero\Locales und die Sprache der Windows-Oberfläche.</remarks>
unit Atlas.IDE.Base.Core.Language;

interface

uses
  Atlas.Plugin.Localization.Language;

type
  /// <summary>Ermittelt die Sprache der IDE.</summary>
  TAtlasIdeLanguageSource = class
  public
    /// <summary>Sprache der IDE wie TAtlasIdeLanguage.Decide; Rückfall Englisch.</summary>
    class function Current: TAtlasIdeLanguage; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.PsAPI,
  System.SysUtils,
  System.Classes,
  System.Win.Registry;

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

{ TAtlasIdeLanguageSource }

class function TAtlasIdeLanguageSource.Current: TAtlasIdeLanguage;
const
  // PRIMARYLANGID: die unteren zehn Bit der Sprachkennung.
  cPrimaryLanguageMask = $3FF;
begin
  Result := TAtlasIdeLanguage.Decide(ResourceCodes, RegisteredLanguage,
    (GetUserDefaultUILanguage and cPrimaryLanguageMask) = LANG_GERMAN);
end;

end.

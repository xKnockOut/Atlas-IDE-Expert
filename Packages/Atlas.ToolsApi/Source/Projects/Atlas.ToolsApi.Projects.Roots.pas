/// <summary>Wurzeln für übertragbare Pfade aus der laufenden IDE: BDS, BDSCOMMONDIR, BDSUSERDIR und die Variablen des
/// Bibliothekspfads.</summary>
/// <remarks>
/// Lesezeichen und Notizen speichern Pfade außerhalb des Projekts mit $(Name) (#3337). Hier kommen die Einträge des
/// Bibliothekspfads („Search Path“ und „Browsing Path“ aller Plattformen aus der Registrierung der IDE) und die Werte
/// der Variablen (TAtlasIdeProjectContext.Macros) zusammen; welche Variablen zählen, entscheidet TAtlasPathRoots. Nur
/// im Hauptthread.</remarks>
unit Atlas.ToolsApi.Projects.Roots;

interface

uses
  System.Generics.Collections;

type
  /// <summary>Wurzeln der laufenden IDE und ihres Bibliothekspfads.</summary>
  TAtlasIdePathRoots = class
  public
    /// <summary>Name und Ordner (ohne Trenner am Ende) der Wurzeln der laufenden IDE; ohne IDE nur, was die Umgebung
    /// kennt.</summary>
    class function Read: TArray<TPair<string, string>>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Win.Registry,
  Winapi.Windows,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.OptionValues,
  Atlas.Plugin.Projects.PathRoots,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.ToolsApi.Projects.Context;

const
  /// <summary>Schlüssel der Bibliothekspfade unter dem Registry-Zweig der IDE.</summary>
  cLibraryKey = '\Library';
  /// <summary>Werte mit Ordnern des Bibliothekspfads.</summary>
  cPathValues: array[0..1] of string = ('Search Path', 'Browsing Path');

/// <summary>Einträge der Pfade cPathValues unter dem Schlüssel AKey.</summary>
function PathsOfPlatform(const AKey: string): TArray<string>;
var
  mRegistry: TRegistry;
  mName: string;
begin
  Result := nil;
  mRegistry := TRegistry.Create(KEY_READ);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    if not mRegistry.OpenKeyReadOnly(AKey) then
    begin
      Exit;
    end;
    for mName in cPathValues do
    begin
      if mRegistry.ValueExists(mName) then
      begin
        Result := Result + TAtlasProjectOptionValues.List(mRegistry.ReadString(mName));
      end;
    end;
  finally
    mRegistry.Free;
  end;
end;

/// <summary>Einträge des Bibliothekspfads aller Plattformen unter dem Schlüssel ABaseKey der IDE.</summary>
function LibraryEntries(const ABaseKey: string): TArray<string>;
var
  mRegistry: TRegistry;
  mPlatforms: TStringList;
  mPlatform: string;
begin
  Result := nil;
  if ABaseKey = '' then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  mPlatforms := TStringList.Create;
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    if mRegistry.OpenKeyReadOnly(ABaseKey + cLibraryKey) then
    begin
      mRegistry.GetKeyNames(mPlatforms);
    end;
    for mPlatform in mPlatforms do
    begin
      Result := Result + PathsOfPlatform(ABaseKey + cLibraryKey + '\' + mPlatform);
    end;
  finally
    mPlatforms.Free;
    mRegistry.Free;
  end;
end;

{ TAtlasIdePathRoots }

class function TAtlasIdePathRoots.Read: TArray<TPair<string, string>>;
var
  mContext: TAtlasProjectContext;
  mBaseKey: string;
begin
  mBaseKey := TAtlasIdeRegistry.BaseKey;
  mContext := Default(TAtlasProjectContext);
  mContext.BdsVersion := TAtlasProjectOptionValues.VersionOfRegistryKey(mBaseKey);
  Result := TAtlasPathRoots.FromLibrary(LibraryEntries(mBaseKey), TAtlasIdeProjectContext.Macros(mContext).Variable());
end;

end.

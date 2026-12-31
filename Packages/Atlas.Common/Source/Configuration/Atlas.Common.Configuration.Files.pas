/// <summary>Namen und Ort der Konfigurationsdatei, auch unter ihrem früheren Namen (#403).</summary>
unit Atlas.Common.Configuration.Files;

interface

/// <summary>True für atlas.json und den früheren Namen (ohne Pfad, ohne Groß-/Kleinschreibung).</summary>
function IsConfigurationFileName(const AFileName: string): Boolean;

/// <summary>Pfad von AFileName im Ordner ADirectory. Fehlt die Datei und existiert nur
/// ALegacyFileName, dann dessen Pfad (Abwärtskompatibilität, #403).</summary>
function ExistingOrLegacyFile(const ADirectory, AFileName, ALegacyFileName: string): string;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract;

function IsConfigurationFileName(const AFileName: string): Boolean;
begin
  Result := SameText(AFileName, cConfigurationFileName) or SameText(AFileName, cLegacyConfigurationFileName);
end;

function ExistingOrLegacyFile(const ADirectory, AFileName, ALegacyFileName: string): string;
var
  mLegacy: string;
begin
  Result := IncludeTrailingPathDelimiter(ADirectory) + AFileName;
  if FileExists(Result) then
  begin
    Exit;
  end;
  mLegacy := IncludeTrailingPathDelimiter(ADirectory) + ALegacyFileName;
  if FileExists(mLegacy) then
  begin
    Result := mLegacy;
  end;
end;

end.

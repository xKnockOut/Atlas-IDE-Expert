/// <summary>Die atlas.json eines Testprojekts oder einer Testunit, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Die atlas.json eines Testprojekts oder einer Testunit, ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// Die Einstellungen des Projekts (tests.benchmark.category, tests.traces.*) liest das Plugin selbst aus der
/// nächsten atlas.json über der Datei, so wie es der Server tut.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.SettingsFile;

interface

type
  TAtlasTestsSettingsFile = class
  public const
    cFileName = 'atlas.json';
  public
    /// <summary>Pfad der nächsten atlas.json von AFileName (Datei oder Ordner) aufwärts; '' ohne.</summary>
    class function NearestOf(const AFileName: string): string; static;
    /// <summary>Text der nächsten atlas.json (UTF-8); '' ohne Datei.</summary>
    class function TextOf(const AFileName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

class function TAtlasTestsSettingsFile.NearestOf(const AFileName: string): string;
var
  mFolder, mParent, mSettings: string;
begin
  Result := '';
  mFolder := ExpandFileName(AFileName);
  if not DirectoryExists(mFolder) then
  begin
    mFolder := ExtractFileDir(mFolder);
  end;
  while (Result = '') and (mFolder <> '') do
  begin
    mSettings := IncludeTrailingPathDelimiter(mFolder) + cFileName;
    if FileExists(mSettings) then
    begin
      Result := mSettings;
    end;
    mParent := ExcludeTrailingPathDelimiter(ExtractFileDir(mFolder));
    if (mParent = mFolder) or (mParent = '') then
    begin
      Break;
    end;
    mFolder := mParent;
  end;
end;

class function TAtlasTestsSettingsFile.TextOf(const AFileName: string): string;
var
  mFile: string;
begin
  Result := '';
  mFile := NearestOf(AFileName);
  if mFile <> '' then
  begin
    try
      Result := TFile.ReadAllText(mFile, TEncoding.UTF8);
    except
      on EInOutError do
        Result := '';
    end;
  end;
end;

end.

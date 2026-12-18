/// <summary>Werte für $(…) in Such- und Bibliothekspfaden, wie die IDE sie kennt.</summary>
/// <remarks>
/// Werte für $(…) in Such- und Bibliothekspfaden wie die IDE sie kennt (#759): Umgebungsvariablen aus den
/// IDE-Optionen (Registry "Environment Variables" des laufenden Profils), BDS-Ordner der laufenden IDE (BDS,
/// BDSLIB, BDSBIN, BDSINCLUDE), BDSCOMMONDIR, BDSUSERDIR und BDSCatalogRepository der Version, Projekt, Plattform
/// und Konfiguration; zuletzt die Umgebung des Prozesses. Registrierungsschlüssel und Installationsordner der IDE
/// gibt der Aufrufer mit; ohne sie fehlen nur deren Werte.</remarks>
unit Atlas.IDE.Base.Platform.Projects.Macros;

interface

uses
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathCheck;

type
  TAtlasIdeProjectMacros = class
  public
    /// <summary>Werte für $(…) in den Pfaden von AContext (siehe Kopf); ABaseKey: Registrierungsschlüssel der IDE,
    /// ARootDirectory: ihr Installationsordner ('' = unbekannt). Das Ergebnis darf in einen Hintergrundthread.
    /// </summary>
    class function Read(const AContext: TAtlasProjectContext; const ABaseKey, ARootDirectory: string): TAtlasPathMacros;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Win.Registry,
  Winapi.Windows,
  Atlas.Text.Files;

/// <summary>Umgebungsvariablen der IDE-Optionen unter ABaseKey in AMacros; nichts ohne Schlüssel.</summary>
procedure AddIdeEnvironment(var AMacros: TAtlasPathMacros; const ABaseKey: string);
var
  mRegistry: TRegistry;
  mNames: TStringList;
  mName: string;
begin
  if ABaseKey = '' then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  mNames := TStringList.Create;
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    if mRegistry.OpenKeyReadOnly(ABaseKey + '\Environment Variables') then
    begin
      mRegistry.GetValueNames(mNames);
      for mName in mNames do
      begin
        // Nur Texte; andere Arten (etwa REG_DWORD) übergehen.
        if mRegistry.GetDataType(mName) in [rdString, rdExpandString] then
        begin
          AMacros.Add(mName, mRegistry.ReadString(mName));
        end;
      end;
    end;
  finally
    mNames.Free;
    mRegistry.Free;
  end;
end;

{ TAtlasIdeProjectMacros }

class function TAtlasIdeProjectMacros.Read(const AContext: TAtlasProjectContext; const ABaseKey,
  ARootDirectory: string): TAtlasPathMacros;
var
  mStudio: string;
begin
  Result := TAtlasPathMacros.Create(
    function(const AName: string): string
    begin
      Result := GetEnvironmentVariable(AName);
    end);
  // Umgebungsvariablen aus den IDE-Optionen (Tools › Optionen › Umgebungsvariablen) gehen allem vor.
  AddIdeEnvironment(Result, ABaseKey);
  // Ordner der laufenden IDE.
  Result.AddBds(ARootDirectory);
  // Ordner der Version unter „Öffentliche Dokumente“ und „Dokumente“, wie sie die IDE setzt.
  if AContext.BdsVersion <> '' then
  begin
    mStudio := 'Embarcadero\Studio\' + AContext.BdsVersion;
    try
      Result.AddDefault('BDSCOMMONDIR', IncludeTrailingPathDelimiter(TPath.GetSharedDocumentsPath) + mStudio);
      Result.AddDefault('BDSUSERDIR', IncludeTrailingPathDelimiter(TPath.GetDocumentsPath) + mStudio);
      Result.AddDefault('BDSCatalogRepository', IncludeTrailingPathDelimiter(TPath.GetDocumentsPath) + mStudio +
        '\CatalogRepository');
    except
      on E: Exception do
      begin
        if not TTextFiles.IsFileError(E) then
        begin
          raise;
        end;
        // Ordner nicht ermittelbar: dann gilt die Umgebung des Prozesses.
      end;
    end;
  end;
  Result.AddProject(AContext.Project, AContext.Platform, AContext.Configuration);
end;

end.

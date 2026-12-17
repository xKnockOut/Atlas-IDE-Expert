/// <summary>Angeheftete Favoriten für die IDE: eine Instanz, gelesen aus favorites.json und nach jeder Änderung
/// gespeichert.</summary>
/// <remarks>
/// Angeheftete Favoriten (#458) für die IDE: eine Instanz für das ganze Plugin, gelesen aus
/// %APPDATA%\Atlas\favorites.json beim ersten Zugriff (neben usage.json der lernenden Gewichtung, #418) und
/// nach jeder Änderung sofort gespeichert, damit ein Absturz der IDE keinen Favoriten kostet. Eine unbrauchbare
/// Datei legt TAtlasDataFile als favorites.json.defekt beiseite, eine gesperrte bleibt unverändert. Die
/// Einstellungsseite listet und entfernt sie über Items und Remove. Andere Teile des Plugins (etwa der Reiter
/// „Gemerkt“ der Willkommensseite, #755) lesen die Datei über FileName und TAtlasFavorites.LoadFromFile, ohne
/// Server.
/// </remarks>
unit Atlas.Plugin.Completion.SavedFavorites;

interface

uses
  Atlas.Plugin.Completion.Favorites;

type
  TAtlasIdeFavorites = class
  private class var
    FFavorites: TAtlasFavorites;
  public
    /// <summary>%APPDATA%\Atlas\favorites.json.</summary>
    class function FileName: string; static;
    /// <summary>Die Instanz der Favoriten; beim ersten Zugriff aus der Datei gelesen.</summary>
    class function Instance: TAtlasFavorites; static;
    /// <summary>Speichert, wenn sich etwas geändert hat; Fehler stören die IDE nie.</summary>
    class procedure Save; static;
    /// <summary>Alle Favoriten in der Reihenfolge des Anheftens.</summary>
    class function Items: TArray<TAtlasFavorite>; static;
    /// <summary>Löst die Favoriten mit den Schlüsseln AKeys und speichert.</summary>
    class procedure Remove(const AKeys: TArray<string>); static;
    /// <summary>Die Instanz freigeben (beim Entladen).</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile;

{ TAtlasIdeFavorites }

class function TAtlasIdeFavorites.FileName: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.GetHomePath, 'Atlas'), 'favorites.json');
end;

class function TAtlasIdeFavorites.Instance: TAtlasFavorites;
begin
  if FFavorites = nil then
  begin
    FFavorites := TAtlasFavorites.Create;
    // Fehlt, unbrauchbar oder gesperrt: leer beginnen; TAtlasDataFile legt Unbrauchbares beiseite und
    // protokolliert, eine gesperrte Datei schreibt Save nicht.
    FFavorites.LoadFromFile(FileName);
  end;
  Result := FFavorites;
end;

class procedure TAtlasIdeFavorites.Save;
begin
  if (FFavorites = nil) or not FFavorites.Changed then
  begin
    Exit;
  end;
  try
    FFavorites.SaveToFile(FileName);
  except
    // Speichern darf die IDE nie stören; der Grund steht einmal im Protokoll, Changed bleibt gesetzt.
    on E: Exception do
      TAtlasDataFile.ReportNotWritten('Favoriten', E);
  end;
end;

class function TAtlasIdeFavorites.Items: TArray<TAtlasFavorite>;
begin
  Result := Instance.Items;
end;

class procedure TAtlasIdeFavorites.Remove(const AKeys: TArray<string>);
var
  mKey: string;
begin
  for mKey in AKeys do
  begin
    Instance.Remove(mKey);
  end;
  Save;
end;

class procedure TAtlasIdeFavorites.Release;
begin
  Save;
  FreeAndNil(FFavorites);
end;

end.

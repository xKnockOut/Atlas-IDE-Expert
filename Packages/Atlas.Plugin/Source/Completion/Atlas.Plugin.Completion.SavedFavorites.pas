/// <summary>Angeheftete Favoriten in ihrer Datei favorites.json, nach jeder Änderung gespeichert.</summary>
/// <remarks>
/// Angeheftete Favoriten (#458) für die IDE: gelesen aus %APPDATA%\Atlas\favorites.json beim ersten Zugriff (neben
/// usage.json der lernenden Gewichtung, #418) und nach jeder Änderung sofort gespeichert, damit ein Absturz der IDE
/// keinen Favoriten kostet. Eine unbrauchbare Datei legt TAtlasDataFile als favorites.json.defekt beiseite, eine
/// gesperrte bleibt unverändert. Die Instanz hält, wer die Vervollständigung zusammensetzt, und gibt sie als
/// IAtlasIdeFavorites weiter; die Einstellungsseite listet und entfernt die Favoriten über Items und Remove. Andere
/// Teile des Plugins (etwa der Reiter „Gemerkt“ der Willkommensseite, #755) lesen die Datei über FileName und
/// TAtlasFavorites.LoadFromFile, ohne Server.
/// </remarks>
unit Atlas.Plugin.Completion.SavedFavorites;

interface

uses
  Atlas.Plugin.Completion.Favorites;

type
  /// <summary>Favoriten mit ihrer Datei.</summary>
  IAtlasIdeFavorites = interface
    ['{0F5D7C62-8A4B-4D0B-A6C1-52D3E9B7F418}']
    /// <summary>Die Favoriten; beim ersten Zugriff aus der Datei gelesen. Sie leben so lange wie dieses Objekt.
    /// </summary>
    function Favorites: TAtlasFavorites;
    /// <summary>Speichert, wenn sich etwas geändert hat; Fehler stören die IDE nie.</summary>
    procedure Save;
    /// <summary>Alle Favoriten in der Reihenfolge des Anheftens.</summary>
    function Items: TArray<TAtlasFavorite>;
    /// <summary>Löst die Favoriten mit den Schlüsseln AKeys und speichert.</summary>
    procedure Remove(const AKeys: TArray<string>);
  end;

  /// <summary>Favoriten in der Datei AFileName.</summary>
  TAtlasIdeFavorites = class(TInterfacedObject, IAtlasIdeFavorites)
  private
    FFileName: string;
    FFavorites: TAtlasFavorites;
  public
    /// <summary>Favoriten in AFileName (in der IDE FileName); gelesen wird erst beim ersten Zugriff.</summary>
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    /// <summary>%APPDATA%\Atlas\favorites.json.</summary>
    class function FileName: string; static;
    /// <inheritdoc/>
    function Favorites: TAtlasFavorites;
    /// <inheritdoc/>
    procedure Save;
    /// <inheritdoc/>
    function Items: TArray<TAtlasFavorite>;
    /// <inheritdoc/>
    procedure Remove(const AKeys: TArray<string>);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile;

{ TAtlasIdeFavorites }

constructor TAtlasIdeFavorites.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
end;

destructor TAtlasIdeFavorites.Destroy;
begin
  FFavorites.Free;
  inherited Destroy;
end;

class function TAtlasIdeFavorites.FileName: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.GetHomePath, 'Atlas'), 'favorites.json');
end;

function TAtlasIdeFavorites.Favorites: TAtlasFavorites;
begin
  if FFavorites = nil then
  begin
    FFavorites := TAtlasFavorites.Create;
    // Fehlt, unbrauchbar oder gesperrt: leer beginnen; TAtlasDataFile legt Unbrauchbares beiseite und
    // protokolliert, eine gesperrte Datei schreibt Save nicht.
    FFavorites.LoadFromFile(FFileName);
  end;
  Result := FFavorites;
end;

procedure TAtlasIdeFavorites.Save;
begin
  if (FFavorites = nil) or not FFavorites.Changed then
  begin
    Exit;
  end;
  try
    FFavorites.SaveToFile(FFileName);
  except
    // Speichern darf die IDE nie stören; der Grund steht einmal im Protokoll, Changed bleibt gesetzt.
    on E: Exception do
      TAtlasDataFile.ReportNotWritten('Favoriten', E);
  end;
end;

function TAtlasIdeFavorites.Items: TArray<TAtlasFavorite>;
begin
  Result := Favorites.Items;
end;

procedure TAtlasIdeFavorites.Remove(const AKeys: TArray<string>);
var
  mKey: string;
begin
  for mKey in AKeys do
  begin
    Favorites.Remove(mKey);
  end;
  Save;
end;

end.

/// <summary>Verlauf der lernenden Gewichtung in seiner Datei usage.json.</summary>
/// <remarks>
/// Verlauf der lernenden Gewichtung (#418) für die IDE: gelesen aus %APPDATA%\Atlas\usage.json beim ersten Zugriff,
/// gespeichert alle paar Übernahmen und beim Entladen. „Verlauf zurücksetzen“ auf der Optionsseite und in der
/// Befehlspalette leert ihn sofort. Die Instanz hält, wer die Vervollständigung zusammensetzt, und gibt sie als
/// IAtlasIdeHistory weiter.
/// </remarks>
unit Atlas.Plugin.Completion.History;

interface

uses
  Atlas.Plugin.Completion.Usage;

type
  /// <summary>Verlauf mit seiner Datei.</summary>
  IAtlasIdeHistory = interface
    ['{6B0E2B0B-3C0E-4C55-9B0E-0C2B7B6C7A31}']
    /// <summary>Der Verlauf; beim ersten Zugriff aus der Datei gelesen. Er lebt so lange wie dieses Objekt.</summary>
    function Usage: TAtlasUsage;
    /// <summary>Nach einer Übernahme: alle 10 Übernahmen speichern.</summary>
    procedure Committed;
    /// <summary>Verlauf speichern, wenn er sich geändert hat; Fehler stören die IDE nicht.</summary>
    procedure Save;
    /// <summary>Verlauf leeren und sofort speichern.</summary>
    procedure Reset;
  end;

  /// <summary>Verlauf in der Datei AFileName.</summary>
  TAtlasIdeHistory = class(TInterfacedObject, IAtlasIdeHistory)
  private
    FFileName: string;
    FUsage: TAtlasUsage;
    FCommits: Integer;
  public
    /// <summary>Verlauf in AFileName (in der IDE FileName); gelesen wird erst beim ersten Zugriff.</summary>
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    /// <summary>Pfad von usage.json unter %APPDATA%\Atlas.</summary>
    class function FileName: string; static;
    /// <inheritdoc/>
    function Usage: TAtlasUsage;
    /// <inheritdoc/>
    procedure Committed;
    /// <inheritdoc/>
    procedure Save;
    /// <inheritdoc/>
    procedure Reset;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile;

const
  /// <summary>Art der Datei im Protokoll, wenn sie nicht geschrieben werden konnte.</summary>
  cDataKind = 'Lernende Gewichtung';

{ TAtlasIdeHistory }

constructor TAtlasIdeHistory.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
end;

destructor TAtlasIdeHistory.Destroy;
begin
  FUsage.Free;
  inherited Destroy;
end;

class function TAtlasIdeHistory.FileName: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.GetHomePath, 'Atlas'), 'usage.json');
end;

function TAtlasIdeHistory.Usage: TAtlasUsage;
begin
  if FUsage = nil then
  begin
    FUsage := TAtlasUsage.Create;
    // Fehlt, unbrauchbar oder gesperrt: leer beginnen; TAtlasDataFile legt Unbrauchbares beiseite und
    // protokolliert, eine gesperrte Datei schreibt Save nicht.
    FUsage.LoadFromFile(FFileName);
  end;
  Result := FUsage;
end;

procedure TAtlasIdeHistory.Committed;
begin
  Inc(FCommits);
  if FCommits mod 10 = 0 then
  begin
    Save;
  end;
end;

procedure TAtlasIdeHistory.Save;
begin
  if (FUsage = nil) or not FUsage.Changed then
  begin
    Exit;
  end;
  try
    FUsage.SaveToFile(FFileName);
  except
    // Speichern darf die IDE nie stören; der Grund steht einmal im Protokoll, Changed bleibt gesetzt.
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cDataKind, E);
  end;
end;

procedure TAtlasIdeHistory.Reset;
begin
  Usage.Clear;
  Save;
end;

end.

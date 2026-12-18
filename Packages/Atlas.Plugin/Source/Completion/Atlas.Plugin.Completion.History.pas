/// <summary>Verlauf der lernenden Gewichtung für die IDE: eine Instanz, gelesen aus und gespeichert nach
/// usage.json.</summary>
/// <remarks>
/// Verlauf der lernenden Gewichtung (#418) für die IDE: eine Instanz für das
/// ganze Plugin, gelesen aus %APPDATA%\Atlas\usage.json beim ersten Zugriff,
/// gespeichert alle paar Übernahmen und beim Entladen. „Verlauf zurücksetzen“
/// auf der Optionsseite leert ihn sofort.
/// </remarks>
unit Atlas.Plugin.Completion.History;

interface

uses
  Atlas.Plugin.Completion.Usage;

type
  TAtlasIdeHistory = class
  private class var
    FUsage: TAtlasUsage;
    FCommits: Integer;
  public
    /// <summary>Pfad von usage.json unter %APPDATA%\Atlas.</summary>
    class function FileName: string; static;
    /// <summary>Die Instanz des Verlaufs; beim ersten Zugriff aus der Datei gelesen.</summary>
    class function Instance: TAtlasUsage; static;
    /// <summary>Nach einer Übernahme: alle 10 Übernahmen speichern.</summary>
    class procedure Committed; static;
    /// <summary>Verlauf speichern, wenn er sich geändert hat; Fehler stören die IDE nicht.</summary>
    class procedure Save; static;
    /// <summary>Verlauf leeren und sofort speichern.</summary>
    class procedure Reset; static;
    /// <summary>Speichern und die Instanz freigeben (beim Entladen).</summary>
    class procedure Release; static;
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

class function TAtlasIdeHistory.FileName: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.GetHomePath, 'Atlas'), 'usage.json');
end;

class function TAtlasIdeHistory.Instance: TAtlasUsage;
begin
  if FUsage = nil then
  begin
    FUsage := TAtlasUsage.Create;
    // Fehlt, unbrauchbar oder gesperrt: leer beginnen; TAtlasDataFile legt Unbrauchbares beiseite und
    // protokolliert, eine gesperrte Datei schreibt Save nicht.
    FUsage.LoadFromFile(FileName);
  end;
  Result := FUsage;
end;

class procedure TAtlasIdeHistory.Committed;
begin
  Inc(FCommits);
  if FCommits mod 10 = 0 then
  begin
    Save;
  end;
end;

class procedure TAtlasIdeHistory.Save;
begin
  if (FUsage = nil) or not FUsage.Changed then
  begin
    Exit;
  end;
  try
    FUsage.SaveToFile(FileName);
  except
    // Speichern darf die IDE nie stören; der Grund steht einmal im Protokoll, Changed bleibt gesetzt.
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cDataKind, E);
  end;
end;

class procedure TAtlasIdeHistory.Reset;
begin
  Instance.Clear;
  Save;
end;

class procedure TAtlasIdeHistory.Release;
begin
  Save;
  FreeAndNil(FUsage);
end;

end.

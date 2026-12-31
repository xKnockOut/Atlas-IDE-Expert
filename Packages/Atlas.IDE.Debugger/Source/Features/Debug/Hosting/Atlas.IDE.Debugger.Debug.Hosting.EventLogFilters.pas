/// <summary>Gemerkte Filter des Ereignisprotokolls je Projekt, in einer Datei des Benutzers.</summary>
/// <remarks>
/// Gemerkte Filter des Ereignisprotokolls (#580) je Projekt in %LOCALAPPDATA%\Atlas\debug-eventlog-filters.json,
/// beim ersten Zugriff geladen. Eine beim Laden gesperrte Datei wird nicht überschrieben. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogFilters;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  /// <summary>Filter des Ereignisprotokolls mit Verlauf.</summary>
  TAtlasIdeEventLogFilters = class
  public const
    /// <summary>Datei unter %LOCALAPPDATA%\Atlas.</summary>
    cFileName = 'debug-eventlog-filters.json';
    /// <summary>So viele Filter merkt sich Atlas je Projekt.</summary>
    cPerProject = 30;
  private class var
    /// <summary>Gemerkte Filter je Projekt.</summary>
    FFilters: IAtlasExpressionHistory;
    /// <summary>Die Datei war beim Laden gesperrt und bleibt, wie sie ist.</summary>
    FKept: Boolean;
    /// <summary>Die Datei ist gelesen.</summary>
    FLoaded: Boolean;
  public
    /// <summary>Beginnt ohne geladene Filter.</summary>
    class procedure Start; static;
    /// <summary>Vergisst die geladenen Filter; die Datei bleibt.</summary>
    class procedure Release; static;
    /// <summary>Gemerkte Filter des aktuellen Projekts; leer vor Start.</summary>
    class function Items: TArray<string>; static;
    /// <summary>Merkt den Filter AText (ARemember) oder vergisst ihn und speichert.</summary>
    class procedure Change(const AText: string; ARemember: Boolean); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateStore,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

const
  /// <summary>Bezeichnung der Datei im Protokoll.</summary>
  cWhat = 'Event log filters';

/// <summary>Voller Pfad der Datei.</summary>
function FilterFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), TAtlasIdeEventLogFilters.cFileName);
end;

{ TAtlasIdeEventLogFilters }

class procedure TAtlasIdeEventLogFilters.Start;
begin
  if FFilters = nil then
  begin
    FFilters := TAtlasDebugDialogsSlot.Get.NewHistory(cPerProject);
    FLoaded := False;
  end;
end;

class procedure TAtlasIdeEventLogFilters.Release;
begin
  FFilters := nil;
end;

class function TAtlasIdeEventLogFilters.Items: TArray<string>;
begin
  Result := nil;
  if FFilters = nil then
  begin
    Exit;
  end;
  if not FLoaded then
  begin
    FLoaded := True;
    // Gesperrt: leer beginnen und die Datei nicht überschreiben.
    FKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(FilterFile, cWhat,
      function(const AText: string): Boolean
      begin
        Result := FFilters.LoadFromText(AText);
      end));
  end;
  Result := FFilters.Items(TAtlasIdeEvaluateStore.CurrentProject);
end;

class procedure TAtlasIdeEventLogFilters.Change(const AText: string; ARemember: Boolean);
var
  mChanged: Boolean;
begin
  if FFilters = nil then
  begin
    Exit;
  end;
  // Erst laden, dann ändern: Sonst gingen die gespeicherten verloren.
  Items;
  if ARemember then
  begin
    mChanged := FFilters.Add(TAtlasIdeEvaluateStore.CurrentProject, AText);
  end
  else
  begin
    mChanged := FFilters.Remove(TAtlasIdeEvaluateStore.CurrentProject, AText);
  end;
  if mChanged and not FKept then
  begin
    try
      TAtlasDataFile.Write(FilterFile, FFilters.ToText);
    except
      on E: Exception do
        TAtlasDataFile.ReportNotWritten(cWhat, E);
    end;
  end;
end;

end.

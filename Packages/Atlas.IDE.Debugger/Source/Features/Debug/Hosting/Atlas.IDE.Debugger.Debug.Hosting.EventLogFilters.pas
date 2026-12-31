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
    /// <summary>Gemerkte Filter je Projekt; nil vor Start.</summary>
    FFilters: IAtlasExpressionStore;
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
  Atlas.IDE.Debugger.Debug.Hosting.CurrentProject,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

const
  /// <summary>Bezeichnung der Datei im Protokoll.</summary>
  cWhat = 'Event log filters';

{ TAtlasIdeEventLogFilters }

class procedure TAtlasIdeEventLogFilters.Start;
begin
  if FFilters = nil then
  begin
    FFilters := TAtlasDebugDialogsSlot.Get.NewStore(cFileName, cWhat, cPerProject);
  end;
end;

class procedure TAtlasIdeEventLogFilters.Release;
begin
  FFilters := nil;
end;

class function TAtlasIdeEventLogFilters.Items: TArray<string>;
begin
  Result := nil;
  if FFilters <> nil then
  begin
    FFilters.Load;
    Result := FFilters.Items(TAtlasIdeDebugCurrentProject.FileName);
  end;
end;

class procedure TAtlasIdeEventLogFilters.Change(const AText: string; ARemember: Boolean);
begin
  if FFilters = nil then
  begin
    Exit;
  end;
  if ARemember then
  begin
    FFilters.Add(TAtlasIdeDebugCurrentProject.FileName, AText);
  end
  else
  begin
    FFilters.Remove(TAtlasIdeDebugCurrentProject.FileName, AText);
  end;
end;

end.

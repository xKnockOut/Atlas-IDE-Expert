/// <summary>Gemerkte Filter des Ereignisprotokolls je Projekt, in einer Datei des Benutzers.</summary>
/// <remarks>
/// Gemerkte Filter des Ereignisprotokolls (#580) je Projekt in %LOCALAPPDATA%\Atlas\debug-eventlog-filters.json,
/// beim ersten Zugriff geladen. Eine beim Laden gesperrte Datei wird nicht überschrieben. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogFilters;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Filter des Ereignisprotokolls mit Verlauf.</summary>
  TAtlasIdeEventLogFilters = class
  private
    FDebug: TAtlasDebugContext;
  public const
    /// <summary>Datei unter %LOCALAPPDATA%\Atlas.</summary>
    cFileName = 'debug-eventlog-filters.json';
    /// <summary>So viele Filter merkt sich Atlas je Projekt.</summary>
    cPerProject = 30;
  private
    /// <summary>Gemerkte Filter je Projekt; nil vor Start.</summary>
    FFilters: IAtlasExpressionStore;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Beginnt ohne geladene Filter.</summary>
    procedure Start;
    /// <summary>Vergisst die geladenen Filter; die Datei bleibt.</summary>
    procedure Release;
    /// <summary>Gemerkte Filter des aktuellen Projekts; leer vor Start.</summary>
    function Items: TArray<string>;
    /// <summary>Merkt den Filter AText (ARemember) oder vergisst ihn und speichert.</summary>
    procedure Change(const AText: string; ARemember: Boolean);
  end;

implementation

const
  /// <summary>Bezeichnung der Datei im Protokoll.</summary>
  cWhat = 'Event log filters';

{ TAtlasIdeEventLogFilters }

constructor TAtlasIdeEventLogFilters.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeEventLogFilters.Start;
begin
  if FFilters = nil then
  begin
    FFilters := FDebug.ValueLogic.Dialogs.NewStore(cFileName, cWhat, cPerProject);
  end;
end;

procedure TAtlasIdeEventLogFilters.Release;
begin
  FFilters := nil;
end;

function TAtlasIdeEventLogFilters.Items: TArray<string>;
begin
  Result := nil;
  if FFilters <> nil then
  begin
    FFilters.Load;
    Result := FFilters.Items(FDebug.CurrentProject.FileName);
  end;
end;

procedure TAtlasIdeEventLogFilters.Change(const AText: string; ARemember: Boolean);
begin
  if FFilters = nil then
  begin
    Exit;
  end;
  if ARemember then
  begin
    FFilters.Add(FDebug.CurrentProject.FileName, AText);
  end
  else
  begin
    FFilters.Remove(FDebug.CurrentProject.FileName, AText);
  end;
end;

end.

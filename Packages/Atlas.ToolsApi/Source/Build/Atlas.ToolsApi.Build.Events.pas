/// <summary>Build-Ereignisse eines Projekts, wie die IDE sie auswertet (IOTABuildEventProvider, #3950).</summary>
/// <remarks>
/// Liest Pre-Build-, Pre-Link- und Post-Build-Ereignis über IOTABuildEventProvider. Die Dokumentation nennt weder das
/// Objekt, das die Schnittstelle anbietet, noch, ob die Werte schon Vererbung und Makros enthalten; deshalb fragt
/// Provider das Projekt, seine Optionen und die Konfiguration nacheinander, und der Aufrufer ergänzt fehlende
/// Befehle aus den Projektoptionen. Nur lesen, nie anlegen. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Build.Events;

interface

uses
  ToolsAPI;

type
  /// <summary>Lesender Zugriff auf die Build-Ereignisse der IDE.</summary>
  TAtlasIdeBuildEvents = class
  public
    /// <summary>Anbieter der Build-Ereignisse von AProject: das Projekt, seine Optionen oder AConfiguration, je
    /// nachdem, welches Objekt IOTABuildEventProvider unterstützt; nil ohne.</summary>
    class function Provider(const AProject: IOTAProject;
      const AConfiguration: IOTABuildConfiguration): IOTABuildEventProvider; static;
    /// <summary>Befehle des Ereignisses AEvent (PreBuildEvent, PreLinkEvent, PostBuildEvent) der Konfiguration mit
    /// dem Schlüssel AConfigKey für APlatform; ACancels: Ein Fehler bricht den Build ab. False ohne Ereignis.
    /// </summary>
    class function Read(const AProvider: IOTABuildEventProvider; const AEvent, AConfigKey, APlatform: string;
      out ACommands: string; out ACancels: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.BuildEvents;

const
  /// <summary>Art des Ereignisses in der Reihenfolge von TBuildEventScan.cEvents.</summary>
  cTypes: array[0..2] of TOTABuildEventType = (betOTAPreCompile, betOTAPreLink, betOTAPostCompile);

class function TAtlasIdeBuildEvents.Provider(const AProject: IOTAProject;
  const AConfiguration: IOTABuildConfiguration): IOTABuildEventProvider;
begin
  if not Supports(AProject, IOTABuildEventProvider, Result) and
    not Supports(AProject.ProjectOptions, IOTABuildEventProvider, Result) and
    not Supports(AConfiguration, IOTABuildEventProvider, Result) then
  begin
    Result := nil;
  end;
end;

class function TAtlasIdeBuildEvents.Read(const AProvider: IOTABuildEventProvider; const AEvent, AConfigKey,
  APlatform: string; out ACommands: string; out ACancels: Boolean): Boolean;
var
  mIndex: Integer;
  mEvent: IOTABuildEvent;
begin
  ACommands := '';
  ACancels := True;
  mEvent := nil;
  for mIndex := Low(cTypes) to High(cTypes) do
  begin
    if SameText(TBuildEventScan.cEvents[mIndex], AEvent) then
    begin
      mEvent := AProvider.GetBuildEvent(cTypes[mIndex], AConfigKey, APlatform);
    end;
  end;
  Result := mEvent <> nil;
  if Result then
  begin
    ACommands := mEvent.GetCommands;
    ACancels := mEvent.GetCancel;
  end;
end;

end.

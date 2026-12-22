/// <summary>Speicheranzeige der IDE (#4010) in der Kompositionswurzel: Zeile im Statusfeld, Takt, Hinweis und
/// Beobachtung der Fenster und Module.</summary>
/// <remarks>
/// Verbindet Messung (Platform), Bewertung (Core) und Anzeige: alle 5 s eine Messung, eine neutrale Zeile
/// „Speicher: …“ im Atlas-Statusfeld (Kennung atlas.memory, ausblendbar über statusField.hidden) mit allen Werten im
/// Tooltip, der einmalige Hinweis über die Benachrichtigungszentrale. Dazu hört die Beobachtung auf TAtlasHandleEvents;
/// Zeilen schreibt sie nur im Diagnosemodus. Lebt als Teil der Feature-Tabelle; danach hört niemand mehr zu.</remarks>
unit Atlas.IDE.Base.Shell.Composition.GuiHandles;

interface

/// <summary>Anzeige, Takt und Beobachtung starten; Hauptthread.</summary>
procedure StartGuiHandles;
/// <summary>Alles wieder abbauen; Hauptthread.</summary>
procedure StopGuiHandles;
/// <summary>Läuft die Speicheranzeige?</summary>
function GuiHandlesStarted: Boolean;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Lines,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Diagnostics.GuiHandles,
  Atlas.IDE.Base.Core.Diagnostics.GuiHandlesTexts,
  Atlas.IDE.Base.Core.Diagnostics.HandleTrace,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.Diagnostics.GuiHandles,
  Atlas.IDE.Base.Settings.Hosting.Options;

const
  cTickMs = 5000;
  // Nach der Datei (20), vor den Zeilen der Module.
  cStatusOrder = 25;

type
  /// <summary>Teile der Speicheranzeige; alle nil, solange sie nicht läuft.</summary>
  TGuiHandleParts = record
    Probe: TAtlasGuiHandleProbe;
    Trace: TAtlasHandleTrace;
    Monitor: TAtlasGuiHandleMonitor;
    Ticker: TAtlasGuiHandleTicker;
    /// <summary>Zeile im Statusfeld; Item hält sie.</summary>
    Line: TAtlasStatusLine;
    Item: IAtlasStatusItem;
  end;

var
  Parts: TGuiHandleParts;

/// <summary>Zugänge der Beobachtung.</summary>
function TraceHost: TAtlasHandleTraceHost;
begin
  Result.Measure :=
    function: TAtlasGuiHandles
    begin
      Result := TAtlasIdeGuiHandles.Measure;
    end;
  Result.NowMs :=
    function: Int64
    begin
      Result := Int64(TThread.GetTickCount64);
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeSettings.Current.DiagnosticMode;
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      TAtlasGuard.Log(AText);
    end;
end;

/// <summary>Zeile und Tooltip im Statusfeld nachführen.</summary>
procedure ShowView(AView: TAtlasGuiHandleView);
var
  mState: TAtlasStatusState;
begin
  mState := TAtlasStatusState.Neutral;
  if AView.Critical then
  begin
    mState := TAtlasStatusState.Yellow;
  end;
  Parts.Line.SetHover(AView.Hover);
  Parts.Line.Update(AView.Text, mState, AView.Summary);
end;

/// <summary>Einmaliger Hinweis vor der Grenze: Benachrichtigung mit „Schwelle …“ und eine Zeile im Protokoll.
/// </summary>
procedure WarnOnce(ATitle, AText: string);
begin
  TAtlasGuard.Log('Speicher der IDE wird knapp: ' + TAtlasIdeGuiHandles.Measure.LogText); // german-ok: Protokollzeile
  TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cMemory, TAtlasNotificationSeverity.Warning,
    ATitle, AText, [TAtlasNotificationCenter.Action(
    TAtlasGuiHandlesTexts.Caption(TAtlasGuiHandlesTextId.Threshold),
    procedure
    begin
      TAtlasOptionsRegistration.ShowSetting('DiagnosticsHandleWarnPercent');
    end)]);
end;

/// <summary>Zugänge der Anzeige.</summary>
function MonitorHost: TAtlasGuiHandleHost;
begin
  Result.Measure :=
    function: TAtlasGuiHandles
    begin
      Result := Parts.Probe.Read;
    end;
  Result.Now :=
    function: TDateTime
    begin
      Result := Now;
    end;
  Result.WarnPercent :=
    function: Integer
    begin
      Result := TAtlasIdeSettings.Current.DiagnosticsHandleWarnPercent;
    end;
  Result.Growth :=
    function: TArray<TAtlasHandleGrowth>
    begin
      Result := Parts.Trace.Growth;
    end;
  Result.Show := ShowView;
  Result.Warn := WarnOnce;
end;

/// <summary>Kennungen der schon angemeldeten Module.</summary>
function LoadedModules: TArray<string>;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: IAtlasModule;
begin
  Result := nil;
  mRegistry := AtlasModuleRegistry;
  if mRegistry = nil then
  begin
    Exit;
  end;
  for mModule in mRegistry.Modules do
  begin
    Result := Result + [mModule.Info.Id];
  end;
end;

procedure StartGuiHandles;
begin
  if GuiHandlesStarted then
  begin
    Exit;
  end;
  Parts.Probe := TAtlasGuiHandleProbe.Create;
  Parts.Trace := TAtlasHandleTrace.Create(TraceHost);
  Parts.Trace.Loaded(LoadedModules);
  Parts.Monitor := TAtlasGuiHandleMonitor.Create(MonitorHost);
  Parts.Line := TAtlasStatusLine.Create(TAtlasStatusRegistry.Default, TAtlasStatusLines.cMemoryId, cStatusOrder);
  Parts.Item := Parts.Line;
  TAtlasStatusRegistry.Default.Add(Parts.Item);
  TAtlasHandleEvents.OnEvent :=
    procedure(AOwner: TAtlasHandleOwner; AName: string; AOpening: Boolean)
    begin
      Parts.Trace.Note(AOwner, AName, AOpening);
    end;
  Parts.Ticker := TAtlasGuiHandleTicker.Create(cTickMs,
    procedure
    begin
      Parts.Trace.Tick;
      Parts.Monitor.Tick;
    end);
end;

procedure StopGuiHandles;
begin
  if not GuiHandlesStarted then
  begin
    Exit;
  end;
  TAtlasHandleEvents.OnEvent := nil;
  FreeAndNil(Parts.Ticker);
  TAtlasStatusRegistry.Default.Remove(TAtlasStatusLines.cMemoryId);
  Parts.Line := nil;
  Parts.Item := nil;
  FreeAndNil(Parts.Monitor);
  FreeAndNil(Parts.Trace);
  FreeAndNil(Parts.Probe);
end;

function GuiHandlesStarted: Boolean;
begin
  Result := Parts.Ticker <> nil;
end;

end.

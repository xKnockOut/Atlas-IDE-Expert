/// <summary>Befehl „Auswirkungen anzeigen“: was betroffen ist, wenn sich das Symbol am Cursor ändert.</summary>
/// <remarks>
/// Befehl „Auswirkungen anzeigen“ (#1120): Was ist betroffen, wenn sich das
/// Symbol am Cursor ändert? Der Server (atlas/impact) sammelt Aufrufer und
/// Verweise, Overrides, Interface-Umsetzungen, Formularbindungen und Tests über
/// mehrere Ebenen; das Ergebnisfenster zeigt sie als Baum.
/// Die Anfrage kann über viele Units laufen. Sie geht deshalb in einen eigenen
/// Thread; die IDE bleibt bedienbar, das Fenster zeigt bis dahin „Ermittle …“.
/// Nur die jüngste Anfrage kommt an. Eine andere Tiefe im Fenster fragt mit
/// derselben Stelle neu, „Betroffene Tests ausführen“ übergibt die Testnamen an
/// den Testläufer (#69). Mit navigation.impact = false gibt es den Befehl nicht.</remarks>
unit Atlas.ToolsApi.Results.Impact;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Vcl.Results.ImpactView;

type
  /// <summary>Testlauf: Datei aus dem Testprojekt und Namen für --run.</summary>
  TAtlasImpactTestRun = reference to procedure(const AFileName: string; const ATests: TArray<string>);

  TAtlasIdeImpact = class
  private class var
    FWorkers: TAtlasWorkerSlot;
    FRequest: Integer;
    FFileName: string;
    FName: string;
    FLine: Integer;
    FCharacter: Integer;
    FRunTests: TAtlasImpactTestRun;
  private
    /// <summary>Legt den Platz für die Hintergrundanfrage an.</summary>
    class constructor Create;
    /// <summary>Gibt den Platz der Hintergrundanfrage frei.</summary>
    class destructor Destroy;
    /// <summary>Fragt den Server im Hintergrund bis zur Tiefe ADepth; ohne Server eine Meldung.</summary>
    class procedure Start(ADepth: Integer); static;
    /// <summary>Andere Tiefe und „Tests ausführen“ der gezeigten Analyse.</summary>
    class function Actions: TAtlasImpactActions; static;
    /// <summary>Zeigt die Antwort AImpact oder den Fehler AError, wenn ARequest die jüngste Anfrage ist.</summary>
    class procedure Show(ARequest: Integer; const AImpact: TAtlasImpact; const AError: string); static;
  public
    /// <summary>Verdrahtet das Ergebnisfenster; ARunTests startet den Testläufer.</summary>
    class procedure Install(const ARunTests: TAtlasImpactTestRun); static;
    /// <summary>Beim Entladen: wartet auf laufende Anfragen und löst die Verdrahtung.</summary>
    class procedure Uninstall; static;
    /// <summary>Ist der Befehl eingeschaltet (navigation.impact)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Auswirkungen des Symbols am Cursor mit der Vorgabe der Tiefe.</summary>
    class procedure ShowAtCursor; static;
    /// <summary>Gleiche Stelle mit anderer Tiefe (Auswahl im Fenster).</summary>
    class procedure Recalculate(ADepth: Integer); static;
    /// <summary>Betroffene Tests über den Testläufer ausführen.</summary>
    class procedure RunTests(const AImpact: TAtlasImpact); static;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Results.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Results.Window,
  Atlas.ToolsApi.Results.Commands;

{ TAtlasIdeImpact }

class constructor TAtlasIdeImpact.Create;
begin
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

class destructor TAtlasIdeImpact.Destroy;
begin
  FreeAndNil(FWorkers);
end;

class procedure TAtlasIdeImpact.Start(ADepth: Integer);
var
  mSession: TLspSession;
  mUse: ILspSessionUse;
  mRequest, mLine, mCharacter: Integer;
  mFileName: string;
  mWorker: TThread;
begin
  mSession := TAtlasIdeResults.Session;
  if mSession = nil then
  begin
    TAtlasIdeResults.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  mFileName := FFileName;
  mLine := FLine;
  mCharacter := FCharacter;
  mUse := mSession.Use;
  TAtlasIdeResultsWindow.ShowEntries(TAtlasResultsStrings.Fmt(TAtlasResultsTextId.ImpactRunning, [FName, ADepth]), nil);
  mWorker := TThread.CreateAnonymousThread(
    procedure
    var
      Impact: TAtlasImpact;
      Error: string;
    begin
      Impact := Default(TAtlasImpact);
      Error := '';
      try
        mUse.Enter;
        try
          Impact := mSession.Impact(mFileName, mLine, mCharacter, ADepth);
        finally
          mUse.Leave;
        end;
      except
        on E: Exception do
          Error := E.Message;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Results,
        procedure
        begin
          Show(mRequest, Impact, Error);
        end);
    end);
  FWorkers.Start(mWorker);
end;

class function TAtlasIdeImpact.Actions: TAtlasImpactActions;
begin
  Result.Depth :=
    procedure(ADepth: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.Results,
        procedure
        begin
          Recalculate(ADepth);
        end);
    end;
  Result.RunTests :=
    procedure(const AImpact: TAtlasImpact)
    var
      Impact: TAtlasImpact;
    begin
      Impact := AImpact;
      TAtlasGuard.Run(TAtlasFeature.Results,
        procedure
        begin
          RunTests(Impact);
        end);
    end;
end;

class procedure TAtlasIdeImpact.Show(ARequest: Integer; const AImpact: TAtlasImpact; const AError: string);
begin
  // Eine neuere Anfrage läuft schon oder das Package wird entladen.
  if ARequest <> FRequest then
  begin
    Exit;
  end;
  if AError <> '' then
  begin
    TAtlasIdeResultsWindow.ShowEntries(TAtlasResultsStrings.Fmt(TAtlasResultsTextId.ResultsFailed, [AError]), nil);
    TAtlasIdeResults.Say(TAtlasResultsStrings.Fmt(TAtlasResultsTextId.ResultsFailed, [AError]));
    Exit;
  end;
  if not AImpact.Found then
  begin
    TAtlasIdeResultsWindow.ShowEntries(TAtlasResultsStrings.Text(TAtlasResultsTextId.ImpactNothing), nil);
    TAtlasIdeResults.Say(TAtlasResultsStrings.Text(TAtlasResultsTextId.ImpactNothing));
    Exit;
  end;
  TAtlasIdeResultsWindow.ShowImpact(TAtlasResultsStrings.Fmt(TAtlasResultsTextId.ImpactTitle,
    [AImpact.Symbol.Name, AImpact.Depth, Length(AImpact.Places)]), AImpact, Actions);
end;

class procedure TAtlasIdeImpact.Install(const ARunTests: TAtlasImpactTestRun);
begin
  FRunTests := ARunTests;
end;

class procedure TAtlasIdeImpact.Uninstall;
begin
  // Spätere Antworten verwerfen; TAtlasMainThread.Stop räumt schon eingereihte weg. Beim Entladen auf die
  // Arbeiter warten: TAtlasShutdown bricht ihre Anfrage sofort ab. Wird nur der Befehl abgeschaltet (Sicherheits-
  // stufe), bleibt das Package geladen; ein laufender Arbeiter endet dann von selbst und wird später freigegeben.
  Inc(FRequest);
  FWorkers.Release(TAtlasShutdown.Signalled);
  FRunTests := nil;
  FFileName := '';
  FName := '';
end;

class function TAtlasIdeImpact.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.Impact;
end;

class procedure TAtlasIdeImpact.ShowAtCursor;
var
  mFileName, mName: string;
  mLine, mCharacter: Integer;
begin
  if not Enabled then
  begin
    TAtlasIdeResults.Say(TAtlasResultsStrings.Text(TAtlasResultsTextId.ImpactOff));
    Exit;
  end;
  if not TAtlasIdeResults.AtCursor(mFileName, mLine, mCharacter, mName) then
  begin
    Exit;
  end;
  FFileName := mFileName;
  FLine := mLine;
  FCharacter := mCharacter;
  FName := mName;
  Start(EnsureRange(TAtlasSettings.Current.ImpactDepth, TAtlasPluginSettings.cMinImpactDepth,
    TAtlasPluginSettings.cMaxImpactDepth));
end;

class procedure TAtlasIdeImpact.Recalculate(ADepth: Integer);
var
  mSession: TLspSession;
begin
  if not Enabled or (FFileName = '') then
  begin
    Exit;
  end;
  mSession := TAtlasIdeResults.Session;
  if mSession = nil then
  begin
    TAtlasIdeResults.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  // Seit der ersten Anfrage kann sich der Text geändert haben.
  TAtlasIdeResults.SyncOpenBuffers(mSession);
  Start(EnsureRange(ADepth, TAtlasPluginSettings.cMinImpactDepth, TAtlasPluginSettings.cMaxImpactDepth));
end;

class procedure TAtlasIdeImpact.RunTests(const AImpact: TAtlasImpact);
begin
  if (Length(AImpact.Tests) = 0) or not Assigned(FRunTests) then
  begin
    Exit;
  end;
  // Der Server meldet nur Tests aus dem Testprogramm des Projekts: Eine Datei genügt, um es zu finden.
  FRunTests(AImpact.Tests[0].FileName, AImpact.RunNames);
end;

end.

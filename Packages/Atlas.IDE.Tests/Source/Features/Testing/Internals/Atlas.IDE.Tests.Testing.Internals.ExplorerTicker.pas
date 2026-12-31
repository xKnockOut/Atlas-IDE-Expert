/// <summary>Zeitgeber des Fensters „Atlas-Tests“: folgt dem Läufer und liest das Fenster bei Bedarf neu.</summary>
/// <remarks>
/// Zeitgeber des Fensters „Atlas-Tests“ (#1776): folgt dem Läufer (Lauf beginnt
/// bzw. endet, neuer Bericht), solange das Fenster zu sehen ist, und liest das
/// Fenster beim nächsten Takt neu, wenn es dazu aufgefordert wurde (Lauf
/// gemeldet, Unit gespeichert). Ohne Fenster hält er an. Er lebt nur so lange
/// wie dieses Objekt; danach erreicht kein Takt mehr den Besitzer. Takt und
/// Fenster kommen über TAtlasTestsHost (IAtlasTestsIde.NewTicker,
/// IAtlasTestsExplorerWindow). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ExplorerTicker;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  TAtlasIdeTestExplorerTicker = class
  private const
    cTickMs = 500;
  private
    FTimer: IAtlasTestsTicker;
    FTests: TAtlasIdeTests;
    FDirty: Boolean;
    FBusy: Boolean;
    FVersion: Integer;
    FOnReload: TProc;
    FOnBusy: TProc<Boolean>;
    /// <summary>Takt: ohne Fenster nichts; sonst bei neuem Stand des Läufers bzw. Aufforderung das Fenster neu
    /// lesen.</summary>
    procedure Tick;
  public
    /// <summary>ATests gehört dem Aufrufer und lebt länger. AOnReload liest das Fenster neu, AOnBusy zeigt einen
    /// neuen Stand des Läufers (läuft bzw. neuer Bericht).</summary>
    constructor Create(ATests: TAtlasIdeTests; const AOnReload: TProc; const AOnBusy: TProc<Boolean>);
    destructor Destroy; override;
    /// <summary>Beim nächsten Takt neu lesen.</summary>
    procedure MarkDirty;
    /// <summary>Das Fenster wurde gerade neu gelesen: nicht mehr veraltet, Stand des Läufers gesehen. Liefert, ob
    /// der Läufer gerade läuft.</summary>
    function Synced: Boolean;
    /// <summary>Zeitgeber starten.</summary>
    procedure Start;
    /// <summary>Zeitgeber anhalten.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tests.Testing.Internals.Host;

{ TAtlasIdeTestExplorerTicker }

constructor TAtlasIdeTestExplorerTicker.Create(ATests: TAtlasIdeTests; const AOnReload: TProc;
  const AOnBusy: TProc<Boolean>);
begin
  inherited Create;
  FTests := ATests;
  FOnReload := AOnReload;
  FOnBusy := AOnBusy;
  FDirty := True;
  FTimer := TAtlasTestsHost.Ide.NewTicker(cTickMs, Tick);
end;

destructor TAtlasIdeTestExplorerTicker.Destroy;
begin
  if FTimer <> nil then
  begin
    FTimer.Stop;
    FTimer := nil;
  end;
  FOnReload := nil;
  FOnBusy := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTestExplorerTicker.Tick;
begin
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      if TAtlasTestsHost.ExplorerWindow.View = nil then
      begin
        FTimer.Stop;
        Exit;
      end;
      if not TAtlasTestsHost.ExplorerWindow.Visible then
      begin
        Exit;
      end;
      if FDirty then
      begin
        FOnReload();
      end
      else if (FBusy <> FTests.Busy) or (FVersion <> FTests.Version) then
      begin
        FBusy := FTests.Busy;
        FVersion := FTests.Version;
        FOnBusy(FBusy);
      end;
    end);
end;

procedure TAtlasIdeTestExplorerTicker.MarkDirty;
begin
  FDirty := True;
end;

function TAtlasIdeTestExplorerTicker.Synced: Boolean;
begin
  FDirty := False;
  FBusy := FTests.Busy;
  FVersion := FTests.Version;
  Result := FBusy;
end;

procedure TAtlasIdeTestExplorerTicker.Start;
begin
  FTimer.Start;
end;

procedure TAtlasIdeTestExplorerTicker.Stop;
begin
  FTimer.Stop;
end;

end.

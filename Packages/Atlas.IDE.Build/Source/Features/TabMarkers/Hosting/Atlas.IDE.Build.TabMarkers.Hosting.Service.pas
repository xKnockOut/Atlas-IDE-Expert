/// <summary>Marken an den Editor-Reitern in der IDE: Zeitgeber, der Haken einhängt, mit dem Stand versorgt und
/// abräumt.</summary>
/// <remarks>
/// Marken an den Editor-Reitern (#563) in der IDE: Ein Zeitgeber (alle 400 ms) sieht nach, ob das oberste Editorfenster
/// ein Reiter-Steuerelement hat, das noch keinen Haken trägt. Er prüft es einmal (TAtlasTabStrip.Probe) und hängt den
/// Haken (TAtlasTabMarkerHook) ein; erkennt er die Bauart nicht, schreibt er das einmal ins Protokoll und lässt die
/// Reiter in Ruhe. Je Takt meldet er den Haken den Stand der Befunde und die Einstellung; die Haken zählen und zeichnen
/// nur bei Änderung neu. Haken, deren Steuerelement die IDE freigegeben hat, räumt er ab.
/// Aus (build.tabMarkers = off) oder beim Freigeben hängt der Dienst alle Haken aus und die IDE zeichnet ihre Reiter
/// wieder wie vorher. Die Dienste (Steuerelement, Zahlen, Stand, Einstellung, Protokoll) reicht die Shell als
/// TAtlasTabMarkerServices herein und gibt den Dienst beim Abmelden frei (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.TabMarkers.Hosting.Service;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  Atlas.IDE.Build.TabMarkers.Contract,
  Atlas.IDE.Build.TabMarkers.Hosting.Hook;

type
  TAtlasIdeTabMarkers = class
  public const
    cTickMs = 400;
  private
    FServices: TAtlasTabMarkerServices;
    FTimer: TTimer;
    FHooks: TObjectList<TAtlasTabMarkerHook>;
    /// <summary>Hat Probe die Bauart des Steuerelements abgelehnt (und ins Protokoll geschrieben)?</summary>
    FUnsupported: Boolean;
    /// <summary>Takt: folgt dem obersten Editorfenster geschützt, solange das Feature nicht abgeschaltet ist.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Ein Takt: abräumen, Haken anlegen, Stand melden (im Hauptthread).</summary>
    procedure Follow;
    /// <summary>Haken für das Reiter-Steuerelement ACandidate anlegen, wo es noch keinen gibt.</summary>
    procedure Attach(ACandidate: TComponent);
    /// <summary>Haken am Steuerelement AControl; nil ohne.</summary>
    function HookOf(AControl: TComponent): TAtlasTabMarkerHook;
    /// <summary>Freigegebene und aufgegebene Haken entfernen.</summary>
    procedure Reap;
    /// <summary>Hängt alle Haken aus.</summary>
    procedure DetachAll;
  public
    /// <summary>Merkt die Dienste AServices und startet den Zeitgeber.</summary>
    constructor Create(const AServices: TAtlasTabMarkerServices);
    /// <summary>Hält den Zeitgeber an und hängt alle Haken aus.</summary>
    destructor Destroy; override;
    /// <summary>Ein Takt, ohne auf den Zeitgeber zu warten (Tests, Einstellung).</summary>
    procedure Poll;
    /// <summary>Einstellung geändert: einer abgelehnten Bauart eine neue Chance geben und sofort nachsehen.</summary>
    procedure SettingsChanged;
    /// <summary>Zahl der Haken (Tests, Diagnose).</summary>
    function HookCount: Integer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Build.TabMarkers.Contract.Marks,
  Atlas.IDE.Build.TabMarkers.Hosting.Strip;

{ TAtlasIdeTabMarkers }

constructor TAtlasIdeTabMarkers.Create(const AServices: TAtlasTabMarkerServices);
begin
  inherited Create;
  FServices := AServices;
  FHooks := TObjectList<TAtlasTabMarkerHook>.Create(True);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeTabMarkers.Destroy;
begin
  FreeAndNil(FTimer);
  DetachAll;
  FreeAndNil(FHooks);
  FServices := Default(TAtlasTabMarkerServices);
  inherited Destroy;
end;

procedure TAtlasIdeTabMarkers.Poll;
begin
  Tick(nil);
end;

procedure TAtlasIdeTabMarkers.SettingsChanged;
begin
  FUnsupported := False;
  Tick(nil);
end;

function TAtlasIdeTabMarkers.HookCount: Integer;
begin
  Result := FHooks.Count;
end;

function TAtlasIdeTabMarkers.HookOf(AControl: TComponent): TAtlasTabMarkerHook;
var
  mHook: TAtlasTabMarkerHook;
begin
  Result := nil;
  for mHook in FHooks do
  begin
    if mHook.Strip.Control = AControl then
    begin
      Result := mHook;
      Exit;
    end;
  end;
end;

procedure TAtlasIdeTabMarkers.Reap;
var
  mIndex: Integer;
begin
  for mIndex := FHooks.Count - 1 downto 0 do
  begin
    if FHooks[mIndex].Gone or FHooks[mIndex].Failed then
    begin
      // Ein aufgegebener Haken käme sonst mit dem nächsten Takt wieder und ginge wieder.
      FUnsupported := FUnsupported or FHooks[mIndex].Failed;
      FHooks.Delete(mIndex);
    end;
  end;
end;

procedure TAtlasIdeTabMarkers.DetachAll;
begin
  if FHooks <> nil then
  begin
    // Freigeben hängt aus (Destroy → Detach) und lässt die IDE ihre Reiter wieder wie vorher zeichnen.
    FHooks.Clear;
  end;
end;

procedure TAtlasIdeTabMarkers.Attach(ACandidate: TComponent);
var
  mStrip: TAtlasTabStrip;
  mHook: TAtlasTabMarkerHook;
  mReason: string;
begin
  mStrip := TAtlasTabStrip.Probe(ACandidate, mReason);
  if mStrip = nil then
  begin
    FUnsupported := True;
    if Assigned(FServices.Log) then
    begin
      FServices.Log(Format('tab markers: tab control %s not supported (%s)', [ACandidate.ClassName, mReason]));
    end;
    Exit;
  end;
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, FServices);
  FHooks.Add(mHook);
  mHook.Attach;
end;

procedure TAtlasIdeTabMarkers.Tick(Sender: TObject);
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Build) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      Follow;
    end);
end;

procedure TAtlasIdeTabMarkers.Follow;
var
  mMode: TAtlasTabMarkMode;
  mControl: TComponent;
  mVersion: Integer;
  mHook: TAtlasTabMarkerHook;
begin
  Reap;
  mMode := FServices.Mode();
  if mMode = TAtlasTabMarkMode.Off then
  begin
    // Ausgeschaltet: die IDE zeichnet ihre Reiter wieder allein.
    DetachAll;
    Exit;
  end;
  mControl := FServices.TabControl();
  if (mControl <> nil) and not FUnsupported and (HookOf(mControl) = nil) then
  begin
    Attach(mControl);
  end;
  mVersion := FServices.Version();
  for mHook in FHooks do
  begin
    mHook.Sync(mVersion, mMode);
  end;
end;

end.

/// <summary>Verbindet die Störungen des Selbsttests mit den Einhängepunkten und räumt danach auf.</summary>
/// <remarks>
/// Störfälle im Selbsttest (#4013): Solange in der Registry jemand IAtlasFaultInjection anmeldet, fragen die
/// Einhängepunkte (TAtlasFaultPoints) diesen Vorrat. Geht der Vertrag, etwa am Ende eines Szenarios oder mit dem
/// Modul, stellt Base den Stand von vorher her: Seitdem abgeschaltete Funktionen und Datenquellen laufen wieder,
/// ausgelöste Fehler unter der Grenze der Sicherung zählen nicht mehr, und die Bremse der Hänger-Sicherung ist für
/// jede aufgehaltene Funktion gelöst. Was vorher schon aus war, bleibt aus. So hinterlässt auch ein abgebrochener Lauf
/// nichts. Ohne den Vertrag ist keine Quelle gesetzt. An- und Abmelden nur im Hauptthread; gefragt wird aus
/// jedem.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.FaultFeed;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.FaultInjection,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Folgt der Registry von Base, bis Revoke.</summary>
  TAtlasFaultFeed = class(TAtlasRegistration)
  private
    FRegistry: IAtlasModuleRegistry;
    FRelease: TProc<TAtlasFeature>;
    FSubscription: IAtlasRegistration;
    /// <summary>Vorrat, den die Einhängepunkte gerade fragen; nil ohne.</summary>
    FInjection: IAtlasFaultInjection;
    /// <summary>Was beim Anmelden des Vorrats schon abgeschaltet war.</summary>
    FFeaturesBefore: TAtlasFeatures;
    FProvidersBefore: TArray<string>;
    /// <summary>Funktionen, die eine Störung aufgehalten hat, Funktionen und Datenquellen, in denen eine geworfen hat;
    /// geschrieben unter der Sperre der Einhängepunkte.</summary>
    FStalled: TAtlasFeatures;
    FThrown: TAtlasFeatures;
    FProvidersThrown: TArray<string>;
    /// <summary>Sucht den Vorrat neu und wechselt, wenn er kam oder ging.</summary>
    procedure Refresh;
    /// <summary>Merkt den Stand und lässt die Einhängepunkte AInjection fragen.</summary>
    procedure Open(const AInjection: IAtlasFaultInjection);
    /// <summary>Löst die Einhängepunkte und stellt den gemerkten Stand her; ohne Vorrat nichts.</summary>
    procedure CloseCurrent;
    /// <summary>Schaltet ein, was seit dem Anmelden des Vorrats abgeschaltet wurde, und vergisst die ausgelösten
    /// Fehler, die dafür noch nicht reichten.</summary>
    procedure ResetFuses;
    /// <summary>Gibt die Anfrage an AInjection weiter und merkt, wen eine Störung traf.</summary>
    function Take(const AInjection: IAtlasFaultInjection; AKind: TAtlasFaultKind; const AName: string;
      out AFault: TAtlasFault): Boolean;
    /// <summary>War die Datenquelle AName schon vorher abgeschaltet?</summary>
    function WasOff(const AName: string): Boolean;
  protected
    /// <inheritdoc/>
    procedure DoRevoke; override;
  public
    /// <summary>ARelease nimmt Zählung und Bremse der Hänger-Sicherung für eine Funktion zurück; nil = ohne.
    /// </summary>
    constructor Create(const ARegistry: IAtlasModuleRegistry; const ARelease: TProc<TAtlasFeature>);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Watch;

{ TAtlasFaultFeed }

constructor TAtlasFaultFeed.Create(const ARegistry: IAtlasModuleRegistry; const ARelease: TProc<TAtlasFeature>);
begin
  inherited Create;
  FRegistry := ARegistry;
  FRelease := ARelease;
  FSubscription := TAtlasRegistryWatch.Subscribe(ARegistry,
    procedure(const AChange: TAtlasRegistryChange)
    begin
      if TAtlasRegistryWatch.Touches(AChange, IAtlasFaultInjection) then
      begin
        Refresh;
      end;
    end);
  Refresh;
end;

procedure TAtlasFaultFeed.DoRevoke;
begin
  if FSubscription <> nil then
  begin
    FSubscription.Revoke;
  end;
  FSubscription := nil;
  CloseCurrent;
  FRelease := nil;
  FRegistry := nil;
end;

procedure TAtlasFaultFeed.Refresh;
var
  mFound: TArray<IInterface>;
  mInjection: IAtlasFaultInjection;
begin
  mInjection := nil;
  if FRegistry <> nil then
  begin
    mFound := FRegistry.FindAll(IAtlasFaultInjection);
    if mFound <> nil then
    begin
      Supports(mFound[0], IAtlasFaultInjection, mInjection);
    end;
  end;
  if mInjection = FInjection then
  begin
    Exit;
  end;
  CloseCurrent;
  if mInjection <> nil then
  begin
    Open(mInjection);
  end;
end;

procedure TAtlasFaultFeed.Open(const AInjection: IAtlasFaultInjection);
begin
  FInjection := AInjection;
  FFeaturesBefore := TAtlasGuard.DisabledSet;
  FProvidersBefore := TAtlasGuard.DisabledProviders;
  FStalled := [];
  FThrown := [];
  FProvidersThrown := nil;
  TAtlasFaultPoints.Use(
    function(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean
    begin
      Result := Take(FInjection, AKind, AName, AFault);
    end);
end;

procedure TAtlasFaultFeed.ResetFuses;
var
  mFeature: TAtlasFeature;
  mProvider: string;
begin
  for mFeature in TAtlasGuard.DisabledSet - FFeaturesBefore do
  begin
    TAtlasGuard.Enable(mFeature);
  end;
  for mProvider in TAtlasGuard.DisabledProviders do
  begin
    if not WasOff(mProvider) then
    begin
      TAtlasGuard.EnableProvider(mProvider);
    end;
  end;
  if TAtlasGuard.Fuse = nil then
  begin
    Exit;
  end;
  for mFeature in FThrown - FFeaturesBefore do
  begin
    TAtlasGuard.Fuse.Reset(mFeature);
  end;
  for mProvider in FProvidersThrown do
  begin
    if not WasOff(mProvider) then
    begin
      TAtlasGuard.Fuse.ResetProvider(mProvider);
    end;
  end;
end;

procedure TAtlasFaultFeed.CloseCurrent;
var
  mFeature: TAtlasFeature;
begin
  if FInjection = nil then
  begin
    Exit;
  end;
  // Zuerst die Einhängepunkte: Danach fragt kein Thread mehr nach dem Vorrat.
  TAtlasFaultPoints.Use(nil);
  FInjection := nil;
  ResetFuses;
  if Assigned(FRelease) then
  begin
    for mFeature in FStalled do
    begin
      FRelease(mFeature);
    end;
  end;
  FStalled := [];
  FThrown := [];
  FProvidersThrown := nil;
  FProvidersBefore := nil;
end;

function TAtlasFaultFeed.Take(const AInjection: IAtlasFaultInjection; AKind: TAtlasFaultKind; const AName: string;
  out AFault: TAtlasFault): Boolean;
var
  mFeature: TAtlasFeature;
begin
  Result := (AInjection <> nil) and AInjection.Take(AKind, AName, AFault);
  if not Result then
  begin
    Exit;
  end;
  case AKind of
    TAtlasFaultKind.TimerStall:
      if TAtlasFaultPoints.FindFeature(AName, mFeature) then
      begin
        Include(FStalled, mFeature);
      end;
    TAtlasFaultKind.TimerThrow:
      if TAtlasFaultPoints.FindFeature(AName, mFeature) then
      begin
        Include(FThrown, mFeature);
      end;
    TAtlasFaultKind.ProviderThrow:
      FProvidersThrown := FProvidersThrown + TArray<string>.Create(AName);
    TAtlasFaultKind.ServerKill, TAtlasFaultKind.ServerStall: ; // Den Server betrifft keine Sicherung.
  end;
end;

function TAtlasFaultFeed.WasOff(const AName: string): Boolean;
var
  mBefore: string;
begin
  Result := False;
  for mBefore in FProvidersBefore do
  begin
    if SameText(mBefore, AName) then
    begin
      Exit(True);
    end;
  end;
end;

end.

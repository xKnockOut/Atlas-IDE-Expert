/// <summary>Bremse für Funktionen mit einem Zeitgeber: verlängert den Takt je Stufe auf das Doppelte.</summary>
/// <remarks>
/// Gemeinsame Umsetzung von IAtlasThrottle (#4009) für Base und die Module: Stufe 1 verdoppelt den Takt, Stufe 2
/// vervierfacht ihn (aus 200 ms werden 800 ms). Die Shell eines Moduls erzeugt sie, stellt sie über ihren Scope bereit
/// und reicht sie an die Funktion weiter. Ohne VCL und Windows.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.Throttle;

interface

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Throttle;

type
  /// <summary>Takt einer Funktion mit zwei Bremsstufen.</summary>
  TAtlasTickThrottle = class(TInterfacedObject, IAtlasThrottle)
  public const
    /// <summary>Höchste Stufe; jede Stufe verdoppelt den Takt.</summary>
    cMaxLevel = 2;
  private
    FFeature: TAtlasFeature;
    FNormalMs: Integer;
    FLevel: Integer;
  public
    /// <summary>Bremse für AFeature mit dem normalen Takt ANormalMs.</summary>
    constructor Create(AFeature: TAtlasFeature; ANormalMs: Integer);
    /// <inheritdoc/>
    function Feature: TAtlasFeature;
    /// <inheritdoc/>
    function NormalMs: Integer;
    /// <inheritdoc/>
    function TickMs: Integer;
    /// <inheritdoc/>
    function Stretched(AMs: Integer): Integer;
    /// <inheritdoc/>
    procedure Slow(ALevel: Integer);
    /// <inheritdoc/>
    procedure Normal;
    /// <summary>Neue Bremse für AFeature mit dem normalen Takt ANormalMs, über AScope angemeldet; für die Shell eines
    /// Moduls.</summary>
    class function ProvideIn(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      ANormalMs: Integer): IAtlasThrottle; static;
    /// <summary>Bremse, die ARegistry für AFeature bereitstellt; nil ohne (auch ohne Registry).</summary>
    class function Find(const ARegistry: IAtlasModuleRegistry; AFeature: TAtlasFeature): IAtlasThrottle; static;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

{ TAtlasTickThrottle }

constructor TAtlasTickThrottle.Create(AFeature: TAtlasFeature; ANormalMs: Integer);
begin
  inherited Create;
  FFeature := AFeature;
  FNormalMs := ANormalMs;
end;

function TAtlasTickThrottle.Feature: TAtlasFeature;
begin
  Result := FFeature;
end;

function TAtlasTickThrottle.NormalMs: Integer;
begin
  Result := FNormalMs;
end;

function TAtlasTickThrottle.TickMs: Integer;
begin
  Result := Stretched(FNormalMs);
end;

function TAtlasTickThrottle.Stretched(AMs: Integer): Integer;
begin
  Result := AMs shl FLevel;
end;

procedure TAtlasTickThrottle.Slow(ALevel: Integer);
begin
  FLevel := EnsureRange(ALevel, 0, cMaxLevel);
end;

procedure TAtlasTickThrottle.Normal;
begin
  FLevel := 0;
end;

class function TAtlasTickThrottle.ProvideIn(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  ANormalMs: Integer): IAtlasThrottle;
begin
  Result := TAtlasTickThrottle.Create(AFeature, ANormalMs);
  AScope.Provide(IAtlasThrottle, Result);
end;

class function TAtlasTickThrottle.Find(const ARegistry: IAtlasModuleRegistry;
  AFeature: TAtlasFeature): IAtlasThrottle;
var
  mItem: IInterface;
  mThrottle: IAtlasThrottle;
begin
  Result := nil;
  if ARegistry = nil then
  begin
    Exit;
  end;
  for mItem in ARegistry.FindAll(IAtlasThrottle) do
  begin
    if Supports(mItem, IAtlasThrottle, mThrottle) and (mThrottle.Feature = AFeature) then
    begin
      Exit(mThrottle);
    end;
  end;
end;

end.

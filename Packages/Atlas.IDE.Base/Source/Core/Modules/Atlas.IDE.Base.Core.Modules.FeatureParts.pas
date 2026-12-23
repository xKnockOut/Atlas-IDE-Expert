/// <summary>Teile der Feature-Tabelle als IAtlasFeaturePart, gebaut aus Methodenreferenzen.</summary>
/// <remarks>
/// Teile der Feature-Tabelle als IAtlasFeaturePart (#1455): Ein Modul baut
/// seine Teile aus Methodenreferenzen und stellt sie über seinen Scope bereit;
/// Base (TAtlasModuleHosting) trägt sie in die Tabelle ein.
/// Die Tabelle startet nach einer Änderung der Einstellungen, was gewünscht ist, hält aber nur Teile ausgeschalteter
/// Module an. Hängt ein Teil an einer eigenen Einstellung und wertet sie nicht selbst aus, ruft sein Modul dafür
/// StopUnwanted.</remarks>
unit Atlas.IDE.Base.Core.Modules.FeatureParts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasFeaturePart = class(TInterfacedObject, IAtlasFeaturePart)
  private
    FName: string;
    FWanted: TAtlasFeatureWanted;
    FIsActive: TFunc<Boolean>;
    FStart: TProc;
    FStop: TProc;
    /// <summary>Bedingung: gewünscht bis zur Stufe AMinLevel des abgesicherten Starts.</summary>
    class function AtLevelWanted(AMinLevel: TAtlasSafeLevel): TAtlasFeatureWanted; static;
  public
    /// <summary>Teil AName mit Bedingung AWanted, Abfrage AIsActive sowie Start und Stop.</summary>
    constructor Create(const AName: string; const AWanted: TAtlasFeatureWanted; const AIsActive: TFunc<Boolean>;
      const AStart, AStop: TProc);
    /// <summary>Teil, das ab Stufe AMinLevel läuft: Normal = nur normal, Safe = nicht minimal, Minimal = immer.
    /// Eigener Name statt Überladung (Delphi wählt zwischen Überladungen mit anonymen Methoden nicht, E2250).
    /// </summary>
    class function AtLevel(const AName: string; AMinLevel: TAtlasSafeLevel; const AIsActive: TFunc<Boolean>;
      const AStart, AStop: TProc): IAtlasFeaturePart; static;
    /// <summary>Teil nach AWanted.</summary>
    class function When(const AName: string; const AWanted: TAtlasFeatureWanted; const AIsActive: TFunc<Boolean>;
      const AStart, AStop: TProc): IAtlasFeaturePart; static;
    /// <summary>Hält in AParts rückwärts an, was läuft und in der Stufe ALevel nicht mehr gewünscht ist.</summary>
    class procedure StopUnwanted(const AParts: TArray<IAtlasFeaturePart>; ALevel: TAtlasSafeLevel); static;
    /// <inheritdoc/>
    function Name: string;
    /// <inheritdoc/>
    function Wanted(ALevel: TAtlasSafeLevel): Boolean;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
  end;

implementation

{ TAtlasFeaturePart }

constructor TAtlasFeaturePart.Create(const AName: string; const AWanted: TAtlasFeatureWanted;
  const AIsActive: TFunc<Boolean>; const AStart, AStop: TProc);
begin
  inherited Create;
  FName := AName;
  FWanted := AWanted;
  FIsActive := AIsActive;
  FStart := AStart;
  FStop := AStop;
end;

class function TAtlasFeaturePart.AtLevelWanted(AMinLevel: TAtlasSafeLevel): TAtlasFeatureWanted;
begin
  Result :=
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := Ord(ALevel) <= Ord(AMinLevel);
    end;
end;

class function TAtlasFeaturePart.AtLevel(const AName: string; AMinLevel: TAtlasSafeLevel;
  const AIsActive: TFunc<Boolean>; const AStart, AStop: TProc): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.Create(AName, AtLevelWanted(AMinLevel), AIsActive, AStart, AStop);
end;

class function TAtlasFeaturePart.When(const AName: string; const AWanted: TAtlasFeatureWanted;
  const AIsActive: TFunc<Boolean>; const AStart, AStop: TProc): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.Create(AName, AWanted, AIsActive, AStart, AStop);
end;

class procedure TAtlasFeaturePart.StopUnwanted(const AParts: TArray<IAtlasFeaturePart>; ALevel: TAtlasSafeLevel);
var
  mIndex: Integer;
begin
  for mIndex := High(AParts) downto 0 do
  begin
    if AParts[mIndex].IsActive and not AParts[mIndex].Wanted(ALevel) then
    begin
      AParts[mIndex].Stop;
    end;
  end;
end;

function TAtlasFeaturePart.Name: string;
begin
  Result := FName;
end;

function TAtlasFeaturePart.Wanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := Assigned(FWanted) and FWanted(ALevel);
end;

function TAtlasFeaturePart.IsActive: Boolean;
begin
  Result := Assigned(FIsActive) and FIsActive();
end;

procedure TAtlasFeaturePart.Start;
begin
  if Assigned(FStart) then
  begin
    FStart();
  end;
end;

procedure TAtlasFeaturePart.Stop;
begin
  if Assigned(FStop) then
  begin
    FStop();
  end;
end;

end.

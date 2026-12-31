/// <summary>Angemeldete Anbieter von Schattentext-Vorschlägen nach Enter; Abmelden wartet, bis Base sie nicht mehr
/// erreicht.</summary>
/// <remarks>
/// Angemeldete Anbieter von Schattentext-Vorschlägen nach Enter (#1890), Vertrag
/// in Atlas.IDE.Base.Foundation.GhostSuggestions: Ein Modul meldet seinen Anbieter mit
/// Provide über seinen Scope an und löst die Anmeldung beim Stoppen. Das ist das Ende des Anbieters
/// (Regel 3, #1922): Base verwirft seinen sichtbaren Vorschlag und wartet, bis
/// keine seiner Arbeiten mehr läuft; danach hält Base keinen Verweis mehr auf ihn
/// oder seine Arbeit. Alles im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.GhostSuggestions;

interface

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  /// <summary>Angemeldete Anbieter in der Reihenfolge der Anmeldung.</summary>
  TAtlasGhostProviders = class
  private class var
    FProviders: TArray<IAtlasGhostProvider>;
    FRemoving: TAtlasGhostRemoving;
  public
    /// <summary>Vergisst alle Anbieter beim Entladen.</summary>
    class destructor Destroy;
    /// <summary>Meldet AProvider an; die Anmeldung gehört AScope, Lösen meldet ihn mit Remove ab.</summary>
    class function Provide(const AScope: IAtlasModuleScope;
      const AProvider: IAtlasGhostProvider): IAtlasRegistration; static;
    /// <summary>Meldet AProvider an; ein schon angemeldeter Anbieter bleibt an seiner Stelle.</summary>
    class procedure Add(const AProvider: IAtlasGhostProvider); static;
    /// <summary>Meldet AProvider ab; kehrt erst zurück, wenn Base ihn nicht mehr erreicht (siehe oben).</summary>
    class procedure Remove(const AProvider: IAtlasGhostProvider); static;
    /// <summary>Gehört AProvider (Zeiger des Interfaces) noch zu den angemeldeten? nil, wenn nicht.</summary>
    class function Find(AProvider: Pointer): IAtlasGhostProvider; static;
    /// <summary>Aufräumen der Anzeige beim Abmelden (nur Base); nil löst es.</summary>
    class procedure Watch(const ARemoving: TAtlasGhostRemoving); static;
    /// <summary>Kopie der angemeldeten Anbieter.</summary>
    class function List: TArray<IAtlasGhostProvider>; static;
    /// <summary>Mindestens ein eingeschalteter Anbieter?</summary>
    class function AnyEnabled: Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Hook;

{ TAtlasGhostProviders }

class destructor TAtlasGhostProviders.Destroy;
begin
  FProviders := nil;
  FRemoving := nil;
end;

class function TAtlasGhostProviders.Provide(const AScope: IAtlasModuleScope;
  const AProvider: IAtlasGhostProvider): IAtlasRegistration;
var
  mProvider: IAtlasGhostProvider;
begin
  mProvider := AProvider;
  Add(mProvider);
  Result := TAtlasModuleHook.Own(AScope,
    procedure
    begin
      Remove(mProvider);
    end);
end;

class procedure TAtlasGhostProviders.Add(const AProvider: IAtlasGhostProvider);
begin
  // Schon angemeldet: bleibt an seiner Stelle.
  if (AProvider <> nil) and (Find(Pointer(AProvider)) = nil) then
  begin
    FProviders := FProviders + [AProvider];
  end;
end;

class procedure TAtlasGhostProviders.Remove(const AProvider: IAtlasGhostProvider);
var
  mIndex: Integer;
begin
  for mIndex := High(FProviders) downto 0 do
  begin
    if FProviders[mIndex] = AProvider then
    begin
      Delete(FProviders, mIndex, 1);
      if Assigned(FRemoving) then
      begin
        FRemoving(AProvider);
      end;
    end;
  end;
end;

class function TAtlasGhostProviders.Find(AProvider: Pointer): IAtlasGhostProvider;
var
  mProvider: IAtlasGhostProvider;
begin
  Result := nil;
  for mProvider in FProviders do
  begin
    if Pointer(mProvider) = AProvider then
    begin
      Exit(mProvider);
    end;
  end;
end;

class procedure TAtlasGhostProviders.Watch(const ARemoving: TAtlasGhostRemoving);
begin
  FRemoving := ARemoving;
end;

class function TAtlasGhostProviders.List: TArray<IAtlasGhostProvider>;
begin
  Result := Copy(FProviders);
end;

class function TAtlasGhostProviders.AnyEnabled: Boolean;
var
  mProvider: IAtlasGhostProvider;
begin
  for mProvider in FProviders do
  begin
    if mProvider.Enabled then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.

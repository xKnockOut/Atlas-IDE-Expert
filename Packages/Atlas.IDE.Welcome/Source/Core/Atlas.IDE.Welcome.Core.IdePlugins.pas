/// <summary>Plugins von Atlas auf der Willkommensseite der IDE: Kennungen und Abgleich.</summary>
/// <remarks>
/// Welche Bereiche die Shell auf der Willkommensseite der IDE anmeldet (#753) und was sie nach einer Meldung abgleicht
/// (#1967), ohne VCL und Open Tools API. Nur der Host kennt die Plugins der IDE; das Feature Page kennt nur seine
/// Bereiche.</remarks>
unit Atlas.IDE.Welcome.Core.IdePlugins;

interface

type
  /// <summary>Welche Plugins auf der Willkommensseite der IDE stehen und was nach einer Meldung neu zu zeichnen
  /// ist (Kennungen ohne Groß-/Kleinschreibung).</summary>
  TAtlasWelcomePlugins = class
  public
    /// <summary>"atlas.state" → "Atlas.Welcome.state".</summary>
    class function PluginId(const ASectionId: string): string; static;
    /// <summary>Umkehrung von PluginId; '' für fremde Plugins.</summary>
    class function SectionOf(const APluginId: string): string; static;
    /// <summary>Gewünschte Plugins: ohne AIdePage keins, im Atlas-Layout nur die Tafel, sonst der Kopf (AHeader)
    /// und je sichtbarem Bereich mit Ansicht (ASections, in ihrer Reihenfolge) eins.</summary>
    class function Wanted(AIdePage, AAtlasLayout, AHeader: Boolean; const ASections: TArray<string>):
      TArray<string>; static;
    /// <summary>Steht AValue in AList (Groß/klein egal)?</summary>
    class function Contains(const AList: TArray<string>; const AValue: string): Boolean; static;
    /// <summary>Angemeldete Plugins aus ARegistered, die nicht mehr in AWanted stehen.</summary>
    class function Stale(const ARegistered, AWanted: TArray<string>): TArray<string>; static;
    /// <summary>AIds der gesammelten Meldungen enthält '' (Bereiche kamen, gingen oder wurden geschaltet): alles
    /// abgleichen statt einzelne Bereiche neu zu zeichnen.</summary>
    class function NeedsSync(const AIds: TArray<string>): Boolean; static;
    /// <summary>Muss das Plugin APluginId für den Titel ANew neu angemeldet werden, weil es unter AOld steht? Nur bei
    /// eigenen Kacheln (#3807): Ihre Titel ändert der Benutzer, die der anderen Bereiche nur die Sprache.</summary>
    class function NeedsNewTitle(const APluginId, AOld, ANew: string): Boolean; static;
    /// <summary>AId zu AIds hinzufügen, wenn sie dort noch fehlt; False, wenn sie schon da war.</summary>
    class function Mark(var AIds: TArray<string>; const AId: string): Boolean; static;
    /// <summary>Was ein Abgleich bei der IDE geändert hat, für atlas.log: 'removed 1 (a), added 2 (b, c)'; '' ohne
    /// Änderung (#4720).</summary>
    class function ChangeText(const ARemoved, AAdded: TArray<string>): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Welcome.Foundation.Ids;

const
  /// <summary>Präfix der Kennungen der Atlas-Bereiche.</summary>
  cSectionPrefix = 'atlas.';

{ TAtlasWelcomePlugins }

class function TAtlasWelcomePlugins.PluginId(const ASectionId: string): string;
begin
  Result := ASectionId;
  if SameText(Copy(Result, 1, Length(cSectionPrefix)), cSectionPrefix) then
  begin
    Delete(Result, 1, Length(cSectionPrefix));
  end;
  Result := TAtlasWelcomeIds.cPluginPrefix + Result;
end;

class function TAtlasWelcomePlugins.SectionOf(const APluginId: string): string;
begin
  Result := '';
  if SameText(Copy(APluginId, 1, Length(TAtlasWelcomeIds.cPluginPrefix)), TAtlasWelcomeIds.cPluginPrefix) and
    (Length(APluginId) > Length(TAtlasWelcomeIds.cPluginPrefix)) then
  begin
    // Kennungen der Bereiche sind klein geschrieben.
    Result := cSectionPrefix + LowerCase(Copy(APluginId, Length(TAtlasWelcomeIds.cPluginPrefix) + 1, MaxInt));
  end;
end;

class function TAtlasWelcomePlugins.Wanted(AIdePage, AAtlasLayout, AHeader: Boolean;
  const ASections: TArray<string>): TArray<string>;
var
  mId: string;
begin
  Result := nil;
  if not AIdePage then
  begin
    Exit;
  end;
  if AAtlasLayout then
  begin
    Result := [PluginId(TAtlasWelcomeIds.cBoard)];
    Exit;
  end;
  if AHeader then
  begin
    Result := [PluginId(TAtlasWelcomeIds.cHeader)];
  end;
  for mId in ASections do
  begin
    Result := Result + [PluginId(mId)];
  end;
end;

class function TAtlasWelcomePlugins.Contains(const AList: TArray<string>; const AValue: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or SameText(mItem, AValue);
  end;
end;

class function TAtlasWelcomePlugins.Stale(const ARegistered, AWanted: TArray<string>): TArray<string>;
var
  mPlugin: string;
begin
  Result := nil;
  for mPlugin in ARegistered do
  begin
    if not Contains(AWanted, mPlugin) then
    begin
      Result := Result + [mPlugin];
    end;
  end;
end;

class function TAtlasWelcomePlugins.NeedsSync(const AIds: TArray<string>): Boolean;
begin
  Result := Contains(AIds, '');
end;

class function TAtlasWelcomePlugins.NeedsNewTitle(const APluginId, AOld, ANew: string): Boolean;
begin
  Result := (AOld <> ANew) and TAtlasOwnTiles.IsTileId(SectionOf(APluginId));
end;

class function TAtlasWelcomePlugins.Mark(var AIds: TArray<string>; const AId: string): Boolean;
begin
  Result := not Contains(AIds, AId);
  if Result then
  begin
    AIds := AIds + [AId];
  end;
end;

class function TAtlasWelcomePlugins.ChangeText(const ARemoved, AAdded: TArray<string>): string;

  function Part(const AVerb: string; const AIds: TArray<string>): string;
  begin
    Result := Format('%s %d', [AVerb, Integer(Length(AIds))]);
    if Length(AIds) > 0 then
    begin
      Result := Format('%s (%s)', [Result, string.Join(', ', AIds)]);
    end;
  end;

begin
  Result := '';
  if Length(ARemoved) + Length(AAdded) > 0 then
  begin
    Result := Part('removed', ARemoved) + ', ' + Part('added', AAdded);
  end;
end;

end.

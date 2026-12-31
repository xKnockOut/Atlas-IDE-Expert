/// <summary>Kennungen von Versionsverwaltung, Trend und Ebene der Hotspots in JSON und Einstellungen (#1354).</summary>
unit Atlas.Common.Hotspots.Keys;

interface

uses
  Atlas.Common.Hotspots.Contract;

type
  /// <summary>Kennungen von Versionsverwaltung, Trend und Ebene der Hotspots in JSON und Einstellungen (#1354).</summary>
  THotspots = class abstract
  public
    /// <summary>"git", "svn" oder "".</summary>
    class function KindName(AKind: THotspotVcsKind): string; static;
    /// <summary>"rising", "steady", "falling", "new" oder "unknown".</summary>
    class function TrendKey(ATrend: THotspotTrend): string; static;
    /// <summary>Gegenstück zu TrendKey; unbekannt = Unknown.</summary>
    class function TrendOf(const AKey: string): THotspotTrend; static;
    /// <summary>"unit" oder "method".</summary>
    class function LevelKey(ALevel: THotspotLevel): string; static;
    /// <summary>Gegenstück zu LevelKey ohne Groß-/Kleinschreibung; '' gilt als "unit". Bei unbekanntem Schlüssel False
    /// und ALevel = Units.</summary>
    class function TryLevelOf(const AKey: string; out ALevel: THotspotLevel): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ THotspots }

class function THotspots.KindName(AKind: THotspotVcsKind): string;
begin
  case AKind of
    THotspotVcsKind.Git:
      Result := 'git';
    THotspotVcsKind.Svn:
      Result := 'svn';
  else
    Result := '';
  end;
end;

class function THotspots.TrendKey(ATrend: THotspotTrend): string;
begin
  case ATrend of
    THotspotTrend.Rising:
      Result := 'rising';
    THotspotTrend.Steady:
      Result := 'steady';
    THotspotTrend.Falling:
      Result := 'falling';
    THotspotTrend.New:
      Result := 'new';
  else
    Result := 'unknown';
  end;
end;

class function THotspots.TrendOf(const AKey: string): THotspotTrend;
begin
  if SameText(AKey, 'rising') then
  begin
    Result := THotspotTrend.Rising;
  end
  else if SameText(AKey, 'steady') then
  begin
    Result := THotspotTrend.Steady;
  end
  else if SameText(AKey, 'falling') then
  begin
    Result := THotspotTrend.Falling;
  end
  else if SameText(AKey, 'new') then
  begin
    Result := THotspotTrend.New;
  end
  else
  begin
    Result := THotspotTrend.Unknown;
  end;
end;

class function THotspots.LevelKey(ALevel: THotspotLevel): string;
begin
  if ALevel = THotspotLevel.Methods then
  begin
    Result := 'method';
  end
  else
  begin
    Result := 'unit';
  end;
end;

class function THotspots.TryLevelOf(const AKey: string; out ALevel: THotspotLevel): Boolean;
begin
  Result := True;
  if (AKey = '') or SameText(AKey, 'unit') then
  begin
    ALevel := THotspotLevel.Units;
  end
  else if SameText(AKey, 'method') then
  begin
    ALevel := THotspotLevel.Methods;
  end
  else
  begin
    ALevel := THotspotLevel.Units;
    Result := False;
  end;
end;

end.

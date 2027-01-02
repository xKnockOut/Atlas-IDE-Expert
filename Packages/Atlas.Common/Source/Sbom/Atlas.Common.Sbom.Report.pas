/// <summary>Textzusammenfassung einer Stückliste (#3613) für die Kommandozeile und das MCP-Werkzeug get_sbom.</summary>
/// <remarks>
/// Zusammenfassung einer Stückliste (#3613) für die Kommandozeile und das MCP-Werkzeug get_sbom:
///
///   Quelle: Index (412 Units), abgeglichen mit Kasse.map vom 2026-12-07 21:40 UTC
///   Komponenten: 9 · ohne Lizenz: 1 · ohne Version: 1
///   Geschrieben: Win64\Release\Kasse.cdx.json (CycloneDX 1.6)
///
/// Der JSON-Text enthält dieselben Angaben für Maschinen: Quelle, Stand der Map-Datei, Zahlen, die Komponenten
/// mit Version und Lizenz und die Units, die sich nicht auflösen ließen.</remarks>
unit Atlas.Common.Sbom.Report;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  TSbomReport = class
  public
    /// <summary>Name und Fassung des Formats: "CycloneDX 1.6" bzw. "SPDX 3.0.1".</summary>
    class function FormatLabel(AFormat: TSbomFormat): string; static;
    /// <summary>Komponenten ohne Lizenzangabe (Installation zählt mit ihrem Lizenznamen, das Programm nicht).</summary>
    class function WithoutLicense(const ADocument: TSbomDocument): Integer; static;
    /// <summary>Zahl der Einträge in ADocument.Components mit leerer Version.</summary>
    class function WithoutVersion(const ADocument: TSbomDocument): Integer; static;
    /// <summary>Bis zu sechs Zeilen für den Menschen; AFileName '' bei dryRun.</summary>
    class function Summary(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
      AWritten: Boolean): string; static;
    /// <summary>Dieselben Angaben als JSON (Format 1), nach einem Abgleich (AVulnerabilities.Done) mit dem Objekt
    /// vulnerabilities.</summary>
    class function Json(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
      AWritten: Boolean; const AVulnerabilities: TSbomVulnerabilityReport): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Sbom.Internals.CycloneDx,
  Atlas.Common.Sbom.Internals.JsonWriter,
  Atlas.Common.Sbom.Internals.Spdx,
  Atlas.Common.Sbom.Vulnerabilities;

{$SCOPEDENUMS ON}

type
  TSbomReportText = (SourceIndex, SourceReconciled, MapStale, MapNotFound, MapUnreadable, Components, Written,
    DryRun, Unresolved, NotLinked, MapOnly);

const
  cTexts: array[TSbomReportText] of TAtlasText = (
    (De: 'Quelle: Index (%d Units)'; En: 'Source: index (%d units)'),
    (De: 'Quelle: Index (%d Units), abgeglichen mit %s vom %s'; En: 'Source: index (%d units), reconciled with %s from %s'),
    (De: 'Quelle: Index (%d Units); %s ist älter als die Quellen und wurde nicht abgeglichen';
      En: 'Source: index (%d units); %s is older than the sources and was not used'),
    (De: 'Quelle: Index (%d Units); Map-Datei nicht gefunden: %s'; En: 'Source: index (%d units); map file not found: %s'),
    (De: 'Quelle: Index (%d Units); Map-Datei nicht lesbar: %s'; En: 'Source: index (%d units); map file unreadable: %s'),
    (De: 'Komponenten: %d · ohne Lizenz: %d · ohne Version: %d'; En: 'Components: %d · without license: %d · without version: %d'),
    (De: 'Geschrieben: %s (%s)'; En: 'Written: %s (%s)'),
    (De: 'Nichts geschrieben (dryRun): %s'; En: 'Nothing written (dryRun): %s'),
    (De: 'Nicht aufgelöste Units: %d (%s)'; En: 'Unresolved units: %d (%s)'),
    (De: 'Nur im Index, nicht in der Map (nicht gelinkt): %d'; En: 'Only in the index, not in the map (not linked): %d'),
    (De: 'Nur in der Map: %d'; En: 'Only in the map: %d'));

  cUnresolvedShown = 5;

function MapName(const ADocument: TSbomDocument): string;
begin
  Result := TProjectPaths.BaseName(ADocument.MapFile) + TProjectPaths.Extension(ADocument.MapFile);
end;

function LinkedUnits(const ADocument: TSbomDocument): Integer;
begin
  Result := Length(ADocument.Units) - ADocument.NotLinkedUnits;
end;

/// <summary>Zeitpunkt AValue der Map-Datei mit Angabe der Zone.</summary>
function StampText(AValue: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn', AValue, TFormatSettings.Invariant) + ' UTC';
end;

function UnresolvedText(const ADocument: TSbomDocument): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ADocument.UnresolvedUnits) do
  begin
    if mIndex >= cUnresolvedShown then
    begin
      Result := Result + ', …';
      Break;
    end;
    if mIndex > 0 then
    begin
      Result := Result + ', ';
    end;
    Result := Result + ADocument.UnresolvedUnits[mIndex];
  end;
end;

{ TSbomReport }

class function TSbomReport.FormatLabel(AFormat: TSbomFormat): string;
begin
  if AFormat = TSbomFormat.Spdx then
  begin
    Result := 'SPDX ' + TSbomSpdx.cSpecVersion;
  end
  else
  begin
    Result := 'CycloneDX ' + TSbomCycloneDx.cSpecVersion;
  end;
end;

class function TSbomReport.WithoutLicense(const ADocument: TSbomDocument): Integer;
var
  mComponent: TSbomComponent;
begin
  Result := 0;
  for mComponent in ADocument.Components do
  begin
    if (mComponent.LicenseId = '') and (mComponent.LicenseName = '') then
    begin
      Inc(Result);
    end;
  end;
end;

class function TSbomReport.WithoutVersion(const ADocument: TSbomDocument): Integer;
var
  mComponent: TSbomComponent;
begin
  Result := 0;
  for mComponent in ADocument.Components do
  begin
    if mComponent.Version = '' then
    begin
      Inc(Result);
    end;
  end;
end;

class function TSbomReport.Summary(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
  AWritten: Boolean): string;
var
  mSource: string;
begin
  case ADocument.MapState of
    TSbomMapState.Reconciled:
      mSource := cTexts[TSbomReportText.SourceReconciled].Fmt([LinkedUnits(ADocument), MapName(ADocument),
        StampText(ADocument.MapStamp)]);
    TSbomMapState.Stale: mSource := cTexts[TSbomReportText.MapStale].Fmt([LinkedUnits(ADocument), MapName(ADocument)]);
    TSbomMapState.NotFound: mSource := cTexts[TSbomReportText.MapNotFound].Fmt([LinkedUnits(ADocument),
      MapName(ADocument)]);
    TSbomMapState.Unreadable: mSource := cTexts[TSbomReportText.MapUnreadable].Fmt([LinkedUnits(ADocument),
      MapName(ADocument)]);
  else
    mSource := cTexts[TSbomReportText.SourceIndex].Fmt([LinkedUnits(ADocument)]);
  end;
  Result := mSource + #10 + cTexts[TSbomReportText.Components].Fmt([Length(ADocument.Components),
    WithoutLicense(ADocument), WithoutVersion(ADocument)]);
  if ADocument.MapState = TSbomMapState.Reconciled then
  begin
    Result := Result + #10 + cTexts[TSbomReportText.NotLinked].Fmt([ADocument.NotLinkedUnits]) + #10 +
      cTexts[TSbomReportText.MapOnly].Fmt([ADocument.MapOnlyUnits]);
  end;
  if Length(ADocument.UnresolvedUnits) > 0 then
  begin
    Result := Result + #10 + cTexts[TSbomReportText.Unresolved].Fmt([Length(ADocument.UnresolvedUnits),
      UnresolvedText(ADocument)]);
  end;
  if AWritten then
  begin
    Result := Result + #10 + cTexts[TSbomReportText.Written].Fmt([AFileName, FormatLabel(AFormat)]);
  end
  else
  begin
    Result := Result + #10 + cTexts[TSbomReportText.DryRun].Fmt([FormatLabel(AFormat)]);
  end;
end;

/// <summary>Abschnitt "map": Stand der Map-Datei und die Zahlen des Abgleichs.</summary>
procedure WriteMap(AWriter: TSbomJsonWriter; const ADocument: TSbomDocument);
begin
  AWriter.OpenObject('map');
  case ADocument.MapState of
    TSbomMapState.Reconciled: AWriter.Text('state', 'reconciled');
    TSbomMapState.Stale: AWriter.Text('state', 'stale');
    TSbomMapState.NotFound: AWriter.Text('state', 'notFound');
    TSbomMapState.Unreadable: AWriter.Text('state', 'unreadable');
  else
    AWriter.Text('state', 'none');
  end;
  if ADocument.MapFile <> '' then
  begin
    AWriter.Text('file', ADocument.MapFile);
  end;
  AWriter.Number('mapOnlyUnits', ADocument.MapOnlyUnits);
  AWriter.Number('notLinkedUnits', ADocument.NotLinkedUnits);
  AWriter.CloseObject;
end;

/// <summary>Abschnitte "unresolvedUnits" und "items": nicht aufgelöste Units und die Komponenten.</summary>
procedure WriteLists(AWriter: TSbomJsonWriter; const ADocument: TSbomDocument);
var
  mComponent: TSbomComponent;
  mName: string;
begin
  AWriter.OpenArray('unresolvedUnits');
  for mName in ADocument.UnresolvedUnits do
  begin
    AWriter.Item(mName);
  end;
  AWriter.CloseArray;
  AWriter.OpenArray('items');
  for mComponent in ADocument.Components do
  begin
    AWriter.OpenObject;
    AWriter.Text('name', mComponent.Name);
    AWriter.Text('version', mComponent.Version);
    AWriter.Text('license', mComponent.LicenseId + mComponent.LicenseName);
    AWriter.Number('units', mComponent.UnitCount);
    AWriter.CloseObject;
  end;
  AWriter.CloseArray;
end;

class function TSbomReport.Json(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
  AWritten: Boolean; const AVulnerabilities: TSbomVulnerabilityReport): string;
var
  mWriter: TSbomJsonWriter;
begin
  mWriter := TSbomJsonWriter.Create;
  try
    mWriter.OpenObject;
    mWriter.Number('format', 1);
    mWriter.Text('sbomFormat', FormatLabel(AFormat));
    mWriter.Text('program', ADocument.Root.Name);
    mWriter.Text('version', ADocument.Root.Version);
    mWriter.Text('config', ADocument.Config);
    mWriter.Text('platform', ADocument.Platform);
    mWriter.Text('source', TSbomCycloneDx.SourceOf(ADocument));
    WriteMap(mWriter, ADocument);
    mWriter.Number('units', LinkedUnits(ADocument));
    mWriter.Number('components', Length(ADocument.Components));
    mWriter.Number('withoutLicense', TSbomReport.WithoutLicense(ADocument));
    mWriter.Number('withoutVersion', TSbomReport.WithoutVersion(ADocument));
    WriteLists(mWriter, ADocument);
    mWriter.Text('output', AFileName);
    mWriter.Flag('written', AWritten);
    if AVulnerabilities.Done then
    begin
      TSbomVulnerabilities.Write(mWriter, AVulnerabilities);
    end;
    mWriter.CloseObject;
    Result := mWriter.Json;
  finally
    mWriter.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Sbom.Report', cTexts);

end.

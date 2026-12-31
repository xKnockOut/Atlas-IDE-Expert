/// <summary>Texte des Fensters „Atlas Components“ aus der Stückliste ohne VCL: Gruppenköpfe, Zellen, Detailbereich und
/// Statuszeile.</summary>
/// <remarks>
/// Texte des Fensters „Atlas Components“ (#3618) aus den Daten der Stückliste, ohne VCL: Überschriften der Gruppen,
/// Zellen der Liste, Detailbereich und Statuszeile („11 Komponenten · 3 Angaben fehlen · Kasse (Release, Win64) ·
/// abgeglichen mit Kasse.map 21:40“).</remarks>
unit Atlas.IDE.Build.Components.Hosting.Format;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Components.Contract;

type
  TAtlasComponentsFormat = class
  public
    /// <summary>Name der Gruppe.</summary>
    class function OriginCaption(AOrigin: TAtlasComponentOrigin): string; static;
    /// <summary>Kopf einer Gruppe mit der Zahl der gezeigten Komponenten.</summary>
    class function GroupHeader(AOrigin: TAtlasComponentOrigin; ACount: Integer): string; static;
    /// <summary>Name für Liste und Detailbereich; „(ohne Namen)“, wenn der Server keinen liefert (statt einer leeren
    /// Zeile, die wie ein Rest des Gruppenkopfs aussieht).</summary>
    class function NameCell(const ARow: TAtlasComponentRow): string; static;
    /// <summary>Version für die Liste; „fehlt“, wenn sie fehlt.</summary>
    class function VersionCell(const ARow: TAtlasComponentRow): string; static;
    /// <summary>Zelle der Lizenz von ARow; „fehlt“, wenn die Lizenz fehlt.</summary>
    class function LicenseCell(const ARow: TAtlasComponentRow): string; static;
    /// <summary>Zahl der nutzenden Units für die Liste; leer bei 0.</summary>
    class function UsedByCell(const ARow: TAtlasComponentRow): string; static;
    /// <summary>Detailbereich der Zeile in bis zu drei Zeilen.</summary>
    class function Details(const ARow: TAtlasComponentRow): string; static;
    /// <summary>Statuszeile: Zahlen, Ziel (Programm, Konfiguration, Plattform) und Stand der Map-Datei. AShown ist
    /// die Zahl der gezeigten Zeilen; sie erscheint nur, wenn sie von der Gesamtzahl abweicht.</summary>
    class function Status(const ASet: TAtlasComponentsSet; AShown: Integer): string; static;
    /// <summary>Datei in Kurzform: nur der Dateiname, auch bei „/“ im Pfad.</summary>
    class function ShortName(const APath: string): string; static;
  end;

implementation

uses
  System.DateUtils,
  Atlas.IDE.Build.Components.Hosting.Texts;

const
  cOriginIds: array[TAtlasComponentOrigin] of TAtlasComponentsTextId = (TAtlasComponentsTextId.OriginInstallation,
    TAtlasComponentsTextId.OriginLibrary, TAtlasComponentsTextId.OriginProjectGroup,
    TAtlasComponentsTextId.OriginRuntime);
  cSeparator = ' · ';
  cTimeFormat = '%.2d:%.2d';

class function TAtlasComponentsFormat.OriginCaption(AOrigin: TAtlasComponentOrigin): string;
begin
  Result := TAtlasComponentsStrings.Text(cOriginIds[AOrigin]);
end;

class function TAtlasComponentsFormat.GroupHeader(AOrigin: TAtlasComponentOrigin; ACount: Integer): string;
begin
  Result := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.GroupHeader, [OriginCaption(AOrigin), ACount]);
end;

class function TAtlasComponentsFormat.NameCell(const ARow: TAtlasComponentRow): string;
begin
  Result := ARow.Name;
  if Trim(Result) = '' then
  begin
    Result := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoName);
  end;
end;

class function TAtlasComponentsFormat.VersionCell(const ARow: TAtlasComponentRow): string;
begin
  Result := ARow.Version;
  if ARow.MissingVersion then
  begin
    Result := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Missing);
  end;
end;

class function TAtlasComponentsFormat.LicenseCell(const ARow: TAtlasComponentRow): string;
begin
  Result := ARow.License;
  if ARow.MissingLicense then
  begin
    Result := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Missing);
  end;
end;

class function TAtlasComponentsFormat.UsedByCell(const ARow: TAtlasComponentRow): string;
begin
  Result := '';
  if ARow.UsedBy > 0 then
  begin
    Result := IntToStr(ARow.UsedBy);
  end;
end;

/// <summary>Version und Lizenz in einer Zeile, mit Hinweis, was fehlt.</summary>
function IdentityLine(const ARow: TAtlasComponentRow): string;
var
  mVersion, mLicense: string;
begin
  mVersion := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DetailsNoVersion);
  if not ARow.MissingVersion then
  begin
    mVersion := ARow.Version;
  end;
  mLicense := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DetailsNoLicense);
  if not ARow.MissingLicense then
  begin
    mLicense := ARow.License;
  end;
  Result := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DetailsLine1,
    [TAtlasComponentsFormat.NameCell(ARow), mVersion, mLicense]);
end;

class function TAtlasComponentsFormat.Details(const ARow: TAtlasComponentRow): string;
var
  mSecond: string;
begin
  Result := IdentityLine(ARow);
  mSecond := '';
  if ARow.Supplier <> '' then
  begin
    mSecond := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DetailsLine2, [ARow.Supplier]);
  end;
  if ARow.UsedBy > 0 then
  begin
    if mSecond <> '' then
    begin
      mSecond := mSecond + cSeparator;
    end;
    mSecond := mSecond + TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DetailsUsedBy, [ARow.UsedBy]);
  end;
  if mSecond <> '' then
  begin
    Result := Result + sLineBreak + mSecond;
  end;
  if ARow.Folder <> '' then
  begin
    Result := Result + sLineBreak + TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.DetailsFolder, [ARow.Folder]);
  end;
end;

/// <summary>Teil der Statuszeile zur Map-Datei; '' ohne Abgleich.</summary>
function MapPart(const ASet: TAtlasComponentsSet): string;
var
  mName, mTime: string;
  mLocal: TDateTime;
begin
  Result := '';
  mName := TAtlasComponentsFormat.ShortName(ASet.MapFile);
  mTime := '';
  if ASet.MapStamp > 0 then
  begin
    mLocal := TTimeZone.Local.ToLocalTime(ASet.MapStamp);
    mTime := Format(cTimeFormat, [HourOf(mLocal), MinuteOf(mLocal)]);
  end;
  case ASet.MapState of
    TAtlasComponentMapState.Reconciled:
      Result := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.StatusMap, [mName, mTime]);
    TAtlasComponentMapState.Stale:
      Result := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.StatusMapStale, [mName]);
    TAtlasComponentMapState.NotFound:
      Result := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.StatusMapMissing);
  else
    // Ohne Map-Datei oder nicht lesbar: kein Abgleich, kein Teil.
  end;
  Result := Trim(Result);
end;

class function TAtlasComponentsFormat.Status(const ASet: TAtlasComponentsSet; AShown: Integer): string;
var
  mMap: string;
begin
  Result := TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.StatusCounts, [Length(ASet.Rows),
    ASet.MissingCount]);
  if AShown <> Length(ASet.Rows) then
  begin
    Result := Result + cSeparator + TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.StatusShown,
      [AShown, Length(ASet.Rows)]);
  end;
  if ASet.Root <> '' then
  begin
    Result := Result + cSeparator + TAtlasComponentsStrings.Fmt(TAtlasComponentsTextId.StatusTarget,
      [ASet.Root, ASet.Configuration, ASet.Platform]);
  end;
  mMap := MapPart(ASet);
  if mMap <> '' then
  begin
    Result := Result + cSeparator + mMap;
  end;
end;

class function TAtlasComponentsFormat.ShortName(const APath: string): string;
begin
  Result := ExtractFileName(StringReplace(APath, '/', PathDelim, [rfReplaceAll]));
end;

end.

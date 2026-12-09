unit Atlas.Text.HangReport.Package;

// Liest das Diagnosepaket von „Problem melden“ (#766) für die Auswertung der Hänger (#3636): eine ZIP-Datei mit
// plugin/atlas.log (Protokoll des Plugins), atlas-diagnosemodus.txt (letzte Diagnosedaten mit dem Bericht der
// Plugin-Zeiten) und atlas-info.txt (Version von Atlas); andere Dateien (Einstellungen, Serverlogs) bleiben
// unberührt. Dieselbe Eingabe darf auch eine einzelne Datei sein (atlas.log, ein kopierter Bericht). Die Dateien
// werden an ihrem Namen erkannt, gleich in welchem Ordner. Ein Fehler liefert einen Grund in Problem, keine
// Ausnahme. In Atlas.Text, weil Server (MCP analyze_report) und Plugin (Knopf „Auswerten“) dieselben Dateien
// lesen.

interface

uses
  System.SysUtils,
  Atlas.Text.HangReport.Contract;

type
  THangPackage = class
  public const
    /// <summary>Protokoll des Plugins im Paket (Ordner egal).</summary>
    cLogFileName = 'atlas.log';
    /// <summary>Letzte Diagnosedaten mit dem Bericht der Plugin-Zeiten.</summary>
    cReportFileName = 'atlas-diagnosemodus.txt';
    /// <summary>Versionen von Atlas, IDE und Windows.</summary>
    cInfoFileName = 'atlas-info.txt';
    /// <summary>Größe, über der eine Datei im Paket nicht gelesen wird.</summary>
    cMaxFileSize = 32 * 1024 * 1024;
  public
    /// <summary>ABytes als ZIP-Datei (Diagnosepaket) oder, wenn sie keine ist, als Text einer einzelnen Datei.
    /// </summary>
    class function Read(const ABytes: TBytes): THangPackageResult; static;
    /// <summary>AText als Protokoll oder Bericht einer einzelnen Datei.</summary>
    class function ReadText(const AText: string): THangPackageResult; static;
    /// <summary>Text einer Datei: UTF-8 (auch mit BOM), sonst Windows-1252.</summary>
    class function DecodeText(const ABytes: TBytes): string; static;
  end;

implementation

uses
  Atlas.Text.Encoding,
  Atlas.Text.Updates,
  Atlas.Text.ZipRead,
  Atlas.Text.HangReport.Log;

const
  cSingleSource = 'text';
  cInfoPrefix = 'Atlas ';
  // Gründe, aus denen ein Paket nichts ergibt (technisch, englisch; sie stehen in Problem).
  cZipUnreadable = 'the ZIP file cannot be read';
  cNoLogInZip = 'no %s or %s in the package';
  cNoHangsInText = 'the text has no hang entries and no Atlas sessions';
  cNothingToRead = 'nothing to read';

/// <summary>Dateiname ohne Ordner, kleingeschrieben.</summary>
function BaseName(const AEntryName: string): string;
begin
  Result := LowerCase(Copy(AEntryName, LastDelimiter('/\', AEntryName) + 1, MaxInt));
end;

/// <summary>Version aus der ersten Zeile "Atlas 2.4.0" von atlas-info.txt; '' ohne gültige Version.</summary>
function VersionOf(const AInfo: string): string;
var
  mFirst: string;
begin
  Result := '';
  mFirst := Trim(AInfo.Split([#10])[0]);
  if mFirst.StartsWith(cInfoPrefix) then
  begin
    mFirst := Trim(Copy(mFirst, Length(cInfoPrefix) + 1, MaxInt));
    if TUpdateVersions.IsValidVersion(mFirst) then
    begin
      Result := mFirst;
    end;
  end;
end;

procedure AddName(var AResult: THangPackageResult; const AName: string);
begin
  SetLength(AResult.Sources, Length(AResult.Sources) + 1);
  AResult.Sources[High(AResult.Sources)] := AName;
end;

/// <summary>Ist AName eine der drei Dateien, die die Auswertung liest?</summary>
function IsPackageFile(const AName: string): Boolean;
begin
  Result := SameText(AName, THangPackage.cLogFileName) or SameText(AName, THangPackage.cReportFileName) or
    SameText(AName, THangPackage.cInfoFileName);
end;

/// <summary>Liest den Eintrag AEntry, wenn er eine der drei Dateien ist und sich öffnen lässt. True, wenn es ein
/// Protokoll oder ein Bericht war (atlas-info.txt zählt nicht: Sie hat keine Hänger).</summary>
function ReadEntry(const ABytes: TBytes; const AEntry: TZipEntry; var AResult: THangPackageResult): Boolean;
var
  mName: string;
  mContent: TBytes;
begin
  Result := False;
  mName := BaseName(AEntry.Name);
  if AEntry.IsFolder or not IsPackageFile(mName) or
    not TZipReader.TryRead(ABytes, AEntry, THangPackage.cMaxFileSize, mContent) then
  begin
    Exit;
  end;
  AddName(AResult, AEntry.Name);
  if SameText(mName, THangPackage.cInfoFileName) then
  begin
    AResult.Version := VersionOf(THangPackage.DecodeText(mContent));
  end
  else
  begin
    AResult.Log := THangLogReader.Merge(AResult.Log, THangLogReader.Parse(THangPackage.DecodeText(mContent)));
    Result := True;
  end;
end;

function ReadZip(const ABytes: TBytes): THangPackageResult;
var
  mEntries: TArray<TZipEntry>;
  mEntry: TZipEntry;
  mRead: Integer;
begin
  Result := Default(THangPackageResult);
  Result.IsZip := True;
  mRead := 0;
  if not TZipReader.TryList(ABytes, mEntries) then
  begin
    Result.Problem := cZipUnreadable;
    Exit;
  end;
  for mEntry in mEntries do
  begin
    if ReadEntry(ABytes, mEntry, Result) then
    begin
      Inc(mRead);
    end;
  end;
  if mRead = 0 then
  begin
    Result.Problem := Format(cNoLogInZip, [THangPackage.cLogFileName, THangPackage.cReportFileName]);
  end;
end;

{ THangPackage }

class function THangPackage.DecodeText(const ABytes: TBytes): string;
var
  mStart: Integer;
begin
  mStart := 0;
  if TTextEncodingProbe.BomOf(ABytes) = TTextBom.Utf8 then
  begin
    mStart := TTextEncodingProbe.BomLength(TTextBom.Utf8);
  end;
  if TTextEncodingProbe.IsValidUtf8(ABytes, mStart) then
  begin
    Result := TTextEncodingProbe.DecodeUtf8(ABytes);
  end
  else
  begin
    Result := TTextEncodingProbe.DecodeCp1252(ABytes, 0);
  end;
end;

class function THangPackage.ReadText(const AText: string): THangPackageResult;
begin
  Result := Default(THangPackageResult);
  Result.Log := THangLogReader.Parse(AText);
  Result.Sources := TArray<string>.Create(cSingleSource);
  if (Length(Result.Log.Hangs) = 0) and (Length(Result.Log.Sessions) = 0) then
  begin
    Result.Sources := nil;
    Result.Problem := cNoHangsInText;
  end;
end;

class function THangPackage.Read(const ABytes: TBytes): THangPackageResult;
begin
  if Length(ABytes) = 0 then
  begin
    Result := Default(THangPackageResult);
    Result.Problem := cNothingToRead;
  end
  else if TZipReader.IsZip(ABytes) then
  begin
    Result := ReadZip(ABytes);
  end
  else
  begin
    Result := ReadText(DecodeText(ABytes));
  end;
end;

end.

/// <summary>Zwischenspeicher der Antworten von OSV.dev (ISbomVulnerabilityCache) als Datei des Benutzers.</summary>
/// <remarks>
/// Host-Adapter für den Zwischenspeicher des Abgleichs mit OSV.dev (#3616): eine JSON-Datei unter
/// %LOCALAPPDATA%\Atlas, gemeinsam für alle Projekte, die Kommandozeile und den Server. Jeder Aufruf liest die Datei neu,
/// weil mehrere Prozesse sie ergänzen; sie ist klein und wird nur beim Abgleich gebraucht. Schreiben zwei zugleich, kann
/// ein Eintrag verloren gehen; der nächste Abgleich fragt ihn neu ab. Lässt sich die Datei nicht lesen oder schreiben,
/// läuft der Abgleich ohne Zwischenspeicher weiter. Erzeugt nur in Shell.* und in Tests.</remarks>
unit Adapters.Sbom.Cache;

interface

uses
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Zwischenspeicher der Antworten von OSV.dev in einer JSON-Datei des Benutzers.</summary>
  TSbomFileCache = class(TInterfacedObject, ISbomVulnerabilityCache)
  private
    FFileName: string;
    /// <summary>Alle Einträge der Datei in AEntries, nil ohne Datei. False, wenn sie gerade nicht lesbar ist
    /// (gesperrt, ohne Leserecht).</summary>
    function TryLoad(out AEntries: TArray<TSbomCachedVulnerabilities>): Boolean;
  public
    /// <summary>Zwischenspeicher in AFileName; Ordner und Datei entstehen beim ersten Put.</summary>
    constructor Create(const AFileName: string);
    /// <summary>Zwischenspeicher des Benutzers als Interface: %LOCALAPPDATA%\Atlas\sbom-vulnerabilities.json.
    /// </summary>
    class function New: ISbomVulnerabilityCache; static;
    /// <inheritdoc/>
    function TryGet(const APackage: string; out AEntry: TSbomCachedVulnerabilities): Boolean;
    /// <inheritdoc/>
    procedure Put(const AEntry: TSbomCachedVulnerabilities);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Text.Files,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Sbom.VulnerabilityCache;

const
  cFolder = 'Atlas';
  cFileName = 'sbom-vulnerabilities.json';

{ TSbomFileCache }

constructor TSbomFileCache.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
end;

class function TSbomFileCache.New: ISbomVulnerabilityCache;
begin
  Result := TSbomFileCache.Create(TPath.Combine(TPath.Combine(TAppData.Local, cFolder), cFileName));
end;

function TSbomFileCache.TryLoad(out AEntries: TArray<TSbomCachedVulnerabilities>): Boolean;
var
  mText: string;
begin
  AEntries := nil;
  Result := True;
  try
    // Eigene Datei, immer UTF-8.
    if TFileEncoding.TryLoadText(FFileName, nil, mText) then
    begin
      AEntries := TSbomVulnerabilityCacheText.Parse(mText);
    end;
  except
    // Gesperrt oder ohne Leserecht: ohne gemerkte Antworten weiter.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

function TSbomFileCache.TryGet(const APackage: string; out AEntry: TSbomCachedVulnerabilities): Boolean;
var
  mEntry: TSbomCachedVulnerabilities;
  mEntries: TArray<TSbomCachedVulnerabilities>;
begin
  AEntry := Default(TSbomCachedVulnerabilities);
  Result := False;
  TryLoad(mEntries);
  for mEntry in mEntries do
  begin
    if mEntry.Package = APackage then
    begin
      AEntry := mEntry;
      Result := True;
    end;
  end;
end;

procedure TSbomFileCache.Put(const AEntry: TSbomCachedVulnerabilities);
var
  mEntries: TArray<TSbomCachedVulnerabilities>;
  mError: string;
begin
  // Ein Fehlschlag kostet nur eine weitere Abfrage; der Ordner fehlt nur beim ersten Mal. Eine gerade gesperrte Datei
  // bleibt, wie sie ist: Ohne ihren Inhalt gingen beim Schreiben alle anderen Einträge verloren.
  if ForceDirectories(ExtractFileDir(FFileName)) and TryLoad(mEntries) then
  begin
    TAtomicFile.TryWriteBytes(FFileName, TEncoding.UTF8.GetBytes(TSbomVulnerabilityCacheText.Render(
      TSbomVulnerabilityCacheText.WithEntry(mEntries, AEntry))), mError);
  end;
end;

end.

/// <summary>IIndexFileSystem auf der echten Platte: Lesen mit Kodierungserkennung, atomares Schreiben des
/// Caches.</summary>
/// <remarks>
/// Lesen erkennt die Kodierung wie beim Öffnen im Editor; der binäre Index-Cache (#617) geht über ReadBytes und
/// WriteBytes. Schreiben (Cache) geht über TAtomicFile: eine Nachbardatei, die die alte in einem Schritt ersetzt. So
/// sieht ein Leser nie einen halben Cache, auch nicht nach einem Abbruch (#184).
///
/// Ein Schreiber je Cache: Den Projekt-Cache schreibt nur die
/// Instanz, die seine Sperre hält (TCoreWorkspaceCache.Lock), den gemeinsamen
/// Bibliotheks-Cache nur, wer TryLockWrite erhalten hat. WriteBytes muss darum
/// keine Wettläufe zweier Schreiber mehr ausgleichen; scheitert es, meldet es
/// den Grund, statt ihn zu verschlucken.</remarks>
unit Atlas.Common.Index.Providers.DiskFileSystem;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Contract;

type
  TDiskIndexFileSystem = class(TInterfacedObject, IIndexFileSystem)
  private
    FEncodings: IFileEncodings;
  public
    /// <summary>AEncodings: Vorgabe-Codepage je Ordner für ReadText; nil = UTF-8.</summary>
    constructor Create(const AEncodings: IFileEncodings);
    /// <inheritdoc/>
    function FileStamp(const AFileName: string; out AStamp: Int64): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function WriteText(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
    /// <inheritdoc/>
    function WriteBytes(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
    /// <inheritdoc/>
    function TryLockWrite(const AFileName: string): IInterface;
  end;

implementation

uses
  System.Classes,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding;

type
  /// <summary>Hält die Sperrdatei offen, solange jemand die Schnittstelle hält.</summary>
  TWriteLock = class(TInterfacedObject)
  private
    FStream: TStream;
  public
    constructor Create(AStream: TStream);
    destructor Destroy; override;
  end;

{ TWriteLock }

constructor TWriteLock.Create(AStream: TStream);
begin
  inherited Create;
  FStream := AStream;
end;

destructor TWriteLock.Destroy;
begin
  FStream.Free;
  inherited;
end;

{ TDiskIndexFileSystem }

constructor TDiskIndexFileSystem.Create(const AEncodings: IFileEncodings);
begin
  inherited Create;
  FEncodings := AEncodings;
end;

function TDiskIndexFileSystem.FileStamp(const AFileName: string; out AStamp: Int64): Boolean;
var
  mAge: TDateTime;
begin
  Result := FileAge(AFileName, mAge);
  if Result then
  begin
    AStamp := Round(mAge * MSecsPerDay);
  end
  else
  begin
    AStamp := 0;
  end;
end;

function TDiskIndexFileSystem.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mFormat: TFileFormat;
begin
  try
    AText := TFileEncoding.LoadFromFile(AFileName, FEncodings, mFormat);
    Result := True;
  except
    on EInOutError do
      Result := False;
    on EFOpenError do
      Result := False;
  end;
  if not Result then
  begin
    AText := '';
  end;
end;

function TDiskIndexFileSystem.WriteText(const AFileName, AText: string): Boolean;
var
  mError: string;
begin
  Result := WriteBytes(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AText), mError);
end;

function TDiskIndexFileSystem.ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  // Ohne Datei keine Ausnahme: Der erste Start hat noch keinen Cache.
  if not FileExists(AFileName) then
  begin
    ABytes := nil;
    Exit(False);
  end;
  try
    // Über TFileEncoding: teilt Löschen, damit ein zweiter Server den Cache währenddessen ersetzen kann
    //.
    ABytes := TFileEncoding.ReadAllBytes(AFileName);
    Result := True;
  except
    on EInOutError do
      Result := False;
    on EFOpenError do
      Result := False;
  end;
  if not Result then
  begin
    ABytes := nil;
  end;
end;

function TDiskIndexFileSystem.WriteBytes(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
begin
  // Fehlt der Ordner auch danach, meldet TryWriteBytes den Grund (ohne Pfad).
  ForceDirectories(ExtractFileDir(AFileName));
  Result := TAtomicFile.TryWriteBytes(AFileName, ABytes, AError);
end;

function TDiskIndexFileSystem.TryLockWrite(const AFileName: string): IInterface;
begin
  // Dieselbe Sperrdatei wie TIndexCacheDirectory.TryLock (cLockExtension), die TCoreWorkspaceCache.Lock hält:
  // Aufräumen und Leeren lassen den Cache dann in Ruhe. Der Test DiskWriteLockIsExclusive prüft, dass beide
  // übereinstimmen; ein Provider importiert den anderen nicht (Rollenmatrix).
  try
    ForceDirectories(ExtractFileDir(AFileName));
    Result := TWriteLock.Create(TFileStream.Create(AFileName + '.lock', fmCreate or fmShareExclusive));
  except
    // Gesperrt: Ein anderer schreibt gerade. Das ist das erwartete Ergebnis, kein Fehler.
    on EStreamError do
      Result := nil;
    on EInOutError do
      Result := nil;
  end;
end;

end.

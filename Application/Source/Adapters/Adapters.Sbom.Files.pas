/// <summary>Dateizugriff der Stückliste auf der Platte (ISbomFiles): lesen, auflisten und hashen.</summary>
/// <remarks>
/// Host-Adapter für den Dateizugriff der Stückliste (#3613): ISbomFiles auf der Platte. Das Framework-Feature Sbom
/// kennt nur den Contract; die Dateien lesen, auflisten und hashen geschieht hier. Erzeugt nur in Shell.* und in
/// Tests; nicht lesbare Dateien und Ordner tragen nichts bei, sie lösen keine Ausnahme aus.</remarks>
unit Adapters.Sbom.Files;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Documents.Contract;

type
  TSbomDiskFiles = class(TInterfacedObject, ISbomFiles, IRuntimeFileSystem)
  private
    FEncodings: IFileEncodings;
  public
    /// <summary>Zugriff, der Texte mit den Codepages AEncodings liest; nil = UTF-8.</summary>
    constructor Create(const AEncodings: IFileEncodings);
    /// <summary>Neuer Zugriff als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AEncodings: IFileEncodings): ISbomFiles; static;
    /// <inheritdoc/>
    function FileExists(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function ListFiles(const AFolder, AMask: string): TArray<string>;
    /// <inheritdoc/>
    function ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
    /// <inheritdoc/>
    function Sha256(const AFileName: string): string;
    /// <inheritdoc/>
    function FolderExists(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function ReadLines(const AFileName: string; const AVisitor: TSbomLineVisitor): Boolean;
    /// <inheritdoc/>
    function FileStamp(const AFileName: string; out AStamp: TDateTime): Boolean;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.RuntimeFiles.Hashes,
  Atlas.Common.RuntimeFiles.Masks;

const
  cBlockSize = 65536;
  cLineSize = 512;

/// <summary>Fehler eines Pfads, der sich nicht lesen lässt: Dateizugriff und Kodierung. Alles andere ist ein Fehler
/// des Programms und geht weiter.</summary>
function IsFileError(AError: Exception): Boolean;
begin
  Result := (AError is EInOutError) or (AError is EStreamError) or (AError is EFileEncodingError);
end;

function ByName(const ALeft, ARight: string): Integer;
begin
  Result := CompareText(TPath.GetFileName(ALeft), TPath.GetFileName(ARight));
  if Result = 0 then
  begin
    Result := CompareStr(ALeft, ARight);
  end;
end;

function Matching(const AFiles: TArray<string>; const AMask: string): TArray<string>;
var
  mList: TList<string>;
  mFile: string;
begin
  mList := TList<string>.Create;
  try
    for mFile in AFiles do
    begin
      if TRuntimeFileMasks.Matches(TPath.GetFileName(mFile), AMask) then
      begin
        mList.Add(mFile);
      end;
    end;
    mList.Sort(TComparer<string>.Construct(ByName));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Die ersten ACount Zeichen von AChars als Zeile.</summary>
function LineOf(const AChars: TArray<Char>; ACount: Integer): string;
begin
  Result := '';
  if ACount > 0 then
  begin
    SetString(Result, PChar(@AChars[0]), ACount);
  end;
end;

/// <summary>Nimmt das Byte AByte einer Textdatei: bei #10 geht die Zeile an AVisitor (dessen Antwort kommt zurück,
/// False beendet das Lesen), #13 fällt weg, jedes andere Byte wird Zeichen der Zeile.</summary>
function TakeByte(AByte: Byte; var AChars: TArray<Char>; var ACount: Integer; const AVisitor: TSbomLineVisitor):
  Boolean;
begin
  Result := True;
  if AByte = 10 then
  begin
    Result := AVisitor(LineOf(AChars, ACount));
    ACount := 0;
  end
  else if AByte <> 13 then
  begin
    if ACount = Length(AChars) then
    begin
      SetLength(AChars, ACount * 2);
    end;
    AChars[ACount] := Char(AByte);
    Inc(ACount);
  end;
end;

{ TSbomDiskFiles }

constructor TSbomDiskFiles.Create(const AEncodings: IFileEncodings);
begin
  inherited Create;
  FEncodings := AEncodings;
end;

class function TSbomDiskFiles.New(const AEncodings: IFileEncodings): ISbomFiles;
begin
  Result := TSbomDiskFiles.Create(AEncodings);
end;

function TSbomDiskFiles.FileExists(const AFileName: string): Boolean;
begin
  Result := (AFileName <> '') and TFile.Exists(AFileName);
end;

function TSbomDiskFiles.FolderExists(const AFolder: string): Boolean;
begin
  Result := (AFolder <> '') and TDirectory.Exists(AFolder);
end;

function TSbomDiskFiles.ListFiles(const AFolder, AMask: string): TArray<string>;
var
  mFiles: TArray<string>;
begin
  Result := nil;
  if not FolderExists(AFolder) then
  begin
    Exit;
  end;
  try
    // Alle Dateien des Ordners und die Maske selbst prüfen: Die Masken der Betriebssysteme unterscheiden sich in
    // der Groß- und Kleinschreibung.
    mFiles := TDirectory.GetFiles(AFolder);
  except
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
      mFiles := nil;
    end;
  end;
  Result := Matching(mFiles, AMask);
end;

function TSbomDiskFiles.ReadBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  Result := False;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    ABytes := TFile.ReadAllBytes(AFileName);
    Result := True;
  except
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
      ABytes := nil;
    end;
  end;
end;

function TSbomDiskFiles.Sha256(const AFileName: string): string;
begin
  Result := TRuntimeHashes.Sha256OfFile(AFileName);
end;

function TSbomDiskFiles.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mFormat: TFileFormat;
begin
  AText := '';
  Result := False;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    AText := TFileEncoding.LoadFromFile(AFileName, FEncodings, mFormat);
    Result := True;
  except
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
      AText := '';
    end;
  end;
end;

function TSbomDiskFiles.ReadLines(const AFileName: string; const AVisitor: TSbomLineVisitor): Boolean;
var
  mStream: TFileStream;
  mBlock: TBytes;
  mChars: TArray<Char>;
  mCount, mRead, mIndex: Integer;
  mContinue: Boolean;
begin
  Result := False;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  except
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
      Exit;
    end;
  end;
  try
    // Ohne Zeichensatz zu deuten: Unit-Namen sind ASCII, jedes Byte darüber wird einfach übernommen und löst keine
    // Ausnahme aus. Zeilen enden mit #10, ein #13 davor fällt weg.
    SetLength(mBlock, cBlockSize);
    SetLength(mChars, cLineSize);
    mCount := 0;
    mContinue := True;
    try
      repeat
        mRead := mStream.Read(mBlock[0], cBlockSize);
        mIndex := 0;
        while mContinue and (mIndex < mRead) do
        begin
          mContinue := TakeByte(mBlock[mIndex], mChars, mCount, AVisitor);
          Inc(mIndex);
        end;
      until (mRead <= 0) or not mContinue;
      if mContinue and (mCount > 0) then
      begin
        AVisitor(LineOf(mChars, mCount));
      end;
      Result := True;
    except
      on E: Exception do
      begin
        if not IsFileError(E) then
        begin
          raise;
        end;
        Result := False;
      end;
    end;
  finally
    mStream.Free;
  end;
end;

function TSbomDiskFiles.FileStamp(const AFileName: string; out AStamp: TDateTime): Boolean;
begin
  AStamp := 0;
  Result := False;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    AStamp := TFile.GetLastWriteTimeUtc(AFileName);
    Result := True;
  except
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
      AStamp := 0;
    end;
  end;
end;

end.

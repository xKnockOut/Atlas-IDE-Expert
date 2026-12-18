/// <summary>Dateizugriff des Trackers auf der lokalen Platte (IAtlasTrackerFiles); Fehler der RTL werden zu False bzw.
/// leer.</summary>
/// <remarks>
/// Dateizugriff des Trackers auf der lokalen Platte (#1455 Paket 2d), ohne VCL
/// und Open Tools API: IAtlasTrackerFiles über System.IOUtils und TFileStream.
/// Jede Methode fängt die Ausnahmen der RTL (gesperrt, keine Rechte, kein
/// Platz) und meldet sie als False, leeres Ergebnis bzw. nil. Ersetzt wird
/// über TAtlasTextFile.Replace (erst daneben schreiben, dann in einem Schritt
/// ersetzen). Erzeugt nur Atlas.IDE.Tracker.Shell.Composition (und die Tests).</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.LocalFiles;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  TAtlasTrackerLocalFiles = class(TInterfacedObject, IAtlasTrackerFiles)
  public const
    /// <summary>So lange wartet Lock zwischen zwei Versuchen.</summary>
    cLockStepMs = 25;
  public
    /// <inheritdoc/>
    function FileExists(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function FolderExists(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
    /// <inheritdoc/>
    function ReadTail(const AFileName: string; AMaxBytes: Integer; out AData: TBytes; out ACut: Boolean): Boolean;
    /// <inheritdoc/>
    function WriteText(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function ReplaceText(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    function WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    function DeleteFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function DeleteFolder(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function RemoveEmptyFolder(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function ForceFolder(const AFolder: string): Boolean;
    /// <inheritdoc/>
    function Files(const AFolder, AMask: string): TArray<string>;
    /// <inheritdoc/>
    function Folders(const AFolder: string): TArray<string>;
    /// <inheritdoc/>
    function WriteTime(const APath: string): TDateTime;
    /// <inheritdoc/>
    function Lock(const AFileName: string; AWaitMs: Integer): IInterface;
    /// <inheritdoc/>
    function Environment(const AName: string): string;
    /// <inheritdoc/>
    function TempFolder: string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Plugin.Files.TextFile;

type
  /// <summary>Hält die Sperrdatei offen, bis der letzte Verweis fällt.</summary>
  TAtlasTrackerFileLock = class(TInterfacedObject)
  private
    FStream: TStream;
  public
    constructor Create(AStream: TStream);
    destructor Destroy; override;
  end;

{ TAtlasTrackerFileLock }

constructor TAtlasTrackerFileLock.Create(AStream: TStream);
begin
  inherited Create;
  FStream := AStream;
end;

destructor TAtlasTrackerFileLock.Destroy;
begin
  FStream.Free;
  inherited;
end;

/// <summary>Höchstens AMaxBytes vom Anfang bzw. Ende lesen; ein anderes Programm darf die Datei offen halten und
/// hineinschreiben.</summary>
function ReadRange(const AFileName: string; AMaxBytes: Integer; AFromEnd: Boolean; out AData: TBytes;
  out ACut: Boolean): Boolean;
var
  mStream: TFileStream;
  mSize, mStart, mCount: Int64;
begin
  AData := nil;
  ACut := False;
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      mSize := mStream.Size;
      mCount := mSize;
      if (AMaxBytes > 0) and (mSize > AMaxBytes) then
      begin
        mCount := AMaxBytes;
      end;
      mStart := 0;
      if AFromEnd then
      begin
        mStart := mSize - mCount;
      end;
      ACut := mCount < mSize;
      SetLength(AData, mCount);
      mStream.Position := mStart;
      if mCount > 0 then
      begin
        mStream.ReadBuffer(AData[0], mCount);
      end;
    finally
      mStream.Free;
    end;
    Result := True;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      AData := nil;
      Result := False;
    end;
  end;
end;

/// <summary>DeleteFile der RTL; in den Methoden verdeckt TAtlasTrackerLocalFiles.DeleteFile den Namen.</summary>
function RemoveFile(const AFileName: string): Boolean;
begin
  Result := DeleteFile(AFileName);
end;

/// <summary>Namen der RTL als TArray&lt;string&gt;, Element für Element. Ein offenes Feld nimmt sowohl
/// TStringDynArray (Delphi) als auch TArray&lt;string&gt; (FPC-Ersatz der RTL) an.</summary>
function ToArray(const ANames: array of string): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := ANames[mIndex];
  end;
end;

{ TAtlasTrackerLocalFiles }

function TAtlasTrackerLocalFiles.FileExists(const AFileName: string): Boolean;
begin
  Result := (AFileName <> '') and TFile.Exists(AFileName);
end;

function TAtlasTrackerLocalFiles.FolderExists(const AFolder: string): Boolean;
begin
  Result := (AFolder <> '') and TDirectory.Exists(AFolder);
end;

function TAtlasTrackerLocalFiles.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    AText := TFile.ReadAllText(AFileName, TEncoding.UTF8);
    Result := True;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      AText := '';
    end;
  end;
end;

function TAtlasTrackerLocalFiles.ReadHead(const AFileName: string; AMaxBytes: Integer; out AData: TBytes): Boolean;
var
  mCut: Boolean;
begin
  Result := ReadRange(AFileName, AMaxBytes, False, AData, mCut);
end;

function TAtlasTrackerLocalFiles.ReadTail(const AFileName: string; AMaxBytes: Integer; out AData: TBytes;
  out ACut: Boolean): Boolean;
begin
  Result := ReadRange(AFileName, AMaxBytes, True, AData, ACut);
end;

function TAtlasTrackerLocalFiles.WriteText(const AFileName, AText: string): Boolean;
begin
  // BOM ausdrücklich: Die Dateien sehen auf jeder Plattform gleich aus wie bisher mit TFile.WriteAllText.
  Result := WriteBytes(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AText));
end;

function TAtlasTrackerLocalFiles.ReplaceText(const AFileName, AText: string): Boolean;
begin
  Result := False;
  if (AFileName = '') or not ForceFolder(ExtractFileDir(AFileName)) then
  begin
    Exit;
  end;
  try
    TAtlasTextFile.Replace(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AText));
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

function TAtlasTrackerLocalFiles.WriteBytes(const AFileName: string; const AData: TBytes): Boolean;
begin
  Result := False;
  if (AFileName = '') or not ForceFolder(ExtractFileDir(AFileName)) then
  begin
    Exit;
  end;
  try
    TFile.WriteAllBytes(AFileName, AData);
    Result := True;
  except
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

function TAtlasTrackerLocalFiles.DeleteFile(const AFileName: string): Boolean;
begin
  Result := not FileExists(AFileName) or RemoveFile(AFileName);
end;

function TAtlasTrackerLocalFiles.DeleteFolder(const AFolder: string): Boolean;
begin
  Result := not FolderExists(AFolder);
  if Result then
  begin
    Exit;
  end;
  try
    TDirectory.Delete(AFolder, True);
  except
    // Eine Datei ist noch offen (z. B. im Bildbetrachter): Der Ordner bleibt.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Exit(False);
    end;
  end;
  Result := not FolderExists(AFolder);
end;

function TAtlasTrackerLocalFiles.RemoveEmptyFolder(const AFolder: string): Boolean;
begin
  Result := FolderExists(AFolder) and RemoveDir(AFolder);
end;

function TAtlasTrackerLocalFiles.ForceFolder(const AFolder: string): Boolean;
begin
  Result := (AFolder <> '') and (FolderExists(AFolder) or ForceDirectories(AFolder));
end;

function TAtlasTrackerLocalFiles.Files(const AFolder, AMask: string): TArray<string>;
begin
  Result := nil;
  if not FolderExists(AFolder) then
  begin
    Exit;
  end;
  try
    Result := ToArray(TDirectory.GetFiles(AFolder, AMask));
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := nil;
    end;
  end;
end;

function TAtlasTrackerLocalFiles.Folders(const AFolder: string): TArray<string>;
begin
  Result := nil;
  if not FolderExists(AFolder) then
  begin
    Exit;
  end;
  try
    Result := ToArray(TDirectory.GetDirectories(AFolder));
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := nil;
    end;
  end;
end;

function TAtlasTrackerLocalFiles.WriteTime(const APath: string): TDateTime;
begin
  Result := 0;
  try
    if FileExists(APath) then
    begin
      Result := TFile.GetLastWriteTime(APath);
    end
    else if FolderExists(APath) then
    begin
      Result := TDirectory.GetLastWriteTime(APath);
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := 0;
    end;
  end;
end;

function TAtlasTrackerLocalFiles.Lock(const AFileName: string; AWaitMs: Integer): IInterface;
var
  mStream: TStream;
  mError: string;
begin
  Result := nil;
  if (AFileName = '') or not ForceFolder(ExtractFileDir(AFileName)) then
  begin
    Exit;
  end;
  // Nur solange ein anderer die Sperre hält, lohnt Warten; ohne Schreibrecht kommt sofort nil.
  if TTextFiles.OpenExclusive(AFileName, True, AWaitMs, cLockStepMs, mStream, mError) = TTextExclusiveOpen.Opened then
  begin
    Result := TAtlasTrackerFileLock.Create(mStream);
  end;
end;

function TAtlasTrackerLocalFiles.Environment(const AName: string): string;
begin
  Result := GetEnvironmentVariable(AName);
end;

function TAtlasTrackerLocalFiles.TempFolder: string;
begin
  Result := TPath.GetTempPath;
end;

end.

{$mode delphi}{$H+}
{$modeswitch unicodestrings}
/// <summary>Ersatz für System.Zip im Linux-Bau (#1435).</summary>
unit AtlasZip;

// Ersatz für Delphis System.Zip im Linux-Bau (#1435). Convert-ForFpc.py leitet System.Zip hierher um. FPC trunk
// bringt kein System.Zip mit, nur Zipper (paszlib). Diese Unit bietet genau die Teile, die Atlas benutzt, mit den
// Signaturen von Delphi: Archiv aus einem Stream lesen, Namen und Größen der Einträge, Eintrag als TBytes, dazu das
// Schreiben in einen Stream (für Tests).

interface

uses
  SysUtils, Classes, Zipper;

type
  /// <summary>Fehler beim Lesen oder Schreiben eines Archivs.</summary>
  EZipException = class(Exception);

  /// <summary>Zustand des Archivs wie in System.Zip.</summary>
  TZipMode = (zmClosed, zmRead, zmReadWrite, zmWrite);

  /// <summary>Angaben zu einem Eintrag; nur die Größen, die Atlas liest.</summary>
  TZipHeader = record
    CompressedSize: Int64;
    UncompressedSize: Int64;
  end;

  /// <summary>ZIP-Archiv über einem Stream.</summary>
  TZipFile = class
  private
    FMode: TZipMode;
    FStream: TStream;
    FReader: TUnZipper;
    FWriter: TZipper;
    FParts: TList;
    FTarget: TBytesStream;
    /// <summary>Gibt dem Leser den Stream des Archivs.</summary>
    procedure OpenInput(Sender: TObject; var AStream: TStream);
    /// <summary>Hält den Leser davon ab, den Stream des Aufrufers freizugeben.</summary>
    procedure KeepInput(Sender: TObject; var AStream: TStream);
    /// <summary>Lenkt einen Eintrag in den Speicher statt auf die Platte.</summary>
    procedure CreateTarget(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
    /// <summary>Hält den Leser davon ab, das Ziel freizugeben: Read liest es noch.</summary>
    procedure KeepTarget(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
    /// <summary>Leser von FileCount.</summary>
    function GetFileCount: Integer;
    /// <summary>Leser von FileName.</summary>
    function GetFileName(Index: Integer): string;
    /// <summary>Leser von FileInfo.</summary>
    function GetFileInfo(Index: Integer): TZipHeader;
  public
    /// <summary>Geschlossenes Archiv.</summary>
    constructor Create;
    /// <summary>Schließt das Archiv.</summary>
    destructor Destroy; override;
    /// <summary>Öffnet ZipFileStream zum Lesen oder Schreiben; der Stream bleibt beim Aufrufer.</summary>
    procedure Open(ZipFileStream: TStream; OpenMode: TZipMode);
    /// <summary>Schreibt ein neues Archiv in den Stream und schließt.</summary>
    procedure Close;
    /// <summary>Entpackt den Eintrag Index.</summary>
    procedure Read(Index: Integer; out Bytes: TBytes); overload;
    /// <summary>Öffnet den Eintrag Index zum Lesen; der Stream gehört dem Aufrufer.</summary>
    procedure Read(Index: Integer; out Stream: TStream; out LocalHeader: TZipHeader); overload;
    /// <summary>Merkt Data als Eintrag ArchiveFileName für Close.</summary>
    procedure Add(Data: TBytes; ArchiveFileName: string);
    /// <summary>Zahl der Einträge.</summary>
    property FileCount: Integer read GetFileCount;
    /// <summary>Name des Eintrags Index mit Ordner.</summary>
    property FileName[Index: Integer]: string read GetFileName;
    /// <summary>Größen des Eintrags Index.</summary>
    property FileInfo[Index: Integer]: TZipHeader read GetFileInfo;
  end;

implementation

constructor TZipFile.Create;
begin
  inherited Create;
  FParts := TList.Create;
end;

destructor TZipFile.Destroy;
begin
  Close;
  FParts.Free;
  inherited;
end;

procedure TZipFile.OpenInput(Sender: TObject; var AStream: TStream);
begin
  FStream.Position := 0;
  AStream := FStream;
end;

procedure TZipFile.KeepInput(Sender: TObject; var AStream: TStream);
begin
  // Der Stream gehört dem Aufrufer.
  AStream := nil;
end;

procedure TZipFile.CreateTarget(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  AStream := FTarget;
end;

procedure TZipFile.KeepTarget(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  AStream := nil;
end;

procedure TZipFile.Open(ZipFileStream: TStream; OpenMode: TZipMode);
begin
  Close;
  FStream := ZipFileStream;
  if OpenMode = zmWrite then
  begin
    FWriter := TZipper.Create;
    FMode := OpenMode;
    Exit;
  end;
  FReader := TUnZipper.Create;
  try
    FReader.OnOpenInputStream := OpenInput;
    FReader.OnCloseInputStream := KeepInput;
    FReader.OnCreateStream := CreateTarget;
    FReader.OnDoneStream := KeepTarget;
    FReader.Examine;
    FMode := zmRead;
  except
    on E: Exception do
    begin
      FreeAndNil(FReader);
      raise EZipException.Create(E.Message);
    end;
  end;
end;

procedure TZipFile.Close;
var
  mIndex: Integer;
begin
  if FMode = zmWrite then
  begin
    FWriter.SaveToStream(FStream);
  end;
  FMode := zmClosed;
  FreeAndNil(FReader);
  FreeAndNil(FWriter);
  for mIndex := 0 to FParts.Count - 1 do
  begin
    TObject(FParts[mIndex]).Free;
  end;
  FParts.Clear;
end;

procedure TZipFile.Add(Data: TBytes; ArchiveFileName: string);
var
  mPart: TBytesStream;
begin
  mPart := TBytesStream.Create(Data);
  FParts.Add(mPart);
  FWriter.Entries.AddFileEntry(mPart, ArchiveFileName);
end;

procedure TZipFile.Read(Index: Integer; out Bytes: TBytes);
var
  mNames: TStringList;
begin
  FTarget := TBytesStream.Create(nil);
  mNames := TStringList.Create;
  try
    mNames.Add(FReader.Entries[Index].ArchiveFileName);
    try
      FReader.UnZipFiles(mNames);
    except
      on E: Exception do
      begin
        raise EZipException.Create(E.Message);
      end;
    end;
    Bytes := Copy(FTarget.Bytes, 0, FTarget.Size);
  finally
    mNames.Free;
    FreeAndNil(FTarget);
  end;
end;

procedure TZipFile.Read(Index: Integer; out Stream: TStream; out LocalHeader: TZipHeader);
var
  mBytes: TBytes;
begin
  Read(Index, mBytes);
  LocalHeader := FileInfo[Index];
  Stream := TBytesStream.Create(mBytes);
end;

function TZipFile.GetFileCount: Integer;
begin
  Result := 0;
  if FReader <> nil then
  begin
    Result := FReader.Entries.Count;
  end;
end;

function TZipFile.GetFileName(Index: Integer): string;
begin
  Result := FReader.Entries[Index].ArchiveFileName;
end;

function TZipFile.GetFileInfo(Index: Integer): TZipHeader;
begin
  Result.CompressedSize := FReader.Entries[Index].CompressedSize;
  Result.UncompressedSize := FReader.Entries[Index].Size;
end;

end.

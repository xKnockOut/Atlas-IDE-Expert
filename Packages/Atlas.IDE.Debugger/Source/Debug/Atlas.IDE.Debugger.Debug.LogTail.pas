/// <summary>Logdatei beim Debuggen mitlesen, ohne IDE und VCL: neue Zeilen, Rotation und Kodierung.</summary>
/// <remarks>
/// Logdatei beim Debuggen mitlesen (#4002), ohne IDE und VCL:
/// - Start merkt das Ende der Datei; Poll liest, was seitdem dazukam, höchstens cMaxBytes je Aufruf, und öffnet die
///   Datei nur dafür. Ist sie beim Start gesperrt oder nicht lesbar, zählt ihr Ende beim ersten gelungenen Lesen: Der
///   Altbestand gehört nicht zur Sitzung.
/// - Rotation und Neuanlage: Ist die Datei kürzer als die gelesene Stelle oder stehen davor andere Bytes als beim
///   letzten Lesen (die letzten cMarkBytes), beginnt das Lesen wieder am Anfang. Zeilen, die das Programm zwischen dem
///   letzten Lesen und der Rotation schrieb, stehen nur noch in der umbenannten Datei und fehlen.
/// - Zeilen und Kodierung wie TAtlasOutputLines: je Zeile UTF-8, wenn gültig, sonst die Codepage.</remarks>
unit Atlas.IDE.Debugger.Debug.LogTail;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Processes.OutputLines,
  Atlas.IDE.Debugger.Debug.Contract.LogTail;

type
  /// <summary>Liest die neuen Zeilen einer Logdatei.</summary>
  TAtlasLogTail = class(TInterfacedObject, IAtlasLogTail)
  public const
    /// <summary>So viel liest ein Aufruf von Poll höchstens.</summary>
    cMaxBytes = 262144;
    /// <summary>So viele Bytes vor der gelesenen Stelle erkennen dieselbe Datei wieder.</summary>
    cMarkBytes = 64;
  private
    /// <summary>Vollständiger Pfad der Logdatei.</summary>
    FFileName: string;
    /// <summary>Öffnet die Datei zum Mitlesen.</summary>
    FOpen: TAtlasLogOpen;
    /// <summary>Codepage für Zeilen, die kein UTF-8 sind.</summary>
    FCodePage: Integer;
    /// <summary>Zerlegt die gelesenen Bytes in Zeilen und behält eine angefangene.</summary>
    FSplitter: TAtlasOutputLines;
    /// <summary>Bis hierher ist die Datei gelesen.</summary>
    FPosition: Int64;
    /// <summary>Die letzten Bytes vor FPosition.</summary>
    FMark: TBytes;
    /// <summary>Die nächste Zeile ist die erste der Datei und kann mit der Kennung von UTF-8 beginnen.</summary>
    FFirstLine: Boolean;
    /// <summary>Das Ende der Datei steht noch nicht fest, weil sie sich seit dem Start nicht lesen ließ.</summary>
    FFromEnd: Boolean;
    /// <summary>Beginnt am Anfang der Datei neu.</summary>
    procedure Restart;
    /// <summary>Beginnt am Ende von AStream mit ASize Bytes.</summary>
    procedure StartAtEnd(AStream: TStream; ASize: Int64);
    /// <summary>Öffnet die Datei; nil, wenn sie fehlt oder gesperrt ist.</summary>
    function OpenFile: TStream;
    /// <summary>Liest aus AStream mit ASize Bytes die Marke vor FPosition nach AMark. False, wenn die Datei sie nicht
    /// hergibt, obwohl sie lang genug ist (gerade nicht lesbar).</summary>
    function TryReadMark(AStream: TStream; ASize: Int64; out AMark: TBytes): Boolean;
    /// <summary>Merkt die letzten Bytes aus FMark und den ACount Bytes in ABytes.</summary>
    procedure Remember(const ABytes: TBytes; ACount: Integer);
  public
    /// <summary>Verfolgt AFileName, geöffnet über AOpen; ACodePage für Zeilen ohne gültiges UTF-8.</summary>
    constructor Create(const AFileName: string; const AOpen: TAtlasLogOpen; ACodePage: Integer);
    /// <summary>Gibt die Zerlegung frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    function Poll(out ALines: TArray<string>): Boolean;
    /// <inheritdoc/>
    function Flush: TArray<string>;
    /// <inheritdoc/>
    function FileName: string;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Kennung von UTF-8 am Anfang der Datei, als Zeichen gelesen.</summary>
  cByteOrderMark = #$FEFF;

/// <summary>ACount Bytes ab APosition aus AStream; weniger, wenn die Datei vorher endet oder nicht lesbar ist.
/// </summary>
function ReadAt(AStream: TStream; APosition: Int64; ACount: Integer): TBytes;
var
  mRead: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  if ACount > 0 then
  begin
    AStream.Position := APosition;
    mRead := AStream.Read(Result[0], ACount);
    SetLength(Result, Max(0, mRead));
  end;
end;

/// <summary>Stehen in ALeft und ARight dieselben Bytes?</summary>
function SameBytes(const ALeft, ARight: TBytes): Boolean;
begin
  Result := (Length(ALeft) = Length(ARight)) and
    ((ALeft = nil) or CompareMem(@ALeft[0], @ARight[0], Length(ALeft)));
end;

{ TAtlasLogTail }

constructor TAtlasLogTail.Create(const AFileName: string; const AOpen: TAtlasLogOpen; ACodePage: Integer);
begin
  inherited Create;
  FFileName := AFileName;
  FOpen := AOpen;
  FCodePage := ACodePage;
  Restart;
end;

destructor TAtlasLogTail.Destroy;
begin
  FreeAndNil(FSplitter);
  inherited Destroy;
end;

function TAtlasLogTail.FileName: string;
begin
  Result := FFileName;
end;

procedure TAtlasLogTail.Restart;
begin
  FreeAndNil(FSplitter);
  FSplitter := TAtlasOutputLines.Create(FCodePage);
  FPosition := 0;
  FMark := nil;
  FFirstLine := True;
end;

procedure TAtlasLogTail.StartAtEnd(AStream: TStream; ASize: Int64);
begin
  FFromEnd := False;
  FPosition := ASize;
  FMark := ReadAt(AStream, Max(0, FPosition - cMarkBytes), Min(cMarkBytes, FPosition));
  FFirstLine := FPosition = 0;
end;

function TAtlasLogTail.OpenFile: TStream;
var
  mMissing: Boolean;
begin
  Result := FOpen(FFileName, mMissing);
  if (Result = nil) and mMissing then
  begin
    // Was nach dem Start erst entsteht, ist ganz neu.
    FFromEnd := False;
  end;
end;

procedure TAtlasLogTail.Start;
var
  mStream: TStream;
  mSize: Int64;
begin
  Restart;
  FFromEnd := True;
  mStream := OpenFile;
  if mStream = nil then
  begin
    Exit;
  end;
  try
    mSize := mStream.Size;
    if mSize >= 0 then
    begin
      StartAtEnd(mStream, mSize);
    end;
  finally
    mStream.Free;
  end;
end;

function TAtlasLogTail.TryReadMark(AStream: TStream; ASize: Int64; out AMark: TBytes): Boolean;
begin
  AMark := nil;
  Result := True;
  if ASize >= FPosition then
  begin
    AMark := ReadAt(AStream, FPosition - Length(FMark), Length(FMark));
    Result := Length(AMark) = Length(FMark);
  end;
end;

procedure TAtlasLogTail.Remember(const ABytes: TBytes; ACount: Integer);
begin
  FMark := FMark + Copy(ABytes, Max(0, ACount - cMarkBytes), cMarkBytes);
  if Length(FMark) > cMarkBytes then
  begin
    FMark := Copy(FMark, Length(FMark) - cMarkBytes, cMarkBytes);
  end;
end;

function TAtlasLogTail.Poll(out ALines: TArray<string>): Boolean;
var
  mStream: TStream;
  mSize: Int64;
  mMark, mBytes: TBytes;
  mNew: TArray<string>;
begin
  Result := False;
  ALines := nil;
  mStream := OpenFile;
  if mStream = nil then
  begin
    Exit;
  end;
  try
    // Einmal gefragt: Die Datei kann während des Lesens wachsen oder geleert werden.
    mSize := mStream.Size;
    // Eine gescheiterte Abfrage (-1) ist keine kürzere, also neue Datei.
    if (mSize < 0) or not TryReadMark(mStream, mSize, mMark) then
    begin
      Exit;
    end;
    if FFromEnd then
    begin
      StartAtEnd(mStream, mSize);
      Exit;
    end;
    if (mSize < FPosition) or not SameBytes(FMark, mMark) then
    begin
      // Rotiert oder neu angelegt: Was von der alten Datei noch angefangen war, ist jetzt vollständig.
      ALines := Flush;
      Restart;
    end;
    mBytes := ReadAt(mStream, FPosition, Max(0, Min(cMaxBytes, mSize - FPosition)));
    Inc(FPosition, Length(mBytes));
    Result := (mBytes <> nil) and (mSize > FPosition);
  finally
    mStream.Free;
  end;
  Remember(mBytes, Length(mBytes));
  mNew := FSplitter.Feed(mBytes, Length(mBytes));
  if FFirstLine and (mNew <> nil) then
  begin
    FFirstLine := False;
    if mNew[0].StartsWith(cByteOrderMark) then
    begin
      Delete(mNew[0], 1, 1);
    end;
  end;
  ALines := ALines + mNew;
end;

function TAtlasLogTail.Flush: TArray<string>;
begin
  Result := FSplitter.Flush;
end;

end.

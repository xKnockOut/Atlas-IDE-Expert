/// <summary>Logdatei beim Debuggen mitlesen, ohne IDE und VCL: neue Zeilen, Rotation und Kodierung.</summary>
/// <remarks>
/// Logdatei beim Debuggen mitlesen (#4002), ohne IDE und VCL:
/// - Start merkt das Ende der Datei; Poll liest, was seitdem dazukam, höchstens cMaxBytes je Aufruf, und öffnet die
///   Datei nur dafür. Ist sie beim Start gesperrt, zählt die Größe, die sich ohne Öffnen ergibt; fehlt auch die, ihr
///   Ende beim ersten gelungenen Lesen: Der Altbestand gehört nicht zur Sitzung.
/// - Größe und Schreibzeit fragt Poll zuerst, ohne die Datei zu öffnen; sind sie wie beim letzten Lesen, bleibt sie zu
///   (#4308). Sonst träfe jeder Takt ein Programm, das sein Log je Meldung ohne Freigabe öffnet. Netzlaufwerke können
///   beides um einige Sekunden verspätet nennen; das letzte Lesen (ReadAnyway) verlässt sich deshalb nicht darauf.
/// - Rotation und Neuanlage: Ist die Datei kürzer als die gelesene Stelle oder stehen davor andere Bytes als beim
///   letzten Lesen (die letzten cMarkBytes), beginnt das Lesen wieder am Anfang. Zeilen, die das Programm zwischen dem
///   letzten Lesen und der Rotation schrieb, stehen nur noch in der umbenannten Datei und fehlen.
/// - Neu geschrieben mit demselben Anfang (feste Startzeilen ohne Zeit): Solange seit dem Start nichts dazukam, zählen
///   auch Schreibzeit und Kennung der Datei. Danach nicht mehr, denn Windows setzt die Schreibzeit beim Schließen noch
///   einmal. Ist dieselbe Datei neu geschrieben und beim ersten Lesen schon länger, sieht das wie Anhängen aus: Dann
///   fehlt der gleiche Anfang.
/// - Zeilen und Kodierung wie TAtlasOutputLines: je Zeile UTF-8, wenn gültig, sonst die Codepage.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.LogTail;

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
    /// <summary>Nennt Größe und Schreibzeit, ohne zu öffnen.</summary>
    FLook: TAtlasLogLook;
    /// <summary>Größe und Schreibzeit vor dem letzten Lesen bis zum Ende; nur mit FReadToEnd gültig.</summary>
    FSight: TAtlasLogSight;
    /// <summary>Die Datei ist mit dem Stand FSight zu Ende gelesen.</summary>
    FReadToEnd: Boolean;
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
    /// <summary>Schreibzeit und Kennung der Datei beim Start.</summary>
    FStamp: TAtlasLogStamp;
    /// <summary>Seit dem Start ist nichts gelesen: Vor FPosition steht nur der Altbestand.</summary>
    FOnlyOld: Boolean;
    /// <summary>Beginnt am Anfang der Datei neu.</summary>
    procedure Restart;
    /// <summary>Beginnt in AStream hinter dem Altbestand von ASize Bytes; AStamp gehört zu dieser Datei.</summary>
    procedure StartAtEnd(AStream: TStream; ASize: Int64; const AStamp: TAtlasLogStamp);
    /// <summary>Beginnt hinter dem Altbestand ASight, ohne die Datei gelesen zu haben.</summary>
    procedure StartBehind(const ASight: TAtlasLogSight);
    /// <summary>Sieht die Datei mit ASight aus wie beim letzten Lesen bis zum Ende?</summary>
    function Unchanged(const ASight: TAtlasLogSight): Boolean;
    /// <summary>Liest den nächsten Abschnitt ab FPosition nach ABytes und beginnt neu, wenn es eine andere Datei ist;
    /// ALines sind dann die angefangenen Zeilen der alten. True, wenn die Datei bis zum Ende gelesen ist; AMore, wenn
    /// sofort noch etwas zu lesen ist.</summary>
    function TryReadNew(out ABytes: TBytes; out ALines: TArray<string>; out AMore: Boolean): Boolean;
    /// <summary>Zerlegt ABytes in Zeilen, ohne die Kennung von UTF-8 am Anfang der Datei.</summary>
    function LinesOf(const ABytes: TBytes): TArray<string>;
    /// <summary>Öffnet die Datei; nil, wenn sie fehlt oder gesperrt ist.</summary>
    function OpenFile(out AStamp: TAtlasLogStamp): TStream;
    /// <summary>Hat das Programm den Altbestand mit demselben Inhalt neu geschrieben? ASize und AStamp gehören zur
    /// Datei von jetzt; Angaben, die fehlen, zählen nicht.</summary>
    function OldWrittenAgain(ASize: Int64; const AStamp: TAtlasLogStamp): Boolean;
    /// <summary>Ist die Datei mit ASize Bytes, AMark vor FPosition und AStamp eine andere als beim letzten Lesen?
    /// </summary>
    function IsNewFile(ASize: Int64; const AMark: TBytes; const AStamp: TAtlasLogStamp): Boolean;
    /// <summary>Liest aus AStream mit ASize Bytes die Marke vor FPosition nach AMark. False, wenn die Datei sie nicht
    /// hergibt, obwohl sie lang genug ist (gerade nicht lesbar).</summary>
    function TryReadMark(AStream: TStream; ASize: Int64; out AMark: TBytes): Boolean;
    /// <summary>Merkt die letzten Bytes aus FMark und den ACount Bytes in ABytes.</summary>
    procedure Remember(const ABytes: TBytes; ACount: Integer);
  public
    /// <summary>Verfolgt AFileName, geöffnet über AOpen, vorher angesehen über ALook; ACodePage für Zeilen ohne
    /// gültiges UTF-8.</summary>
    constructor Create(const AFileName: string; const AOpen: TAtlasLogOpen; const ALook: TAtlasLogLook;
      ACodePage: Integer);
    /// <summary>Gibt die Zerlegung frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    function Poll(out ALines: TArray<string>): Boolean;
    /// <inheritdoc/>
    procedure ReadAnyway;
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

constructor TAtlasLogTail.Create(const AFileName: string; const AOpen: TAtlasLogOpen; const ALook: TAtlasLogLook;
  ACodePage: Integer);
begin
  inherited Create;
  FFileName := AFileName;
  FOpen := AOpen;
  FLook := ALook;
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
  FOnlyOld := False;
  FReadToEnd := False;
end;

procedure TAtlasLogTail.ReadAnyway;
begin
  FReadToEnd := False;
end;

procedure TAtlasLogTail.StartBehind(const ASight: TAtlasLogSight);
begin
  FFromEnd := False;
  // Ohne Schreibzeit: Schließt ein anderes Programm die Datei, ändert Windows sie, ohne dass etwas neu ist.
  FStamp := Default(TAtlasLogStamp);
  FOnlyOld := True;
  FPosition := ASight.Size;
  // Die Bytes davor sind unbekannt: Bis zum ersten Lesen fällt nur eine kürzere Datei als neue auf.
  FMark := nil;
  FFirstLine := FPosition = 0;
end;

procedure TAtlasLogTail.StartAtEnd(AStream: TStream; ASize: Int64; const AStamp: TAtlasLogStamp);
begin
  FFromEnd := False;
  FStamp := AStamp;
  FOnlyOld := True;
  FPosition := ASize;
  FMark := ReadAt(AStream, Max(0, FPosition - cMarkBytes), Min(cMarkBytes, FPosition));
  FFirstLine := FPosition = 0;
end;

function TAtlasLogTail.OpenFile(out AStamp: TAtlasLogStamp): TStream;
var
  mMissing: Boolean;
begin
  Result := FOpen(FFileName, mMissing, AStamp);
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
  mStamp: TAtlasLogStamp;
  mSight: TAtlasLogSight;
  mLooked: Boolean;
begin
  Restart;
  FFromEnd := True;
  // Vor dem Öffnen angesehen: Auf einem langsamen Laufwerk schreibt das Programm schon, bis die Datei offen ist.
  mLooked := FLook(FFileName, mSight);
  mStream := OpenFile(mStamp);
  if mStream = nil then
  begin
    if mLooked and FFromEnd then
    begin
      StartBehind(mSight);
    end;
    Exit;
  end;
  try
    mSize := mStream.Size;
    if mLooked and (mSight.Size < mSize) then
    begin
      mSize := mSight.Size;
    end;
    if mSize >= 0 then
    begin
      StartAtEnd(mStream, mSize, mStamp);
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

function TAtlasLogTail.OldWrittenAgain(ASize: Int64; const AStamp: TAtlasLogStamp): Boolean;
var
  mWritten, mOtherFile: Boolean;
begin
  mWritten := (FStamp.Written <> 0) and (AStamp.Written <> 0) and (AStamp.Written <> FStamp.Written);
  mOtherFile := (FStamp.FileId <> 0) and (AStamp.FileId <> 0) and (AStamp.FileId <> FStamp.FileId);
  // Dieselbe Datei mit neuer Schreibzeit und mehr Bytes ist der Normalfall: Das Programm hat angehängt.
  Result := FOnlyOld and mWritten and (mOtherFile or (ASize = FPosition));
end;

function TAtlasLogTail.IsNewFile(ASize: Int64; const AMark: TBytes; const AStamp: TAtlasLogStamp): Boolean;
begin
  Result := (ASize < FPosition) or not SameBytes(FMark, AMark) or OldWrittenAgain(ASize, AStamp);
end;

function TAtlasLogTail.Unchanged(const ASight: TAtlasLogSight): Boolean;
begin
  Result := FReadToEnd and (ASight.Size = FSight.Size) and (ASight.Written = FSight.Written);
end;

function TAtlasLogTail.TryReadNew(out ABytes: TBytes; out ALines: TArray<string>; out AMore: Boolean): Boolean;
var
  mStream: TStream;
  mStamp: TAtlasLogStamp;
  mSize: Int64;
  mMark: TBytes;
begin
  ABytes := nil;
  ALines := nil;
  AMore := False;
  Result := False;
  mStream := OpenFile(mStamp);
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
      StartAtEnd(mStream, mSize, mStamp);
      Exit;
    end;
    if IsNewFile(mSize, mMark, mStamp) then
    begin
      // Rotiert oder neu angelegt: Was von der alten Datei noch angefangen war, ist jetzt vollständig.
      ALines := Flush;
      Restart;
    end;
    ABytes := ReadAt(mStream, FPosition, Max(0, Min(cMaxBytes, mSize - FPosition)));
    Inc(FPosition, Length(ABytes));
    FOnlyOld := FOnlyOld and (ABytes = nil);
    AMore := (ABytes <> nil) and (mSize > FPosition);
    Result := mSize = FPosition;
  finally
    mStream.Free;
  end;
  Remember(ABytes, Length(ABytes));
end;

function TAtlasLogTail.LinesOf(const ABytes: TBytes): TArray<string>;
begin
  Result := FSplitter.Feed(ABytes, Length(ABytes));
  if FFirstLine and (Result <> nil) then
  begin
    FFirstLine := False;
    if Result[0].StartsWith(cByteOrderMark) then
    begin
      Delete(Result[0], 1, 1);
    end;
  end;
end;

function TAtlasLogTail.Poll(out ALines: TArray<string>): Boolean;
var
  mSight: TAtlasLogSight;
  mLooked: Boolean;
  mBytes: TBytes;
begin
  Result := False;
  ALines := nil;
  // Vor dem Öffnen angesehen: Was danach dazukommt, sieht beim nächsten Aufruf anders aus.
  mLooked := FLook(FFileName, mSight);
  if mLooked and Unchanged(mSight) then
  begin
    Exit;
  end;
  FReadToEnd := False;
  FReadToEnd := TryReadNew(mBytes, ALines, Result) and mLooked;
  FSight := mSight;
  ALines := ALines + LinesOf(mBytes);
end;

function TAtlasLogTail.Flush: TArray<string>;
begin
  Result := FSplitter.Flush;
end;

end.

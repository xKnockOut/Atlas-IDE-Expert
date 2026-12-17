/// <summary>Entpackt Deflate-Daten (RFC 1951) ohne Bibliothek und ohne Windows, gleich unter Delphi und Free
/// Pascal.</summary>
/// <remarks>
/// Entpackt Deflate-Daten (RFC 1951), wie sie in ZIP-Dateien stehen, ohne Bibliothek und ohne Windows (gemeinsam
/// für Server und Plugin). Die RTL von Delphi (System.ZLib) und von Free Pascal (ZStream) unterscheiden sich in
/// Aufbau und Fenstergröße; der Server liest Diagnosepakete (#3636) aber unter beiden Compilern und in der Cloud
/// unter Linux, deshalb liest eine eigene Fassung den Strom. Der Aufbau der Huffman-Tabellen folgt dem
/// Referenzleser puff von Mark Adler: erst die Zahl der Codes je Länge, dann die Symbole nach Länge geordnet.
/// Fehlerhafte oder abgeschnittene Daten und Ausgaben über dem Limit ergeben False, nie eine Ausnahme.</remarks>
unit Atlas.Text.Inflate;

interface

uses
  System.SysUtils;

type
  TInflate = class
  public const
    /// <summary>Größte Ausgabe, die TryRun ohne eigenes Limit erzeugt (Schutz vor gepackten Bomben).</summary>
    cDefaultMaxSize = 128 * 1024 * 1024;
  public
    /// <summary>Entpackt ALength Bytes ab AStart in ASource als rohen Deflate-Strom (ohne zlib-Kopf). AMaxSize
    /// begrenzt die Ausgabe; False bei fehlerhaften oder abgeschnittenen Daten und über dem Limit.</summary>
    class function TryRun(const ASource: TBytes; AStart, ALength, AMaxSize: Integer;
      out AOutput: TBytes): Boolean; static;
  end;

implementation

const
  cMaxBits = 15;
  cLiteralCodes = 288;
  cDistanceCodes = 30;
  cMaxCodes = 320;
  cEndOfBlock = 256;
  cFirstLength = 257;
  cLengthSymbols = 29;
  cStoredBlock = 0;
  cFixedBlock = 1;
  cDynamicBlock = 2;
  cByteBits = 8;
  cFixedLiteralEight = 143;
  cFixedLiteralNine = 255;
  cFixedLiteralSeven = 279;
  cFixedEightBits = 8;
  cFixedNineBits = 9;
  cFixedSevenBits = 7;
  cFixedDistanceBits = 5;
  cStoredHeaderSize = 4;
  cLiteralCountBits = 5;
  cDistanceCountBits = 5;
  cCodeCountBits = 4;
  cCodeLengthBits = 3;
  cMinCodeCount = 4;
  cRepeatPrevious = 16;
  cRepeatZeroShort = 17;
  cRepeatPreviousBits = 2;
  cRepeatZeroShortBits = 3;
  cRepeatLongBits = 7;
  cRepeatShortBase = 3;
  cRepeatLongBase = 11;
  cMinBuffer = 4096;
  cCodeLengthOrder: array[0..18] of Byte = (16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15);
  cLengthBase: array[0..28] of Word = (3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67,
    83, 99, 115, 131, 163, 195, 227, 258);
  cLengthExtra: array[0..28] of Byte = (0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5,
    5, 5, 0);
  cDistanceBase: array[0..29] of Word = (1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769,
    1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577);
  cDistanceExtra: array[0..29] of Byte = (0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11,
    11, 12, 12, 13, 13);

type
  /// <summary>Canonische Huffman-Tabelle: Zahl der Codes je Länge und die Symbole nach Länge geordnet.</summary>
  THuffman = record
    Count: array[0..cMaxBits] of Integer;
    Symbol: array[0..cLiteralCodes - 1] of Integer;
  end;

  TInflateState = record
    Source: TBytes;
    Position: Integer;
    Stop: Integer;
    BitBuffer: Cardinal;
    BitCount: Integer;
    Output: TBytes;
    OutputLength: Integer;
    MaxSize: Integer;
    function Bits(ANeed: Integer; out AValue: Integer): Boolean;
    function Emit(AValue: Byte): Boolean;
    function Decode(const ATable: THuffman; out ASymbol: Integer): Boolean;
    function CopyBack(ALength, ADistance: Integer): Boolean;
  end;

{ TInflateState }

function TInflateState.Bits(ANeed: Integer; out AValue: Integer): Boolean;
begin
  Result := False;
  AValue := 0;
  while BitCount < ANeed do
  begin
    if Position >= Stop then
    begin
      Exit;
    end;
    BitBuffer := BitBuffer or (Cardinal(Source[Position]) shl BitCount);
    Inc(Position);
    Inc(BitCount, cByteBits);
  end;
  AValue := Integer(BitBuffer and ((Cardinal(1) shl ANeed) - 1));
  BitBuffer := BitBuffer shr ANeed;
  Dec(BitCount, ANeed);
  Result := True;
end;

function TInflateState.Emit(AValue: Byte): Boolean;
var
  mSize: Integer;
begin
  Result := OutputLength < MaxSize;
  if not Result then
  begin
    Exit;
  end;
  if OutputLength >= Length(Output) then
  begin
    mSize := Length(Output) * 2;
    if mSize < cMinBuffer then
    begin
      mSize := cMinBuffer;
    end;
    if (mSize > MaxSize) or (mSize < 0) then
    begin
      mSize := MaxSize;
    end;
    SetLength(Output, mSize);
  end;
  Output[OutputLength] := AValue;
  Inc(OutputLength);
end;

function TInflateState.Decode(const ATable: THuffman; out ASymbol: Integer): Boolean;
var
  mLength, mCode, mFirst, mIndex, mCount, mBit: Integer;
begin
  Result := False;
  ASymbol := -1;
  mCode := 0;
  mFirst := 0;
  mIndex := 0;
  for mLength := 1 to cMaxBits do
  begin
    if not Bits(1, mBit) then
    begin
      Exit;
    end;
    mCode := mCode or mBit;
    mCount := ATable.Count[mLength];
    if mCode - mFirst < mCount then
    begin
      ASymbol := ATable.Symbol[mIndex + (mCode - mFirst)];
      Result := True;
      Exit;
    end;
    Inc(mIndex, mCount);
    Inc(mFirst, mCount);
    mFirst := mFirst shl 1;
    mCode := mCode shl 1;
  end;
end;

function TInflateState.CopyBack(ALength, ADistance: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := ADistance <= OutputLength;
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 1 to ALength do
  begin
    if not Emit(Output[OutputLength - ADistance]) then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

/// <summary>Baut ATable aus den ACount Längen ab ALengths[AStart]; Ergebnis: 0 vollständig, kleiner 0 überzeichnet,
/// größer 0 unvollständig.</summary>
function Construct(var ATable: THuffman; const ALengths: TArray<Integer>; AStart, ACount: Integer): Integer;
var
  mOffsets: array[0..cMaxBits] of Integer;
  mIndex, mLength, mLeft: Integer;
begin
  for mLength := 0 to cMaxBits do
  begin
    ATable.Count[mLength] := 0;
  end;
  for mIndex := 0 to ACount - 1 do
  begin
    Inc(ATable.Count[ALengths[AStart + mIndex]]);
  end;
  Result := 0;
  if ATable.Count[0] = ACount then
  begin
    Exit;
  end;
  mLeft := 1;
  for mLength := 1 to cMaxBits do
  begin
    mLeft := mLeft shl 1;
    Dec(mLeft, ATable.Count[mLength]);
    if mLeft < 0 then
    begin
      Result := mLeft;
      Exit;
    end;
  end;
  mOffsets[1] := 0;
  for mLength := 1 to cMaxBits - 1 do
  begin
    mOffsets[mLength + 1] := mOffsets[mLength] + ATable.Count[mLength];
  end;
  for mIndex := 0 to ACount - 1 do
  begin
    mLength := ALengths[AStart + mIndex];
    if mLength <> 0 then
    begin
      ATable.Symbol[mOffsets[mLength]] := mIndex;
      Inc(mOffsets[mLength]);
    end;
  end;
  Result := mLeft;
end;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang eines Schritts in einem Block mit Längen- und Abstandscodes.</summary>
  TCodeStep = (More, Finished, Failed);
{$SCOPEDENUMS OFF}

/// <summary>Kopiert eine Wiederholung: ASymbol ist ein Längensymbol, danach folgt der Abstand.</summary>
function CopyMatch(var AState: TInflateState; ASymbol: Integer; const ADistances: THuffman): Boolean;
var
  mSymbol, mExtra, mLength: Integer;
begin
  Result := False;
  Dec(ASymbol, cFirstLength);
  if (ASymbol >= cLengthSymbols) or not AState.Bits(cLengthExtra[ASymbol], mExtra) then
  begin
    Exit;
  end;
  mLength := cLengthBase[ASymbol] + mExtra;
  if not AState.Decode(ADistances, mSymbol) or (mSymbol >= cDistanceCodes) or
    not AState.Bits(cDistanceExtra[mSymbol], mExtra) then
  begin
    Exit;
  end;
  Result := AState.CopyBack(mLength, cDistanceBase[mSymbol] + mExtra);
end;

/// <summary>Ein Symbol: Zeichen ausgeben, Block beenden oder eine Wiederholung kopieren.</summary>
function CodeStep(var AState: TInflateState; const ALiterals, ADistances: THuffman): TCodeStep;
var
  mSymbol: Integer;
begin
  Result := TCodeStep.Failed;
  if not AState.Decode(ALiterals, mSymbol) then
  begin
    Exit;
  end;
  if mSymbol < cEndOfBlock then
  begin
    if AState.Emit(Byte(mSymbol)) then
    begin
      Result := TCodeStep.More;
    end;
  end
  else if mSymbol = cEndOfBlock then
  begin
    Result := TCodeStep.Finished;
  end
  else if CopyMatch(AState, mSymbol, ADistances) then
  begin
    Result := TCodeStep.More;
  end;
end;

/// <summary>Liest einen Block mit Längen-/Abstandscodes bis zum Ende des Blocks.</summary>
function RunCodes(var AState: TInflateState; const ALiterals, ADistances: THuffman): Boolean;
var
  mStep: TCodeStep;
begin
  repeat
    mStep := CodeStep(AState, ALiterals, ADistances);
  until mStep <> TCodeStep.More;
  Result := mStep = TCodeStep.Finished;
end;

/// <summary>Zwei Bytes ab AOffset, niederwertiges zuerst.</summary>
function LittleWord(const ASource: TBytes; AOffset: Integer): Integer;
begin
  Result := Integer(ASource[AOffset]) or (Integer(ASource[AOffset + 1]) shl cByteBits);
end;

function RunStored(var AState: TInflateState): Boolean;
var
  mLength, mComplement, mIndex: Integer;
begin
  Result := False;
  // Rest des angefangenen Bytes verwerfen: LEN und NLEN beginnen an einer Bytegrenze.
  AState.BitBuffer := 0;
  AState.BitCount := 0;
  if AState.Position + cStoredHeaderSize > AState.Stop then
  begin
    Exit;
  end;
  mLength := LittleWord(AState.Source, AState.Position);
  mComplement := LittleWord(AState.Source, AState.Position + 2);
  Inc(AState.Position, cStoredHeaderSize);
  if (mLength <> ((not mComplement) and $FFFF)) or (AState.Position + mLength > AState.Stop) then
  begin
    Exit;
  end;
  for mIndex := 0 to mLength - 1 do
  begin
    if not AState.Emit(AState.Source[AState.Position + mIndex]) then
    begin
      Exit;
    end;
  end;
  Inc(AState.Position, mLength);
  Result := True;
end;

/// <summary>Länge des Codes von ASymbol in der festen Tabelle des Blocktyps 1.</summary>
function FixedLength(ASymbol: Integer): Integer;
begin
  if ASymbol <= cFixedLiteralEight then
  begin
    Result := cFixedEightBits;
  end
  else if ASymbol <= cFixedLiteralNine then
  begin
    Result := cFixedNineBits;
  end
  else if ASymbol <= cFixedLiteralSeven then
  begin
    Result := cFixedSevenBits;
  end
  else
  begin
    Result := cFixedEightBits;
  end;
end;

function RunFixed(var AState: TInflateState): Boolean;
var
  mLengths: TArray<Integer>;
  mLiterals, mDistances: THuffman;
  mIndex: Integer;
begin
  SetLength(mLengths, cLiteralCodes);
  for mIndex := 0 to cLiteralCodes - 1 do
  begin
    mLengths[mIndex] := FixedLength(mIndex);
  end;
  Construct(mLiterals, mLengths, 0, cLiteralCodes);
  SetLength(mLengths, cDistanceCodes);
  for mIndex := 0 to cDistanceCodes - 1 do
  begin
    mLengths[mIndex] := cFixedDistanceBits;
  end;
  Construct(mDistances, mLengths, 0, cDistanceCodes);
  Result := RunCodes(AState, mLiterals, mDistances);
end;

/// <summary>Zahl der Wiederholungen nach dem Symbol ASymbol (16, 17 oder 18) der Längencodes; liest die
/// Zusatzbits.</summary>
function RepeatCount(var AState: TInflateState; ASymbol: Integer; out ACount: Integer): Boolean;
var
  mExtra, mBits, mBase: Integer;
begin
  mBase := cRepeatLongBase;
  mBits := cRepeatLongBits;
  if ASymbol = cRepeatPrevious then
  begin
    mBase := cRepeatShortBase;
    mBits := cRepeatPreviousBits;
  end
  else if ASymbol = cRepeatZeroShort then
  begin
    mBase := cRepeatShortBase;
    mBits := cRepeatZeroShortBits;
  end;
  Result := AState.Bits(mBits, mExtra);
  ACount := mBase + mExtra;
end;

/// <summary>Trägt die Wiederholung nach ASymbol (16: letzte Länge, 17 und 18: null) ab AIndex ein.</summary>
function AddRepeat(var AState: TInflateState; ASymbol, ACount: Integer; var ALengths: TArray<Integer>;
  var AIndex: Integer): Boolean;
var
  mRepeat, mValue: Integer;
begin
  Result := False;
  if (ASymbol = cRepeatPrevious) and (AIndex = 0) then
  begin
    Exit;
  end;
  if not RepeatCount(AState, ASymbol, mRepeat) or (AIndex + mRepeat > ACount) then
  begin
    Exit;
  end;
  mValue := 0;
  if ASymbol = cRepeatPrevious then
  begin
    mValue := ALengths[AIndex - 1];
  end;
  while mRepeat > 0 do
  begin
    ALengths[AIndex] := mValue;
    Inc(AIndex);
    Dec(mRepeat);
  end;
  Result := True;
end;

/// <summary>Liest die Längen der Codes eines dynamischen Blocks (selbst mit Huffman gepackt).</summary>
function ReadCodeLengths(var AState: TInflateState; const ALengthCodes: THuffman; ACount: Integer;
  var ALengths: TArray<Integer>): Boolean;
var
  mIndex, mSymbol: Integer;
begin
  Result := True;
  mIndex := 0;
  while Result and (mIndex < ACount) do
  begin
    Result := AState.Decode(ALengthCodes, mSymbol);
    if Result and (mSymbol < cRepeatPrevious) then
    begin
      ALengths[mIndex] := mSymbol;
      Inc(mIndex);
    end
    else if Result then
    begin
      Result := AddRepeat(AState, mSymbol, ACount, ALengths, mIndex);
    end;
  end;
end;

type
  /// <summary>Kopf eines dynamischen Blocks: Zahl der Literal-, Abstands- und Längencodes.</summary>
  TDynamicCounts = record
    Literals: Integer;
    Distances: Integer;
    Codes: Integer;
  end;

function ReadCounts(var AState: TInflateState; out ACounts: TDynamicCounts): Boolean;
begin
  ACounts := Default(TDynamicCounts);
  Result := AState.Bits(cLiteralCountBits, ACounts.Literals) and AState.Bits(cDistanceCountBits, ACounts.Distances) and
    AState.Bits(cCodeCountBits, ACounts.Codes);
  Inc(ACounts.Literals, cFirstLength);
  Inc(ACounts.Distances);
  Inc(ACounts.Codes, cMinCodeCount);
  Result := Result and (ACounts.Literals <= cLiteralCodes) and (ACounts.Distances <= cDistanceCodes);
end;

/// <summary>Liest die ACodeCount Längen der Längencodes (in der Reihenfolge cCodeLengthOrder) und baut ATable.
/// </summary>
function ReadLengthCodes(var AState: TInflateState; ACodeCount: Integer; var ALengths: TArray<Integer>;
  out ATable: THuffman): Boolean;
var
  mIndex, mValue: Integer;
begin
  Result := False;
  for mIndex := 0 to ACodeCount - 1 do
  begin
    if not AState.Bits(cCodeLengthBits, mValue) then
    begin
      Exit;
    end;
    ALengths[cCodeLengthOrder[mIndex]] := mValue;
  end;
  Result := Construct(ATable, ALengths, 0, Length(cCodeLengthOrder)) = 0;
end;

/// <summary>Baut ATable; unvollständig ist nur der Sonderfall mit einem einzigen Code erlaubt.</summary>
function BuildTable(var ATable: THuffman; const ALengths: TArray<Integer>; AStart, ACount: Integer): Boolean;
var
  mState: Integer;
begin
  mState := Construct(ATable, ALengths, AStart, ACount);
  Result := (mState = 0) or ((mState > 0) and (ACount - ATable.Count[0] = 1));
end;

function RunDynamic(var AState: TInflateState): Boolean;
var
  mCounts: TDynamicCounts;
  mLengths: TArray<Integer>;
  mLengthCodes, mLiterals, mDistances: THuffman;
begin
  Result := False;
  if not ReadCounts(AState, mCounts) then
  begin
    Exit;
  end;
  SetLength(mLengths, cMaxCodes);
  if not ReadLengthCodes(AState, mCounts.Codes, mLengths, mLengthCodes) or
    not ReadCodeLengths(AState, mLengthCodes, mCounts.Literals + mCounts.Distances, mLengths) or
    (mLengths[cEndOfBlock] = 0) then
  begin
    Exit;
  end;
  if BuildTable(mLiterals, mLengths, 0, mCounts.Literals) and
    BuildTable(mDistances, mLengths, mCounts.Literals, mCounts.Distances) then
  begin
    Result := RunCodes(AState, mLiterals, mDistances);
  end;
end;

function RunBlock(var AState: TInflateState; AType: Integer): Boolean;
begin
  case AType of
    cStoredBlock:
      Result := RunStored(AState);
    cFixedBlock:
      Result := RunFixed(AState);
    cDynamicBlock:
      Result := RunDynamic(AState);
  else
    Result := False;
  end;
end;

{ TInflate }

class function TInflate.TryRun(const ASource: TBytes; AStart, ALength, AMaxSize: Integer;
  out AOutput: TBytes): Boolean;
var
  mState: TInflateState;
  mLast, mType: Integer;
begin
  AOutput := nil;
  Result := False;
  if (AStart < 0) or (ALength < 0) or (AStart + ALength > Length(ASource)) or (AMaxSize < 0) then
  begin
    Exit;
  end;
  mState := Default(TInflateState);
  mState.Source := ASource;
  mState.Position := AStart;
  mState.Stop := AStart + ALength;
  mState.MaxSize := AMaxSize;
  repeat
    if not mState.Bits(1, mLast) or not mState.Bits(2, mType) or not RunBlock(mState, mType) then
    begin
      Exit;
    end;
  until mLast = 1;
  SetLength(mState.Output, mState.OutputLength);
  AOutput := mState.Output;
  Result := True;
end;

end.

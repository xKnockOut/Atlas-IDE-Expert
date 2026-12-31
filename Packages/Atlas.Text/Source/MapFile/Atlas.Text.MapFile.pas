/// <summary>Liest die detaillierte Map-Datei des Linkers (#282) und löst Adressen aus Stacktraces in Unit, Routine und
/// Zeile auf.</summary>
/// <remarks>
/// Liest die detaillierte Map-Datei des Linkers (DCC_MapFile=3, #282) und löst
/// Adressen aus Stacktraces ("AtlasServer.exe+$1A2B3C") in Unit, Routine
/// und Zeile auf. Ausgewertet werden
/// - der Kopf mit der Startadresse des Codesegments (z. B. 0001:00401000),
/// - "Detailed map of segments" (Namen der Units, auch solcher ohne Zeilennummern),
/// - "Publics by Value" (Routinen nach Adresse),
/// - "Line numbers for Unit(Datei.pas) segment .text".
/// Adressen in der Map sind relativ zum Segmentanfang; im Stacktrace stehen
/// Offsets relativ zur Modulbasis, das Codesegment beginnt dort bei $1000.
/// Absolute Adressen (Absturzberichte, #74) gehen über die Basisadresse des
/// Moduls; Kopf und Einsprungpunkt („Program entry point at …“) liefern
/// Vorzugsbasis, Länge des Codes und Einsprungpunkt für den Vergleich mit der
/// EXE (Atlas.Text.MapFile.PeImage).
/// Aus einer Datei liest CreateFromFile zeilenweise: Eine Map kann 60 MB groß sein, und als ganzer Text,
/// bereinigt und in Zeilen zerlegt belegte sie ein Vielfaches davon. In der 32-Bit-IDE fehlte dieser
/// Adressraum danach dem Compiler (interne Fehler F2084).
/// In Atlas.Text, weil Server (Atlas.Windows.Diagnostics.StackTrace) und
/// IDE-Plugin (Atlas.Plugin.Diagnostics.StackCapture) dieselbe Auflösung nutzen.</remarks>
unit Atlas.Text.MapFile;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections;

type
  /// <summary>Aufgelöste Adresse; Found = False, wenn sie in keiner Routine liegt.</summary>
  TMapLocation = record
    Found: Boolean;
    UnitName: string;
    /// <summary>Voller Name aus der Map, z. B. Shell.Composition.TComposition.Run.</summary>
    Routine: string;
    FileName: string;
    /// <summary>Zeile ab 1; 0 ohne Zeilennummer.</summary>
    Line: Integer;
    /// <summary>Routine mit „ (Datei:Zeile)“, ohne Zeile nur die Routine; '' wenn nicht gefunden.</summary>
    function ToString: string;
  end;

  TMapFile = class
  private type
    TSection = (Header, Segments, Publics, Lines, Other);
    TSymbol = record
      Address: UInt64;
      Name: string;
    end;
    TLineEntry = record
      Address: UInt64;
      Line: Integer;
      UnitName: string;
      FileName: string;
    end;
  private
    FCodeStart: UInt64;
    FImageBase: UInt64;
    FCodeSize: UInt64;
    FEntryPoint: UInt64;
    FSymbols: TList<TSymbol>;
    FLines: TList<TLineEntry>;
    /// <summary>Namen der Units aus der Segmentliste.</summary>
    FUnits: TDictionary<string, Boolean>;
    // Zustand nur während Parse.
    FSection: TSection;
    FHeaderDone: Boolean;
    FCurrentUnit: string;
    FCurrentFile: string;
    /// <summary>Legt die Listen an und setzt den Lesezustand auf den Kopf; Codeanfang zunächst auf der üblichen Vorgabe
    /// ($1000).</summary>
    procedure Init;
    /// <summary>Liest den ganzen Map-Text zeilenweise (LF oder CRLF) und schließt mit FinishParse ab.</summary>
    procedure Parse(const AText: string);
    /// <summary>Wertet eine Zeile nach dem aktuellen Abschnitt aus (Kopf, Segmente, Publics, Zeilennummern);
    /// Leerzeilen und Abschnittsköpfe stellen nur den Abschnitt um, Übriges bleibt ungelesen.</summary>
    procedure ParseLine(const ALine: string);
    /// <summary>Nach der letzten Zeile: Einsprungpunkt relativ zur Modulbasis umrechnen, Routinen und Zeilen nach
    /// Adresse sortieren und die Listen auf ihre Länge kürzen.</summary>
    procedure FinishParse;
    /// <summary>Wie Parse, liest aber AStream in Blöcken zu 64 KB, ohne den ganzen Text im Speicher zu
    /// halten.</summary>
    procedure ParseStream(AStream: TStream);
    /// <summary>True, wenn ALine einen Abschnitt beginnt (und FSection umstellt).</summary>
    function StartsSection(const ALine: string): Boolean;
    /// <summary>Beginnt einen Abschnitt „Line numbers for Unit(Datei) segment …“: merkt Unit und Datei; nur Zeilen des
    /// Codesegments .text werden gelesen, andere Segmente übersprungen.</summary>
    procedure StartLineSection(const ALine: string);
    /// <summary>Liest „Program entry point at 0001:…“ (relativ zum Codesegment); FinishParse rechnet ihn auf die
    /// Modulbasis um.</summary>
    procedure ReadEntryPoint(const ALine: string);
    /// <summary>Liest aus der ersten Segmentzeile des Kopfs Vorzugsbasis, Codeanfang und Codelänge; weitere Kopfzeilen
    /// werden übergangen.</summary>
    procedure ReadHeader(const AParts: TArray<string>);
    /// <summary>Merkt den Namen der Unit („M=Vcl.Forms“) aus einer Zeile der Segmentliste.</summary>
    procedure ReadSegment(const AParts: TArray<string>);
    /// <summary>Unit der Routine ARoutine: der längste Name aus der Segmentliste, mit dem sie beginnt; sonst der Teil
    /// vor dem ersten Punkt.</summary>
    function UnitOf(const ARoutine: string): string;
    /// <summary>Nimmt eine Zeile „0001:Adresse Name“ aus dem Abschnitt Publics als Routine auf; andere Segmente als
    /// Code fallen weg.</summary>
    procedure ReadPublic(const AParts: TArray<string>);
    /// <summary>Nimmt die Paare „Zeile Adresse“ einer Zeile mit der aktuellen Unit und Datei auf; unlesbare Paare
    /// fallen weg.</summary>
    procedure ReadLineNumbers(const AParts: TArray<string>);
    /// <summary>Sortiert Routinen und Zeilen aufsteigend nach Adresse; Voraussetzung für die Suche in
    /// Resolve.</summary>
    procedure SortEntries;
    /// <summary>Lesezugriff für SymbolCount.</summary>
    function GetSymbolCount: Integer;
    /// <summary>Lesezugriff für HasLines.</summary>
    function GetHasLines: Boolean;
    /// <summary>Leere Map für CreateFromFile, ohne Text zu parsen.</summary>
    constructor CreateEmpty;
  public
    /// <summary>Liest die Map aus dem Text AText (Inhalt, kein Dateiname); ein Text ohne Map ergibt eine leere Map mit
    /// SymbolCount 0.</summary>
    constructor Create(const AText: string);
    /// <summary>Liest die Map-Datei AFileName zeilenweise, ohne sie ganz in den Speicher zu laden; Ausnahme,
    /// wenn sie sich nicht öffnen lässt. Klassenfunktion statt Konstruktor: Zwei Konstruktoren mit gleicher
    /// Parameterliste (string) meldet Delphi als W1029.</summary>
    class function CreateFromFile(const AFileName: string): TMapFile; static;
    destructor Destroy; override;
    /// <summary>Offset relativ zur Modulbasis wie in "Modul+$Offset"; nicht gefunden außerhalb des Codes.</summary>
    function Resolve(AModuleOffset: UInt64): TMapLocation;
    /// <summary>Absolute Adresse eines Moduls mit Basisadresse ABase; nicht gefunden unterhalb von ABase.</summary>
    function ResolveAddress(AAddress, ABase: UInt64): TMapLocation;
    /// <summary>Ersetzt in AStackTrace jede Zeile "AModule+$Offset" durch die aufgelöste Stelle dahinter.</summary>
    function Symbolize(const AStackTrace, AModule: string): string;
    /// <summary>Anzahl der Routinen; 0, wenn der Text keine Map war.</summary>
    property SymbolCount: Integer read GetSymbolCount;
    /// <summary>True, wenn die Map Zeilennummern hat (Map-Datei „Detailliert“).</summary>
    property HasLines: Boolean read GetHasLines;
    /// <summary>Vorzugsbasis des Moduls aus dem Kopf (z. B. $400000); 0, wenn der Kopf keine nennt.</summary>
    property ImageBase: UInt64 read FImageBase;
    /// <summary>Anfang des Codesegments relativ zur Modulbasis (meist $1000).</summary>
    property CodeStart: UInt64 read FCodeStart;
    /// <summary>Länge des Codesegments laut Kopf; 0 unbekannt.</summary>
    property CodeSize: UInt64 read FCodeSize;
    /// <summary>Einsprungpunkt relativ zur Modulbasis (wie AddressOfEntryPoint der EXE); 0 unbekannt.</summary>
    property EntryPoint: UInt64 read FEntryPoint;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults;

const
  // Linker legt das Codesegment an die Modulbasis + $1000.
  cDefaultCodeOffset = $1000;
  // Modulbasen sind auf 64 KB ausgerichtet: die unteren 16 Bit gehören zum Abstand des Segments.
  cImageBaseAlignment = $10000;
  cLengthSuffix = 'H';
  /// <summary>Feld einer Zeile der Segmentliste mit dem Namen der Unit.</summary>
  cModulePrefix = 'M=';
  cEntryPointText = 'Program entry point at';
  /// <summary>Kopf eines Abschnitts mit Zeilennummern, vom Linker englisch geschrieben.</summary>
  cLineSectionText = 'Line numbers for ';
  /// <summary>Segment einer Adresse "0001:00ABCDEF": vier Hexziffern, dann der Doppelpunkt.</summary>
  cSegmentDigits = 4;
  /// <summary>Mindestens Adresse, Länge und Name in einer Zeile des Kopfs.</summary>
  cHeaderParts = 3;

{ TMapLocation }

function TMapLocation.ToString: string;
begin
  if not Found then
  begin
    Exit('');
  end;
  Result := Routine;
  if Line > 0 then
  begin
    Result := Result + Format(' (%s:%d)', [FileName, Line]);
  end;
end;

/// <summary>Liest "0001:00ABCDEF"; False bei anderem Segment oder Format.</summary>
function ReadAddress(const AText: string; out ASegment: Integer; out AAddress: UInt64): Boolean;
var
  mColon: Integer;
  mValue: Int64;
begin
  mColon := Pos(':', AText);
  Result := (mColon = cSegmentDigits + 1) and TryStrToInt('$' + Copy(AText, 1, cSegmentDigits), ASegment) and
    TryStrToInt64('$' + Copy(AText, mColon + 1, MaxInt), mValue);
  if Result then
  begin
    AAddress := UInt64(mValue);
  end;
end;

/// <summary>Teile einer Zeile, durch Leerzeichen getrennt.</summary>
function Words(const ALine: string): TArray<string>;
var
  mIndex, mStart: Integer;
begin
  Result := nil;
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    while (mIndex <= Length(ALine)) and CharInSet(ALine[mIndex], [' ', #9]) do
    begin
      Inc(mIndex);
    end;
    mStart := mIndex;
    while (mIndex <= Length(ALine)) and not CharInSet(ALine[mIndex], [' ', #9]) do
    begin
      Inc(mIndex);
    end;
    if mIndex > mStart then
    begin
      Result := Result + [Copy(ALine, mStart, mIndex - mStart)];
    end;
  end;
end;

/// <summary>Adresse im Codesegment 0001; False bei anderem Segment oder Format.</summary>
function ReadCodeAddress(const AText: string; out AAddress: UInt64): Boolean;
var
  mSegment: Integer;
begin
  Result := ReadAddress(AText, mSegment, AAddress) and (mSegment = 1);
end;

function CompareAddress(ALeft, ARight: UInt64): Integer;
begin
  Result := 0;
  if ALeft < ARight then
  begin
    Result := -1;
  end
  else if ALeft > ARight then
  begin
    Result := 1;
  end;
end;

/// <summary>Letzter Index mit Adresse &lt;= AAddress in einer nach Adresse sortierten Folge; -1 ohne.</summary>
function LastAtOrBefore(ACount: Integer; const AAddressOf: TFunc<Integer, UInt64>; AAddress: UInt64): Integer;
var
  mLeft, mRight, mMiddle: Integer;
begin
  Result := -1;
  mLeft := 0;
  mRight := ACount - 1;
  while mLeft <= mRight do
  begin
    mMiddle := (mLeft + mRight) div 2;
    if AAddressOf(mMiddle) <= AAddress then
    begin
      Result := mMiddle;
      mLeft := mMiddle + 1;
    end
    else
    begin
      mRight := mMiddle - 1;
    end;
  end;
end;

{ TMapFile }

constructor TMapFile.CreateEmpty;
begin
  inherited Create;
  Init;
end;

constructor TMapFile.Create(const AText: string);
begin
  inherited Create;
  Init;
  Parse(AText);
end;

class function TMapFile.CreateFromFile(const AFileName: string): TMapFile;
var
  mStream: TFileStream;
begin
  mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    Result := TMapFile.CreateEmpty;
    try
      Result.ParseStream(mStream);
    except
      Result.Free;
      raise;
    end;
  finally
    mStream.Free;
  end;
end;

procedure TMapFile.Init;
begin
  FSymbols := TList<TSymbol>.Create;
  FLines := TList<TLineEntry>.Create;
  FUnits := TDictionary<string, Boolean>.Create;
  FCodeStart := cDefaultCodeOffset;
  FSection := TSection.Header;
  FHeaderDone := False;
end;

destructor TMapFile.Destroy;
begin
  FUnits.Free;
  FLines.Free;
  FSymbols.Free;
  inherited;
end;

function TMapFile.GetHasLines: Boolean;
begin
  Result := FLines.Count > 0;
end;

function TMapFile.GetSymbolCount: Integer;
begin
  Result := FSymbols.Count;
end;

procedure TMapFile.Parse(const AText: string);
var
  mStart: Integer;
  mIndex: Integer;
begin
  mStart := 1;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = #10 then
    begin
      ParseLine(Copy(AText, mStart, mIndex - mStart));
      mStart := mIndex + 1;
    end;
  end;
  ParseLine(Copy(AText, mStart, MaxInt));
  FinishParse;
end;

/// <summary>Zeile aus der Datei: UTF-8, sonst die ANSI-Codepage (Pfade mit Umlauten).</summary>
function DecodeLine(const ABytes: TBytes; ACount: Integer): string;
begin
  // Delphis TEncoding.UTF8 wirft bei ungültigen Folgen EEncodingError, FPC ersetzt sie durch U+FFFD.
  try
    Result := TEncoding.UTF8.GetString(ABytes, 0, ACount);
  except
    on EEncodingError do
    begin
      Result := #$FFFD;
    end;
  end;
  if Pos(#$FFFD, Result) > 0 then
  begin
    Result := TEncoding.ANSI.GetString(ABytes, 0, ACount);
  end;
end;

procedure TMapFile.ParseStream(AStream: TStream);
const
  cChunk = 64 * 1024;
  // Anfangslänge einer Zeile; längere verdoppeln den Puffer.
  cLineStart = 256;
var
  mBuffer: TBytes;
  mLine: TBytes;
  mLineLength: Integer;
  mRead: Integer;
  mIndex: Integer;
begin
  SetLength(mBuffer, cChunk);
  SetLength(mLine, cLineStart);
  mLineLength := 0;
  repeat
    mRead := AStream.Read(mBuffer[0], cChunk);
    for mIndex := 0 to mRead - 1 do
    begin
      if mBuffer[mIndex] = 10 then
      begin
        ParseLine(DecodeLine(mLine, mLineLength));
        mLineLength := 0;
      end
      else
      begin
        if mLineLength = Length(mLine) then
        begin
          SetLength(mLine, 2 * Length(mLine));
        end;
        mLine[mLineLength] := mBuffer[mIndex];
        Inc(mLineLength);
      end;
    end;
  until mRead < cChunk;
  ParseLine(DecodeLine(mLine, mLineLength));
  FinishParse;
end;

procedure TMapFile.ParseLine(const ALine: string);
var
  mLine: string;
  mParts: TArray<string>;
begin
  mLine := ALine;
  if (mLine <> '') and (mLine[Length(mLine)] = #13) then
  begin
    SetLength(mLine, Length(mLine) - 1);
  end;
  if (Trim(mLine) = '') or StartsSection(mLine) then
  begin
    Exit;
  end;
  mParts := Words(mLine);
  case FSection of
    TSection.Header:
      ReadHeader(mParts);
    TSection.Segments:
      ReadSegment(mParts);
    TSection.Publics:
      ReadPublic(mParts);
    TSection.Lines:
      ReadLineNumbers(mParts);
  else
    // Übrige Abschnitte liest die Map-Datei nicht aus.
  end;
end;

procedure TMapFile.FinishParse;
begin
  FCurrentUnit := '';
  FCurrentFile := '';
  if FEntryPoint > 0 then
  begin
    FEntryPoint := FEntryPoint + FCodeStart;
  end;
  SortEntries;
  // Die Listen bleiben so lange wie die Map; ohne Kürzen hielten sie bis zur doppelten Kapazität.
  FSymbols.TrimExcess;
  FLines.TrimExcess;
end;

function TMapFile.StartsSection(const ALine: string): Boolean;
var
  mTrimmed: string;
begin
  Result := True;
  mTrimmed := Trim(ALine);
  if StartsText('Detailed map of segments', mTrimmed) then
  begin
    FSection := TSection.Segments;
  end
  else if ContainsText(ALine, 'Publics by Value') then
  begin
    FSection := TSection.Publics;
  end
  else if StartsText(cEntryPointText, mTrimmed) then
  begin
    ReadEntryPoint(mTrimmed);
    FSection := TSection.Other;
  end
  else if ContainsText(ALine, 'Publics by Name') or StartsText('Bound resource files', mTrimmed) then
  begin
    FSection := TSection.Other;
  end
  else if StartsText(cLineSectionText, ALine) then
  begin
    StartLineSection(ALine);
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Länge „0000A000H“ aus dem Kopf; False bei anderem Text.</summary>
function ReadLength(const AText: string; out ALength: UInt64): Boolean;
var
  mValue: Int64;
begin
  Result := EndsText(cLengthSuffix, AText) and
    TryStrToInt64('$' + Copy(AText, 1, Length(AText) - Length(cLengthSuffix)), mValue) and (mValue >= 0);
  ALength := 0;
  if Result then
  begin
    ALength := UInt64(mValue);
  end;
end;

procedure TMapFile.StartLineSection(const ALine: string);
var
  mInside: string;
  mOpen, mClose: Integer;
begin
  // Line numbers for System(System.pas) segment .text
  mInside := Copy(ALine, Length(cLineSectionText) + 1, MaxInt);
  mOpen := Pos('(', mInside);
  mClose := Pos(')', mInside);
  FCurrentUnit := Copy(mInside, 1, mOpen - 1);
  FCurrentFile := Copy(mInside, mOpen + 1, mClose - mOpen - 1);
  // Nur Codesegment .text zählt.
  FSection := TSection.Other;
  if ContainsText(Copy(mInside, mClose + 1, MaxInt), '.text') then
  begin
    FSection := TSection.Lines;
  end;
end;

procedure TMapFile.ReadEntryPoint(const ALine: string);
var
  mParts: TArray<string>;
  mAddress: UInt64;
begin
  // Program entry point at 0001:00000180 (relativ zum Codesegment); erst nach dem Kopf bekannt.
  mParts := Words(ALine);
  if (Length(mParts) > 0) and ReadCodeAddress(mParts[High(mParts)], mAddress) then
  begin
    FEntryPoint := mAddress;
  end;
end;

procedure TMapFile.ReadHeader(const AParts: TArray<string>);
var
  mAddress: UInt64;
begin
  // 0001:00401000 0012345H .text CODE
  if FHeaderDone or (Length(AParts) < cHeaderParts) or not ReadCodeAddress(AParts[0], mAddress) then
  begin
    Exit;
  end;
  // Die Vorzugsbasis ist auf 64 KB ausgerichtet, der Rest ist der Abstand des Codesegments ($401000 → $400000
  // und $1000, bei Packages z. B. $50001000 → $50000000).
  FImageBase := mAddress - mAddress mod cImageBaseAlignment;
  if mAddress mod cImageBaseAlignment > 0 then
  begin
    FCodeStart := mAddress mod cImageBaseAlignment;
  end;
  ReadLength(AParts[1], FCodeSize);
  FHeaderDone := True;
end;

procedure TMapFile.ReadSegment(const AParts: TArray<string>);
var
  mPart: string;
begin
  // 0001:00000100 00000200 C=CODE S=.text G=(none) M=Vcl.Forms ACBP=A9
  for mPart in AParts do
  begin
    if mPart.StartsWith(cModulePrefix) then
    begin
      FUnits.AddOrSetValue(Copy(mPart, Length(cModulePrefix) + 1, MaxInt), True);
      Break;
    end;
  end;
end;

function TMapFile.UnitOf(const ARoutine: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to Length(ARoutine) do
  begin
    if ARoutine[mIndex] = '<' then
    begin
      // Punkte in Typargumenten gehören zu anderen Units.
      Break;
    end;
    if (ARoutine[mIndex] = '.') and ((Result = '') or FUnits.ContainsKey(Copy(ARoutine, 1, mIndex - 1))) then
    begin
      Result := Copy(ARoutine, 1, mIndex - 1);
    end;
  end;
end;

procedure TMapFile.ReadPublic(const AParts: TArray<string>);
var
  mSymbol: TSymbol;
begin
  if (Length(AParts) >= 2) and ReadCodeAddress(AParts[0], mSymbol.Address) then
  begin
    mSymbol.Name := AParts[High(AParts)];
    FSymbols.Add(mSymbol);
  end;
end;

procedure TMapFile.ReadLineNumbers(const AParts: TArray<string>);
var
  mIndex: Integer;
  mEntry: TLineEntry;
begin
  // Paare "Zeile Adresse".
  mIndex := 0;
  while mIndex + 1 <= High(AParts) do
  begin
    if TryStrToInt(AParts[mIndex], mEntry.Line) and ReadCodeAddress(AParts[mIndex + 1], mEntry.Address) then
    begin
      mEntry.UnitName := FCurrentUnit;
      mEntry.FileName := FCurrentFile;
      FLines.Add(mEntry);
    end;
    Inc(mIndex, 2);
  end;
end;

procedure TMapFile.SortEntries;
begin
  FSymbols.Sort(TComparer<TSymbol>.Construct(
    function(const ALeft, ARight: TSymbol): Integer
    begin
      Result := CompareAddress(ALeft.Address, ARight.Address);
    end));
  FLines.Sort(TComparer<TLineEntry>.Construct(
    function(const ALeft, ARight: TLineEntry): Integer
    begin
      Result := CompareAddress(ALeft.Address, ARight.Address);
    end));
end;

function TMapFile.Resolve(AModuleOffset: UInt64): TMapLocation;
var
  mAddress: UInt64;
  mFound, mSymbol: Integer;
begin
  Result := Default(TMapLocation);
  if (AModuleOffset < FCodeStart) or (FSymbols.Count = 0) then
  begin
    Exit;
  end;
  mAddress := AModuleOffset - FCodeStart;
  // Hinter dem Code liegt nichts aus dieser Map (Adressen anderer Module, Daten).
  if (FCodeSize > 0) and (mAddress >= FCodeSize) then
  begin
    Exit;
  end;
  mFound := LastAtOrBefore(FSymbols.Count,
    function(AIndex: Integer): UInt64
    begin
      Result := FSymbols[AIndex].Address;
    end, mAddress);
  if mFound < 0 then
  begin
    Exit;
  end;
  mSymbol := mFound;
  Result.Found := True;
  Result.Routine := FSymbols[mSymbol].Name;
  Result.UnitName := UnitOf(Result.Routine);
  // Zeile: letzte Zeilenangabe <= Address, nicht vor dem Anfang der Routine. Routinen ohne Zeileninfo
  // (System, Generika, Units ohne Debug-Info) bekämen sonst die Zeile einer Routine davor.
  mFound := LastAtOrBefore(FLines.Count,
    function(AIndex: Integer): UInt64
    begin
      Result := FLines[AIndex].Address;
    end, mAddress);
  if (mFound >= 0) and (FLines[mFound].Address >= FSymbols[mSymbol].Address) then
  begin
    Result.Line := FLines[mFound].Line;
    Result.FileName := FLines[mFound].FileName;
    Result.UnitName := FLines[mFound].UnitName;
  end;
end;

function TMapFile.ResolveAddress(AAddress, ABase: UInt64): TMapLocation;
begin
  Result := Default(TMapLocation);
  if AAddress >= ABase then
  begin
    Result := Resolve(AAddress - ABase);
  end;
end;

function TMapFile.Symbolize(const AStackTrace, AModule: string): string;
var
  mLine, mPrefix: string;
  mOffset: Int64;
  mLocation: TMapLocation;
  mBuilder: TStringBuilder;
begin
  mPrefix := AModule + '+$';
  mBuilder := TStringBuilder.Create;
  try
    for mLine in StringReplace(AStackTrace, #13, '', [rfReplaceAll]).Split([#10]) do
    begin
      if mLine = '' then
      begin
        Continue;
      end;
      mBuilder.Append(mLine);
      if StartsText(mPrefix, Trim(mLine)) and
        TryStrToInt64('$' + Copy(Trim(mLine), Length(mPrefix) + 1, MaxInt), mOffset) then
      begin
        mLocation := Resolve(UInt64(mOffset));
        if mLocation.Found then
        begin
          mBuilder.Append(' ').Append(mLocation.ToString);
        end;
      end;
      mBuilder.Append(sLineBreak);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

end.

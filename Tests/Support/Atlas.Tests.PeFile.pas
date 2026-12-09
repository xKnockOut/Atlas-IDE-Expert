unit Atlas.Tests.PeFile;

// Baut kleine PE-Dateien (.dll, .bpl, .exe) mit Versionsressource für Tests, ohne Windows und ohne Compiler
// (#3613): DOS-Kopf, PE-Kopf mit einem Abschnitt .rsrc, Ressourcenverzeichnis Typ → Name → Sprache und der Block
// VS_VERSIONINFO mit fester Dateiversion und der Zeichenfolgentabelle 040904B0.

interface

uses
  System.SysUtils;

type
  TTestPeFile = class
  public
    /// <summary>Gültige PE-Datei mit Versionsressource. AFileVersion steht fest (a.b.c.d) und als Text FileVersion.
    /// APlus wählt PE32+ (Win64).</summary>
    class function WithVersion(AMajor, AMinor, ARelease, ABuild: Word; const ACompany, AProduct,
      ADescription: string; APlus: Boolean = False): TBytes; static;
    /// <summary>PE-Datei ohne Ressourcen.</summary>
    class function WithoutResources: TBytes; static;
  end;

implementation

uses
  System.Generics.Collections;

type
  TWriter = record
    Data: TList<Byte>;
    procedure Word16(AValue: Integer);
    procedure Word32(AValue: Int64);
    procedure Text(const AValue: string);
    procedure Pad(AAlign: Integer);
    procedure Zeros(ACount: Integer);
    function Count: Integer;
    procedure Patch16(AOffset, AValue: Integer);
    procedure AddBytes(const ABytes: TBytes);
  end;

procedure TWriter.Word16(AValue: Integer);
begin
  Data.Add(AValue and $FF);
  Data.Add((AValue shr 8) and $FF);
end;

procedure TWriter.Word32(AValue: Int64);
begin
  Word16(Integer(AValue and $FFFF));
  Word16(Integer((AValue shr 16) and $FFFF));
end;

procedure TWriter.Text(const AValue: string);
var
  mChar: Char;
begin
  for mChar in AValue do
  begin
    Word16(Ord(mChar));
  end;
  Word16(0);
end;

procedure TWriter.Pad(AAlign: Integer);
begin
  while Data.Count mod AAlign <> 0 do
  begin
    Data.Add(0);
  end;
end;

procedure TWriter.Zeros(ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 1 to ACount do
  begin
    Data.Add(0);
  end;
end;

function TWriter.Count: Integer;
begin
  Result := Data.Count;
end;

procedure TWriter.Patch16(AOffset, AValue: Integer);
begin
  Data[AOffset] := AValue and $FF;
  Data[AOffset + 1] := (AValue shr 8) and $FF;
end;

procedure TWriter.AddBytes(const ABytes: TBytes);
var
  mByte: Byte;
begin
  for mByte in ABytes do
  begin
    Data.Add(mByte);
  end;
end;

/// <summary>Block mit Kopf (Länge, Wertlänge, Art), Schlüssel und Inhalt; die Länge trägt AInner nach.</summary>
function Block(AValueLength, AType: Integer; const AKey: string; const AValue, AChildren: TBytes): TBytes;
var
  mWriter: TWriter;
begin
  mWriter.Data := TList<Byte>.Create;
  try
    mWriter.Word16(0);
    mWriter.Word16(AValueLength);
    mWriter.Word16(AType);
    mWriter.Text(AKey);
    mWriter.Pad(4);
    mWriter.AddBytes(AValue);
    mWriter.Pad(4);
    mWriter.AddBytes(AChildren);
    mWriter.Patch16(0, mWriter.Count);
    Result := mWriter.Data.ToArray;
  finally
    mWriter.Data.Free;
  end;
end;

function Padded(const ABytes: TBytes): TBytes;
begin
  Result := Copy(ABytes, 0, Length(ABytes));
  while Length(Result) mod 4 <> 0 do
  begin
    Result := Result + [0];
  end;
end;

function StringEntry(const AKey, AValue: string): TBytes;
var
  mWriter: TWriter;
  mValue: TBytes;
begin
  mWriter.Data := TList<Byte>.Create;
  try
    mWriter.Text(AValue);
    mValue := mWriter.Data.ToArray;
  finally
    mWriter.Data.Free;
  end;
  Result := Block(Length(AValue) + 1, 1, AKey, mValue, nil);
end;

function VersionResource(AMajor, AMinor, ARelease, ABuild: Word; const ACompany, AProduct,
  ADescription: string): TBytes;
var
  mFixed: TWriter;
  mEntries, mTable, mInfo: TBytes;
begin
  mFixed.Data := TList<Byte>.Create;
  try
    mFixed.Word32($FEEF04BD);
    mFixed.Word32($10000);
    mFixed.Word16(AMinor);
    mFixed.Word16(AMajor);
    mFixed.Word16(ABuild);
    mFixed.Word16(ARelease);
    mFixed.Word16(AMinor);
    mFixed.Word16(AMajor);
    mFixed.Word16(ABuild);
    mFixed.Word16(ARelease);
    mFixed.Zeros(52 - mFixed.Count);
    mEntries := Padded(StringEntry('CompanyName', ACompany)) + Padded(StringEntry('FileDescription', ADescription)) +
      Padded(StringEntry('FileVersion', Format('%d.%d.%d.%d', [AMajor, AMinor, ARelease, ABuild]))) +
      Padded(StringEntry('ProductName', AProduct));
    mTable := Block(0, 1, '040904B0', nil, mEntries);
    mInfo := Block(0, 1, 'StringFileInfo', nil, Padded(mTable));
    Result := Block(52, 0, 'VS_VERSION_INFO', mFixed.Data.ToArray, mInfo);
  finally
    mFixed.Data.Free;
  end;
end;

/// <summary>Ressourcenabschnitt: Verzeichnisse Typ 16 → Name 1 → Sprache 1033 und die Daten; ARva ist die
/// Adresse des Abschnitts.</summary>
function ResourceSection(ARva: Int64; const AVersion: TBytes): TBytes;
var
  mWriter: TWriter;
  mDataOffset: Integer;
begin
  mWriter.Data := TList<Byte>.Create;
  try
    mDataOffset := 16 + 8 + 16 + 8 + 16 + 8 + 16;
    // Typ-Verzeichnis
    mWriter.Zeros(12);
    mWriter.Word16(0);
    mWriter.Word16(1);
    mWriter.Word32(16);
    mWriter.Word32($80000000 or 24);
    // Namens-Verzeichnis
    mWriter.Zeros(12);
    mWriter.Word16(0);
    mWriter.Word16(1);
    mWriter.Word32(1);
    mWriter.Word32($80000000 or 48);
    // Sprach-Verzeichnis
    mWriter.Zeros(12);
    mWriter.Word16(0);
    mWriter.Word16(1);
    mWriter.Word32(1033);
    mWriter.Word32(72);
    // Datenelement
    mWriter.Word32(ARva + mDataOffset);
    mWriter.Word32(Length(AVersion));
    mWriter.Word32(1252);
    mWriter.Word32(0);
    mWriter.AddBytes(AVersion);
    Result := mWriter.Data.ToArray;
  finally
    mWriter.Data.Free;
  end;
end;

function Image(const ASection: TBytes; APlus: Boolean): TBytes;
const
  cSectionRva = $2000;
  cSectionOffset = $200;
  cPeOffset = $80;
var
  mWriter: TWriter;
  mOptional, mDirectories: Integer;
begin
  mWriter.Data := TList<Byte>.Create;
  try
    mWriter.Word16($5A4D);
    mWriter.Zeros($3C - mWriter.Count);
    mWriter.Word32(cPeOffset);
    mWriter.Zeros(cPeOffset - mWriter.Count);
    mWriter.Word32($00004550);
    // COFF: Maschine, Abschnitte, Zeit, Symbole, Zahl der Symbole, Größe des optionalen Kopfes, Merkmale
    mWriter.Word16($14C);
    mWriter.Word16(1);
    mWriter.Zeros(12);
    mDirectories := 96;
    if APlus then
    begin
      mDirectories := 112;
    end;
    mOptional := mDirectories + 16 * 8;
    mWriter.Word16(mOptional);
    mWriter.Word16($2102);
    // Optionaler Kopf
    if APlus then
    begin
      mWriter.Word16($20B);
    end
    else
    begin
      mWriter.Word16($10B);
    end;
    mWriter.Zeros(mDirectories - 2);
    // 16 Datenverzeichnisse; Nummer 2 ist die Ressource
    mWriter.Zeros(2 * 8);
    mWriter.Word32(cSectionRva);
    mWriter.Word32(Length(ASection));
    mWriter.Zeros(13 * 8);
    // Abschnittstabelle
    mWriter.AddBytes(TEncoding.ASCII.GetBytes('.rsrc'));
    mWriter.Zeros(3);
    mWriter.Word32(Length(ASection));
    mWriter.Word32(cSectionRva);
    mWriter.Word32(Length(ASection));
    mWriter.Word32(cSectionOffset);
    mWriter.Zeros(16);
    while mWriter.Count < cSectionOffset do
    begin
      mWriter.Zeros(1);
    end;
    mWriter.AddBytes(ASection);
    Result := mWriter.Data.ToArray;
  finally
    mWriter.Data.Free;
  end;
end;

{ TTestPeFile }

class function TTestPeFile.WithVersion(AMajor, AMinor, ARelease, ABuild: Word; const ACompany, AProduct,
  ADescription: string; APlus: Boolean): TBytes;
begin
  Result := Image(ResourceSection($2000, VersionResource(AMajor, AMinor, ARelease, ABuild, ACompany, AProduct,
    ADescription)), APlus);
end;

class function TTestPeFile.WithoutResources: TBytes;
begin
  Result := Image(nil, False);
  // Kein Ressourcenverzeichnis: die Adresse in der Tabelle bleibt leer.
  Result[$80 + 4 + 20 + 96 + 2 * 8] := 0;
  Result[$80 + 4 + 20 + 96 + 2 * 8 + 1] := 0;
  Result[$80 + 4 + 20 + 96 + 2 * 8 + 2] := 0;
  Result[$80 + 4 + 20 + 96 + 2 * 8 + 3] := 0;
end;

end.

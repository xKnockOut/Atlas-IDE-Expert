/// <summary>Liest die Versionsressource einer PE-Datei aus ihren Bytes ohne Windows-API (#3613).</summary>
/// <remarks>
/// Liest die Versionsressource (VS_VERSIONINFO) einer PE-Datei (EXE, DLL, BPL) aus ihren Bytes (#3613):
/// Dateiversion, Produktversion, Hersteller, Produktname und Beschreibung. Ohne Windows-API, damit der Server
/// (auch unter Linux) und das Plugin dieselben Angaben lesen.
///
/// Aufbau der Datei: PE-Kopf → Datenverzeichnis „Ressourcen“ → Verzeichnisbaum Typ (RT_VERSION = 16) → Name →
/// Sprache → Datenblock. Der Block besteht aus verschachtelten Strukturen (Länge, Wertlänge, Art, Schlüssel in
/// UTF-16, Auffüllung auf 4 Bytes): VS_FIXEDFILEINFO und die Tabelle StringFileInfo mit den Zeichenfolgen.</remarks>
unit Atlas.Common.RuntimeFiles.PeVersion;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract;

type
  TPeVersionReader = class
  public
    /// <summary>Angaben der Versionsressource von ABytes; Valid = False, wenn es keine PE-Datei ist oder die
    /// Ressource fehlt oder beschädigt ist.</summary>
    class function Read(const ABytes: TBytes): TRuntimeVersion; static;
  end;

implementation

uses
  System.Generics.Collections;

const
  cDosSignature = $5A4D;
  cPeSignature = $00004550;
  cLfanewOffset = $3C;
  cCoffSections = 2;
  cCoffOptionalSize = 16;
  cCoffSize = 20;
  cMagicPe32 = $10B;
  cMagicPe32Plus = $20B;
  cDirectories32 = 96;
  cDirectories64 = 112;
  cResourceDirectory = 2;
  cDirectoryEntrySize = 8;
  cSectionSize = 40;
  cMaxSections = 96;
  cSectionVirtualSize = 8;
  cSectionVirtualAddress = 12;
  cSectionRawSize = 16;
  cSectionRawOffset = 20;
  cTypeVersion = 16;
  cResourceHeader = 16;
  cResourceNamed = 12;
  cResourceIds = 14;
  cSubdirectoryBit = $80000000;
  cOffsetMask = $7FFFFFFF;
  cInfoKey = 6;
  cFixedSignature = $FEEF04BD;
  cFixedSize = 52;
  cFixedFileVersion = 8;
  cFixedProductVersion = 16;
  cStringFileInfo = 'StringFileInfo';
  cAlignment = 4;
  cWordBits = 16;
  cWordMask = $FFFF;
  cChildHeader = 6;
  cTextFileVersion = 'FileVersion';
  cTextProductVersion = 'ProductVersion';
  cTextCompany = 'CompanyName';
  cTextProduct = 'ProductName';
  cTextDescription = 'FileDescription';

type
  /// <summary>Lesezugriff auf die Bytes; außerhalb der Daten geben alle Funktionen -1.</summary>
  TPeBytes = record
    Data: TBytes;
    function Word16(AOffset: Integer): Integer;
    function Word32(AOffset: Integer): Int64;
    /// <summary>AValue als Dateiposition; -1, wenn sie nicht in den Daten liegt (beschädigte Datei). Mit einer
    /// Position in den Daten läuft auch die Summe mit einem Feldversatz nicht über.</summary>
    function Position(AValue: Int64): Integer;
    /// <summary>UTF-16-Text bis zum Nullzeichen ab AOffset, höchstens bis ALimit; AEnd hinter dem Nullzeichen.
    /// </summary>
    function Utf16Text(AOffset, ALimit: Integer; out AEnd: Integer): string;
  end;

  /// <summary>Abschnitt der PE-Datei: Zuordnung von Adressen (RVA) zu Dateipositionen.</summary>
  TPeSection = record
    Address: Int64;
    Size: Int64;
    FileOffset: Int64;
  end;

  TPeResources = record
    Bytes: TPeBytes;
    Sections: TArray<TPeSection>;
    /// <summary>Datei-Offset des Ressourcenverzeichnisses.</summary>
    Base: Integer;
    function FileOffsetOf(ARva: Int64): Integer;
  end;

/// <summary>AValue als Länge; -1, wenn sie negativ ist oder nicht in Integer passt (beschädigte Datei).</summary>
function ToLength(AValue: Int64): Integer;
begin
  Result := -1;
  if (AValue >= 0) and (AValue <= High(Integer)) then
  begin
    Result := Integer(AValue);
  end;
end;

function TPeBytes.Position(AValue: Int64): Integer;
begin
  Result := -1;
  if (AValue >= 0) and (AValue < Length(Data)) then
  begin
    Result := Integer(AValue);
  end;
end;

function TPeBytes.Word16(AOffset: Integer): Integer;
begin
  Result := -1;
  if (AOffset >= 0) and (AOffset <= Length(Data) - 2) then
  begin
    Result := Data[AOffset] or (Data[AOffset + 1] shl 8);
  end;
end;

function TPeBytes.Word32(AOffset: Integer): Int64;
begin
  Result := -1;
  if (AOffset >= 0) and (AOffset <= Length(Data) - 4) then
  begin
    Result := Int64(Data[AOffset]) or (Int64(Data[AOffset + 1]) shl 8) or (Int64(Data[AOffset + 2]) shl 16) or
      (Int64(Data[AOffset + 3]) shl 24);
  end;
end;

function TPeBytes.Utf16Text(AOffset, ALimit: Integer; out AEnd: Integer): string;
var
  mUnit: Integer;
begin
  Result := '';
  AEnd := AOffset;
  repeat
    mUnit := Word16(AEnd);
    Inc(AEnd, 2);
    if (mUnit > 0) and (AEnd <= ALimit) then
    begin
      Result := Result + Char(mUnit);
    end;
  until (mUnit <= 0) or (AEnd > ALimit);
end;

function TPeResources.FileOffsetOf(ARva: Int64): Integer;
var
  mSection: TPeSection;
begin
  Result := -1;
  for mSection in Sections do
  begin
    if (ARva >= mSection.Address) and (ARva < mSection.Address + mSection.Size) then
    begin
      Exit(Bytes.Position(mSection.FileOffset + ARva - mSection.Address));
    end;
  end;
end;

/// <summary>Abschnittstabelle der Datei.</summary>
function ReadSections(const ABytes: TPeBytes; ATable, ACount: Integer): TArray<TPeSection>;
var
  mIndex, mOffset: Integer;
  mVirtual, mRaw: Int64;
begin
  if (ACount < 0) or (ACount > cMaxSections) then
  begin
    ACount := 0;
  end;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mOffset := ATable + mIndex * cSectionSize;
    mVirtual := ABytes.Word32(mOffset + cSectionVirtualSize);
    mRaw := ABytes.Word32(mOffset + cSectionRawSize);
    Result[mIndex].Address := ABytes.Word32(mOffset + cSectionVirtualAddress);
    Result[mIndex].FileOffset := ABytes.Word32(mOffset + cSectionRawOffset);
    Result[mIndex].Size := mVirtual;
    if mRaw > mVirtual then
    begin
      Result[mIndex].Size := mRaw;
    end;
  end;
end;

/// <summary>Kopf der PE-Datei bis zum Ressourcenverzeichnis; False ohne PE-Kopf oder ohne Ressourcen.</summary>
function OpenResources(const ABytes: TBytes; out AResources: TPeResources): Boolean;
var
  mPe, mCoff, mOptional, mDirectories, mSections: Integer;
  mMagic: Integer;
  mRva: Int64;
begin
  AResources := Default(TPeResources);
  AResources.Bytes.Data := ABytes;
  Result := False;
  if AResources.Bytes.Word16(0) <> cDosSignature then
  begin
    Exit;
  end;
  mPe := AResources.Bytes.Position(AResources.Bytes.Word32(cLfanewOffset));
  if AResources.Bytes.Word32(mPe) <> cPeSignature then
  begin
    Exit;
  end;
  mCoff := mPe + 4;
  mOptional := mCoff + cCoffSize;
  mMagic := AResources.Bytes.Word16(mOptional);
  mDirectories := mOptional + cDirectories32;
  if mMagic = cMagicPe32Plus then
  begin
    mDirectories := mOptional + cDirectories64;
  end
  else if mMagic <> cMagicPe32 then
  begin
    Exit;
  end;
  mSections := mOptional + AResources.Bytes.Word16(mCoff + cCoffOptionalSize);
  AResources.Sections := ReadSections(AResources.Bytes, mSections, AResources.Bytes.Word16(mCoff + cCoffSections));
  mRva := AResources.Bytes.Word32(mDirectories + cResourceDirectory * cDirectoryEntrySize);
  AResources.Base := AResources.FileOffsetOf(mRva);
  Result := (mRva > 0) and (AResources.Base >= 0);
end;

/// <summary>Verzeichniseintrag Nummer AIndex des Verzeichnisses bei ADirectory: Name bzw. Kennung und Ziel.</summary>
function ReadEntry(const AResources: TPeResources; ADirectory, AIndex: Integer; out AId: Int64;
  out ATarget: Int64): Boolean;
var
  mEntries, mOffset: Integer;
begin
  mEntries := AResources.Bytes.Word16(ADirectory + cResourceNamed) + AResources.Bytes.Word16(ADirectory + cResourceIds);
  Result := (AIndex >= 0) and (AIndex < mEntries);
  AId := -1;
  ATarget := -1;
  if Result then
  begin
    mOffset := ADirectory + cResourceHeader + AIndex * cDirectoryEntrySize;
    AId := AResources.Bytes.Word32(mOffset);
    ATarget := AResources.Bytes.Word32(mOffset + 4);
  end;
end;

/// <summary>Unterverzeichnis (Datei-Offset) des Eintrags AIndex bei ADirectory; AWantedId >= 0 wählt den Eintrag
/// mit dieser Kennung, sonst zählt AIndex. -1 ohne Treffer oder ohne Unterverzeichnis.</summary>
function SubdirectoryOf(const AResources: TPeResources; ADirectory, AWantedId: Integer): Integer;
var
  mIndex: Integer;
  mId, mTarget: Int64;
begin
  Result := -1;
  mIndex := 0;
  while ReadEntry(AResources, ADirectory, mIndex, mId, mTarget) do
  begin
    if ((AWantedId < 0) or (mId = AWantedId)) and ((mTarget and cSubdirectoryBit) <> 0) then
    begin
      Exit(AResources.Bytes.Position(Int64(AResources.Base) + (mTarget and cOffsetMask)));
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Datei-Offset und Länge der Rohdaten des Versionsblocks; False ohne.</summary>
function FindVersionBlock(const AResources: TPeResources; out AOffset, ASize: Integer): Boolean;
var
  mType, mName, mLanguage: Integer;
  mId, mTarget: Int64;
  mRva: Int64;
begin
  Result := False;
  mType := SubdirectoryOf(AResources, AResources.Base, cTypeVersion);
  mName := -1;
  mLanguage := -1;
  if mType >= 0 then
  begin
    mName := SubdirectoryOf(AResources, mType, -1);
  end;
  if (mName >= 0) and ReadEntry(AResources, mName, 0, mId, mTarget) and ((mTarget and cSubdirectoryBit) = 0) then
  begin
    mLanguage := AResources.Bytes.Position(Int64(AResources.Base) + mTarget);
  end;
  if mLanguage < 0 then
  begin
    Exit;
  end;
  mRva := AResources.Bytes.Word32(mLanguage);
  ASize := ToLength(AResources.Bytes.Word32(mLanguage + 4));
  AOffset := AResources.FileOffsetOf(mRva);
  Result := (AOffset >= 0) and (ASize > 0);
end;

function Align(AOffset: Integer): Integer;
begin
  Result := (AOffset + cAlignment - 1) and not (cAlignment - 1);
end;

/// <summary>Version als "a.b.c.d" aus zwei 32-Bit-Werten (höherer und niedrigerer Teil).</summary>
function VersionText(AHigh, ALow: Int64): string;
begin
  Result := Format('%d.%d.%d.%d', [(AHigh shr cWordBits) and cWordMask, AHigh and cWordMask,
    (ALow shr cWordBits) and cWordMask, ALow and cWordMask]);
end;

/// <summary>Zeichenfolgen einer Tabelle (ATable = Anfang, ALimit = Ende) in AValues.</summary>
procedure ReadStringTable(const ABytes: TPeBytes; ATable, ALimit: Integer; AValues: TDictionary<string, string>);
var
  mEntry, mLength, mValueLength, mKeyEnd, mValueEnd: Integer;
  mKey: string;
begin
  mEntry := Align(ATable + cChildHeader + (Length('040904b0') + 1) * 2);
  while mEntry + cChildHeader < ALimit do
  begin
    mLength := ABytes.Word16(mEntry);
    mValueLength := ABytes.Word16(mEntry + 2);
    if mLength <= 0 then
    begin
      Break;
    end;
    mKey := ABytes.Utf16Text(mEntry + cChildHeader, ALimit, mKeyEnd);
    if mValueLength > 0 then
    begin
      AValues.AddOrSetValue(mKey, Trim(ABytes.Utf16Text(Align(mKeyEnd), ALimit, mValueEnd)));
    end;
    mEntry := Align(mEntry + mLength);
  end;
end;

/// <summary>Blöcke ab AFirst bis ALimit; die Tabelle StringFileInfo füllt AValues.</summary>
procedure ReadChildren(const ABytes: TPeBytes; AFirst, ALimit: Integer; AValues: TDictionary<string, string>);
var
  mChild, mLength, mKeyEnd: Integer;
  mKey: string;
begin
  mChild := AFirst;
  while mChild + cChildHeader < ALimit do
  begin
    mLength := ABytes.Word16(mChild);
    if mLength <= 0 then
    begin
      Break;
    end;
    mKey := ABytes.Utf16Text(mChild + cChildHeader, ALimit, mKeyEnd);
    if mKey = cStringFileInfo then
    begin
      ReadStringTable(ABytes, Align(mKeyEnd), mChild + mLength, AValues);
    end;
    mChild := Align(mChild + mLength);
  end;
end;

/// <summary>Wert zu AName aus AValues; '' ohne.</summary>
function ValueOf(AValues: TDictionary<string, string>; const AName: string): string;
begin
  if not AValues.TryGetValue(AName, Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Liest den Block bei AOffset (VS_VERSIONINFO) in AVersion.</summary>
procedure ReadBlock(const ABytes: TPeBytes; AOffset, ASize: Integer; var AVersion: TRuntimeVersion);
var
  mLength, mValueLength, mKeyEnd, mFixed: Integer;
  mValues: TDictionary<string, string>;
begin
  mLength := ABytes.Word16(AOffset);
  mValueLength := ABytes.Word16(AOffset + 2);
  if (mLength <= 0) or (mLength > ASize) then
  begin
    Exit;
  end;
  ABytes.Utf16Text(AOffset + cInfoKey, AOffset + mLength, mKeyEnd);
  mFixed := Align(mKeyEnd);
  mValues := TDictionary<string, string>.Create;
  try
    if (mValueLength >= cFixedSize) and (ABytes.Word32(mFixed) = cFixedSignature) then
    begin
      AVersion.Valid := True;
      AVersion.FileVersion := VersionText(ABytes.Word32(mFixed + cFixedFileVersion),
        ABytes.Word32(mFixed + cFixedFileVersion + 4));
      AVersion.ProductVersion := VersionText(ABytes.Word32(mFixed + cFixedProductVersion),
        ABytes.Word32(mFixed + cFixedProductVersion + 4));
    end;
    ReadChildren(ABytes, Align(mFixed + mValueLength), AOffset + mLength, mValues);
    if ValueOf(mValues, cTextFileVersion) <> '' then
    begin
      AVersion.FileVersion := ValueOf(mValues, cTextFileVersion);
    end;
    if ValueOf(mValues, cTextProductVersion) <> '' then
    begin
      AVersion.ProductVersion := ValueOf(mValues, cTextProductVersion);
    end;
    AVersion.CompanyName := ValueOf(mValues, cTextCompany);
    AVersion.ProductName := ValueOf(mValues, cTextProduct);
    AVersion.FileDescription := ValueOf(mValues, cTextDescription);
    AVersion.Valid := AVersion.Valid or (AVersion.FileVersion <> '');
  finally
    mValues.Free;
  end;
end;

class function TPeVersionReader.Read(const ABytes: TBytes): TRuntimeVersion;
var
  mResources: TPeResources;
  mOffset, mSize: Integer;
begin
  Result := Default(TRuntimeVersion);
  if OpenResources(ABytes, mResources) and FindVersionBlock(mResources, mOffset, mSize) then
  begin
    ReadBlock(mResources.Bytes, mOffset, mSize, Result);
  end;
end;

end.

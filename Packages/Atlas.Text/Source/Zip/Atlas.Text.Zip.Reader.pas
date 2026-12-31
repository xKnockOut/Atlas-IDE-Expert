/// <summary>Liest eine kleine ZIP-Datei aus dem Speicher: Inhaltsverzeichnis und Einträge, gespeichert oder mit Deflate
/// gepackt.</summary>
/// <remarks>
/// Liest eine ZIP-Datei aus dem Speicher (gemeinsam für Server und Plugin): das Inhaltsverzeichnis am Ende der
/// Datei (End of Central Directory) und je Eintrag die Daten, gespeichert oder mit Deflate gepackt
/// (Atlas.Text.Zip.Inflate). Gedacht für das Diagnosepaket „Problem melden“ (#766, #3636): wenige kleine Dateien, kein
/// ZIP64, keine Verschlüsselung, keine mehrteiligen Archive. Was darüber hinausgeht, ergibt False.
/// Sicher gegen kaputte Dateien: jede Angabe wird gegen die Länge geprüft, die Ausgabe hat ein Limit.</remarks>
unit Atlas.Text.Zip.Reader;

interface

uses
  System.SysUtils,
  Atlas.Text.TestSeam;

type
  TZipEntry = record
    /// <summary>Name im Archiv, Unterordner mit „/“.</summary>
    Name: string;
    /// <summary>0 = gespeichert, 8 = Deflate.</summary>
    Method: Integer;
    CompressedSize: Int64;
    Size: Int64;
    /// <summary>Lage des lokalen Dateikopfs in der Datei.</summary>
    HeaderOffset: Int64;
    /// <summary>Ordner-Eintrag (Name endet auf „/“); hat keine Daten zum Entpacken.</summary>
    function IsFolder: Boolean;
  end;

  TZipReader = class
  public const
    /// <summary>Größte Datei, die TryRead entpackt.</summary>
    cDefaultMaxSize = 64 * 1024 * 1024;
  public
    /// <summary>Beginnt ABytes wie eine ZIP-Datei (Kennung „PK“ und Dateikopf)?</summary>
    class function IsZip(const ABytes: TBytes): Boolean; static;
    /// <summary>Die Einträge von ABytes in der Reihenfolge des Inhaltsverzeichnisses; False bei anderem Aufbau.
    /// </summary>
    class function TryList(const ABytes: TBytes; out AEntries: TArray<TZipEntry>): Boolean; static;
    /// <summary>Inhalt von AEntry; False bei kaputten Angaben, unbekanntem Verfahren und über AMaxSize.</summary>
    class function TryRead(const ABytes: TBytes; const AEntry: TZipEntry; AMaxSize: Integer;
      out AContent: TBytes): Boolean; static;
    /// <summary>Wie TryRead mit cDefaultMaxSize (für Tests).</summary>
    [TestSeam]
    class function TryReadDefault(const ABytes: TBytes; const AEntry: TZipEntry; out AContent: TBytes): Boolean;
      static;
  end;

implementation

uses
  Atlas.Text.Zip.Inflate;

const
  cLocalSignature = $04034B50;
  cCentralSignature = $02014B50;
  cEndSignature = $06054B50;
  cEndSize = 22;
  cCentralSize = 46;
  cLocalSize = 30;
  // Der Kommentar am Ende ist höchstens 65535 Bytes lang.
  cMaxComment = 65535;
  cNoZip64 = $FFFFFFFF;
  cNoZip64Count = $FFFF;
  cEncryptedFlag = 1;
  cStored = 0;
  cDeflated = 8;
  cByteBits = 8;
  cWordBits = 16;
  // Lage der Felder im Eintrag des Inhaltsverzeichnisses, im lokalen Kopf und am Ende des Verzeichnisses.
  cCentralMethodAt = 10;
  cCentralCompressedAt = 20;
  cCentralSizeAt = 24;
  cCentralNameLengthAt = 28;
  cCentralExtraLengthAt = 30;
  cCentralCommentLengthAt = 32;
  cCentralHeaderOffsetAt = 42;
  cLocalFlagsAt = 6;
  cLocalNameLengthAt = 26;
  cLocalExtraLengthAt = 28;
  cEndCountAt = 10;
  cEndDirectoryAt = 16;

function ReadWord(const ABytes: TBytes; AOffset: Integer): Cardinal;
begin
  Result := Cardinal(ABytes[AOffset]) or (Cardinal(ABytes[AOffset + 1]) shl cByteBits);
end;

function ReadDWord(const ABytes: TBytes; AOffset: Integer): Cardinal;
begin
  Result := ReadWord(ABytes, AOffset) or (ReadWord(ABytes, AOffset + 2) shl cWordBits);
end;

/// <summary>Lage des Endes des Inhaltsverzeichnisses, von hinten gesucht; -1 ohne.</summary>
function FindEnd(const ABytes: TBytes): Integer;
var
  mFirst: Integer;
begin
  Result := Length(ABytes) - cEndSize;
  mFirst := Result - cMaxComment;
  if mFirst < 0 then
  begin
    mFirst := 0;
  end;
  while Result >= mFirst do
  begin
    if ReadDWord(ABytes, Result) = cEndSignature then
    begin
      Exit;
    end;
    Dec(Result);
  end;
  Result := -1;
end;

{ TZipEntry }

function TZipEntry.IsFolder: Boolean;
begin
  Result := (Name <> '') and (Name[Length(Name)] = '/');
end;

{ TZipReader }

class function TZipReader.IsZip(const ABytes: TBytes): Boolean;
begin
  Result := (Length(ABytes) >= cEndSize) and (ReadDWord(ABytes, 0) = cLocalSignature);
end;

/// <summary>Der Eintrag ab AOffset im Inhaltsverzeichnis; AOffset danach hinter ihm.</summary>
function ReadCentral(const ABytes: TBytes; var AOffset: Integer; out AEntry: TZipEntry): Boolean;
var
  mNameLength, mExtraLength, mCommentLength: Integer;
begin
  Result := False;
  AEntry := Default(TZipEntry);
  if (AOffset < 0) or (AOffset > Length(ABytes) - cCentralSize) or
    (ReadDWord(ABytes, AOffset) <> cCentralSignature) then
  begin
    Exit;
  end;
  mNameLength := Integer(ReadWord(ABytes, AOffset + cCentralNameLengthAt));
  mExtraLength := Integer(ReadWord(ABytes, AOffset + cCentralExtraLengthAt));
  mCommentLength := Integer(ReadWord(ABytes, AOffset + cCentralCommentLengthAt));
  if AOffset + cCentralSize + mNameLength + mExtraLength + mCommentLength > Length(ABytes) then
  begin
    Exit;
  end;
  AEntry.Method := Integer(ReadWord(ABytes, AOffset + cCentralMethodAt));
  AEntry.CompressedSize := ReadDWord(ABytes, AOffset + cCentralCompressedAt);
  AEntry.Size := ReadDWord(ABytes, AOffset + cCentralSizeAt);
  AEntry.HeaderOffset := ReadDWord(ABytes, AOffset + cCentralHeaderOffsetAt);
  AEntry.Name := TEncoding.UTF8.GetString(ABytes, AOffset + cCentralSize, mNameLength);
  AEntry.Name := StringReplace(AEntry.Name, '\', '/', [rfReplaceAll]);
  Inc(AOffset, cCentralSize + mNameLength + mExtraLength + mCommentLength);
  Result := True;
end;

class function TZipReader.TryList(const ABytes: TBytes; out AEntries: TArray<TZipEntry>): Boolean;
var
  mEnd, mOffset, mCount, mIndex: Integer;
  mEntry: TZipEntry;
  mStart: Cardinal;
begin
  AEntries := nil;
  Result := False;
  mEnd := FindEnd(ABytes);
  if mEnd < 0 then
  begin
    Exit;
  end;
  mCount := Integer(ReadWord(ABytes, mEnd + cEndCountAt));
  mStart := ReadDWord(ABytes, mEnd + cEndDirectoryAt);
  if (mCount = cNoZip64Count) or (mStart = cNoZip64) or (mStart > Cardinal(Length(ABytes))) then
  begin
    Exit;
  end;
  mOffset := Integer(mStart);
  SetLength(AEntries, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    if not ReadCentral(ABytes, mOffset, mEntry) then
    begin
      AEntries := nil;
      Exit;
    end;
    AEntries[mIndex] := mEntry;
  end;
  Result := True;
end;

/// <summary>Beginn der gepackten Daten von AEntry hinter dem lokalen Dateikopf; False, wenn Kopf oder Daten nicht
/// in die Datei passen oder der Eintrag verschlüsselt ist.</summary>
function DataStart(const ABytes: TBytes; const AEntry: TZipEntry; out AStart: Integer): Boolean;
var
  mHeader: Integer;
  mStart: Int64;
begin
  Result := False;
  AStart := 0;
  if (AEntry.HeaderOffset < 0) or (AEntry.HeaderOffset > Int64(Length(ABytes)) - cLocalSize) then
  begin
    Exit;
  end;
  mHeader := Integer(AEntry.HeaderOffset);
  if (ReadDWord(ABytes, mHeader) <> cLocalSignature) or
    ((ReadWord(ABytes, mHeader + cLocalFlagsAt) and cEncryptedFlag) <> 0) then
  begin
    Exit;
  end;
  mStart := Int64(mHeader) + cLocalSize + ReadWord(ABytes, mHeader + cLocalNameLengthAt) +
    ReadWord(ABytes, mHeader + cLocalExtraLengthAt);
  Result := mStart + AEntry.CompressedSize <= Length(ABytes);
  if Result then
  begin
    AStart := Integer(mStart);
  end;
end;

class function TZipReader.TryRead(const ABytes: TBytes; const AEntry: TZipEntry; AMaxSize: Integer;
  out AContent: TBytes): Boolean;
var
  mStart: Integer;
begin
  AContent := nil;
  Result := False;
  if (AEntry.Size > AMaxSize) or not DataStart(ABytes, AEntry, mStart) then
  begin
    Exit;
  end;
  case AEntry.Method of
    cStored:
      begin
        Result := AEntry.CompressedSize = AEntry.Size;
        if Result then
        begin
          SetLength(AContent, Integer(AEntry.Size));
          if Length(AContent) > 0 then
          begin
            Move(ABytes[mStart], AContent[0], Length(AContent));
          end;
        end;
      end;
    cDeflated:
      begin
        Result := TInflate.TryRun(ABytes, mStart, Integer(AEntry.CompressedSize), Integer(AEntry.Size),
          AContent) and (Int64(Length(AContent)) = AEntry.Size);
      end;
  end;
  if not Result then
  begin
    AContent := nil;
  end;
end;

class function TZipReader.TryReadDefault(const ABytes: TBytes; const AEntry: TZipEntry;
  out AContent: TBytes): Boolean;
begin
  Result := TryRead(ABytes, AEntry, cDefaultMaxSize, AContent);
end;

end.

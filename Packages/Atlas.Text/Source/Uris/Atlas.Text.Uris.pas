/// <summary>Wandelt zwischen file-URIs des LSP und Dateipfaden (Laufwerk und UNC) um.</summary>
/// <remarks>
/// Umwandlung zwischen file-URIs des LSP und Dateipfaden (gemeinsam für Server
/// und Plugin).
///   file:///c%3A/Projekt/A.pas  ↔  c:\Projekt\A.pas
///   file://server/share/A.pas   ↔  \\server\share\A.pas
///   file:///home/a/A.pas        ↔  /home/a/A.pas
/// Wie VS Code wird beim Erzeugen der Laufwerksbuchstabe klein geschrieben
/// und ":" kodiert; beim Lesen werden alle %XX-Folgen als UTF-8 entschlüsselt.</remarks>
unit Atlas.Text.Uris;

interface

uses
  System.SysUtils;

type
  TTextUris = class
  public
    /// <summary>%XX-Folgen als UTF-8 entschlüsseln; ungültige Folgen bleiben stehen.</summary>
    class function PercentDecode(const AValue: string): string; static;
    /// <summary>Alles außer A–Z, a–z, 0–9, "-", ".", "_", "~" und "/" als %XX (UTF-8).</summary>
    class function PercentEncode(const AValue: string): string; static;
    /// <summary>Vereinheitlicht Trenner, "\\?\"-Präfix, "." und ".."; Windows-Pfade mit "\" und großem
    /// Laufwerksbuchstaben.</summary>
    class function NormalizePath(const APath: string): string; static;
    /// <summary>Pfad → file-URI; Laufwerksbuchstabe klein, ":" kodiert (wie VS Code).</summary>
    class function FromPath(const APath: string): string; static;
    /// <summary>file-URI → Pfad; '' für andere Schemata. Windows-Pfade mit "\", POSIX-Pfade behalten "/".</summary>
    class function ToPath(const AUri: string): string; static;
    /// <summary>Pfad mit Laufwerk ("c:…") oder UNC ("\\…").</summary>
    class function IsWindowsPath(const APath: string): Boolean; static;
    /// <summary>Dateiname ohne Ordner und Endung („Atlas.Core.A“ aus „C:\P\Atlas.Core.A.pas“); trennt unter jedem
    /// System an „\“ und „/“, ein Punkt im Ordnernamen zählt nie als Endung.</summary>
    class function BaseName(const APath: string): string; static;
    /// <summary>Dateiname mit Endung, ohne Ordner („Atlas.Core.A.pas“ aus „C:\P\Atlas.Core.A.pas“); trennt unter jedem
    /// System an „\“ und „/“. Ohne Trenner APath selbst.</summary>
    class function FileNameOf(const APath: string): string; static;
  end;

implementation

uses
  System.Character,
  Atlas.Text.Encoding;

const
  cScheme = 'file://';
  cHexDigits = '0123456789ABCDEF';
  /// <summary>Länge einer Folge "%XX".</summary>
  cPercentLength = 3;
  /// <summary>Höchstens so viele UTF-8-Bytes ergibt ein UTF-16-Zeichen (Surrogate einzeln gezählt).</summary>
  cMaxUtf8BytesPerChar = 3;
  /// <summary>Bits und Maske einer Hexadezimalziffer.</summary>
  cNibbleBits = 4;
  cNibbleMask = $0F;
  /// <summary>Doppelter Schrägstrich vor einem Rechnernamen (UNC).</summary>
  cUncPrefix = '//';
  /// <summary>Laufwerk am Anfang eines Pfads ("c:").</summary>
  cDriveLength = 2;
  /// <summary>Laufwerk in der URI-Form "/c:".</summary>
  cUriDriveLength = 3;
  // Präfixe langer Windows-Pfade.
  cLongUncPrefix = '\\?\UNC\';
  cLongPrefix = '\\?\';

{ TTextUris }

class function TTextUris.PercentDecode(const AValue: string): string;
var
  mBytes, mChunk: TBytes;
  mCount, mIndex, mCode, mLength: Integer;
begin
  if Pos('%', AValue) = 0 then
  begin
    Exit(AValue);
  end;
  mBytes := nil;
  SetLength(mBytes, Length(AValue) * cMaxUtf8BytesPerChar);
  mCount := 0;
  mIndex := 1;
  while mIndex <= Length(AValue) do
  begin
    if (AValue[mIndex] = '%') and (mIndex + cPercentLength - 1 <= Length(AValue)) then
    begin
      mCode := StrToIntDef('$' + Copy(AValue, mIndex + 1, cPercentLength - 1), -1);
      if mCode >= 0 then
      begin
        mBytes[mCount] := mCode;
        Inc(mCount);
        Inc(mIndex, cPercentLength);
        Continue;
      end;
    end;
    // Ein Surrogatpaar nur zusammen kodieren, eine Hälfte allein hat keine Bytes.
    mLength := 1;
    if AValue[mIndex].IsHighSurrogate then
    begin
      mLength := 2;
    end;
    mChunk := TEncoding.UTF8.GetBytes(Copy(AValue, mIndex, mLength));
    if Length(mChunk) > 0 then
    begin
      Move(mChunk[0], mBytes[mCount], Length(mChunk));
    end;
    Inc(mCount, Length(mChunk));
    Inc(mIndex, mLength);
  end;
  // TEncoding.UTF8 wirft unter Delphi bei ungültigen Folgen; manche Programme kodieren in Windows-1252.
  Result := TTextEncodingProbe.DecodeMixedLines(Copy(mBytes, 0, mCount));
end;

class function TTextUris.PercentEncode(const AValue: string): string;
var
  mBytes: TBytes;
  mValue: Byte;
  mBuilder: TStringBuilder;
begin
  mBytes := TEncoding.UTF8.GetBytes(AValue);
  mBuilder := TStringBuilder.Create;
  try
    for mValue in mBytes do
    begin
      if (mValue < TTextEncodingProbe.cFirstNonAscii) and
        CharInSet(Char(mValue), ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~', '/']) then
      begin
        mBuilder.Append(Char(mValue));
      end
      else
      begin
        mBuilder.Append('%').Append(cHexDigits[(mValue shr cNibbleBits) + 1]).Append(
          cHexDigits[(mValue and cNibbleMask) + 1]);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TTextUris.FromPath(const APath: string): string;
var
  mPath: string;
begin
  mPath := StringReplace(NormalizePath(APath), '\', '/', [rfReplaceAll]);
  if mPath.StartsWith(cUncPrefix) then
  begin
    Exit(cScheme + PercentEncode(Copy(mPath, Length(cUncPrefix) + 1, MaxInt)));
  end;
  if (Length(mPath) >= cDriveLength) and (mPath[cDriveLength] = ':') then
  begin
    mPath := '/' + LowerCase(mPath[1]) + ':' + Copy(mPath, cDriveLength + 1, MaxInt);
  end;
  Result := cScheme + PercentEncode(mPath);
end;

class function TTextUris.ToPath(const AUri: string): string;
var
  mRest, mHost: string;
  mSlash: Integer;
begin
  if not SameText(Copy(AUri, 1, Length(cScheme)), cScheme) then
  begin
    Exit('');
  end;
  mRest := Copy(AUri, Length(cScheme) + 1, MaxInt);
  mSlash := Pos('/', mRest);
  if mSlash = 0 then
  begin
    mSlash := Length(mRest) + 1;
  end;
  mHost := Copy(mRest, 1, mSlash - 1);
  Result := PercentDecode(Copy(mRest, mSlash, MaxInt));
  if (mHost <> '') and not SameText(mHost, 'localhost') then
  begin
    Exit('\\' + PercentDecode(mHost) + StringReplace(Result, '/', '\', [rfReplaceAll]));
  end;
  // /c:/... → c:\...
  if (Length(Result) >= cUriDriveLength) and (Result[1] = '/') and (Result[cUriDriveLength] = ':') then
  begin
    Result := StringReplace(Copy(Result, 2, MaxInt), '/', '\', [rfReplaceAll]);
  end;
end;

class function TTextUris.IsWindowsPath(const APath: string): Boolean;
begin
  Result := ((Length(APath) >= 2) and (APath[2] = ':')) or (Copy(APath, 1, 2) = '\\');
end;

class function TTextUris.BaseName(const APath: string): string;
begin
  // Selbst trennen: ExtractFileName trennt unter Windows nur an '\', ChangeFileExt erst danach, sonst gälte ein
  // Punkt im Ordnernamen als Endung.
  Result := ChangeFileExt(FileNameOf(APath), '');
end;

class function TTextUris.FileNameOf(const APath: string): string;
begin
  // Selbst trennen: ExtractFileName trennt unter Windows nur an '\'.
  Result := Copy(APath, LastDelimiter('\/', APath) + 1, MaxInt);
end;

// Lange Pfade: \\?\C:\... und \\?\UNC\server\... in die kurze Form.
function WithoutLongPrefix(const APath: string): string;
begin
  if APath.StartsWith(cLongUncPrefix, True) then
  begin
    Result := '\\' + Copy(APath, Length(cLongUncPrefix) + 1, MaxInt);
  end
  else if APath.StartsWith(cLongPrefix) then
  begin
    Result := Copy(APath, Length(cLongPrefix) + 1, MaxInt);
  end
  else
  begin
    Result := APath;
  end;
end;

// Wurzel des Pfads (\\, C:\, / oder ''); ein Laufwerk wird aus APath entfernt.
function TakeRoot(var APath: string; const ASeparator: string): string;
begin
  if Copy(APath, 1, 2) = '\\' then
  begin
    Result := '\\';
  end
  else if (Length(APath) >= 2) and (APath[2] = ':') then
  begin
    Result := UpperCase(APath[1]) + ':' + ASeparator;
    Delete(APath, 1, 2);
  end
  else if Copy(APath, 1, 1) = ASeparator then
  begin
    Result := ASeparator;
  end
  else
  begin
    Result := '';
  end;
end;

// Löst . und .. auf; mit Wurzel (ARooted) fällt .. über die Wurzel hinaus weg.
function ResolveParts(const AParts: TArray<string>; ARooted: Boolean): TArray<string>;
var
  mPart: string;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AParts));
  mCount := 0;
  for mPart in AParts do
  begin
    if (mPart = '..') and (mCount > 0) and (Result[mCount - 1] <> '..') then
    begin
      Dec(mCount);
    end
    else if not ((mPart = '') or (mPart = '.') or ((mPart = '..') and ARooted)) then
    begin
      Result[mCount] := mPart;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TTextUris.NormalizePath(const APath: string): string;
var
  mPath, mRoot, mSeparator: string;
begin
  mPath := WithoutLongPrefix(APath);
  if IsWindowsPath(StringReplace(mPath, '/', '\', [rfReplaceAll])) then
  begin
    mSeparator := '\';
    mPath := StringReplace(mPath, '/', '\', [rfReplaceAll]);
  end
  else
  begin
    mSeparator := '/';
  end;
  mRoot := TakeRoot(mPath, mSeparator);
  Result := mRoot + string.Join(mSeparator, ResolveParts(mPath.Split([mSeparator]), mRoot <> ''));
end;

end.

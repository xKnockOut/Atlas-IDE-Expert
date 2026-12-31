/// <summary>Namen der Ressourcen einer 32-Bit-Ressourcendatei und der Dateiname aus einer {$R}-Direktive.</summary>
/// <remarks>
/// Namen der Ressourcen in einer 32-Bit-Ressourcendatei (.res, .dcr) für #114 und der Dateiname aus einer
/// {$R …}-Direktive (Palettensymbole, Formulardateien; #3986).
/// Aufbau je Eintrag: DataSize, HeaderSize, Typ, Name (jeweils Ordinalzahl $FFFF+Wort oder
/// UTF-16 mit Null-Ende), Rest des Kopfes; Daten und nächster Eintrag auf 4 Byte ausgerichtet.
/// </remarks>
unit Rules.Internals.ResourceNames;

interface

uses
  System.SysUtils;

type
  TResourceNames = class
  public
    /// <summary>Namen aller Einträge mit Textnamen in Großbuchstaben; Ordinalnamen fehlen.
    /// Bei beschädigten Daten die bis dahin gelesenen Namen.</summary>
    class function Read(const AData: TBytes): TArray<string>; static;
    /// <summary>Dateiname aus {$R name.ext} bzw. {$RESOURCE 'name.ext' …}: nur die erste Angabe, mit einer der
    /// Endungen AExtensions (etwa '.res'); "*" steht für AUnitName. False bei {$R+}, anderen Endungen und "*" ohne
    /// AUnitName.</summary>
    class function DirectiveFile(const ADirective, AUnitName: string; const AExtensions: array of string;
      out AFileName: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils;

function ReadWord(const AData: TBytes; AAt: Integer): Integer;
begin
  Result := AData[AAt] or (AData[AAt + 1] shl 8);
end;

function ReadCardinal(const AData: TBytes; AAt: Integer): Int64;
begin
  Result := Int64(ReadWord(AData, AAt)) or (Int64(ReadWord(AData, AAt + 2)) shl 16);
end;

/// <summary>Typ oder Name ab AAt; AName = '' bei Ordinalzahl. False, wenn die Daten nicht reichen.</summary>
function ReadId(const AData: TBytes; var AAt: Integer; ALimit: Integer; out AName: string): Boolean;
var
  mCh: Integer;
begin
  AName := '';
  Result := False;
  if AAt + 2 > ALimit then
  begin
    Exit;
  end;
  if ReadWord(AData, AAt) = $FFFF then
  begin
    Inc(AAt, 4);
    Exit(AAt <= ALimit);
  end;
  while AAt + 2 <= ALimit do
  begin
    mCh := ReadWord(AData, AAt);
    Inc(AAt, 2);
    if mCh = 0 then
    begin
      Exit(True);
    end;
    AName := AName + Char(mCh);
  end;
end;

{ TResourceNames }

class function TResourceNames.Read(const AData: TBytes): TArray<string>;
var
  mAt, mNext, mHeaderEnd, mPos: Integer;
  mDataSize, mHeaderSize: Int64;
  mTypeName, mName: string;
begin
  Result := nil;
  mAt := 0;
  while mAt + 8 <= Length(AData) do
  begin
    mDataSize := ReadCardinal(AData, mAt);
    mHeaderSize := ReadCardinal(AData, mAt + 4);
    if (mHeaderSize < 8) or (mAt + mHeaderSize + mDataSize > Length(AData)) then
    begin
      Exit;
    end;
    mHeaderEnd := mAt + Integer(mHeaderSize);
    mPos := mAt + 8;
    if not ReadId(AData, mPos, mHeaderEnd, mTypeName) or not ReadId(AData, mPos, mHeaderEnd, mName) then
    begin
      Exit;
    end;
    if mName <> '' then
    begin
      Result := Result + [UpperCase(mName)];
    end;
    mNext := mHeaderEnd + Integer(mDataSize);
    mAt := (mNext + 3) and not 3;
  end;
end;

/// <summary>Erste Angabe ohne Anführungszeichen: a.res aus 'a.res' 'a.rc', a.fmx aus a.fmx MSWINDOWS.</summary>
function FirstArgument(const AText: string): string;
begin
  Result := AText;
  if StartsText('''', Result) then
  begin
    Result := Copy(Result, 2, Pos('''', Copy(Result, 2, MaxInt)) - 1);
  end
  else if Pos(' ', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos(' ', Result) - 1);
  end;
end;

class function TResourceNames.DirectiveFile(const ADirective, AUnitName: string; const AExtensions: array of string;
  out AFileName: string): Boolean;
var
  mText: string;
  mExtension: string;
begin
  Result := False;
  mText := Trim(ADirective);
  if not (StartsText('{$R ', mText) or StartsText('{$RESOURCE ', mText)) or not EndsText('}', mText) then
  begin
    Exit;
  end;
  mText := FirstArgument(Trim(Copy(mText, Pos(' ', mText) + 1, Length(mText) - Pos(' ', mText) - 1)));
  for mExtension in AExtensions do
  begin
    if EndsText(mExtension, mText) then
    begin
      Result := not StartsText('*', mText) or (AUnitName <> '');
      Break;
    end;
  end;
  if Result then
  begin
    if StartsText('*', mText) then
    begin
      mText := AUnitName + Copy(mText, 2, MaxInt);
    end;
    AFileName := mText;
  end;
end;

end.

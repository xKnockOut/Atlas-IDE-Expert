/// <summary>Ordnet die Absturzadresse einer Delphi-Fehlermeldung über die Map-Datei Routine und Zeile zu
/// (#3856).</summary>
/// <remarks>
/// Absturzadresse einer Delphi-Meldung zur Quelltextzeile (#3856): liest aus dem Text des Fehlerdialogs
/// („Exception ERangeError in Modul X.bpl bei 0089CDC2.“, „Access violation at address … in module '…'“) oder aus
/// einer bloßen Adresse bzw. „Modul+$Offset“ Adresse, Modul und Exception-Klasse und ordnet die Adresse über die
/// Map-Datei (Atlas.Text.MapFile) Segment, Offset, Routine und Zeile zu. Hinter „in Modul X bei“ steht der Offset ab
/// der Modulbasis (die RTL zieht die Ladeadresse ab), ebenso in „(offset …)“ ab Delphi 12; nur „bei Adresse“ nennt
/// die absolute Adresse. Bei ERangeError und EIntOverflow nennt die Antwort die Laufzeitprüfung, hinter deren Aufruf
/// (System.@BoundErr bzw. @IntOver) die Adresse liegt. Gemeinsame Grundlage des MCP-Werkzeugs resolve_address
/// (Argument message) und der Kommandozeile --resolve-address.</remarks>
unit Atlas.Common.Diagnostics.CrashAddress;

interface

uses
  Atlas.Text.MapFile;

type
{$SCOPEDENUMS ON}
  /// <summary>Laufzeitprüfung, die die Exception ausgelöst hat; None für andere Exceptions.</summary>
  TRuntimeCheck = (None, Range, Overflow);
{$SCOPEDENUMS OFF}

  /// <summary>Adresse aus einer Meldung oder Eingabe.</summary>
  TCrashAddressQuery = record
    Address: UInt64;
    /// <summary>Address ist ein Offset relativ zur Modulbasis („Modul+$Offset“, „in Modul X bei N“, „(offset N)“).
    /// </summary>
    IsOffset: Boolean;
    /// <summary>Modul aus der Meldung; '' ohne.</summary>
    Module: string;
    /// <summary>Exception-Klasse aus der Meldung; '' ohne.</summary>
    ExceptionClass: string;
    /// <summary>Laufzeitprüfung zur Exception-Klasse: Range bei ERangeError, Overflow bei EIntOverflow, sonst
    /// None.</summary>
    function Check: TRuntimeCheck;
  end;

  TCrashAddresses = class
  public
    /// <summary>Meldung des Fehlerdialogs, Adresse („0089CDC2“, „$…“, „0x…“) oder „Modul+$Offset“; False ohne
    /// Adresse.</summary>
    class function TryParse(const AText: string; out AQuery: TCrashAddressQuery): Boolean; static;
    /// <summary>Segment und Offset, Routine, Datei und Zeile zu AQuery; ABase ist die Ladeadresse des Moduls,
    /// 0 = Vorzugsbasis aus der Map, sonst $400000, und zählt nicht bei einem Offset. Außerhalb des Codesegments ein
    /// Hinweis auf Modul und Ladeadresse, ohne Zeilennummern in der Map einer auf DCC_MapFile=3.</summary>
    class function Describe(AMap: TMapFile; const AQuery: TCrashAddressQuery; ABase: UInt64): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.CrashReport,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TCrashAddressText = (Segment, NotFound, Location, RangeCheck, OverflowCheck, Outside, OutsideHint, OffsetOutside,
    OffsetOutsideHint, NoLines);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TCrashAddressText] of TAtlasText = (
    (De: 'Segment 0001, Offset %s'; En: 'Segment 0001, offset %s'),
    (De: 'Keine Routine der Map an dieser Stelle'; En: 'No routine of the map at this location'),
    (De: '  %s:%d'; En: '  %s:%d'),
    (De: 'Rücksprung hinter System.@BoundErr: Bereichsprüfung (R+)';
     En: 'Return address after System.@BoundErr: range check (R+)'),
    (De: 'Rücksprung hinter System.@IntOver: Überlaufprüfung (Q+)';
     En: 'Return address after System.@IntOver: overflow check (Q+)'),
    (De: 'Adresse %s liegt außerhalb des Moduls%s (Segment 0001 reicht bis %s, beginnt bei %s).';
     En: 'Address %s lies outside the module%s (segment 0001 ends at %s, starts at %s).'),
    (De: 'Modulname und Ladeadresse in der Meldung prüfen (Ladeadresse: %s).';
     En: 'Check module name and load address in the message (load address: %s).'),
    (De: 'Offset %s liegt außerhalb des Moduls%s (Segment 0001 reicht bis %s, beginnt bei %s).';
     En: 'Offset %s lies outside the module%s (segment 0001 ends at %s, starts at %s).'),
    (De: 'Prüfen, ob die Map-Datei zum Modul der Meldung gehört.';
     En: 'Check that the map file belongs to the module in the message.'),
    (De: 'Die Map hat keine Zeilennummern: Linker-Option „Map-Datei: Detailliert“ (DCC_MapFile=3).';
     En: 'The map has no line numbers: linker option "Map file: Detailed" (DCC_MapFile=3).'));

  /// <summary>Vorzugsbasis von Win32-Programmen, wenn weder Aufrufer noch Map eine nennen.</summary>
  cDefaultBase = $400000;
  /// <summary>Adressen in Meldungen haben mindestens so viele Hexziffern; kürzere Wörter sind keine Adresse.</summary>
  cMinAddressDigits = 6;
  cHexDigits = 8;

function Hex(AValue: UInt64): string;
begin
  Result := IntToHex(Int64(AValue), cHexDigits);
end;

{ TCrashAddressQuery }

function TCrashAddressQuery.Check: TRuntimeCheck;
begin
  Result := TRuntimeCheck.None;
  if SameText(ExceptionClass, 'ERangeError') then
  begin
    Result := TRuntimeCheck.Range;
  end
  else if SameText(ExceptionClass, 'EIntOverflow') then
  begin
    Result := TRuntimeCheck.Overflow;
  end;
end;

{ TCrashAddresses }

/// <summary>Wort ohne Anführungszeichen und Satzzeichen am Rand.</summary>
function Cleaned(const AWord: string): string;
begin
  Result := AWord;
  while (Result <> '') and CharInSet(Result[Length(Result)], ['''', '"', '.', ',', ';', ':']) do
  begin
    Delete(Result, Length(Result), 1);
  end;
  while (Result <> '') and CharInSet(Result[1], ['''', '"']) do
  begin
    Delete(Result, 1, 1);
  end;
end;

function TryAddressWord(const AWord: string; out AValue: UInt64): Boolean;
begin
  Result := (Length(AWord) >= cMinAddressDigits) and TCrashReports.TryParseHex(AWord, AValue);
end;

/// <summary>„Modul+$Offset“ bzw. „Modul+Offset“.</summary>
function TryModuleOffset(const AText: string; var AQuery: TCrashAddressQuery): Boolean;
var
  mPlus: Integer;
begin
  mPlus := LastDelimiter('+', AText);
  Result := (mPlus > 1) and TCrashReports.TryParseHex(Copy(AText, mPlus + 1, MaxInt), AQuery.Address);
  if Result then
  begin
    AQuery.Module := Copy(AText, 1, mPlus - 1);
    AQuery.IsOffset := True;
  end;
end;

/// <summary>Beginnt bei AIndex „bei N“ bzw. „at N“ mit einer Hexzahl N?</summary>
function IsOffsetAt(const AWords: TArray<string>; AIndex: Integer; out AValue: UInt64): Boolean;
begin
  Result := (AIndex < High(AWords)) and MatchText(AWords[AIndex], ['bei', 'at']) and
    TryAddressWord(Cleaned(AWords[AIndex + 1]), AValue);
end;

/// <summary>Modulname ab dem Wort AIndex, auch mit Leerzeichen: in Anführungszeichen bis zum schließenden, sonst bis
/// „bei N“ (Hexzahl) im selben Satz; ohne eins davon nur das Wort selbst.</summary>
function ModuleAt(const AWords: TArray<string>; AIndex: Integer): string;
var
  mLast: Integer;
  mQuoted, mFound, mEnd: Boolean;
  mValue: UInt64;
begin
  mQuoted := CharInSet(AWords[AIndex][1], ['''', '"']);
  mLast := AIndex - 1;
  repeat
    Inc(mLast);
    mEnd := mLast >= High(AWords);
    if mQuoted then
    begin
      mFound := AWords[mLast].TrimRight(['.', ',', ';', ':']).EndsWith(AWords[AIndex][1]);
    end
    else
    begin
      mFound := IsOffsetAt(AWords, mLast + 1, mValue);
      mEnd := mEnd or AWords[mLast].EndsWith('.');
    end;
  until mFound or mEnd;
  if not mFound then
  begin
    mLast := AIndex;
  end;
  Result := Cleaned(string.Join(' ', Copy(AWords, AIndex, mLast - AIndex + 1)));
end;

/// <summary>Meldung des Fehlerdialogs: Wörter nach „Exception“, „Modul“/„module“ und „bei“/„at“/„Adresse“/
/// „address“. Hinter dem Modul nennt „bei“ den Offset ab der Modulbasis; „(offset …)“ geht allem vor.</summary>
function TryMessage(const AText: string; var AQuery: TCrashAddressQuery): Boolean;
var
  mWords: TArray<string>;
  mIndex: Integer;
  mWord, mNext: string;
  mValue: UInt64;
begin
  Result := False;
  mWords := AText.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty);
  for mIndex := 0 to High(mWords) - 1 do
  begin
    mWord := Cleaned(mWords[mIndex]);
    mNext := Cleaned(mWords[mIndex + 1]);
    if SameText(mWord, 'Exception') and (AQuery.ExceptionClass = '') and StartsText('E', mNext) then
    begin
      AQuery.ExceptionClass := mNext;
    end
    else if (SameText(mWord, 'Modul') or SameText(mWord, 'module')) and (AQuery.Module = '') then
    begin
      AQuery.Module := ModuleAt(mWords, mIndex + 1);
    end
    else if not Result and (MatchText(mWord, ['bei', 'at', 'Adresse', 'address'])) and
      TryAddressWord(mNext, mValue) then
    begin
      AQuery.Address := mValue;
      AQuery.IsOffset := (AQuery.Module <> '') and IsOffsetAt(mWords, mIndex, mValue);
      Result := True;
    end;
  end;
  if Result and TCrashReports.TryMessageOffset(AText, mValue) then
  begin
    AQuery.Address := mValue;
    AQuery.IsOffset := True;
  end;
end;

class function TCrashAddresses.TryParse(const AText: string; out AQuery: TCrashAddressQuery): Boolean;
var
  mText: string;
begin
  AQuery := Default(TCrashAddressQuery);
  mText := Trim(AText);
  if mText = '' then
  begin
    Exit(False);
  end;
  Result := TCrashReports.TryParseHex(mText, AQuery.Address) or TryModuleOffset(mText, AQuery);
  if not Result then
  begin
    AQuery := Default(TCrashAddressQuery);
    Result := TryMessage(mText, AQuery);
  end;
end;

function CheckText(ACheck: TRuntimeCheck; const ARoutine: string): string;
begin
  Result := '';
  if (ACheck = TRuntimeCheck.Range) or SameText(ARoutine, 'System.@BoundErr') then
  begin
    Result := cTexts[TCrashAddressText.RangeCheck].Text;
  end
  else if (ACheck = TRuntimeCheck.Overflow) or SameText(ARoutine, 'System.@IntOver') then
  begin
    Result := cTexts[TCrashAddressText.OverflowCheck].Text;
  end;
end;

/// <summary>Antwort für eine Stelle außerhalb des Codesegments, Grenzen wie die Frage: als Offset oder als absolute
/// Adresse mit der Ladeadresse ABase.</summary>
function OutsideText(AMap: TMapFile; const AQuery: TCrashAddressQuery; ABase: UInt64): string;
var
  mStart, mEnd: UInt64;
  mModule: string;
begin
  mModule := IfThen(AQuery.Module <> '', ' ' + AQuery.Module);
  mStart := AMap.CodeStart;
  mEnd := mStart + AMap.CodeSize;
  if AQuery.IsOffset then
  begin
    Result := cTexts[TCrashAddressText.OffsetOutside].Fmt([Hex(AQuery.Address), mModule, Hex(mEnd), Hex(mStart)]) +
      sLineBreak + cTexts[TCrashAddressText.OffsetOutsideHint].Text;
  end
  else
  begin
    Result := cTexts[TCrashAddressText.Outside].Fmt([Hex(AQuery.Address), mModule, Hex(ABase + mEnd),
      Hex(ABase + mStart)]) + sLineBreak + cTexts[TCrashAddressText.OutsideHint].Fmt([Hex(ABase)]);
  end;
end;

/// <summary>Stelle in der Map zu AOffset. Hinter einer Laufzeitprüfung ist der Offset die Rücksprungadresse und
/// gehört womöglich schon zur nächsten Zeile; der Aufruf davor zählt.</summary>
function LocationOf(AMap: TMapFile; const AQuery: TCrashAddressQuery; AOffset: UInt64): TMapLocation;
begin
  if (AQuery.Check <> TRuntimeCheck.None) and (AOffset > AMap.CodeStart) then
  begin
    Result := AMap.Resolve(AOffset - 1);
  end
  else
  begin
    Result := AMap.Resolve(AOffset);
  end;
end;

class function TCrashAddresses.Describe(AMap: TMapFile; const AQuery: TCrashAddressQuery; ABase: UInt64): string;
var
  mBase, mOffset: UInt64;
  mLocation: TMapLocation;
  mLines: TArray<string>;
  mCheck: string;
begin
  mBase := ABase;
  if mBase = 0 then
  begin
    mBase := AMap.ImageBase;
  end;
  if mBase = 0 then
  begin
    mBase := cDefaultBase;
  end;
  mOffset := AQuery.Address;
  if not AQuery.IsOffset then
  begin
    // Unterhalb der Basis: Offset 0 fällt unten als außerhalb auf, ohne Überlauf.
    mOffset := 0;
    if AQuery.Address >= mBase then
    begin
      mOffset := AQuery.Address - mBase;
    end;
  end;
  if (mOffset < AMap.CodeStart) or
    ((AMap.CodeSize > 0) and (mOffset - AMap.CodeStart >= AMap.CodeSize)) then
  begin
    Exit(OutsideText(AMap, AQuery, mBase));
  end;
  mLines := [cTexts[TCrashAddressText.Segment].Fmt([Hex(mOffset - AMap.CodeStart)])];
  mLocation := LocationOf(AMap, AQuery, mOffset);
  if not mLocation.Found then
  begin
    mLines := mLines + [cTexts[TCrashAddressText.NotFound].Text];
  end
  else
  begin
    mLines := mLines + [mLocation.Routine];
    if mLocation.Line > 0 then
    begin
      mLines := mLines + [cTexts[TCrashAddressText.Location].Fmt([mLocation.FileName, mLocation.Line])];
    end;
  end;
  mCheck := CheckText(AQuery.Check, mLocation.Routine);
  if mCheck <> '' then
  begin
    mLines := mLines + [mCheck];
  end;
  if not AMap.HasLines then
  begin
    mLines := mLines + [cTexts[TCrashAddressText.NoLines].Text];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Diagnostics.CrashAddress', cTexts);

end.

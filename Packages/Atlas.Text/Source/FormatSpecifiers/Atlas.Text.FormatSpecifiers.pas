/// <summary>Platzhalter in Format-Strings (#2579): angefangener Platzhalter an der Cursorstelle (Spalte des "%", das
/// danach Getippte, der Text des Literals davor) und Beispielausgabe eines Platzhalters. Reine Zeilenauswertung ohne
/// Syntaxbaum, nur RTL; nutzen die Vervollständigung des Servers (Lsp.Internals.Completion.FormatSpecifiers) und das Plugin
/// (automatisches Öffnen nach "%", Beispielausgabe in der Liste).</summary>
unit Atlas.Text.FormatSpecifiers;

interface

type
  /// <summary>Angefangener Platzhalter im String-Literal am Cursor.</summary>
  TFormatSpecifierSite = record
    /// <summary>Spalte des "%" in der Zeile (ab 0).</summary>
    Percent: Integer;
    /// <summary>Nach dem "%" bis zum Cursor Getipptes (".2", "0:", "-").</summary>
    Typed: string;
    /// <summary>Wert des Literals vor dem "%" ('' als ein Hochkomma).</summary>
    Prefix: string;
    /// <summary>Das Literal ist in der Zeile hinter dem Cursor geschlossen.</summary>
    Closed: Boolean;
  end;

  TFormatSpecifierSites = record
  public
    /// <summary>Angefangener Platzhalter an Spalte ACharacter (ab 0) der Zeile ALine; False außerhalb eines
    /// String-Literals, in Kommentaren, ohne "%" und bei "%%".</summary>
    class function SiteAt(const ALine: string; ACharacter: Integer; out ASite: TFormatSpecifierSite): Boolean;
      static;
    /// <summary>Beispielausgabe des Platzhalters ASpecifier ("%.2f") mit einem Beispielwert passend zum
    /// Typbuchstaben, nach den Formateinstellungen des Systems; '' bei "*" und unbekanntem Typbuchstaben.</summary>
    class function Sample(const ASpecifier: string): string; static;
    /// <summary>Zeile für die Vervollständigung: "Double → '1,234.50'"; ohne ATypeName nur die Beispielausgabe,
    /// ohne Beispielausgabe ATypeName.</summary>
    class function SampleDetail(const ATypeName, ASpecifier: string): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Zeichen zwischen "%" und Typbuchstabe.</summary>
  cSpecChars = ['0'..'9', '.', ':', '*', '-'];
  cQuote = '''';

/// <summary>Spalte (ab 1) hinter dem Kommentar ab AFrom ({ … } oder (* … *)) in ALine; 0, wenn er bis ALimit nicht
/// endet.</summary>
function SkipComment(const ALine: string; AFrom, ALimit: Integer): Integer;
var
  mClose: string;
  mEnd: Integer;
begin
  mClose := '}';
  if ALine[AFrom] = '(' then
  begin
    mClose := '*)';
  end;
  mEnd := Pos(mClose, ALine, AFrom + 1);
  Result := 0;
  if (mEnd > 0) and (mEnd + Length(mClose) - 1 <= ALimit) then
  begin
    Result := mEnd + Length(mClose);
  end;
end;

/// <summary>Beginnt an AIndex ein Kommentar ("//", "{", "(*")?</summary>
function CommentAt(const ALine: string; AIndex: Integer): Boolean;
begin
  Result := ALine[AIndex] = '{';
  if not Result and (AIndex < Length(ALine)) then
  begin
    Result := ((ALine[AIndex] = '/') and (ALine[AIndex + 1] = '/')) or
      ((ALine[AIndex] = '(') and (ALine[AIndex + 1] = '*'));
  end;
end;

/// <summary>Hochkomma an AIndex im Literal: True, wenn es das Literal schließt; bei '' (ein Hochkomma im Text) False
/// und AIndex auf dem zweiten.</summary>
function QuoteCloses(const ALine: string; ALimit: Integer; var AIndex: Integer): Boolean;
begin
  Result := not ((AIndex < ALimit) and (ALine[AIndex + 1] = cQuote));
  if not Result then
  begin
    Inc(AIndex);
  end;
end;

/// <summary>Spalte (ab 1) hinter dem Kommentar an AIndex; 0 bei "//" und wenn er bis ALimit nicht endet.</summary>
function CommentEnd(const ALine: string; AIndex, ALimit: Integer): Integer;
begin
  Result := 0;
  if ALine[AIndex] <> '/' then
  begin
    Result := SkipComment(ALine, AIndex, ALimit);
  end;
end;

/// <summary>Spalte (ab 1) des öffnenden Hochkommas des Literals, in dem der Cursor an ACharacter (ab 0) steht; 0
/// außerhalb eines Literals und im Kommentar.</summary>
function LiteralStart(const ALine: string; ACharacter: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  mIndex := 1;
  while mIndex <= ACharacter do
  begin
    if ALine[mIndex] = cQuote then
    begin
      if Result = 0 then
      begin
        Result := mIndex;
      end
      else if QuoteCloses(ALine, ACharacter, mIndex) then
      begin
        Result := 0;
      end;
    end
    else if (Result = 0) and CommentAt(ALine, mIndex) then
    begin
      mIndex := CommentEnd(ALine, mIndex, ACharacter);
      if mIndex = 0 then
      begin
        Exit;
      end;
      Continue;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Schließt ein Hochkomma ab Spalte AFrom (ab 1) das Literal in ALine?</summary>
function ClosedAfter(const ALine: string; AFrom: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AFrom;
  while mIndex <= Length(ALine) do
  begin
    if ALine[mIndex] = cQuote then
    begin
      if (mIndex < Length(ALine)) and (ALine[mIndex + 1] = cQuote) then
      begin
        Inc(mIndex, 2);
        Continue;
      end;
      Exit(True);
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

/// <summary>Spalte (ab 1) des "%", das den Platzhalter vor ACharacter beginnt; 0 ohne oder bei "%%".</summary>
function PercentBefore(const ALine: string; AStart, ACharacter: Integer): Integer;
var
  mRun: Integer;
begin
  Result := ACharacter;
  while (Result > AStart) and CharInSet(ALine[Result], cSpecChars) do
  begin
    Dec(Result);
  end;
  if (Result <= AStart) or (ALine[Result] <> '%') then
  begin
    Exit(0);
  end;
  // "%%" ist ein Prozentzeichen: Nur eine ungerade Zahl von "%" beginnt einen Platzhalter.
  mRun := 0;
  while (Result - mRun > AStart) and (ALine[Result - mRun] = '%') do
  begin
    Inc(mRun);
  end;
  if not Odd(mRun) then
  begin
    Result := 0;
  end;
end;

class function TFormatSpecifierSites.SiteAt(const ALine: string; ACharacter: Integer;
  out ASite: TFormatSpecifierSite): Boolean;
var
  mStart, mPercent: Integer;
begin
  ASite := Default(TFormatSpecifierSite);
  Result := False;
  if (ACharacter < 1) or (ACharacter > Length(ALine)) then
  begin
    Exit;
  end;
  mStart := LiteralStart(ALine, ACharacter);
  if mStart = 0 then
  begin
    Exit;
  end;
  mPercent := PercentBefore(ALine, mStart, ACharacter);
  if mPercent = 0 then
  begin
    Exit;
  end;
  ASite.Percent := mPercent - 1;
  ASite.Typed := Copy(ALine, mPercent + 1, ACharacter - mPercent);
  ASite.Prefix := Copy(ALine, mStart + 1, mPercent - mStart - 1).Replace(cQuote + cQuote, cQuote);
  ASite.Closed := ClosedAfter(ALine, ACharacter + 1);
  Result := True;
end;

class function TFormatSpecifierSites.Sample(const ASpecifier: string): string;
const
  cInteger = 42;
  cFloat = 1234.5;
  cText = 'Text';
var
  mLower: string;
  mType: Char;
begin
  Result := '';
  if (ASpecifier = '') or (Pos('*', ASpecifier) > 0) then
  begin
    Exit;
  end;
  mLower := LowerCase(ASpecifier);
  mType := mLower[Length(mLower)];
  try
    case mType of
      'd', 'u', 'x':
        Result := Format(ASpecifier, [cInteger]);
      'e', 'f', 'g', 'n', 'm':
        Result := Format(ASpecifier, [cFloat]);
      's':
        Result := Format(ASpecifier, [cText]);
    end;
  except
    on EConvertError do
    begin
      Result := '';
    end;
  end;
end;

class function TFormatSpecifierSites.SampleDetail(const ATypeName, ASpecifier: string): string;
var
  mSample: string;
begin
  mSample := Sample(ASpecifier);
  Result := ATypeName;
  if mSample = '' then
  begin
    Exit;
  end;
  mSample := cQuote + mSample + cQuote;
  if Result = '' then
  begin
    Result := mSample;
  end
  else
  begin
    Result := Result + ' → ' + mSample;
  end;
end;

end.

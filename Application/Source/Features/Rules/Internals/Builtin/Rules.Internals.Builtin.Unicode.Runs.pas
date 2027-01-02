/// <summary>Läufe auffälliger Unicode-Zeichen in Quelltext und Formularen.</summary>
/// <remarks>
/// Läufe auffälliger Zeichen in Quelltext und Formularen, gemeinsam für bidi-control, invisible-char und control-char
/// (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Unicode.Runs;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Wo ein Zeichen steht.</summary>
  TCharPlace = (Code, StringLiteral, Comment);
  /// <summary>Welche Regel ein Zeichen meldet.</summary>
  TCharRule = (Bidi, Invisible, Control);
  {$SCOPEDENUMS OFF}
  /// <summary>Ein auffälliges Zeichen.</summary>
  THit = record
    Code: Integer;
    /// <summary>Offset ab 1 im geprüften Text.</summary>
    Offset: Integer;
    Pos: TTextPosition;
    Confidence: TRuleConfidence;
    /// <summary>Roh im Text; False bei #nnnn in einer Formulardatei.</summary>
    Raw: Boolean;
  end;
  /// <summary>Zusammenhängender Bereich auffälliger Zeichen einer Regel.</summary>
  TRun = record
    Hits: TArray<THit>;
    Place: TCharPlace;
    /// <summary>Hinter dem letzten Zeichen.</summary>
    EndPos: TTextPosition;
    /// <summary>Ende des Bereichs im Text (Offset ab 1, exklusiv).</summary>
    EndOffset: Integer;
    /// <summary>Der umgebende String ist mehrzeilig (''') und lässt sich nicht teilen.</summary>
    MultiLine: Boolean;
  end;

/// <summary>"U+200B" bzw. "50 Zeichen U+200B, U+200C" für einen Bereich.</summary>
function RunCodes(const ARun: TRun): string;

/// <summary>Zusammenhängende Bereiche: gleiche Stelle (Ort), Zeichen direkt hintereinander.</summary>
function RunsOf(ARule: TCharRule; const AContext: TRuleContext): TArray<TRun>;

/// <summary>Korrektur eines Bereichs in der geprüften Datei; nil ohne passende.</summary>
function RunFixes(const ARun: TRun): TArray<TRuleFix>;

/// <summary>Bereich des Laufs ARun.</summary>
function RunRange(const ARun: TRun): TTextRange;

/// <summary>Meldet einen Bereich mit dem Schweregrad aus ReplacementSeverity; Off meldet nichts.</summary>
procedure AddRun(ARule: TCharRule; const ARun: TRun; const AReport: IRuleReport; const ARange: TTextRange;
  const AMessage: string; const AFixes: TArray<TRuleFix>);

/// <summary>Name der Formularklasse in der Unit; Default(TTextRange) ohne.</summary>
function FormClassRange(const AUnitIndex: TUnitIndex; const AFormClass: string): TTextRange;

/// <summary>Meldet die Bereiche einer Regel in der Formulardatei an der passenden Stelle der Unit.</summary>
procedure CheckForm(ARule: TCharRule; const AContext: TRuleContext; const AReport: IRuleReport;
  const AWhat: string; ASkipReplacement: Boolean);

/// <summary>Meldet die Bereiche einer Regel in der Unit und in der Formulardatei.</summary>
procedure CheckText(ARule: TCharRule; const AContext: TRuleContext; const AReport: IRuleReport;
  const AWhat: string);

implementation

uses
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Unicode.Shared,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Dfm.Parser,
  Rules.Internals.Trees,
  System.Generics.Collections,
  Atlas.Common.Dfm.FormModel,
  Rules.Internals.Derived;

function IsBidiControl(AC: Integer): Boolean;
begin
  case AC of
    $061C, $200E, $200F, $202A..$202E, $2066..$2069:
      Result := True;
  else
    Result := False;
  end;
end;

/// <summary>Richtungsmarke ohne Einbettung: legitim in RTL-Text.</summary>
function IsBidiMark(AC: Integer): Boolean;
begin
  Result := (AC = $061C) or (AC = $200E) or (AC = $200F);
end;

function IsInvisible(AC: Integer): Boolean;
begin
  case AC of
    $00AD, $180E, $200B..$200D, $2060..$2064, $FEFF:
      Result := True;
  else
    Result := False;
  end;
end;

function IsBadControl(AC: Integer): Boolean;
begin
  case AC of
    0..8, 11, 14..31, $7F, $FFFD:
      Result := True;
  else
    Result := False;
  end;
end;

function IsRtlLetter(AC: Char): Boolean;
begin
  case Ord(AC) of
    $0590..$08FF, $FB1D..$FDFF, $FE70..$FEFC:
      Result := True;
  else
    Result := False;
  end;
end;

function Matches(ARule: TCharRule; ACode: Integer): Boolean;
begin
  case ARule of
    TCharRule.Bidi:
      Result := IsBidiControl(ACode);
    TCharRule.Invisible:
      Result := IsInvisible(ACode);
  else
    Result := IsBadControl(ACode);
  end;
end;

function CodeName(ACode: Integer): string;
begin
  Result := 'U+' + IntToHex(ACode, 4);
end;

/// <summary>"U+200B" bzw. "50 Zeichen U+200B, U+200C" für einen Bereich.</summary>
function RunCodes(const ARun: TRun): string;
var
  mCodes: TList<Integer>;
  mHit: THit;
  mCode: Integer;
begin
  mCodes := TList<Integer>.Create;
  try
    for mHit in ARun.Hits do
    begin
      if not mCodes.Contains(mHit.Code) then
      begin
        mCodes.Add(mHit.Code);
      end;
    end;
    Result := '';
    for mCode in mCodes do
    begin
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + CodeName(mCode);
    end;
    if Length(ARun.Hits) > 1 then
    begin
      Result := cTexts[TUnicodeText.CharCount].Fmt([Length(ARun.Hits), Result]);
    end;
  finally
    mCodes.Free;
  end;
end;

/// <summary>Ort jedes Zeichens nach den Token des Baums; ohne Baum alles Code.</summary>
function PlacesOf(const AContext: TRuleContext; out AMultiLine: TArray<Boolean>;
  out ATokenStart, ATokenEnd: TArray<Integer>): TArray<TCharPlace>;
var
  mToken: TPascalToken;
  mIndex, mLast: Integer;
  mPlace: TCharPlace;
begin
  SetLength(Result, Length(AContext.Text) + 1);
  SetLength(AMultiLine, Length(AContext.Text) + 1);
  SetLength(ATokenStart, Length(AContext.Text) + 1);
  SetLength(ATokenEnd, Length(AContext.Text) + 1);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := TCharPlace.Code;
    ATokenStart[mIndex] := mIndex;
    ATokenEnd[mIndex] := mIndex + 1;
  end;
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  for mToken in AContext.Tree.Tokens do
  begin
    case mToken.Kind of
      TPascalTokenKind.StringLiteral:
        mPlace := TCharPlace.StringLiteral;
      TPascalTokenKind.Comment, TPascalTokenKind.Directive:
        mPlace := TCharPlace.Comment;
    else
      Continue;
    end;
    mLast := mToken.Offset + Length(mToken.Text);
    if mLast > Length(AContext.Text) then
    begin
      mLast := Length(AContext.Text);
    end;
    for mIndex := mToken.Offset + 1 to mLast do
    begin
      Result[mIndex] := mPlace;
      AMultiLine[mIndex] := TStringLiterals.IsMultilineToken(mToken.Text);
      ATokenStart[mIndex] := mToken.Offset + 1;
      ATokenEnd[mIndex] := mLast + 1;
    end;
  end;
end;

/// <summary>Stehen alle Einbettungen eines Tokens paarweise geschlossen, und enthält es RTL-Schrift?</summary>
function BalancedRtl(const AText: string; AStart, AStop: Integer): Boolean;
var
  mIndex, mEmbeddings, mIsolates: Integer;
  mRtl: Boolean;
begin
  mEmbeddings := 0;
  mIsolates := 0;
  mRtl := False;
  for mIndex := AStart to AStop - 1 do
    case Ord(AText[mIndex]) of
      $202A, $202B, $202D, $202E:
        Inc(mEmbeddings);
      $202C:
        begin
          Dec(mEmbeddings);
          if mEmbeddings < 0 then
          begin
            Exit(False);
          end;
        end;
      $2066..$2068:
        Inc(mIsolates);
      $2069:
        begin
          Dec(mIsolates);
          if mIsolates < 0 then
          begin
            Exit(False);
          end;
        end;
    else
      if IsRtlLetter(AText[mIndex]) then
      begin
        mRtl := True;
      end;
    end;
  Result := mRtl and (mEmbeddings = 0) and (mIsolates = 0);
end;

function ConfidenceOf(ARule: TCharRule; ACode: Integer; APlace: TCharPlace; ABalancedRtl: Boolean): TRuleConfidence;
begin
  Result := TRuleConfidence.High;
  case ARule of
    TCharRule.Bidi:
      if IsBidiMark(ACode) or ((APlace = TCharPlace.StringLiteral) and ABalancedRtl) then
      begin
        Result := TRuleConfidence.Low;
      end;
    TCharRule.Invisible:
      if APlace <> TCharPlace.Code then
      begin
        Result := TRuleConfidence.Medium;
      end;
    TCharRule.Control: ;
  end;
end;

type
  /// <summary>Fasst Treffer zu Bereichen zusammen: gleicher Ort, Zeichen direkt hintereinander.</summary>
  TRunBuilder = class
  private
    FRuns: TArray<TRun>;
    FRun: TRun;
    FOpen: Boolean;
  public
    /// <summary>Schließt den offenen Bereich ab.</summary>
    procedure Flush;
    /// <summary>Hängt einen Treffer an; ein anderer Ort oder eine Lücke beginnt einen neuen Bereich.</summary>
    procedure Add(const AHit: THit; APlace: TCharPlace; AMultiLine: Boolean; AStop: Integer;
      const AEndPos: TTextPosition);
    /// <summary>Alle Bereiche, der offene eingeschlossen.</summary>
    function Runs: TArray<TRun>;
  end;

{ TRunBuilder }
procedure TRunBuilder.Flush;
begin
  if FOpen then
  begin
    FRuns := FRuns + [FRun];
  end;
  FOpen := False;
end;

procedure TRunBuilder.Add(const AHit: THit; APlace: TCharPlace; AMultiLine: Boolean; AStop: Integer;
  const AEndPos: TTextPosition);
begin
  if FOpen and ((FRun.EndOffset <> AHit.Offset) or (FRun.Place <> APlace)) then
  begin
    Flush;
  end;
  if not FOpen then
  begin
    FRun := Default(TRun);
    FRun.Place := APlace;
    FRun.MultiLine := AMultiLine;
    FOpen := True;
  end;
  FRun.Hits := FRun.Hits + [AHit];
  FRun.EndOffset := AStop;
  FRun.EndPos := AEndPos;
end;

function TRunBuilder.Runs: TArray<TRun>;
begin
  Flush;
  Result := FRuns;
end;

/// <summary>Ein Treffer an APos.</summary>
function MakeHit(ACode, AOffset: Integer; const APos: TTextPosition; ARaw: Boolean;
  AConfidence: TRuleConfidence): THit;
begin
  Result.Code := ACode;
  Result.Offset := AOffset;
  Result.Pos := APos;
  Result.Raw := ARaw;
  Result.Confidence := AConfidence;
end;

/// <summary>Meldet die Regel das Zeichen an AIndex (ab 1)? Eine BOM am Dateianfang ist erlaubt.</summary>
function Flagged(ARule: TCharRule; ACode, AIndex: Integer): Boolean;
begin
  Result := Matches(ARule, ACode) and not ((AIndex = 1) and (ACode = $FEFF));
end;

/// <summary>Zeile und Spalte hinter AChar.</summary>
procedure Advance(AChar: Char; var ALine, AColumn: Integer);
begin
  if AChar = #10 then
  begin
    Inc(ALine);
    AColumn := 0;
  end
  else
  begin
    Inc(AColumn);
  end;
end;

/// <summary>Ist die Unit eine ANSI-Datei (ohne BOM, kein gültiges UTF-8)? Ihre Codepage kennt nur der Rechner, auf
/// dem dcc läuft.</summary>
function IsAnsiFile(const AContext: TRuleContext): Boolean;
var
  mBytes: TBytes;
begin
  Result := ReadBytes(AContext, AContext.RelativePath, mBytes) and not TFileEncoding.IsBinaryForm(mBytes) and
    (TFileEncoding.DetectEncoding(mBytes) = TFileEncodingKind.Ansi1252);
end;

/// <summary>U+00AD neben einem anderen Nicht-ASCII-Zeichen einer ANSI-Datei: In einer Codepage mit zwei Bytes je
/// Zeichen (GBK, Big5, Shift-JIS) ist das Byte $AD Teil eines Zeichens, kein weiches Trennzeichen. Gelesen als
/// Windows-1252 sieht es aus wie U+00AD.</summary>
function IsMultiByteTrail(const AText: string; AIndex: Integer): Boolean;
begin
  Result := (Ord(AText[AIndex]) = $00AD) and (((AIndex > 1) and (Ord(AText[AIndex - 1]) > $7F)) or
    ((AIndex < Length(AText)) and (Ord(AText[AIndex + 1]) > $7F)));
end;

/// <summary>Zusammenhängende Bereiche: gleiche Stelle (Ort), Zeichen direkt hintereinander.</summary>
function RunsOf(ARule: TCharRule; const AContext: TRuleContext): TArray<TRun>;
var
  mPlaces: TArray<TCharPlace>;
  mMultiLine: TArray<Boolean>;
  mTokenStart, mTokenEnd: TArray<Integer>;
  mIndex, mLine, mColumn, mCode: Integer;
  mConfidence: TRuleConfidence;
  mBuilder: TRunBuilder;
  mAnsi: Boolean;
begin
  mPlaces := PlacesOf(AContext, mMultiLine, mTokenStart, mTokenEnd);
  mAnsi := (ARule = TCharRule.Invisible) and (Pos(Char($00AD), AContext.Text) > 0) and IsAnsiFile(AContext);
  mLine := 0;
  mColumn := 0;
  mBuilder := TRunBuilder.Create;
  try
    for mIndex := 1 to Length(AContext.Text) do
    begin
      mCode := Ord(AContext.Text[mIndex]);
      if Flagged(ARule, mCode, mIndex) and not (mAnsi and IsMultiByteTrail(AContext.Text, mIndex)) then
      begin
        mConfidence := ConfidenceOf(ARule, mCode, mPlaces[mIndex],
          BalancedRtl(AContext.Text, mTokenStart[mIndex], mTokenEnd[mIndex]));
        mBuilder.Add(MakeHit(mCode, mIndex, TTextPosition.Create(mLine, mColumn), True, mConfidence),
          mPlaces[mIndex], mMultiLine[mIndex], mIndex + 1, TTextPosition.Create(mLine, mColumn + 1));
      end
      else
      begin
        mBuilder.Flush;
      end;
      Advance(AContext.Text[mIndex], mLine, mColumn);
    end;
    Result := mBuilder.Runs;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Höchste Konfidenz eines Bereichs: ein gefährliches Zeichen macht den ganzen Bereich gefährlich.</summary>
function RunConfidence(const ARun: TRun): TRuleConfidence;
var
  mHit: THit;
begin
  Result := TRuleConfidence.Low;
  for mHit in ARun.Hits do
  begin
    if Ord(mHit.Confidence) > Ord(Result) then
    begin
      Result := mHit.Confidence;
    end;
  end;
end;

/// <summary>"#$200B#$200B" für die Zeichen eines Bereichs.</summary>
function CharLiterals(const ARun: TRun; ADecimal: Boolean): string;
var
  mHit: THit;
begin
  Result := '';
  for mHit in ARun.Hits do
  begin
    if ADecimal then
    begin
      Result := Result + '#' + IntToStr(mHit.Code);
    end
    else
    begin
      Result := Result + '#$' + IntToHex(mHit.Code, 4);
    end;
  end;
end;

/// <summary>Korrektur eines Bereichs in der geprüften Datei; nil ohne passende.</summary>
function RunFixes(const ARun: TRun): TArray<TRuleFix>;
var
  mRange: TTextRange;
begin
  Result := nil;
  mRange := TTextRange.Create(ARun.Hits[0].Pos, ARun.EndPos);
  if ARun.Place = TCharPlace.StringLiteral then
  begin
    // 'a<ZWSP>b' → 'a'#$200B'b': gleicher Wert, sichtbar. Mehrzeilige Strings lassen sich nicht teilen.
    if not ARun.MultiLine then
    begin
      Result := [TRuleFix.Create(cTexts[TUnicodeText.ReplaceWith].Fmt([CharLiterals(ARun, False)]),
        [TTextEdit.Create(mRange, '''' + CharLiterals(ARun, False) + '''')], True)];
    end;
  end
  else
  begin
    Result := [TRuleFix.Create(cTexts[TUnicodeText.RemoveChar].Text, [TTextEdit.Create(mRange, '')])];
  end;
end;

function RunRange(const ARun: TRun): TTextRange;
begin
  Result := TTextRange.Create(ARun.Hits[0].Pos, ARun.EndPos);
end;

type
  /// <summary>Text der Formulardatei mit dem Ort jedes Zeichens; #nnnn-Folgen als eigene Treffer.</summary>
  TFormScan = class
  private
    FText: string;
    FDocument: TDfmDocument;
  public
    /// <summary>Formulardatei mit dem Text AText, gleich zerlegt.</summary>
    constructor Create(const AText: string);
    destructor Destroy; override;
    /// <summary>Bereiche einer Regel; Place StringLiteral innerhalb von Hochkommas und bei #nnnn.</summary>
    function Runs(ARule: TCharRule): TArray<TRun>;
    /// <summary>Innerstes Objekt und Property an APos; '' ohne.</summary>
    procedure Locate(const APos: TTextPosition; out AObject: TDfmObject; out AProperty: string);
    /// <summary>Zerlegte Formulardatei.</summary>
    property Document: TDfmDocument read FDocument;
  end;

{ TFormScan }
constructor TFormScan.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FDocument := TDfmParser.Parse(AText);
end;

destructor TFormScan.Destroy;
begin
  FDocument.Free;
  inherited;
end;

type
  /// <summary>Liest die Bereiche einer Regel aus dem Text einer Formulardatei.</summary>
  TFormRunScanner = class
  private
    FText: string;
    FRule: TCharRule;
    FBuilder: TRunBuilder;
    FIndex: Integer;
    FLine: Integer;
    FColumn: Integer;
    FInQuote: Boolean;
    /// <summary>Treffer von AOffset bis AStop (exklusiv) an der aktuellen Spalte.</summary>
    procedure AddHit(ACode, AOffset, AStop: Integer; APlace: TCharPlace; ARaw: Boolean);
    procedure SkipWhile(const AChars: TSysCharSet);
    procedure ScanQuote;
    procedure ScanCharConstant;
    procedure ScanChar;
  public
    constructor Create(const AText: string; ARule: TCharRule);
    destructor Destroy; override;
    function Run: TArray<TRun>;
  end;

{ TFormRunScanner }
constructor TFormRunScanner.Create(const AText: string; ARule: TCharRule);
begin
  inherited Create;
  FText := AText;
  FRule := ARule;
  FBuilder := TRunBuilder.Create;
end;

destructor TFormRunScanner.Destroy;
begin
  FBuilder.Free;
  inherited;
end;

procedure TFormRunScanner.AddHit(ACode, AOffset, AStop: Integer; APlace: TCharPlace; ARaw: Boolean);
begin
  FBuilder.Add(MakeHit(ACode, AOffset, TTextPosition.Create(FLine, FColumn), ARaw,
    ConfidenceOf(FRule, ACode, APlace, False)), APlace, False, AStop,
    TTextPosition.Create(FLine, FColumn + AStop - AOffset));
end;

procedure TFormRunScanner.SkipWhile(const AChars: TSysCharSet);
begin
  while (FIndex <= Length(FText)) and CharInSet(FText[FIndex], AChars) do
  begin
    Inc(FIndex);
  end;
end;

procedure TFormRunScanner.ScanQuote;
begin
  FBuilder.Flush;
  // '' innerhalb eines Strings ist ein Hochkomma, kein Ende.
  if FInQuote and (FIndex < Length(FText)) and (FText[FIndex + 1] = '''') then
  begin
    Inc(FIndex, 2);
    Inc(FColumn, 2);
    Exit;
  end;
  FInQuote := not FInQuote;
  Inc(FIndex);
  Inc(FColumn);
end;

procedure TFormRunScanner.ScanCharConstant;
var
  mStart, mCode: Integer;
  mDigits: string;
begin
  // Zeichenkonstante #8238 oder #$202E.
  mStart := FIndex;
  Inc(FIndex);
  if (FIndex <= Length(FText)) and (FText[FIndex] = '$') then
  begin
    Inc(FIndex);
    SkipWhile(['0'..'9', 'A'..'F', 'a'..'f']);
    mDigits := '$' + Copy(FText, mStart + 2, FIndex - mStart - 2);
  end
  else
  begin
    SkipWhile(['0'..'9']);
    mDigits := Copy(FText, mStart + 1, FIndex - mStart - 1);
  end;
  // Direkt folgende Konstanten setzen den Bereich fort: #8203#8203 ist eine Folge.
  if TryStrToInt(mDigits, mCode) and Matches(FRule, mCode) then
  begin
    AddHit(mCode, mStart, FIndex, TCharPlace.StringLiteral, False);
  end
  else
  begin
    FBuilder.Flush;
  end;
  Inc(FColumn, FIndex - mStart);
end;

procedure TFormRunScanner.ScanChar;
var
  mCode: Integer;
  mPlace: TCharPlace;
begin
  mCode := Ord(FText[FIndex]);
  if Flagged(FRule, mCode, FIndex) then
  begin
    mPlace := TCharPlace.Code;
    if FInQuote then
    begin
      mPlace := TCharPlace.StringLiteral;
    end;
    AddHit(mCode, FIndex, FIndex + 1, mPlace, True);
  end
  else
  begin
    FBuilder.Flush;
  end;
  Advance(FText[FIndex], FLine, FColumn);
  Inc(FIndex);
end;

function TFormRunScanner.Run: TArray<TRun>;
begin
  FIndex := 1;
  while FIndex <= Length(FText) do
  begin
    if FText[FIndex] = '''' then
    begin
      ScanQuote;
    end
    else if not FInQuote and (FText[FIndex] = '#') then
    begin
      ScanCharConstant;
    end
    else
    begin
      ScanChar;
    end;
  end;
  Result := FBuilder.Runs;
end;

function TFormScan.Runs(ARule: TCharRule): TArray<TRun>;
var
  mScanner: TFormRunScanner;
begin
  mScanner := TFormRunScanner.Create(FText, ARule);
  try
    Result := mScanner.Run;
  finally
    mScanner.Free;
  end;
end;

procedure TFormScan.Locate(const APos: TTextPosition; out AObject: TDfmObject; out AProperty: string);

  procedure Visit(AObj: TDfmObject);
  var
    mChild: TDfmObject;
    mProp: TDfmProperty;
  begin
    if not AObj.Range.Encloses(APos) then
    begin
      Exit;
    end;
    AObject := AObj;
    AProperty := '';
    for mProp in AObj.Properties do
    begin
      if mProp.ValueRange.Encloses(APos) or mProp.NameRange.Encloses(APos) then
      begin
        AProperty := mProp.Name;
      end;
    end;
    for mChild in AObj.Children do
    begin
      Visit(mChild);
    end;
  end;

begin
  AObject := nil;
  AProperty := '';
  if FDocument.Root <> nil then
  begin
    Visit(FDocument.Root);
  end;
end;

function OnlyReplacement(const ARun: TRun): Boolean;
var
  mHit: THit;
begin
  for mHit in ARun.Hits do
  begin
    if mHit.Code <> $FFFD then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>
/// Schweregrad eines Bereichs, der nur aus U+FFFD besteht (#1327): Off im Kommentar, Hint im String, sonst der
/// der Regel. dcc übersetzt das Ersatzzeichen in Kommentaren und Strings; nur im Code ist es ein Fehler (E2038).
/// Ein Ersatzzeichen im String deutet auf ein beim Umkodieren verlorenes Zeichen hin, ist aber kein Fehler.
/// </summary>
function ReplacementSeverity(ARule: TCharRule; const ARun: TRun): TRuleSeverity;
begin
  Result := TRuleSeverity.Default;
  if (ARule <> TCharRule.Control) or not OnlyReplacement(ARun) then
  begin
    Exit;
  end;
  case ARun.Place of
    TCharPlace.Comment:
      Result := TRuleSeverity.Off;
    TCharPlace.StringLiteral:
      Result := TRuleSeverity.Hint;
    TCharPlace.Code: ;
  end;
end;

/// <summary>Meldet einen Bereich mit dem Schweregrad aus ReplacementSeverity; Off meldet nichts.</summary>
procedure AddRun(ARule: TCharRule; const ARun: TRun; const AReport: IRuleReport; const ARange: TTextRange;
  const AMessage: string; const AFixes: TArray<TRuleFix>);
var
  mSeverity: TRuleSeverity;
begin
  mSeverity := ReplacementSeverity(ARule, ARun);
  if mSeverity = TRuleSeverity.Off then
  begin
    Exit;
  end;
  if mSeverity = TRuleSeverity.Default then
  begin
    AReport.Add(ARange, AMessage, RunConfidence(ARun), AFixes);
  end
  else
  begin
    AReport.AddWithSeverity(ARange, AMessage, mSeverity, AFixes);
  end;
end;

/// <summary>Name der Formularklasse in der Unit; Default(TTextRange) ohne.</summary>
function FormClassRange(const AUnitIndex: TUnitIndex; const AFormClass: string): TTextRange;
var
  mSymbol: TIndexSymbol;
begin
  Result := Default(TTextRange);
  for mSymbol in AUnitIndex.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.ClassType) and (mSymbol.Container = '') and
      SameText(mSymbol.Name, AFormClass) then
    begin
      Exit(mSymbol.SelectionRange);
    end;
  end;
end;

type
  /// <summary>Meldet die Bereiche einer Regel in der Formulardatei an der passenden Stelle der Unit.</summary>
  TFormCharCheck = class
  private
    FRule: TCharRule;
    FContext: TRuleContext;
    FReport: IRuleReport;
    FWhat: string;
    FScan: TFormScan;
    FCache: IRuleDerivedCache;
    FUnitIndex: TUnitIndex;
    FFormClass: string;
    FClassRange: TTextRange;
    /// <summary>Feld der Komponente in der Formularklasse; sonst die Formularklasse.</summary>
    function FieldRange(AObject: TDfmObject): TTextRange;
    /// <summary>AFix als einzige Korrektur, angewendet auf die Formulardatei.</summary>
    function InFormFile(const AFix: TRuleFix): TArray<TRuleFix>;
    /// <summary>Korrektur in der Formulardatei; nil ohne.</summary>
    function FormFixes(const ARun: TRun): TArray<TRuleFix>;
    /// <summary>Meldet den Lauf ARun mit Objekt und Property der Formulardatei.</summary>
    procedure ReportRun(const ARun: TRun);
  public
    /// <summary>Prüfung der Formulardatei aus AContext für die Regel ARule; AWhat nennt die Zeichen in der
    /// Meldung.</summary>
    constructor Create(ARule: TCharRule; const AContext: TRuleContext; const AReport: IRuleReport;
      const AWhat: string);
    destructor Destroy; override;
    /// <summary>ASkipReplacement: Bereiche nur aus U+FFFD übergehen.</summary>
    procedure Run(ASkipReplacement: Boolean);
  end;

{ TFormCharCheck }
constructor TFormCharCheck.Create(ARule: TCharRule; const AContext: TRuleContext; const AReport: IRuleReport;
  const AWhat: string);
begin
  inherited Create;
  FRule := ARule;
  FContext := AContext;
  FReport := AReport;
  FWhat := AWhat;
  FScan := TFormScan.Create(AContext.FormText);
end;

destructor TFormCharCheck.Destroy;
begin
  FScan.Free;
  inherited;
end;

function TFormCharCheck.FieldRange(AObject: TDfmObject): TTextRange;
var
  mSymbol: TIndexSymbol;
begin
  Result := FClassRange;
  if (AObject = nil) or (AObject = FScan.Document.Root) then
  begin
    Exit;
  end;
  for mSymbol in FUnitIndex.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Field) and SameText(mSymbol.Container, FFormClass) and
      SameText(mSymbol.Name, AObject.Name) then
    begin
      Exit(mSymbol.SelectionRange);
    end;
  end;
end;

/// <summary>" (Objekt.Property)" für die Meldung; '' ohne Objekt.</summary>
function WhereText(AObject: TDfmObject; const AProperty: string): string;
begin
  Result := '';
  if AObject = nil then
  begin
    Exit;
  end;
  Result := AObject.DisplayName;
  if AProperty <> '' then
  begin
    Result := Result + '.' + AProperty;
  end;
  if Result <> '' then
  begin
    Result := ' (' + Result + ')';
  end;
end;

function TFormCharCheck.InFormFile(const AFix: TRuleFix): TArray<TRuleFix>;
var
  mFix: TRuleFix;
begin
  mFix := AFix;
  mFix.FileName := FContext.FormFile;
  Result := [mFix];
end;

function TFormCharCheck.FormFixes(const ARun: TRun): TArray<TRuleFix>;
begin
  Result := nil;
  if FContext.FormFile = '' then
  begin
    Exit;
  end;
  // Rohe Zeichen in einem String der Formulardatei: als #nnnn ausschreiben, wie Delphi es tut.
  if (ARun.Place = TCharPlace.StringLiteral) and ARun.Hits[0].Raw and ARun.Hits[High(ARun.Hits)].Raw then
  begin
    Result := InFormFile(TRuleFix.Create(cTexts[TUnicodeText.ReplaceInForm].Fmt([CharLiterals(ARun, True)]),
      [TTextEdit.Create(RunRange(ARun), '''' + CharLiterals(ARun, True) + '''')], True));
  end
  else if ARun.Place = TCharPlace.Code then
  begin
    Result := InFormFile(TRuleFix.Create(cTexts[TUnicodeText.RemoveInForm].Text, [TTextEdit.Create(RunRange(ARun),
      '')]));
  end;
end;

procedure TFormCharCheck.ReportRun(const ARun: TRun);
var
  mObject: TDfmObject;
  mProperty: string;
begin
  FScan.Locate(ARun.Hits[0].Pos, mObject, mProperty);
  AddRun(FRule, ARun, FReport, FieldRange(mObject), cTexts[TUnicodeText.InFormFile].Fmt(
    [ARun.Hits[0].Pos.Line + 1, WhereText(mObject, mProperty), FWhat, RunCodes(ARun)]), FormFixes(ARun));
end;

procedure TFormCharCheck.Run(ASkipReplacement: Boolean);
var
  mRun: TRun;
begin
  if FScan.Document.Root = nil then
  begin
    Exit;
  end;
  FFormClass := FScan.Document.Root.TypeName;
  FCache := TRuleDerived.Open(FContext);
  FUnitIndex := TRuleDerived.UnitIndex(FCache, FContext);
  // Ohne Formularklasse in der Unit: am Anfang der Unit.
  FClassRange := FormClassRange(FUnitIndex, FFormClass);
  for mRun in FScan.Runs(FRule) do
  begin
    // U+FFFD an ungültigen Bytes meldet control-char schon mit Zeile und Spalte.
    if not (ASkipReplacement and OnlyReplacement(mRun)) then
    begin
      ReportRun(mRun);
    end;
  end;
end;

/// <summary>Meldet die Bereiche einer Regel in der Formulardatei an der passenden Stelle der Unit.</summary>
procedure CheckForm(ARule: TCharRule; const AContext: TRuleContext; const AReport: IRuleReport;
  const AWhat: string; ASkipReplacement: Boolean);
var
  mCheck: TFormCharCheck;
begin
  if (AContext.FormText = '') or (AContext.Tree = nil) or TFormModel.IsBinary(AContext.FormText) then
  begin
    Exit;
  end;
  mCheck := TFormCharCheck.Create(ARule, AContext, AReport, AWhat);
  try
    mCheck.Run(ASkipReplacement);
  finally
    mCheck.Free;
  end;
end;

/// <summary>Meldet die Bereiche einer Regel in der Unit und in der Formulardatei.</summary>
procedure CheckText(ARule: TCharRule; const AContext: TRuleContext; const AReport: IRuleReport;
  const AWhat: string);
var
  mRun: TRun;
begin
  for mRun in RunsOf(ARule, AContext) do
  begin
    AReport.Add(RunRange(mRun), AWhat + ' ' + RunCodes(mRun), RunConfidence(mRun), RunFixes(mRun));
  end;
  CheckForm(ARule, AContext, AReport, AWhat, False);
end;

end.

unit Editing.Properties.Tests;

// Eigenschaftsbasierte Tests von Atlas selbst (#2629, Vorlage Atlas.Testing.Properties): Zufallseingaben mit festem
// Startwert und fester Zahl von Läufen, damit die CI nicht wackelt. Freie Läufe (anderer Startwert) nur lokal: Seed
// und Runs oben ändern oder die Umgebungsvariable ATLAS_PROPERTY_SEED setzen und cSeed auf 0 stellen.
//   - Formatierer: zweimal formatieren ergibt dasselbe wie einmal; die Tokenfolge bleibt.
//   - Tokenizer: die Tokens setzen den Text lückenlos zusammen (Zwischenräume und Tokentexte ergeben die Eingabe).
//   - Parser: kein Absturz bei beliebigem Text, Fehlerpositionen liegen innerhalb des Texts; erzeugte Units liest er
//     überwiegend ohne Syntaxfehler (Gen.UnitText).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPropertyTests = class
  public
    [Test]
    procedure FormatTwiceEqualsOnce;
    [Test]
    procedure FormatKeepsTheTokens;
    [Test]
    procedure TokensReassembleTheInput;
    [Test]
    procedure ParserSurvivesAnyText;
    [Test]
    procedure ErrorPositionsLieInsideTheText;
    [Test]
    procedure GeneratedUnitsMostlyParse;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Testing.Properties,
  Atlas.Text.Lines.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Configuration.Contract,
  Editing.Internals.Formatter;

const
  /// <summary>Fester Startwert der CI; derselbe Wert gibt in jeder Delphi-Fassung dieselben Fälle.</summary>
  cSeed = 20260801;
  cRuns = 150;
  /// <summary>Anteil der erzeugten Units, die ohne Syntaxfehler gelesen werden, mindestens (Prozent).</summary>
  cMinParsedPercent = 90;

/// <summary>Syntaxfehler, wie Atlas sie zeigt: Fehler in inaktiven Zweigen von {$IFDEF} zählen nicht.</summary>
function SyntaxErrors(const AText: string): TArray<TSyntaxDiagnostic>;
var
  mTree: TSyntaxTree;
begin
  if TPascalParser.ActiveDiagnostics(AText, nil, Result) then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := mTree.Diagnostics;
  finally
    mTree.Free;
  end;
end;

function Formatted(const AText: string): string;
begin
  Result := TFormatter.FormatText(AText, TPascalLexer.Tokenize(AText), TFormatStyle.Default);
end;

/// <summary>Die Tokenfolge: je Token Art und Text; Leerraum am Ende eines Zeilenkommentars entfernt der Formatierer
/// mit dem Leerraum am Zeilenende und gehört nicht dazu.</summary>
function TokenTexts(const AText: string): string;
var
  mToken: TPascalToken;
begin
  Result := '';
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    Result := Result + IntToStr(Ord(mToken.Kind)) + ':' + TrimRight(mToken.Text) + #1;
  end;
end;

/// <summary>Die Tokens ergeben mit den Zwischenräumen den Text: Der Tokentext steht an seinem Offset, die Lücken davor
/// sind Leerraum.</summary>
function Reassembled(const AText: string; out AReason: string): string;
var
  mToken: TPascalToken;
  mFrom, mGap: Integer;
begin
  Result := '';
  AReason := '';
  mFrom := 1;
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    if (mToken.Offset + 1 < mFrom) or (Copy(AText, mToken.Offset + 1, Length(mToken.Text)) <> mToken.Text) then
    begin
      AReason := 'Token überlappt oder steht nicht an seinem Offset: ' + mToken.Text;
      Exit;
    end;
    for mGap := mFrom to mToken.Offset do
    begin
      if Ord(AText[mGap]) > 32 then
      begin
        AReason := 'Lücke mit Zeichen zwischen den Tokens bei ' + IntToStr(mGap);
        Exit;
      end;
    end;
    Result := Result + Copy(AText, mFrom, mToken.Offset + 1 - mFrom) + mToken.Text;
    mFrom := mToken.Offset + 1 + Length(mToken.Text);
  end;
  Result := Result + Copy(AText, mFrom, Length(AText));
end;

function LineLengths(const AText: string): TArray<Integer>;
var
  mIndex, mCurrent: Integer;
  mLengths: TList<Integer>;
begin
  mLengths := TList<Integer>.Create;
  try
    mCurrent := 0;
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      if (AText[mIndex] = #13) or (AText[mIndex] = #10) then
      begin
        if (AText[mIndex] = #13) and (mIndex < Length(AText)) and (AText[mIndex + 1] = #10) then
        begin
          Inc(mIndex);
        end;
        mLengths.Add(mCurrent);
        mCurrent := 0;
      end
      else
      begin
        Inc(mCurrent);
      end;
      Inc(mIndex);
    end;
    mLengths.Add(mCurrent);
    Result := mLengths.ToArray;
  finally
    mLengths.Free;
  end;
end;

function InsideText(const AText: string; const APosition: TTextPosition): Boolean;
var
  mLines: TArray<Integer>;
begin
  mLines := LineLengths(AText);
  Result := (APosition.Line >= 0) and (APosition.Line < Length(mLines)) and (APosition.Character >= 0) and
    (APosition.Character <= mLines[APosition.Line]);
end;

{ TAtlasPropertyTests }

procedure TAtlasPropertyTests.FormatTwiceEqualsOnce;
begin
  TProperty.Check<string>(Gen.UnitText, cRuns,
    function(const ASource: string): Boolean
    var
      mOnce: string;
    begin
      mOnce := Formatted(ASource);
      Result := Formatted(mOnce) = mOnce;
    end, cSeed);
end;

procedure TAtlasPropertyTests.FormatKeepsTheTokens;
begin
  TProperty.Check<string>(Gen.UnitText, cRuns,
    function(const ASource: string): Boolean
    begin
      Result := TokenTexts(Formatted(ASource)) = TokenTexts(ASource);
    end, cSeed);
end;

procedure TAtlasPropertyTests.TokensReassembleTheInput;
var
  mReassemble: TPropertyFunc<string>;
  mReason: string;
begin
  mReason := '';
  mReassemble :=
    function(const ASource: string): Boolean
    begin
      Result := Reassembled(ASource, mReason) = ASource;
    end;
  TProperty.Check<string>(Gen.UnitText, cRuns, mReassemble, cSeed);
  TProperty.Check<string>(Gen.Unicode(80), cRuns, mReassemble, cSeed);
  TProperty.Check<string>(Gen.Controls(80), cRuns, mReassemble, cSeed);
end;

procedure TAtlasPropertyTests.ParserSurvivesAnyText;
var
  mSurvives: TPropertyFunc<string>;
begin
  mSurvives :=
    function(const ASource: string): Boolean
    var
      mTree: TSyntaxTree;
    begin
      mTree := TSyntaxTreeCache.Parse(ASource);
      try
        Result := mTree <> nil;
      finally
        mTree.Free;
      end;
    end;
  TProperty.Check<string>(Gen.Unicode(120), cRuns, mSurvives, cSeed);
  TProperty.Check<string>(Gen.Controls(120), cRuns, mSurvives, cSeed);
  TProperty.Check<string>(Gen.Expression, cRuns, mSurvives, cSeed);
  TProperty.Check<string>(Gen.UnitText, cRuns, mSurvives, cSeed);
end;

procedure TAtlasPropertyTests.ErrorPositionsLieInsideTheText;
var
  mInside: TPropertyFunc<string>;
begin
  mInside :=
    function(const ASource: string): Boolean
    var
      mDiagnostic: TSyntaxDiagnostic;
    begin
      Result := True;
      for mDiagnostic in SyntaxErrors(ASource) do
      begin
        Result := Result and InsideText(ASource, mDiagnostic.StartPos) and InsideText(ASource, mDiagnostic.EndPos);
      end;
    end;
  TProperty.Check<string>(Gen.Unicode(120), cRuns, mInside, cSeed);
  TProperty.Check<string>(Gen.Controls(120), cRuns, mInside, cSeed);
  TProperty.Check<string>(Gen.UnitText, cRuns, mInside, cSeed);
end;

procedure TAtlasPropertyTests.GeneratedUnitsMostlyParse;
var
  mGen: IGen<string>;
  mRandom: TPropertyRandom;
  mIndex, mParsed: Integer;
begin
  mGen := Gen.UnitText;
  mRandom := TPropertyRandom.Create(cSeed);
  try
    mParsed := 0;
    for mIndex := 1 to cRuns do
    begin
      if Length(SyntaxErrors(mGen.Generate(mRandom, 1 + mIndex * 99 div cRuns))) = 0 then
      begin
        Inc(mParsed);
      end;
    end;
  finally
    mRandom.Free;
  end;
  Assert.IsTrue(mParsed * 100 >= cRuns * cMinParsedPercent,
    Format('Nur %d von %d erzeugten Units ohne Syntaxfehler (mindestens %d %%)', [mParsed, cRuns, cMinParsedPercent]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPropertyTests);

end.

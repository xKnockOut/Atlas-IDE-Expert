/// <summary>Regel confusable-identifier: Bezeichner mit verwechselbaren Zeichen.</summary>
/// <remarks>
/// Regel confusable-identifier aus Rules.Internals.Builtin.Unicode (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unicode.ConfusableIdentifier;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TConfusableIdentifierRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Lateinisches Gegenstück eines verwechselbaren Zeichens (kyrillisch "а" → "a"); #0 ohne.</summary>
    class function LatinOf(AChar: Char): Char; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Unicode.FileEncodingUnsupported,
  Rules.Internals.Builtin.Unicode.Runs,
  Atlas.Common.Severity.Contract;

function HasIllegalChar(const AText: string): Boolean;
var
  mIndex, mSize: Integer;
begin
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    if TFileEncodingUnsupportedRule.IsIllegal(CodeAt(AText, mIndex, mSize)) then
    begin
      Exit(True);
    end;
    Inc(mIndex, mSize);
  end;
  Result := False;
end;

type
  TScript = (Other, Latin, Greek, Cyrillic);

function ScriptOf(AC: Char): TScript;
begin
  case Ord(AC) of
    Ord('A')..Ord('Z'), Ord('a')..Ord('z'), $00C0..$024F:
      Result := TScript.Latin;
    $0370..$03FF:
      Result := TScript.Greek;
    $0400..$04FF, $0500..$052F:
      Result := TScript.Cyrillic;
  else
    Result := TScript.Other;
  end;
end;

const
  // Auszug aus der Unicode-Confusables-Liste: Zeichen, die lateinischen Buchstaben gleichen; cConfusableLatin
  // nennt an gleicher Stelle das lateinische Gegenstück.
  cConfusableChars =
    // Kyrillisch klein
    #$0430#$0435#$043E#$0440#$0441#$0445#$0443#$0456#$0458#$0455#$0501#$04BB +
    // Kyrillisch groß
    #$0410#$0412#$0415#$041A#$041C#$041D#$041E#$0420#$0421#$0422#$0425#$0406#$0408#$0405 +
    // Griechisch
    #$03BF#$03BD#$0391#$0392#$0395#$0396#$0397#$0399#$039A#$039C#$039D#$039F#$03A1#$03A4#$03A5#$03A7;
  cConfusableLatin = 'aeopcxyijsdh' + 'ABEKMHOPCTXIJS' + 'ovABEZHIKMNOPTYX';

{ TConfusableIdentifierRule }
function TConfusableIdentifierRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('confusable-identifier', TRuleSeverity.Warning,
    cTexts[TUnicodeText.ConfusableTitle].Text);
end;

class function TConfusableIdentifierRule.LatinOf(AChar: Char): Char;
var
  mIndex: Integer;
begin
  mIndex := Pos(AChar, cConfusableChars);
  if mIndex = 0 then
  begin
    Result := #0;
  end
  else
  begin
    Result := cConfusableLatin[mIndex];
  end;
end;

type
  TScripts = set of TScript;
  /// <summary>Schriften und Gegenstücke der Zeichen eines Bezeichners.</summary>
  TIdentifierScan = record
    Scripts: TScripts;
    NonAscii: Boolean;
    /// <summary>Mindestens ein Zeichen hat ein lateinisches Gegenstück.</summary>
    Confusable: Boolean;
    /// <summary>Jedes Nicht-ASCII-Zeichen hat ein lateinisches Gegenstück.</summary>
    OnlyLookalikes: Boolean;
    /// <summary>Bezeichner mit lateinischen Gegenstücken.</summary>
    Replaced: string;
  end;

function ScanIdentifier(const AText: string): TIdentifierScan;
var
  mChar, mLatin: Char;
begin
  Result := Default(TIdentifierScan);
  Result.OnlyLookalikes := True;
  for mChar in AText do
  begin
    mLatin := mChar;
    if Ord(mChar) > 127 then
    begin
      Result.NonAscii := True;
      mLatin := TConfusableIdentifierRule.LatinOf(mChar);
      Result.Confusable := Result.Confusable or (mLatin <> #0);
      Result.OnlyLookalikes := Result.OnlyLookalikes and (mLatin <> #0);
    end;
    if mLatin = #0 then
    begin
      mLatin := mChar;
    end;
    Result.Replaced := Result.Replaced + mLatin;
    Include(Result.Scripts, ScriptOf(mChar));
  end;
end;

procedure ReportIdentifier(const AToken: TPascalToken; const AScan: TIdentifierScan; const AReport: IRuleReport);
var
  mRange: TTextRange;
  mFixes: TArray<TRuleFix>;
begin
  mRange := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  if AScan.Confusable and ((TScript.Latin in AScan.Scripts) or AScan.OnlyLookalikes) then
  begin
    mFixes := nil;
    // Eindeutig nur, wenn jedes Nicht-ASCII-Zeichen ein lateinisches Gegenstück hat.
    if AScan.OnlyLookalikes then
    begin
      mFixes := [TRuleFix.Create(cTexts[TUnicodeText.ReplaceLatin].Fmt([AScan.Replaced]),
        [TTextEdit.Create(mRange, AScan.Replaced)])];
    end;
    AReport.Add(mRange, cTexts[TUnicodeText.Confusable].Fmt([AToken.Text, AScan.Replaced]), TRuleConfidence.High,
      mFixes);
  end
  else if (TScript.Latin in AScan.Scripts) and (AScan.Scripts * [TScript.Greek, TScript.Cyrillic] <> []) then
  begin
    AReport.Add(mRange, cTexts[TUnicodeText.MixedScripts].Fmt([AToken.Text]), TRuleConfidence.Medium);
  end
  else
  begin
    AReport.Add(mRange, cTexts[TUnicodeText.NonAscii].Fmt([AToken.Text]), TRuleConfidence.Low);
  end;
end;

procedure TConfusableIdentifierRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mToken: TPascalToken;
  mScan: TIdentifierScan;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  for mToken in AContext.Tree.Tokens do
  begin
    // Satz- und Sonderzeichen machen keinen Bezeichner; das meldet file-encoding-unsupported.
    if (mToken.Kind = TPascalTokenKind.Identifier) and not HasIllegalChar(mToken.Text) then
    begin
      mScan := ScanIdentifier(mToken.Text);
      if mScan.NonAscii then
      begin
        ReportIdentifier(mToken, mScan, AReport);
      end;
    end;
  end;
end;

end.

/// <summary>Regel conditional-directive-unbalanced: bedingte Direktiven unvollständig oder unbekannt.</summary>
/// <remarks>
/// Regel conditional-directive-unbalanced aus Rules.Internals.Builtin.Directives (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Directives.Unbalanced;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures;

const
  cConditionalDirectiveUnbalancedRuleId = 'conditional-directive-unbalanced';

type
  TConditionalDirectiveUnbalancedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DirectiveNames,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Text.Fuzzy,
  Atlas.Text.Lines,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Directives.Shared,
  Atlas.Common.Severity.Contract;

const
  /// <summary>BDS-Nummer von Delphi 13: ab hier ist eine unbekannte Direktive ein Fehler (E1030, #1382).</summary>
  cDelphi13 = '37.0';

type
  /// <summary>Offenes {$IF…} mit seiner Kette aus {$ELSEIF}/{$ELSE}.</summary>
  TOpenConditional = record
    /// <summary>Index der öffnenden Direktive in den Token.</summary>
    Opening: Integer;
    /// <summary>Index der letzten Direktive der Kette.</summary>
    Last: Integer;
    Name: string;
    /// <summary>Bedingung für die Meldung, z. B. DEBUG oder not DEBUG.</summary>
    Condition: string;
    HadElse: Boolean;
    /// <summary>Fragt diese oder eine umschließende Kette FPC ab?</summary>
    Fpc: Boolean;
  end;

/// <summary>Leerraum zu einem Zeichen zusammengefasst, höchstens AMax Zeichen.</summary>
function Compact(const AText: string; AMax: Integer): string;
var
  mCh: Char;
  mSpace: Boolean;
begin
  Result := '';
  mSpace := False;
  for mCh in Trim(AText) do
  begin
    if CharInSet(mCh, [' ', #9, #10, #13]) then
    begin
      mSpace := True;
    end
    else
    begin
      if mSpace then
      begin
        Result := Result + ' ';
      end;
      mSpace := False;
      Result := Result + mCh;
    end;
  end;
  if Length(Result) > AMax then
  begin
    Result := Copy(Result, 1, AMax - 1) + '…';
  end;
end;

/// <summary>Erstes Wort bis Leerraum oder Komma.</summary>
function FirstWord(const AText: string): string;
var
  mIndex: Integer;
begin
  mIndex := 1;
  while (mIndex <= Length(AText)) and not CharInSet(AText[mIndex], [' ', #9, #10, #13, ',']) do
  begin
    Inc(mIndex);
  end;
  Result := Copy(AText, 1, mIndex - 1);
end;

/// <summary>Bezeichnerzeichen am Anfang von AText: dcc liest das Symbol einer Direktive nur so weit und übergeht den
/// Rest ({$DEFINE DELPHI10.2_TOKYO_UP} definiert DELPHI10). Ziffern vorn nimmt dcc auch ({$define 32Bit}).</summary>
function LeadingIdentifier(const AText: string): string;
var
  mIndex: Integer;
begin
  mIndex := 1;
  while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
  begin
    Inc(mIndex);
  end;
  Result := Copy(AText, 1, mIndex - 1);
end;

{ TConditionalDirectiveUnbalancedRule }
function TConditionalDirectiveUnbalancedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cConditionalDirectiveUnbalancedRuleId, TRuleSeverity.Error,
    cTexts[TDirectivesText.ConditionalTitle].Text);
end;

type
  /// <summary>Ein Lauf von TConditionalDirectiveUnbalancedRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TConditionalDirectiveUnbalancedScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TArray<TPascalToken>;
    FStack: TArray<TOpenConditional>;
    FOptions: TArray<Integer>;
    FOptionInBranch: Boolean;
    FLineBreak, FUnknownCode: string;
    /// <summary>Programm für Free Pascal: {$MODE …} steht außerhalb jedes bedingten Zweigs eines Programms. Delphi
    /// übersetzt es nicht (fpc Datei.dpr); unbekannte Namen sind dort Direktiven von FPC. Eine Unit mit {$MODE}
    /// ohne Zweig bleibt gemeldet: Sie kann in einem Delphi-Projekt stehen.</summary>
    FFpcSource: Boolean;
    function RangeOf(AIndex: Integer): TTextRange;
    function InFpcBranch: Boolean;
    function InInactive(AIndex: Integer): Boolean;
    function UnknownConfidence: TRuleConfidence;
    function ReplaceFix(AIndex: Integer; const AWord, AReplacement, AShown: string; AFrom: Integer;
      out AFix: TRuleFix): Boolean;
    function RemoveFix(AIndex: Integer; const ATitle: string): TRuleFix;
    function EndifFix(const AOpen: TOpenConditional; out AFix: TRuleFix): Boolean;
    procedure Stray(AIndex: Integer; const AName: string);
    procedure CheckSymbol(AIndex: Integer; const AName, ARest: string);
    procedure CheckAlignValue(AIndex: Integer; const AValue: string; ALong: Boolean);
    procedure CheckShortSwitches(AIndex: Integer; const ABody: string);
    procedure CheckUnknown(AIndex: Integer; const AName: string);
    procedure CheckWarn(AIndex, AFrom: Integer; const ARest: string);
    procedure Open(AIndex: Integer; const AName, ARest: string);
    procedure Unclosed(const AItem: TOpenConditional; ATop: Boolean);
    procedure VisitElse(AIndex: Integer; const AName, ARest: string);
    procedure VisitEnd(AIndex: Integer; const AName: string);
    procedure VisitOther(AIndex: Integer; const ABody, AName, ARest: string);
    procedure Visit(AIndex: Integer);
    procedure CheckOptionStack;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TConditionalDirectiveUnbalancedScan }
constructor TConditionalDirectiveUnbalancedScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TConditionalDirectiveUnbalancedScan.RangeOf(AIndex: Integer): TTextRange;
begin
  Result := TTextRange.Create(FTokens[AIndex].StartPos, FTokens[AIndex].EndPos);
end;

function TConditionalDirectiveUnbalancedScan.InFpcBranch: Boolean;
begin
  Result := (FStack <> nil) and FStack[High(FStack)].Fpc;
end;

/// <summary>Steht die Direktive AIndex in einem Zweig, der unter den Defines des Projekts nicht gilt? dcc
/// überspringt ihn und liest dort nur die Bedingungen ({$ifdef BSD}{$linklib c}{$endif} meldet er nicht).
/// </summary>
function TConditionalDirectiveUnbalancedScan.InInactive(AIndex: Integer): Boolean;
var
  mRange: TTextRange;
  mPos: TTextPosition;
begin
  mPos := FTokens[AIndex].StartPos;
  for mRange in FContext.InactiveRanges do
  begin
    if ((mRange.StartPos.Line < mPos.Line) or (mRange.StartPos.Line = mPos.Line) and
      (mRange.StartPos.Character <= mPos.Character)) and ((mPos.Line < mRange.EndPos.Line) or
      (mPos.Line = mRange.EndPos.Line) and (mPos.Character < mRange.EndPos.Character)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Konfidenz eines unbekannten Namens: In einem bedingten Zweig weiß die Regel nicht, ob er gilt, und
/// dcc meldet nur aus geltenden Zweigen (z. B. {$error} im {$else} hinter {$if defined(TARGET_x64)}).</summary>
function TConditionalDirectiveUnbalancedScan.UnknownConfidence: TRuleConfidence;
begin
  if FStack = nil then
  begin
    Result := TRuleConfidence.High;
  end
  else
  begin
    Result := TRuleConfidence.Low;
  end;
end;

/// <summary>Korrektur, die das Wort AWord (ab Zeichen AFrom der Direktive) durch AReplacement in seiner
/// Schreibweise ersetzt; AShown steht im Titel.</summary>
function TConditionalDirectiveUnbalancedScan.ReplaceFix(AIndex: Integer; const AWord, AReplacement, AShown: string;
  AFrom: Integer;
  out AFix: TRuleFix): Boolean;
var
  mAt: Integer;
  mStart: TTextPosition;
begin
  AFix := Default(TRuleFix);
  mAt := PosEx(AWord, FTokens[AIndex].Text, AFrom);
  Result := (mAt > 0) and (FTokens[AIndex].StartPos.Line = FTokens[AIndex].EndPos.Line);
  if not Result then
  begin
    Exit;
  end;
  mStart := TTextPosition.Create(FTokens[AIndex].StartPos.Line, FTokens[AIndex].StartPos.Character + mAt - 1);
  AFix := TRuleFix.Create(cTexts[TDirectivesText.FixTypo].Fmt([AShown]),
    [TTextEdit.Create(TTextRange.Create(mStart, TTextPosition.Create(mStart.Line, mStart.Character + Length(AWord))),
    LikeOriginal(AWord, AReplacement))]);
end;

/// <summary>Entfernt die Direktive AIndex, steht sie allein in der Zeile, mitsamt der Zeile.</summary>
function TConditionalDirectiveUnbalancedScan.RemoveFix(AIndex: Integer; const ATitle: string): TRuleFix;
var
  mLine: Integer;
  mAlone: Boolean;
begin
  mLine := FTokens[AIndex].StartPos.Line;
  mAlone := FTokens[AIndex].EndPos.Line = mLine;
  if mAlone and (AIndex > 0) then
  begin
    mAlone := FTokens[AIndex - 1].EndPos.Line < mLine;
  end;
  if mAlone and (AIndex < High(FTokens)) then
  begin
    mAlone := FTokens[AIndex + 1].StartPos.Line > mLine;
  end;
  if mAlone then
  begin
    Result := TRuleFix.Create(ATitle, [TTextEdit.Create(TTextRange.Create(mLine, 0, mLine + 1, 0), '')]);
  end
  else
  begin
    Result := TRuleFix.Create(ATitle, [TTextEdit.Create(RangeOf(AIndex), '')]);
  end;
end;

/// <summary>{$ENDIF} vor der ersten Leerzeile hinter der Kette; False ohne Leerzeile.</summary>
function TConditionalDirectiveUnbalancedScan.EndifFix(const AOpen: TOpenConditional; out AFix: TRuleFix): Boolean;
var
  mIndex, mLine: Integer;
begin
  AFix := Default(TRuleFix);
  for mIndex := AOpen.Last + 1 to High(FTokens) do
  begin
    if FTokens[mIndex].StartPos.Line > FTokens[mIndex - 1].EndPos.Line + 1 then
    begin
      mLine := FTokens[mIndex - 1].EndPos.Line;
      AFix := TRuleFix.Create(cTexts[TDirectivesText.AddEndif].Fmt([mLine + 1]),
        [TTextEdit.Create(TTextRange.Create(mLine + 1, 0, mLine + 1, 0),
        StringOfChar(' ', FTokens[AOpen.Opening].StartPos.Character) + '{$ENDIF}' + FLineBreak)]);
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TConditionalDirectiveUnbalancedScan.Stray(AIndex: Integer; const AName: string);
begin
  FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.NoIf].Fmt([AName]), TRuleConfidence.High,
    [RemoveFix(AIndex, cTexts[TDirectivesText.RemoveExtra].Fmt([AName]))]);
end;

procedure TConditionalDirectiveUnbalancedScan.CheckSymbol(AIndex: Integer; const AName, ARest: string);
var
  mSymbol: string;
begin
  mSymbol := FirstWord(ARest);
  if mSymbol = '' then
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.NoSymbol].Fmt([AName]), TRuleConfidence.High);
  end
  else if LeadingIdentifier(mSymbol) = '' then
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.BadSymbol].Fmt([mSymbol, AName]),
      TRuleConfidence.High);
  end;
end;

procedure TConditionalDirectiveUnbalancedScan.CheckAlignValue(AIndex: Integer; const AValue: string; ALong: Boolean);
begin
  if AValue = '' then
  begin
    Exit;
  end;
  if MatchText(AValue, ['1', '2', '4', '8', '16']) then
  begin
    Exit;
  end;
  if ALong and MatchText(AValue, ['ON', 'OFF']) then
  begin
    Exit;
  end;
  if not ALong and not CharInSet(AValue[1], ['0'..'9']) then
  begin
    Exit;
  end;
  FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.BadAlign].Fmt([AValue]), TRuleConfidence.High);
end;

procedure TConditionalDirectiveUnbalancedScan.CheckShortSwitches(AIndex: Integer; const ABody: string);
var
  mPart: string;
begin
  for mPart in SplitString(ABody, ',') do
  begin
    if SameText(TDirectiveNames.LeadingName(Trim(mPart)), 'A') then
    begin
      CheckAlignValue(AIndex, Trim(Copy(Trim(mPart), 2, MaxInt)), False);
    end;
  end;
end;

/// <summary>Steht {$MODE …} außerhalb jedes bedingten Zweigs? Dann ist die Datei Quelltext für Free Pascal.
/// </summary>
function UnguardedFpcMode(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
  mDepth: Integer;
  mName: string;
begin
  mDepth := 0;
  for mToken in ATokens do
  begin
    if mToken.Kind <> TPascalTokenKind.Directive then
    begin
      Continue;
    end;
    mName := UpperCase(TDirectiveNames.LeadingName(TDirectiveNames.Body(mToken.Text)));
    if MatchStr(mName, ['IF', 'IFDEF', 'IFNDEF', 'IFOPT']) then
    begin
      Inc(mDepth);
    end
    else if MatchStr(mName, ['ENDIF', 'IFEND']) and (mDepth > 0) then
    begin
      Dec(mDepth);
    end
    else if (mName = 'MODE') and (mDepth = 0) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TConditionalDirectiveUnbalancedScan.CheckUnknown(AIndex: Integer; const AName: string);
var
  mClosest: string;
  mFix: TRuleFix;
begin
  if InFpcBranch or FFpcSource or TDirectiveNames.IsDirective(AName) then
  begin
    Exit;
  end;
  mClosest := TTextFuzzy.Closest(AName, TDirectiveNames.Directives);
  if (mClosest <> '') and ReplaceFix(AIndex, AName, mClosest, '{$' + mClosest + '}', 1, mFix) then
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.UnknownDirectiveGuess].Fmt(
      [AName, mClosest, FUnknownCode]), UnknownConfidence, [mFix]);
  end
  else
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.UnknownDirectiveCode].Fmt([AName, FUnknownCode]),
      UnknownConfidence);
  end;
end;

/// <summary>AFrom: erstes Zeichen hinter WARN in der Direktive.</summary>
procedure TConditionalDirectiveUnbalancedScan.CheckWarn(AIndex, AFrom: Integer; const ARest: string);
var
  mId, mClosest: string;
  mFix: TRuleFix;
begin
  mId := TDirectiveNames.LeadingName(ARest);
  if (mId = '') or InFpcBranch or TDirectiveNames.IsWarning(mId) then
  begin
    Exit;
  end;
  mClosest := TTextFuzzy.Closest(mId, TDirectiveNames.Warnings);
  if (mClosest <> '') and ReplaceFix(AIndex, mId, mClosest, mClosest, AFrom, mFix) then
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.UnknownWarningGuess].Fmt(
      [mId, mClosest, FUnknownCode]), UnknownConfidence, [mFix]);
  end
  else
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.UnknownWarning].Fmt([mId, FUnknownCode]),
      UnknownConfidence);
  end;
end;

procedure TConditionalDirectiveUnbalancedScan.Open(AIndex: Integer; const AName, ARest: string);
var
  mItem: TOpenConditional;
begin
  mItem.Opening := AIndex;
  mItem.Last := AIndex;
  mItem.Name := AName;
  mItem.HadElse := False;
  mItem.Fpc := InFpcBranch or MentionsFpc(ARest);
  if AName = 'IFNDEF' then
  begin
    mItem.Condition := 'not ' + FirstWord(ARest);
  end
  else if AName = 'IFDEF' then
  begin
    mItem.Condition := FirstWord(ARest);
  end
  else
  begin
    mItem.Condition := Compact(ARest, 40);
  end;
  FStack := FStack + [mItem];
end;

procedure TConditionalDirectiveUnbalancedScan.Unclosed(const AItem: TOpenConditional; ATop: Boolean);
var
  mCode: string;
  mMessage: string;
  mFix: TRuleFix;
begin
  mCode := 'E2095';
  if AItem.Name = 'IF' then
  begin
    mCode := 'E2280';
  end;
  mMessage := cTexts[TDirectivesText.NeverClosed].Fmt(
    [Compact(FTokens[AItem.Opening].Text, 60), AItem.Condition, mCode]);
  if ATop and EndifFix(AItem, mFix) then
  begin
    FReport.Add(RangeOf(AItem.Opening), mMessage, TRuleConfidence.High, [mFix]);
  end
  else
  begin
    FReport.Add(RangeOf(AItem.Opening), mMessage, TRuleConfidence.High);
  end;
end;

/// <summary>{$ELSE} oder {$ELSEIF} an AIndex.</summary>
procedure TConditionalDirectiveUnbalancedScan.VisitElse(AIndex: Integer; const AName, ARest: string);
begin
  if FStack = nil then
  begin
    Stray(AIndex, AName);
  end
  else if FStack[High(FStack)].HadElse then
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.AfterElse].Fmt(
      [AName, Compact(FTokens[FStack[High(FStack)].Opening].Text, 60),
      FTokens[FStack[High(FStack)].Opening].StartPos.Line + 1]), TRuleConfidence.High);
  end
  else
  begin
    FStack[High(FStack)].HadElse := AName = 'ELSE';
    FStack[High(FStack)].Last := AIndex;
    FStack[High(FStack)].Fpc := FStack[High(FStack)].Fpc or MentionsFpc(ARest);
  end;
end;

/// <summary>{$ENDIF} oder {$IFEND} an AIndex.</summary>
procedure TConditionalDirectiveUnbalancedScan.VisitEnd(AIndex: Integer; const AName: string);
begin
  if FStack = nil then
  begin
    Stray(AIndex, AName);
  end
  else
  begin
    SetLength(FStack, Length(FStack) - 1);
  end;
end;

/// <summary>Direktiven ohne Bedingung: Symbole, Optionen, Schalter.</summary>
procedure TConditionalDirectiveUnbalancedScan.VisitOther(AIndex: Integer; const ABody, AName, ARest: string);
begin
  if MatchStr(AName, ['PUSHOPT', 'POPOPT']) then
  begin
    FOptions := FOptions + [AIndex];
    FOptionInBranch := FOptionInBranch or (FStack <> nil);
  end
  else if InInactive(AIndex) then
  begin
    Exit;
  end
  else if MatchStr(AName, ['DEFINE', 'UNDEF']) then
  begin
    CheckSymbol(AIndex, AName, ARest);
  end
  else if AName = 'ALIGN' then
  begin
    CheckAlignValue(AIndex, FirstWord(ARest), True);
  end
  else if AName = 'WARN' then
  begin
    CheckWarn(AIndex, Pos(TDirectiveNames.LeadingName(ABody), FTokens[AIndex].Text) + Length(AName), ARest);
  end
  else if Length(AName) = 1 then
  begin
    CheckShortSwitches(AIndex, ABody);
  end
  else
  begin
    CheckUnknown(AIndex, TDirectiveNames.LeadingName(ABody));
  end;
end;

procedure TConditionalDirectiveUnbalancedScan.Visit(AIndex: Integer);
var
  mBody, mName, mRest: string;
begin
  mBody := TDirectiveNames.Body(FTokens[AIndex].Text);
  mName := UpperCase(TDirectiveNames.LeadingName(mBody));
  mRest := Trim(Copy(mBody, Length(mName) + 1, MaxInt));
  if mName = '' then
  begin
    Exit;
  end;
  if MatchStr(mName, ['IF', 'IFDEF', 'IFNDEF', 'IFOPT']) then
  begin
    if MatchStr(mName, ['IFDEF', 'IFNDEF']) then
    begin
      CheckSymbol(AIndex, mName, mRest);
    end;
    Open(AIndex, mName, mRest);
  end
  else if MatchStr(mName, ['ELSE', 'ELSEIF']) then
  begin
    VisitElse(AIndex, mName, mRest);
  end
  else if MatchStr(mName, ['ENDIF', 'IFEND']) then
  begin
    VisitEnd(AIndex, mName);
  end
  else
  begin
    VisitOther(AIndex, mBody, mName, mRest);
  end;
end;

procedure TConditionalDirectiveUnbalancedScan.CheckOptionStack;
var
  mPushes: TArray<Integer>;
  mIndex: Integer;
begin
  if FOptionInBranch then
  begin
    Exit;
  end;
  mPushes := nil;
  for mIndex in FOptions do
  begin
    if SameText(TDirectiveNames.LeadingName(TDirectiveNames.Body(FTokens[mIndex].Text)), 'PUSHOPT') then
    begin
      mPushes := mPushes + [mIndex];
    end
    else if mPushes = nil then
    begin
      FReport.Add(RangeOf(mIndex), cTexts[TDirectivesText.PopWithoutPush].Text, TRuleConfidence.High);
    end
    else
    begin
      SetLength(mPushes, Length(mPushes) - 1);
    end;
  end;
  for mIndex in mPushes do
  begin
    FReport.Add(RangeOf(mIndex), cTexts[TDirectivesText.PushWithoutPop].Text, TRuleConfidence.High);
  end;
end;

procedure TConditionalDirectiveUnbalancedScan.Run;
var
  mIndex: Integer;
begin
  if FContext.Tree = nil then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FLineBreak := #10;
  if Pos(#13#10, FContext.Text) > 0 then
  begin
    FLineBreak := #13#10;
  end;
  FStack := nil;
  FOptions := nil;
  FOptionInBranch := False;
  FFpcSource := (FContext.Tree.Root <> nil) and (FContext.Tree.Root.Kind = TSyntaxKind.ProgramFile) and
    UnguardedFpcMode(FTokens);
  // Delphi 13 meldet unbekannte Direktiven und {$WARN}-Bezeichner als Fehler E1030, ältere Versionen als W1030
  // (#1382).
  FUnknownCode := 'W1030';
  if TLanguageFeatures.IsAtLeast(FContext.DelphiVersion, cDelphi13) then
  begin
    FUnknownCode := 'E1030';
  end;
  for mIndex := 0 to High(FTokens) do
  begin
    if FTokens[mIndex].Kind = TPascalTokenKind.Directive then
    begin
      Visit(mIndex);
    end;
  end;
  for mIndex := 0 to High(FStack) do
  begin
    Unclosed(FStack[mIndex], mIndex = High(FStack));
  end;
  CheckOptionStack;
end;

procedure TConditionalDirectiveUnbalancedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TConditionalDirectiveUnbalancedScan;
begin
  mScan := TConditionalDirectiveUnbalancedScan.Create(AContext, AReport);
  mScan.Run;
end;

end.

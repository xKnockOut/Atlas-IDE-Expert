/// <summary>Regel compiler-warnings-disabled: Warnungen oder Prüfungen bis zum Ende der Unit abgeschaltet.</summary>
/// <remarks>
/// Regel compiler-warnings-disabled aus Rules.Internals.Builtin.Directives (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Directives.WarningsDisabled;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures;

const
  cCompilerWarningsDisabledRuleId = 'compiler-warnings-disabled';

type
  TCompilerWarningsDisabledRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Pascal.ConditionalBranches,
  Atlas.Common.Pascal.DirectiveNames,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Text.Lines,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Directives.Shared,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Ein Schalter in einer Direktive: WARNINGS, HINTS, RANGECHECKS, OVERFLOWCHECKS, WARN:Name,
  /// PUSHOPT oder POPOPT.</summary>
  TCompilerSwitch = record
    Switch: string;
    /// <summary>So stand der Schalter da: R, RANGECHECKS, WARN usw.; bestimmt die Form der Wiederherstellung.
    /// </summary>
    Written: string;
    Off: Boolean;
  end;
  /// <summary>Ein ausgeschalteter Schalter und ob er wiederhergestellt wird.</summary>
  TSwitchOff = record
    Item: TCompilerSwitch;
    Token: Integer;
    Restored: Boolean;
  end;

/// <summary>Schalter aus {$WARNINGS OFF}, {$HINTS ON} usw.; False bei anderem Wert.</summary>
function LongSwitch(const AName, ARest: string; out AItem: TCompilerSwitch): Boolean;
begin
  AItem := Default(TCompilerSwitch);
  AItem.Written := AName;
  Result := MatchStr(ARest, ['ON', 'OFF']);
  AItem.Switch := AName;
  AItem.Off := ARest = 'OFF';
end;

/// <summary>Schalter aus {$WARN Name ON|OFF|ERROR|DEFAULT}; False bei anderer Form.</summary>
function WarnSwitch(const ARest: string; out AItem: TCompilerSwitch): Boolean;
var
  mWords: TArray<string>;
begin
  AItem := Default(TCompilerSwitch);
  AItem.Written := 'WARN';
  mWords := ARest.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
  Result := (Length(mWords) = 2) and MatchStr(mWords[1], ['ON', 'OFF', 'ERROR', 'DEFAULT']);
  if Result then
  begin
    AItem.Switch := 'WARN:' + mWords[0];
    AItem.Off := mWords[1] = 'OFF';
  end;
end;

/// <summary>Ist APart ein Kurzschalter wie R- oder Q+?</summary>
function IsShortSwitch(const APart: string): Boolean;
var
  mPart: string;
begin
  mPart := Trim(APart);
  Result := (Length(mPart) = 2) and CharInSet(mPart[1], ['A'..'Z', 'a'..'z']) and CharInSet(mPart[2], ['+', '-']);
end;

/// <summary>Kurzschalter: {$R-}, {$Q+}, {$R-,Q-,O+}; {$R *.dfm} ist eine Ressource. Nur R und Q zählen.
/// </summary>
function ShortSwitches(const ABody: string): TArray<TCompilerSwitch>;
var
  mParts: TArray<string>;
  mPart: string;
  mItem: TCompilerSwitch;
begin
  Result := nil;
  mParts := ABody.Split([',']);
  for mPart in mParts do
  begin
    if not IsShortSwitch(mPart) then
    begin
      Exit;
    end;
  end;
  for mPart in mParts do
  begin
    mItem := Default(TCompilerSwitch);
    mItem.Written := UpperCase(Trim(mPart)[1]);
    if mItem.Written = 'R' then
    begin
      mItem.Switch := 'RANGECHECKS';
    end
    else if mItem.Written = 'Q' then
    begin
      mItem.Switch := 'OVERFLOWCHECKS';
    end
    else
    begin
      Continue;
    end;
    mItem.Off := Trim(mPart)[2] = '-';
    Result := Result + [mItem];
  end;
end;

/// <summary>Schalter der Direktive ADirective; leer bei allen anderen Direktiven, auch {$R *.dfm}.</summary>
function SwitchesOf(const ADirective: string): TArray<TCompilerSwitch>;
var
  mBody, mName, mRest: string;
  mItem: TCompilerSwitch;
  mFound: Boolean;
begin
  mBody := TDirectiveNames.Body(ADirective);
  mName := UpperCase(TDirectiveNames.LeadingName(mBody));
  mRest := UpperCase(Trim(Copy(mBody, Length(mName) + 1, MaxInt)));
  mItem := Default(TCompilerSwitch);
  mItem.Written := mName;
  mItem.Switch := mName;
  if MatchStr(mName, ['WARNINGS', 'HINTS', 'RANGECHECKS', 'OVERFLOWCHECKS']) then
  begin
    mFound := LongSwitch(mName, mRest, mItem);
  end
  else if mName = 'WARN' then
  begin
    mFound := WarnSwitch(mRest, mItem);
  end
  else if MatchStr(mName, ['PUSHOPT', 'POPOPT']) then
  begin
    mFound := True;
  end
  else
  begin
    Exit(ShortSwitches(mBody));
  end;
  Result := nil;
  if mFound then
  begin
    Result := [mItem];
  end;
end;

/// <summary>Direktive, die AItem wieder einschaltet.</summary>
function RestoreText(const AItem: TCompilerSwitch): string;
begin
  if StartsStr('WARN:', AItem.Switch) then
  begin
    Result := Format('{$WARN %s DEFAULT}', [Copy(AItem.Switch, 6, MaxInt)]);
  end
  else if Length(AItem.Written) = 1 then
  begin
    Result := Format('{$%s+}', [AItem.Written]);
  end
  else
  begin
    Result := Format('{$%s ON}', [AItem.Written]);
  end;
end;

function SwitchMessage(const AItem: TCompilerSwitch): string;
begin
  if AItem.Switch = 'WARNINGS' then
  begin
    Result := cTexts[TDirectivesText.WarningsOff].Text;
  end
  else if AItem.Switch = 'HINTS' then
  begin
    Result := cTexts[TDirectivesText.HintsOff].Text;
  end
  else if AItem.Switch = 'RANGECHECKS' then
  begin
    Result := cTexts[TDirectivesText.RangeOff].Text;
  end
  else if AItem.Switch = 'OVERFLOWCHECKS' then
  begin
    Result := cTexts[TDirectivesText.OverflowOff].Text;
  end
  else
  begin
    Result := cTexts[TDirectivesText.WarningOff].Fmt([Copy(AItem.Switch, 6, MaxInt)]);
  end;
end;

/// <summary>Steht AItem in der Liste allow (Warnungsname, WARNINGS, HINTS, R bzw. RANGECHECKS, Q bzw.
/// OVERFLOWCHECKS)?</summary>
function SwitchAllowed(const AItem: TCompilerSwitch; const AAllow: TArray<string>): Boolean;
begin
  if StartsStr('WARN:', AItem.Switch) then
  begin
    Result := MatchText(Copy(AItem.Switch, 6, MaxInt), AAllow);
  end
  else
  begin
    Result := MatchText(AItem.Switch, AAllow) or ((AItem.Switch = 'RANGECHECKS') and MatchText('R', AAllow)) or
      ((AItem.Switch = 'OVERFLOWCHECKS') and MatchText('Q', AAllow));
  end;
end;

/// <summary>Folgt hinter dem Token AIndex noch Code außer dem abschließenden "end."?</summary>
function CodeFollows(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := AIndex + 1 to High(ATokens) do
  begin
    if not (ATokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) and
      not ATokens[mIndex].IsKeyword('end') and not ATokens[mIndex].IsSymbol('.') then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Der nächste Block hinter AOffset: das erste Geschwister hinter der Direktive im innersten Knoten,
/// der sie umschließt; nil ohne oder wenn es ein ganzer Abschnitt wäre.</summary>
function NextBlock(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode;
var
  mNode, mInner: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mNode := ATree.Root;
  while mNode <> nil do
  begin
    mInner := nil;
    for mIndex := 0 to mNode.ChildCount - 1 do
    begin
      if (mNode[mIndex].StartOffset <= AOffset) and (AOffset < mNode[mIndex].EndOffset) then
      begin
        mInner := mNode[mIndex];
        Break;
      end
      else if mNode[mIndex].StartOffset >= AOffset then
      begin
        Result := mNode[mIndex];
        Break;
      end;
    end;
    mNode := mInner;
  end;
  if (Result <> nil) and (Result.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection,
    TSyntaxKind.InitializationSection, TSyntaxKind.FinalizationSection]) then
  begin
    Result := nil;
  end;
end;

{ TCompilerWarningsDisabledRule }
function TCompilerWarningsDisabledRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCompilerWarningsDisabledRuleId, TRuleSeverity.Warning,
    cTexts[TDirectivesText.OffTitle].Text);
end;

/// <summary>Schalter AItem aus der Direktive an AIndex in die ausgeschalteten AOffs eintragen.</summary>
procedure ApplySwitch(var AOffs: TArray<TSwitchOff>; const AItem: TCompilerSwitch; AIndex: Integer);
var
  mOther: Integer;
  mOff: TSwitchOff;
begin
  if AItem.Off then
  begin
    mOff := Default(TSwitchOff);
    mOff.Item := AItem;
    mOff.Token := AIndex;
    AOffs := AOffs + [mOff];
    Exit;
  end;
  // {$POPOPT} stellt alles wieder her, was seit {$PUSHOPT} umgestellt wurde.
  for mOther := 0 to High(AOffs) do
  begin
    if (AItem.Switch = 'POPOPT') or (AOffs[mOther].Item.Switch = AItem.Switch) then
    begin
      AOffs[mOther].Restored := True;
    end;
  end;
end;

/// <summary>Alle ausgeschalteten Schalter der Datei und ob sie wiederhergestellt werden.</summary>
function SwitchOffs(const ATokens: TArray<TPascalToken>): TArray<TSwitchOff>;
var
  mIndex: Integer;
  mItem: TCompilerSwitch;
begin
  Result := nil;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].Kind = TPascalTokenKind.Directive then
    begin
      for mItem in SwitchesOf(ATokens[mIndex].Text) do
      begin
        ApplySwitch(Result, mItem, mIndex);
      end;
    end;
  end;
end;

/// <summary>Schaltet die Direktive ADirective den Schalter ASwitch ein?</summary>
function SwitchesOn(const ADirective, ASwitch: string): Boolean;
var
  mItem: TCompilerSwitch;
begin
  for mItem in SwitchesOf(ADirective) do
  begin
    if (mItem.Switch = ASwitch) and not mItem.Off then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>{$IFDEF DEBUG}{$R+}{$ELSE}{$R-}{$ENDIF}: gewollt je Konfiguration, kein Vergessen.</summary>
function Deliberate(const ATokens: TArray<TPascalToken>; const APaths: TArray<string>;
  const AOff: TSwitchOff): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATokens) do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Directive) and TConditionalBranches.Exclusive(
      TConditionalBranches.PathAt(APaths, mIndex), TConditionalBranches.PathAt(APaths, AOff.Token)) and
      SwitchesOn(ATokens[mIndex].Text, AOff.Item.Switch) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Korrektur: den Schalter nach dem nächsten Block wiederherstellen.</summary>
function RestoreFixes(ATree: TSyntaxTree; const ALines: TArray<string>; const ALineBreak: string;
  const AOff: TSwitchOff): TArray<TRuleFix>;
var
  mBlock: TSyntaxNode;
  mLine: Integer;
  mIndent: string;
  mToken: TPascalToken;
begin
  Result := nil;
  mToken := ATree.Tokens[AOff.Token];
  mBlock := NextBlock(ATree, mToken.Offset + Length(mToken.Text));
  if (mBlock = nil) or (mBlock.EndPos.Line > High(ALines)) then
  begin
    Exit;
  end;
  mLine := mBlock.EndPos.Line;
  mIndent := '';
  if mToken.StartPos.Line <= High(ALines) then
  begin
    mIndent := TTextLines.IndentOf(ALines[mToken.StartPos.Line]);
  end;
  // Bereichs- und Überlaufprüfung: {$R+} schaltet sie womöglich erst ein, wenn das Projekt sie aus hat;
  // deshalb nur einzeln.
  Result := [TRuleFix.Create(cTexts[TDirectivesText.Restore].Text,
    [TTextEdit.Create(TTextRange.Create(mLine, Length(ALines[mLine]), mLine, Length(ALines[mLine])),
    ALineBreak + mIndent + RestoreText(AOff.Item))], not MatchStr(AOff.Item.Switch, ['RANGECHECKS',
    'OVERFLOWCHECKS']))];
end;

procedure TCompilerWarningsDisabledRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TArray<TPascalToken>;
  mPaths, mAllow, mLines: TArray<string>;
  mOffs: TArray<TSwitchOff>;
  mOff: TSwitchOff;
  mLineBreak: string;
begin
  // Die Schalter einer .dpk sind die Optionen des Packages, die die IDE dort pflegt.
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or (AContext.Tree.Root.Kind = TSyntaxKind.PackageFile) then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mOffs := SwitchOffs(mTokens);
  if mOffs = nil then
  begin
    Exit;
  end;
  mAllow := TRuleOptions.Strings(AContext.Options, 'allow', nil);
  mPaths := TConditionalBranches.Paths(mTokens);
  mLines := TTextLines.SplitLines(AContext.Text, mLineBreak);
  for mOff in mOffs do
  begin
    if mOff.Restored or SwitchAllowed(mOff.Item, mAllow) or not CodeFollows(mTokens, mOff.Token) or
      Deliberate(mTokens, mPaths, mOff) then
    begin
      Continue;
    end;
    AReport.Add(TTextRange.Create(mTokens[mOff.Token].StartPos, mTokens[mOff.Token].EndPos),
      SwitchMessage(mOff.Item), TRuleConfidence.High, RestoreFixes(AContext.Tree, mLines, mLineBreak, mOff));
  end;
end;

end.

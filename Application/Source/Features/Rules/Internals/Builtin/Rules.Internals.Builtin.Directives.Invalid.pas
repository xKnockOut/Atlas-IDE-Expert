/// <summary>Regel compiler-directive-invalid: ungültige Compileranweisung oder fehlende Datei aus {$I} bzw.
/// {$R}.</summary>
/// <remarks>
/// Regel compiler-directive-invalid aus Rules.Internals.Builtin.Directives (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Directives.Invalid;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures;

const
  cCompilerDirectiveInvalidRuleId = 'compiler-directive-invalid';

type
  TCompilerDirectiveInvalidRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.ConditionalBranches,
  Atlas.Common.Pascal.DirectiveNames,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Projects.Contract.UnitLookup,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Directives.Shared;

const
  /// <summary>So tief folgt compiler-directive-invalid Include-Dateien in Include-Dateien.</summary>
  cMaxIncludeDepth = 16;
  /// <summary>Zeichen, die in keinem Dateinamen stehen (Masken, Makros); dann schweigt die Regel.</summary>
  cNoFileChars: TSysCharSet = ['*', '?', '<', '>', '|', '"', '%'];

/// <summary>Text in Hochkommas ab AText[2] ('' für ein Hochkomma); AIndex steht danach auf dem schließenden
/// Hochkomma bzw. hinter dem Ende.</summary>
function QuotedArgument(const AText: string; out AIndex: Integer): string;
begin
  Result := '';
  AIndex := 2;
  while AIndex <= Length(AText) do
  begin
    if AText[AIndex] = '''' then
    begin
      if (AIndex >= Length(AText)) or (AText[AIndex + 1] <> '''') then
      begin
        Exit;
      end;
      Inc(AIndex);
    end;
    Result := Result + AText[AIndex];
    Inc(AIndex);
  end;
end;

/// <summary>Erstes Argument einer Direktive: Text in Hochkommas ('' für ein Hochkomma) oder bis zum Leerraum;
/// ARest erhält den Rest ohne Rand.</summary>
function FirstArgument(const AText: string; out ARest: string): string;
var
  mText: string;
  mIndex: Integer;
begin
  mText := Trim(AText);
  if (mText <> '') and (mText[1] = '''') then
  begin
    Result := QuotedArgument(mText, mIndex);
  end
  else
  begin
    mIndex := 1;
    while (mIndex <= Length(mText)) and not CharInSet(mText[mIndex], [' ', #9, #10, #13]) do
    begin
      Inc(mIndex);
    end;
    Result := Copy(mText, 1, mIndex - 1);
  end;
  ARest := Trim(Copy(mText, mIndex + 1, MaxInt));
end;

/// <summary>Kann AName ein Dateiname sein (keine Maske, kein Makro)?</summary>
function PlainFileName(const AName: string): Boolean;
var
  mChar: Char;
begin
  Result := AName <> '';
  for mChar in AName do
  begin
    if CharInSet(mChar, cNoFileChars) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Namen, unter denen dcc die Datei aus {$I} bzw. {$R} sucht: wie geschrieben, ohne passende Endung
/// zusätzlich mit .inc und .pas bzw. .res. Lieber ein Name zu viel als eine Meldung, wo dcc die Datei findet.
/// </summary>
function FileCandidates(const AName: string; AResource: Boolean): TArray<string>;
begin
  Result := [AName];
  if AResource then
  begin
    if not EndsText('.res', AName) then
    begin
      Result := Result + [AName + '.res'];
    end;
  end
  else if not EndsText('.inc', AName) and not EndsText('.pas', AName) then
  begin
    Result := Result + [AName + '.inc', AName + '.pas'];
  end;
end;

/// <summary>Datei aus {$I}/{$INCLUDE} bzw. {$R}/{$RESOURCE} (ARest: alles hinter dem Namen der Direktive);
/// False für Kurzschalter ({$I+}, {$R-,Q+}) und ohne Dateinamen.</summary>
function DirectiveFile(const AName, ARest: string; out AResource: Boolean; out AFile, AMore: string): Boolean;
begin
  AFile := '';
  AMore := '';
  AResource := (AName = 'R') or (AName = 'RESOURCE');
  Result := AResource or (AName = 'I') or (AName = 'INCLUDE');
  if not Result then
  begin
    Exit;
  end;
  Result := (ARest <> '') and not CharInSet(ARest[1], ['+', '-', ',']);
  if Result then
  begin
    AFile := FirstArgument(ARest, AMore);
  end;
end;

/// <summary>Schlüssel einer Include-Datei für den Vergleich: "\" als Trenner, klein.</summary>
function IncludeKey(const AName: string): string;
begin
  Result := LowerCase(StringReplace(AName, '/', '\', [rfReplaceAll]));
end;

{ TCompilerDirectiveInvalidRule }
function TCompilerDirectiveInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCompilerDirectiveInvalidRuleId, TRuleSeverity.Error,
    cTexts[TDirectivesText.DirectiveTitle].Text);
end;

type
  /// <summary>Ein Lauf von TCompilerDirectiveInvalidRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TCompilerDirectiveInvalidScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TArray<TPascalToken>;
    FPaths: TArray<string>;
    FWeak, FDeny, FPackageUnknown: Boolean;
    function RangeOf(AIndex: Integer): TTextRange;
    function Locate(const ACandidates: TArray<string>): TUnitAnswer;
    function ReadInclude(const AName: string; out AFound, AText: string): Boolean;
    function UnconditionalInclude(const AToken: TPascalToken; const AFolder: string; var ADepth: Integer;
      out AFile: string): Boolean;
    function Recursive(const AName: string; const AStack: TArray<string>; out AChain: string): Boolean;
    procedure CheckFile(AIndex: Integer; AResource: Boolean; const AFile, AMore: string);
    procedure CheckMessage(AIndex: Integer; const ARest: string);
    procedure CheckPackageSwitch(AIndex: Integer; const AName, ARest: string);
    procedure CheckPackageOnly(AIndex: Integer; const AName, ARest: string);
    function IsGlobalAlias(ADecl: TSyntaxNode): Boolean;
    procedure CheckObjTypeName(AIndex: Integer; const ARest: string);
    procedure CheckCodePage(AIndex: Integer; const ARest: string);
    procedure Visit(AIndex: Integer);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TCompilerDirectiveInvalidScan }
constructor TCompilerDirectiveInvalidScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TCompilerDirectiveInvalidScan.RangeOf(AIndex: Integer): TTextRange;
begin
  Result := TTextRange.Create(FTokens[AIndex].StartPos, FTokens[AIndex].EndPos);
end;

/// <summary>Gibt es eine der Dateien ACandidates (relativ zur Unit bzw. über die Suchpfade des Projekts)?
/// Unknown ohne Dateizugriff oder wenn die Suche keine sichere Aussage trifft.</summary>
function TCompilerDirectiveInvalidScan.Locate(const ACandidates: TArray<string>): TUnitAnswer;
var
  mName: string;
  mAnswer: TUnitAnswer;
begin
  if not Assigned(FContext.FileExists) or (FContext.FileName = '') then
  begin
    Exit(TUnitAnswer.Unknown);
  end;
  for mName in ACandidates do
  begin
    if FContext.FileExists(mName) then
    begin
      Exit(TUnitAnswer.Found);
    end;
  end;
  if FContext.Units = nil then
  begin
    Exit(TUnitAnswer.Unknown);
  end;
  Result := TUnitAnswer.Missing;
  for mName in ACandidates do
  begin
    mAnswer := FContext.Units.FindFile(mName, FContext.FileName);
    if mAnswer = TUnitAnswer.Found then
    begin
      Exit(TUnitAnswer.Found);
    end;
    if mAnswer = TUnitAnswer.Unknown then
    begin
      Result := TUnitAnswer.Unknown;
    end;
  end;
end;

/// <summary>Text der Include-Datei AName relativ zum Ordner der Unit; AFound ist der gelesene Name.</summary>
function TCompilerDirectiveInvalidScan.ReadInclude(const AName: string; out AFound, AText: string): Boolean;
var
  mName: string;
  mData: TBytes;
  mFormat: TFileFormat;
begin
  AFound := '';
  AText := '';
  Result := False;
  if not Assigned(FContext.ReadFile) or not PlainFileName(AName) then
  begin
    Exit;
  end;
  for mName in FileCandidates(AName, False) do
  begin
    if FContext.ReadFile(mName, mData) then
    begin
      AFound := mName;
      AText := TFileEncoding.Decode(mData, mFormat);
      Exit(True);
    end;
  end;
end;

/// <summary>Ist die Direktive AToken ein {$I} außerhalb jeder Bedingung? ADepth: Tiefe der Bedingungen,
/// nachgeführt; AFile: die Datei, ohne Laufwerk relativ zu AFolder. Ein Wächter wie {$IFNDEF X_INC}
/// {$DEFINE X_INC} … {$ENDIF} beendet so den Kreis.</summary>
function TCompilerDirectiveInvalidScan.UnconditionalInclude(const AToken: TPascalToken; const AFolder: string;
  var ADepth: Integer;
  out AFile: string): Boolean;
var
  mBody, mDirective, mRest, mMore: string;
  mResource: Boolean;
begin
  AFile := '';
  mBody := TDirectiveNames.Body(AToken.Text);
  mDirective := UpperCase(TDirectiveNames.LeadingName(mBody));
  mRest := Trim(Copy(mBody, Length(mDirective) + 1, MaxInt));
  Result := False;
  if MatchStr(mDirective, ['IF', 'IFDEF', 'IFNDEF', 'IFOPT']) then
  begin
    Inc(ADepth);
  end
  else if MatchStr(mDirective, ['ENDIF', 'IFEND']) then
  begin
    Dec(ADepth);
  end
  else
  begin
    Result := (ADepth = 0) and DirectiveFile(mDirective, mRest, mResource, AFile, mMore) and not mResource and
      PlainFileName(AFile);
    if Result and (ExtractFileDrive(AFile) = '') then
    begin
      AFile := AFolder + AFile;
    end;
  end;
end;

/// <summary>Bindet sich die Include-Datei AName (relativ zur Unit) über unbedingte {$I} selbst ein, direkt oder
/// über weitere Include-Dateien? AStack: Schlüssel der Dateien auf dem Weg dorthin; AChain: der Weg bis zur
/// Wiederholung, z. B. "A.inc → B.inc → A.inc".</summary>
function TCompilerDirectiveInvalidScan.Recursive(const AName: string; const AStack: TArray<string>;
  out AChain: string): Boolean;
var
  mFound, mText, mKey, mFile, mInner, mFolder: string;
  mToken: TPascalToken;
  mDepth: Integer;
begin
  AChain := '';
  Result := False;
  if (Length(AStack) >= cMaxIncludeDepth) or not ReadInclude(AName, mFound, mText) then
  begin
    Exit;
  end;
  mKey := IncludeKey(mFound);
  if IndexStr(mKey, AStack) >= 0 then
  begin
    AChain := ExtractFileName(mFound);
    Exit(True);
  end;
  mFolder := ExtractFilePath(StringReplace(mFound, '/', '\', [rfReplaceAll]));
  mDepth := 0;
  for mToken in TPascalLexer.Tokenize(mText) do
  begin
    if (mToken.Kind = TPascalTokenKind.Directive) and UnconditionalInclude(mToken, mFolder, mDepth, mFile) and
      Recursive(mFile, AStack + [mKey], mInner) then
    begin
      AChain := ExtractFileName(mFound) + ' → ' + mInner;
      Exit(True);
    end;
  end;
end;

procedure TCompilerDirectiveInvalidScan.CheckFile(AIndex: Integer; AResource: Boolean; const AFile, AMore: string);
var
  mChain: string;
begin
  if not PlainFileName(AFile) then
  begin
    Exit;
  end;
  if AResource then
  begin
    // {$R Name.res Name.rc}: Die .res entsteht beim Bau aus der .rc; Formulare prüft form-resource-missing.
    if (AMore <> '') or MatchText(ExtractFileExt(AFile), ['.dfm', '.fmx', '.xfm', '.lfm']) then
    begin
      Exit;
    end;
    // Eine .rc gleichen Namens übersetzt die IDE vor dem Compiler (RcCompile in der .dproj).
    if Assigned(FContext.FileExists) and FContext.FileExists(ChangeFileExt(AFile, '.rc')) then
    begin
      Exit;
    end;
    if Locate(FileCandidates(AFile, True)) = TUnitAnswer.Missing then
    begin
      FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.ResourceMissing].Fmt([AFile]));
    end;
    Exit;
  end;
  case Locate(FileCandidates(AFile, False)) of
    TUnitAnswer.Missing:
      FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.IncludeMissing].Fmt([AFile]));
    TUnitAnswer.Found:
      if Recursive(AFile, nil, mChain) then
      begin
        FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.RecursiveInclude].Fmt([mChain]));
      end;
  end;
end;

procedure TCompilerDirectiveInvalidScan.CheckMessage(AIndex: Integer; const ARest: string);
var
  mKind, mText, mAfter: string;
begin
  // {$MESSAGE HINT|WARN 'Text'}; ohne Art und mit ERROR/FATAL noch nicht mit dcc abgeglichen.
  mKind := UpperCase(FirstArgument(ARest, mText));
  if (mText = '') or (mText[1] <> '''') then
  begin
    Exit;
  end;
  mText := FirstArgument(mText, mAfter);
  if mKind = 'WARN' then
  begin
    FReport.AddWithSeverity(RangeOf(AIndex), cTexts[TDirectivesText.MessageWarn].Fmt([mText]),
      TRuleSeverity.Warning, nil);
  end
  else if mKind = 'HINT' then
  begin
    FReport.AddWithSeverity(RangeOf(AIndex), cTexts[TDirectivesText.MessageHint].Fmt([mText]),
      TRuleSeverity.Hint, nil);
  end;
end;

procedure TCompilerDirectiveInvalidScan.CheckPackageSwitch(AIndex: Integer; const AName, ARest: string);
var
  mValue, mAfter: string;
  mOn: Boolean;
begin
  mValue := UpperCase(FirstArgument(ARest, mAfter));
  if (mValue <> 'ON') and (mValue <> 'OFF') then
  begin
    FPackageUnknown := True;
    Exit;
  end;
  mOn := mValue = 'ON';
  if AName = 'WEAKPACKAGEUNIT' then
  begin
    if mOn and FDeny and not FWeak and not FPackageUnknown then
    begin
      FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.WeakDeny].Text);
    end;
    FWeak := mOn;
  end
  else
  begin
    if mOn and FWeak and not FDeny and not FPackageUnknown then
    begin
      FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.WeakDeny].Text);
    end;
    FDeny := mOn;
  end;
end;

procedure TCompilerDirectiveInvalidScan.CheckPackageOnly(AIndex: Integer; const AName, ARest: string);
var
  mValue, mAfter: string;
begin
  if (FContext.Tree.Root = nil) or (FContext.Tree.Root.Kind <> TSyntaxKind.UnitFile) then
  begin
    Exit;
  end;
  mValue := UpperCase(FirstArgument(ARest, mAfter));
  if (mValue = '') or (mValue = 'ON') then
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.PackageOnly].Fmt([AName]));
  end;
end;

/// <summary>Ist ADecl ein globaler, schlichter Alias wie TZahl = Integer (nicht TZahl = type Integer)?</summary>
function TCompilerDirectiveInvalidScan.IsGlobalAlias(ADecl: TSyntaxNode): Boolean;
var
  mTarget: TSyntaxNode;
  mToken: Integer;
begin
  Result := False;
  if (ADecl.Parent = nil) or (ADecl.Parent.Kind <> TSyntaxKind.TypeSection) or (ADecl.Parent.Parent = nil) or
    not (ADecl.Parent.Parent.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection]) or
    (ADecl.ChildCount <> 1) then
  begin
    Exit;
  end;
  mTarget := ADecl[0];
  if (mTarget.Kind <> TSyntaxKind.TypeReference) or (mTarget.ChildCount > 0) or
    MatchText(mTarget.Name, ['', 'string', 'file', 'const']) then
  begin
    Exit;
  end;
  mToken := FContext.Tree.FirstTokenFrom(mTarget.StartOffset) - 1;
  while (mToken >= 0) and (FTokens[mToken].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    Dec(mToken);
  end;
  Result := (mToken >= 0) and (FTokens[mToken].Text = '=');
end;

procedure TCompilerDirectiveInvalidScan.CheckObjTypeName(AIndex: Integer; const ARest: string);
var
  mName, mAfter: string;
  mDecls, mPending: TArray<TSyntaxNode>;
  mDecl, mNode: TSyntaxNode;
  mChild: Integer;
begin
  mName := FirstArgument(ARest, mAfter);
  if not IsValidIdent(mName) then
  begin
    Exit;
  end;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); Typen stehen nicht in Anweisungen.
  mDecls := nil;
  mPending := [FContext.Tree.Root];
  while mPending <> nil do
  begin
    mNode := mPending[High(mPending)];
    SetLength(mPending, Length(mPending) - 1);
    if (mNode.Kind = TSyntaxKind.TypeDecl) and SameText(mNode.Name, mName) then
    begin
      mDecls := mDecls + [mNode];
    end;
    if not (mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.AsmBlock]) then
    begin
      for mChild := 0 to mNode.ChildCount - 1 do
      begin
        mPending := mPending + [mNode[mChild]];
      end;
    end;
  end;
  if mDecls = nil then
  begin
    Exit;
  end;
  for mDecl in mDecls do
  begin
    if not IsGlobalAlias(mDecl) then
    begin
      Exit;
    end;
  end;
  FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.ObjTypeName].Fmt([mName]));
end;

procedure TCompilerDirectiveInvalidScan.CheckCodePage(AIndex: Integer; const ARest: string);
var
  mValue, mAfter: string;
  mNumber: Int64;
begin
  // Codepages sind 16 Bit groß; welche installiert sind, weiß nur der Rechner, der übersetzt (E2424).
  mValue := FirstArgument(ARest, mAfter);
  if TryStrToInt64(mValue, mNumber) and (mNumber > 65535) then
  begin
    FReport.Add(RangeOf(AIndex), cTexts[TDirectivesText.BadCodepage].Fmt([mValue]));
  end;
end;

procedure TCompilerDirectiveInvalidScan.Visit(AIndex: Integer);
var
  mBody, mName, mRest, mFile, mMore: string;
  mResource: Boolean;
begin
  mBody := TDirectiveNames.Body(FTokens[AIndex].Text);
  mName := UpperCase(TDirectiveNames.LeadingName(mBody));
  mRest := Trim(Copy(mBody, Length(mName) + 1, MaxInt));
  if (mName = 'WEAKPACKAGEUNIT') or (mName = 'DENYPACKAGEUNIT') then
  begin
    // Was in bedingten Zweigen steht, wird vielleicht nicht übersetzt: dann ohne Aussage.
    if TConditionalBranches.PathAt(FPaths, AIndex) <> '' then
    begin
      FPackageUnknown := True;
    end
    else
    begin
      CheckPackageSwitch(AIndex, mName, mRest);
    end;
    Exit;
  end;
  if TConditionalBranches.PathAt(FPaths, AIndex) <> '' then
  begin
    Exit;
  end;
  if DirectiveFile(mName, mRest, mResource, mFile, mMore) then
  begin
    CheckFile(AIndex, mResource, mFile, mMore);
  end
  else if mName = 'MESSAGE' then
  begin
    CheckMessage(AIndex, mRest);
  end
  else if (mName = 'DESIGNONLY') or (mName = 'RUNONLY') then
  begin
    CheckPackageOnly(AIndex, mName, mRest);
  end
  else if mName = 'OBJTYPENAME' then
  begin
    CheckObjTypeName(AIndex, mRest);
  end
  else if mName = 'CODEPAGE' then
  begin
    CheckCodePage(AIndex, mRest);
  end;
end;

procedure TCompilerDirectiveInvalidScan.Run;
var
  mIndex: Integer;
begin
  if (FContext.Tree = nil) or (Pos('$', FContext.Text) = 0) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FPaths := TConditionalBranches.Paths(FTokens);
  FWeak := False;
  FDeny := False;
  FPackageUnknown := False;
  for mIndex := 0 to High(FTokens) do
  begin
    if FTokens[mIndex].Kind = TPascalTokenKind.Directive then
    begin
      Visit(mIndex);
    end;
  end;
end;

procedure TCompilerDirectiveInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCompilerDirectiveInvalidScan;
begin
  mScan := TCompilerDirectiveInvalidScan.Create(AContext, AReport);
  mScan.Run;
end;

end.

/// <summary>Ein Lauf des Präprozessors über einen Text.</summary>
/// <remarks>
/// Ein Lauf des Präprozessors, Teil von Atlas.Common.Pascal.Preprocessor (TPascalPreprocessor.Process): aktive
/// Token, bedingte Zweige, $DEFINE/$UNDEF, Schalter und $IFOPT, Include-Dateien, Befunde und die Stellen für
/// Hover und Abblenden.</remarks>
unit Atlas.Common.Pascal.Preprocessor.Run;

interface

uses
  Atlas.Common.Pascal.Preprocessor.Shared;

/// <summary>Verarbeitet AText nach AOptions (siehe TPascalPreprocessor.Process).</summary>
function RunPreprocessor(const AText: string; const AOptions: TPreprocessorOptions): TPreprocessorResult;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Math,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Preprocessor.Expressions,
  Atlas.Common.Pascal.Preprocessor.FileDeclarations,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TPreprocessorText = (InvalidIFExpression, InvalidIFOPTSwitch, IncludeFileMissing, IncludeFileNotFound,
    IncludeFileIncludesItself, AndText, AfterELSE, ENDIFMissing, InLineText, InLineText2, IncludeFilesNestedTooDeeply,
    Unknown, CompilerDefault, WithoutIF, POPOPTWithoutPUSHOPT);

const
  cTexts: array[TPreprocessorText] of TAtlasText = (
    (De: 'Ungültiger $IF-Ausdruck: '; En: 'Invalid $IF expression: '),
    (De: 'Ungültiger $IFOPT-Schalter: '; En: 'Invalid $IFOPT switch: '),
    (De: 'Include-Datei fehlt'; En: 'Include file missing'),
    (De: 'Include-Datei "%s" nicht gefunden'; En: 'Include file "%s" not found'),
    (De: 'Include-Datei "%s" bindet sich selbst ein'; En: 'Include file "%s" includes itself'),
    (De: ' und '; En: ' and '),
    (De: '$%s nach $ELSE'; En: '$%s after $ELSE'),
    (De: '$ENDIF fehlt'; En: '$ENDIF missing'),
    (De: '{$%s} in Zeile %d'; En: '{$%s} in line %d'),
    (De: '{$%s} in %s, Zeile %d'; En: '{$%s} in %s, line %d'),
    (De: 'Include-Dateien zu tief verschachtelt'; En: 'Include files nested too deeply'),
    (De: 'unbekannt'; En: 'unknown'),
    (De: '(Vorgabe des Compilers)'; En: '(compiler default)'),
    (De: '$%s ohne $IF'; En: '$%s without $IF'),
    (De: '$POPOPT ohne $PUSHOPT'; En: '$POPOPT without $PUSHOPT'));

/// <summary>Herkunft eines Schalters ohne Eintrag in der .dproj.</summary>
function DefaultSuffix: string;
begin
  Result := cTexts[TPreprocessorText.CompilerDefault].Text;
end;

type
  /// <summary>Stand eines Schalters für $IFOPT; fehlt ein Buchstabe, ist er unbekannt.</summary>
  TSwitchState = record
    On_: Boolean;
    /// <summary>"DCC_RangeChecking" oder "{$R-} in Zeile 4".</summary>
    Origin: string;
  end;

  TSwitchTable = TDictionary<Char, TSwitchState>;

  TBranchState = record
    ParentActive: Boolean;
    Taken: Boolean;
    Active: Boolean;
    InElse: Boolean;
    /// <summary>Elternzweig gilt nur vielleicht; ein Zweig davor war unbekannt; der laufende gilt nur vielleicht
    /// (#3133).</summary>
    ParentUncertain: Boolean;
    Doubt: Boolean;
    Uncertain: Boolean;
    /// <summary>Bedingung des übergeordneten Zweigs, des $IF und des laufenden Zweigs (#476).</summary>
    Outer: string;
    IfText: string;
    Text: string;
    Start: TTextPosition;
  end;

  TPreprocessorRun = class
  private
    FOptions: TPreprocessorOptions;
    FDefines: TDictionary<string, Boolean>;
    FTokens: TList<TPascalToken>;
    FFileIndexes: TList<Integer>;
    FFiles: TList<string>;
    FInactive: TList<TInactiveRange>;
    FConditionals: TList<TConditionalRange>;
    FIssues: TList<TPreprocessorIssue>;
    FDefineSites: TList<TDefineSite>;
    FDirectiveSites: TList<TDirectiveSite>;
    FIncludeSites: TList<TIncludeSite>;
    FChecks: TList<TConditionCheck>;
    FSwitches: TSwitchTable;
    FSwitchStack: TObjectStack<TSwitchTable>;
    FIncludeStack: TList<string>;
    // $I-Direktive der Hauptdatei, die gerade verarbeitet wird.
    FRootRange: TTextRange;
    // Konstanten und Aufzählungen aus den aktiven Token (#3133).
    FDeclarations: TFileDeclarations;
    /// <summary>Einstellungen des Auswerters samt den Deklarationen der Datei bis hier.</summary>
    function Settings: TExpressionSettings;
    function ConstantValue(const AExpression: string; out AValue: Double): Boolean;
    procedure AddDefineSite(AFileIndex: Integer; const AToken: TPascalToken; const AName: string;
      AUndefine: Boolean);
    procedure AddIssue(AFileIndex: Integer; const AToken: TPascalToken; const AMessage: string;
      AKind: TPreprocessorIssueKind); overload;
    procedure AddIssue(AFileIndex: Integer; const AToken: TPascalToken; const AMessage: string); overload;
    procedure AddDirectiveSite(AFileIndex: Integer; const AToken: TPascalToken);
    procedure ProcessText(const AText: string; AFileIndex, ADepth: Integer);
    procedure Include(const AName: string; AFileIndex, ADepth: Integer; const AToken: TPascalToken);
    function EvaluateCondition(const AExpression, ADirective: string; AFileIndex: Integer;
      const AToken: TPascalToken): TConditionValue;
    function EvaluateSwitch(const AArgument: string; AFileIndex: Integer; const AToken: TPascalToken): TConditionValue;
    function ApplySwitches(const ABody: string; AFileIndex: Integer; const AToken: TPascalToken): Boolean;
    procedure AddCheck(AFileIndex: Integer; const AToken: TPascalToken; const ADirective, AExpression: string;
      AValue: TConditionValue; const AParts: TArray<TConditionPart>);
    /// <summary>Symbol oder Schaltereintrag ("$R+", "$R-*") aus den Optionen.</summary>
    procedure AddProjectDefine(const ADefine: string);
  public
    constructor Create(const AOptions: TPreprocessorOptions);
    destructor Destroy; override;
    function Run(const AText: string): TPreprocessorResult;
  end;

  /// <summary>Bedingte Zweige und Direktiven einer Datei (Hauptdatei oder Include-Datei) für
  /// TPreprocessorRun.ProcessText; Ergebnisse landen im Lauf.</summary>
  TPreprocessorFileScan = class
  private
    FRun: TPreprocessorRun;
    FFileIndex: Integer;
    FDepth: Integer;
    FStack: TStack<TBranchState>;
    /// <summary>Öffnende $IF-Direktiven, für "$ENDIF fehlt".</summary>
    FOpening: TStack<TPascalToken>;
    FActive: Boolean;
    // Der laufende Zweig gilt nur vielleicht (#3133).
    FUncertain: Boolean;
    FInactiveStart: TTextPosition;
    procedure AddToken(const AToken: TPascalToken);
    /// <summary>Inaktiver Bereich von FInactiveStart bis AEnd.</summary>
    procedure AddInactive(const AEnd: TTextPosition);
    /// <summary>Laufenden Zweig bis vor AToken als bedingten Bereich festhalten (nur unter geltendem
    /// Elternzweig).</summary>
    procedure CloseBranch(const AState: TBranchState; const AToken: TPascalToken);
    /// <summary>Bedingung des innersten geltenden Zweigs, für verschachtelte $IFs.</summary>
    function OuterText: string;
    /// <summary>Bedingung eines $IFDEF, $IFNDEF oder $IF als Text; '' bei $IFOPT.</summary>
    function IfText(const AName, AArgument: string): string;
    function IfCondition(const AName, AArgument: string; const AToken: TPascalToken): TConditionValue;
    procedure OpenIf(const AName, AArgument: string; const AToken: TPascalToken);
    /// <summary>Bedingung des $ELSE-Zweigs als Text.</summary>
    function ElseText(const AState: TBranchState): string;
    /// <summary>$ELSE oder $ELSEIF.</summary>
    procedure NextBranch(const AName, AArgument: string; const AToken: TPascalToken);
    procedure EndIf(const AName: string; const AToken: TPascalToken);
    /// <summary>$DEFINE, $UNDEF, $I und Schalter in einem aktiven Zweig.</summary>
    procedure ActiveDirective(const AName, AArgument: string; const AToken: TPascalToken);
    procedure SwitchDirective(const AName: string; const AToken: TPascalToken);
    procedure Directive(const AToken: TPascalToken);
  public
    constructor Create(ARun: TPreprocessorRun; AFileIndex, ADepth: Integer);
    destructor Destroy; override;
    procedure Scan(const AText: string);
  end;

/// <summary>"R+" bzw. "r-" → Buchstabe und Stand; sonst False.</summary>
function ParseSwitch(const AText: string; out ALetter: Char; out AOn: Boolean): Boolean;
var
  mText: string;
begin
  mText := Trim(AText);
  Result := (Length(mText) = 2) and CharInSet(UpCase(mText[1]), ['A'..'Z']) and CharInSet(mText[2], ['+', '-']);
  if not Result then
  begin
    Exit;
  end;
  ALetter := UpCase(mText[1]);
  AOn := mText[2] = '+';
end;

function CopySwitches(ASource: TSwitchTable): TSwitchTable;
var
  mLetter: Char;
begin
  Result := TSwitchTable.Create;
  for mLetter in ASource.Keys do
  begin
    Result.Add(mLetter, ASource[mLetter]);
  end;
end;

function ConditionOf(AValue: Boolean): TConditionValue;
begin
  if AValue then
  begin
    Result := TConditionValue.Yes;
  end
  else
  begin
    Result := TConditionValue.No;
  end;
end;

function DirectiveBody(const AText: string): string;
begin
  // '{$IFDEF X}' bzw. '(*$IFDEF X*)' → 'IFDEF X'
  if (Length(AText) >= 2) and (AText[1] = '{') then
  begin
    Result := Copy(AText, 3, MaxInt);
    if (Result <> '') and (Result[Length(Result)] = '}') then
    begin
      Delete(Result, Length(Result), 1);
    end;
  end
  else
  begin
    Result := Copy(AText, 4, MaxInt);
    if (Length(Result) >= 2) and (Copy(Result, Length(Result) - 1, 2) = '*)') then
    begin
      Delete(Result, Length(Result) - 1, 2);
    end;
  end;
  Result := Trim(Result);
end;

procedure SplitDirective(const ABody: string; out AName, AArgument: string);
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(ABody)) and CharInSet(ABody[I], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
  begin
    Inc(I);
  end;
  AName := UpperCase(Copy(ABody, 1, I - 1));
  AArgument := Trim(Copy(ABody, I, MaxInt));
end;

function FirstWord(const AArgument: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(AArgument)) and CharInSet(AArgument[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']) do
  begin
    Inc(I);
  end;
  Result := Copy(AArgument, 1, I - 1);
end;

function IncludeName(const AArgument: string): string;
var
  mStop: Integer;
begin
  Result := Trim(AArgument);
  if (Result <> '') and (Result[1] = '''') then
  begin
    mStop := Pos('''', Copy(Result, 2, MaxInt));
    if mStop > 0 then
    begin
      Result := Copy(Result, 2, mStop - 1);
    end
    else
    begin
      Result := Copy(Result, 2, MaxInt);
    end;
  end
  else
  begin
    mStop := Pos(' ', Result);
    if mStop > 0 then
    begin
      Result := Copy(Result, 1, mStop - 1);
    end;
  end;
end;

function IsSwitch(const AArgument: string): Boolean;
begin
  // {$I+} / {$I-}: E/A-Prüfung, kein Include.
  Result := (AArgument = '+') or (AArgument = '-') or
    ((Length(AArgument) >= 1) and CharInSet(AArgument[1], ['+', '-']) and
     ((Length(AArgument) = 1) or (AArgument[2] = ',') or (AArgument[2] = ' ')));
end;

{ TPreprocessorRun }

constructor TPreprocessorRun.Create(const AOptions: TPreprocessorOptions);
var
  mDefine: string;
begin
  inherited Create;
  FOptions := AOptions;
  // Ohne ausdrückliche Angabe folgen CompilerVersion und RTLVersion dem VERnnn der Defines,
  // damit {$IF CompilerVersion >= 36} zu den Projektsymbolen passt.
  if FOptions.CompilerVersion = 0 then
  begin
    FOptions.CompilerVersion := CompilerVersionFromDefines(AOptions.Defines);
  end;
  if FOptions.RTLVersion = 0 then
  begin
    FOptions.RTLVersion := FOptions.CompilerVersion;
  end;
  FDefines := TDictionary<string, Boolean>.Create;
  FSwitches := TSwitchTable.Create;
  for mDefine in AOptions.Defines do
  begin
    AddProjectDefine(mDefine);
  end;
  FSwitchStack := TObjectStack<TSwitchTable>.Create;
  FChecks := TList<TConditionCheck>.Create;
  FTokens := TList<TPascalToken>.Create;
  FFileIndexes := TList<Integer>.Create;
  FFiles := TList<string>.Create;
  FInactive := TList<TInactiveRange>.Create;
  FConditionals := TList<TConditionalRange>.Create;
  FIssues := TList<TPreprocessorIssue>.Create;
  FDefineSites := TList<TDefineSite>.Create;
  FDirectiveSites := TList<TDirectiveSite>.Create;
  FIncludeSites := TList<TIncludeSite>.Create;
  FIncludeStack := TList<string>.Create;
  FDeclarations := TFileDeclarations.Create(
    function(const AExpression: string; out AValue: Double): Boolean
    begin
      Result := ConstantValue(AExpression, AValue);
    end);
end;

destructor TPreprocessorRun.Destroy;
begin
  FDeclarations.Free;
  FIncludeSites.Free;
  FIncludeStack.Free;
  FChecks.Free;
  FSwitchStack.Free;
  FSwitches.Free;
  FDirectiveSites.Free;
  FDefineSites.Free;
  FIssues.Free;
  FInactive.Free;
  FConditionals.Free;
  FFiles.Free;
  FFileIndexes.Free;
  FTokens.Free;
  FDefines.Free;
  inherited;
end;

procedure TPreprocessorRun.AddDefineSite(AFileIndex: Integer; const AToken: TPascalToken; const AName: string;
  AUndefine: Boolean);
var
  mSite: TDefineSite;
begin
  if AName = '' then
  begin
    Exit;
  end;
  mSite.FileIndex := AFileIndex;
  mSite.Range := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  if AFileIndex = 0 then
  begin
    mSite.RootPos := AToken.StartPos;
  end
  else
  begin
    mSite.RootPos := FRootRange.StartPos;
  end;
  mSite.Name := AName;
  mSite.Undefine := AUndefine;
  FDefineSites.Add(mSite);
end;

procedure TPreprocessorRun.AddIssue(AFileIndex: Integer; const AToken: TPascalToken; const AMessage: string;
  AKind: TPreprocessorIssueKind);
var
  mIssue: TPreprocessorIssue;
begin
  mIssue.Kind := AKind;
  mIssue.FileIndex := AFileIndex;
  mIssue.Range := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  if AFileIndex = 0 then
  begin
    mIssue.RootRange := mIssue.Range;
  end
  else
  begin
    mIssue.RootRange := FRootRange;
  end;
  mIssue.Message := AMessage;
  FIssues.Add(mIssue);
end;

procedure TPreprocessorRun.AddIssue(AFileIndex: Integer; const AToken: TPascalToken; const AMessage: string);
begin
  AddIssue(AFileIndex, AToken, AMessage, TPreprocessorIssueKind.General);
end;

procedure TPreprocessorRun.AddDirectiveSite(AFileIndex: Integer; const AToken: TPascalToken);
var
  mSite: TDirectiveSite;
begin
  mSite.FileIndex := AFileIndex;
  mSite.Range := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  if AFileIndex = 0 then
  begin
    mSite.RootPos := AToken.StartPos;
  end
  else
  begin
    mSite.RootPos := FRootRange.StartPos;
  end;
  mSite.Body := Trim(DirectiveBody(AToken.Text));
  FDirectiveSites.Add(mSite);
end;

procedure TPreprocessorRun.ProcessText(const AText: string; AFileIndex, ADepth: Integer);
var
  mScan: TPreprocessorFileScan;
begin
  mScan := TPreprocessorFileScan.Create(Self, AFileIndex, ADepth);
  try
    mScan.Scan(AText);
  finally
    mScan.Free;
  end;
end;

procedure TPreprocessorRun.Include(const AName: string; AFileIndex, ADepth: Integer; const AToken: TPascalToken);
var
  mFileName, mText, mExisting: string;
  mIndex: Integer;
  mSite: TIncludeSite;
begin
  if AFileIndex = 0 then
  begin
    FRootRange := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  end;
  if AName = '' then
  begin
    AddIssue(AFileIndex, AToken, cTexts[TPreprocessorText.IncludeFileMissing].Text);
    Exit;
  end;
  if not Assigned(FOptions.ResolveInclude) or
    not FOptions.ResolveInclude(AName, FFiles[AFileIndex], mFileName, mText) then
  begin
    AddIssue(AFileIndex, AToken, cTexts[TPreprocessorText.IncludeFileNotFound].Fmt([AName]),
      TPreprocessorIssueKind.IncludeMissing);
    Exit;
  end;
  if ADepth >= FOptions.MaxIncludeDepth then
  begin
    AddIssue(AFileIndex, AToken, cTexts[TPreprocessorText.IncludeFilesNestedTooDeeply].Text,
      TPreprocessorIssueKind.IncludeCycle);
    Exit;
  end;
  for mExisting in FIncludeStack do
  begin
    if TPathKeys.Same(mExisting, mFileName) then
    begin
      AddIssue(AFileIndex, AToken, cTexts[TPreprocessorText.IncludeFileIncludesItself].Fmt([AName]),
        TPreprocessorIssueKind.IncludeCycle);
      Exit;
    end;
  end;
  mIndex := FFiles.Add(mFileName);
  FIncludeStack.Add(mFileName);
  mSite.Range := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  mSite.FirstToken := FTokens.Count;
  try
    ProcessText(mText, mIndex, ADepth + 1);
  finally
    FIncludeStack.Delete(FIncludeStack.Count - 1);
  end;
  if AFileIndex = 0 then
  begin
    mSite.TokenCount := FTokens.Count - mSite.FirstToken;
    FIncludeSites.Add(mSite);
  end;
end;

function TPreprocessorRun.EvaluateCondition(const AExpression, ADirective: string; AFileIndex: Integer;
  const AToken: TPascalToken): TConditionValue;
var
  mEvaluator: TExpressionEvaluator;
begin
  mEvaluator := TExpressionEvaluator.Create(Settings, FDefines);
  try
    try
      Result := mEvaluator.Evaluate(AExpression);
      AddCheck(AFileIndex, AToken, ADirective, AExpression, Result, mEvaluator.Parts);
    except
      on E: EPreprocessorExpression do
      begin
        AddIssue(AFileIndex, AToken, cTexts[TPreprocessorText.InvalidIFExpression].Text + E.Message);
        Result := TConditionValue.No;
      end;
    end;
  finally
    mEvaluator.Free;
  end;
end;

function TPreprocessorRun.Settings: TExpressionSettings;
var
  mDeclarations: TFileDeclarations;
begin
  Result := ExpressionSettings(FOptions, FDefines);
  mDeclarations := FDeclarations;
  Result.FileConstants :=
    function(const AName: string; out AValue: Double): Boolean
    begin
      Result := mDeclarations.TryConstant(AName, AValue);
    end;
  Result.FileTypeSizes :=
    function(const AName: string; out AValue: Double): Boolean
    begin
      Result := mDeclarations.TrySize(AName, AValue);
    end;
end;

function TPreprocessorRun.ConstantValue(const AExpression: string; out AValue: Double): Boolean;
var
  mEvaluator: TExpressionEvaluator;
  mValue: TEvalValue;
begin
  AValue := 0;
  mEvaluator := TExpressionEvaluator.Create(Settings, FDefines);
  try
    try
      mValue := mEvaluator.Value(AExpression);
    except
      // Kein Zahlenausdruck (String, Typumwandlung): Die Konstante bleibt unbekannt.
      on EPreprocessorExpression do
      begin
        mValue := TEvalValue.Unknown;
      end;
    end;
  finally
    mEvaluator.Free;
  end;
  AValue := mValue.Number;
  Result := mValue.Known;
end;

function TPreprocessorRun.EvaluateSwitch(const AArgument: string; AFileIndex: Integer;
  const AToken: TPascalToken): TConditionValue;
var
  mLetter: Char;
  mWanted: Boolean;
  mSwitch: TSwitchState;
  mPart: TConditionPart;
begin
  // {$IFOPT R+}: Stand aus der .dproj bzw. dem letzten lokalen Schalter davor; sonst unbekannt (#847).
  mPart.Text := Trim(AArgument);
  mPart.Origin := '';
  if not ParseSwitch(FirstWord(AArgument) + Copy(Trim(AArgument), Length(FirstWord(AArgument)) + 1, 1), mLetter,
    mWanted) then
  begin
    AddIssue(AFileIndex, AToken, cTexts[TPreprocessorText.InvalidIFOPTSwitch].Text + Trim(AArgument));
    Exit(TConditionValue.No);
  end;
  mPart.Text := mLetter + Copy('-+', Ord(mWanted) + 1, 1);
  if FSwitches.TryGetValue(mLetter, mSwitch) then
  begin
    if mSwitch.On_ = mWanted then
    begin
      Result := TConditionValue.Yes;
    end
    else
    begin
      Result := TConditionValue.No;
    end;
    mPart.Value := mLetter + Copy('-+', Ord(mSwitch.On_) + 1, 1);
    mPart.Origin := mSwitch.Origin;
  end
  else
  begin
    Result := TConditionValue.Unknown;
    mPart.Value := cTexts[TPreprocessorText.Unknown].Text;
  end;
  AddCheck(AFileIndex, AToken, 'IFOPT', Trim(AArgument), Result, [mPart]);
end;

function TPreprocessorRun.ApplySwitches(const ABody: string; AFileIndex: Integer;
  const AToken: TPascalToken): Boolean;
var
  mParts: TArray<string>;
  mPart, mName, mArgument, mOrigin: string;
  mLetters: TArray<Char>;
  mStates: TArray<Boolean>;
  mLetter: Char;
  mOn_: Boolean;
  mIndex: Integer;
  mSwitch: TSwitchState;
  mSwitchName: TSwitchName;
begin
  // {$R-} und {$R-,Q+} bzw. {$RANGECHECKS OFF} (#847); {$R Datei.res} und {$A8} sind keine Schalter.
  mLetters := nil;
  mStates := nil;
  SplitDirective(ABody, mName, mArgument);
  for mSwitchName in cSwitchNames do
  begin
    if (mName = mSwitchName.Long) and (SameText(mArgument, 'ON') or SameText(mArgument, 'OFF')) then
    begin
      mLetters := [mSwitchName.Letter];
      mStates := [SameText(mArgument, 'ON')];
    end;
  end;
  if mLetters = nil then
  begin
    mParts := ABody.Split([',']);
    for mPart in mParts do
    begin
      if not ParseSwitch(mPart, mLetter, mOn_) then
      begin
        Exit(False);
      end;
      mLetters := mLetters + [mLetter];
      mStates := mStates + [mOn_];
    end;
  end;
  Result := Length(mLetters) > 0;
  if AFileIndex = 0 then
  begin
    mOrigin := cTexts[TPreprocessorText.InLineText].Fmt([ABody, AToken.StartPos.Line + 1]);
  end
  else
  begin
    mOrigin := cTexts[TPreprocessorText.InLineText2].Fmt([ABody, ExtractFileName(FFiles[AFileIndex]),
      AToken.StartPos.Line + 1]);
  end;
  for mIndex := 0 to High(mLetters) do
  begin
    mSwitch.On_ := mStates[mIndex];
    mSwitch.Origin := mOrigin;
    FSwitches.AddOrSetValue(mLetters[mIndex], mSwitch);
  end;
end;

procedure TPreprocessorRun.AddCheck(AFileIndex: Integer; const AToken: TPascalToken;
  const ADirective, AExpression: string; AValue: TConditionValue; const AParts: TArray<TConditionPart>);
var
  mCheck: TConditionCheck;
begin
  mCheck.FileIndex := AFileIndex;
  mCheck.Range := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  mCheck.Directive := ADirective;
  mCheck.Expression := AExpression;
  mCheck.Value := AValue;
  mCheck.Parts := AParts;
  FChecks.Add(mCheck);
end;

procedure TPreprocessorRun.AddProjectDefine(const ADefine: string);
var
  mEntry: string;
  mIsDefault: Boolean;
  mLetter: Char;
  mSwitch: TSwitchState;
begin
  if not IsSwitchEntry(ADefine) then
  begin
    if Trim(ADefine) <> '' then
    begin
      FDefines.AddOrSetValue(UpperCase(Trim(ADefine)), True);
    end;
    Exit;
  end;
  // "$R+" aus der .dproj, "$R-*" Vorgabe des Compilers ohne Eintrag dort (#847).
  mEntry := Copy(Trim(ADefine), 2, MaxInt);
  mIsDefault := EndsStr('*', mEntry);
  if mIsDefault then
  begin
    mEntry := Copy(mEntry, 1, Length(mEntry) - 1);
  end;
  if not ParseSwitch(mEntry, mLetter, mSwitch.On_) then
  begin
    Exit;
  end;
  mSwitch.Origin := SwitchProperty(mLetter);
  if mIsDefault then
  begin
    mSwitch.Origin := mSwitch.Origin + ' ' + DefaultSuffix;
  end;
  FSwitches.AddOrSetValue(mLetter, mSwitch);
end;

{ TPreprocessorFileScan }

constructor TPreprocessorFileScan.Create(ARun: TPreprocessorRun; AFileIndex, ADepth: Integer);
begin
  inherited Create;
  FRun := ARun;
  FFileIndex := AFileIndex;
  FDepth := ADepth;
  FStack := TStack<TBranchState>.Create;
  FOpening := TStack<TPascalToken>.Create;
end;

destructor TPreprocessorFileScan.Destroy;
begin
  FOpening.Free;
  FStack.Free;
  inherited Destroy;
end;

procedure TPreprocessorFileScan.AddToken(const AToken: TPascalToken);
begin
  FRun.FDeclarations.Feed(AToken);
  FRun.FTokens.Add(AToken);
  FRun.FFileIndexes.Add(FFileIndex);
end;

procedure TPreprocessorFileScan.AddInactive(const AEnd: TTextPosition);
var
  mRange: TInactiveRange;
begin
  mRange.FileIndex := FFileIndex;
  mRange.Range := TTextRange.Create(FInactiveStart, AEnd);
  FRun.FInactive.Add(mRange);
end;

procedure TPreprocessorFileScan.CloseBranch(const AState: TBranchState; const AToken: TPascalToken);
var
  mConditional: TConditionalRange;
begin
  if not AState.ParentActive or (AState.Text = '') then
  begin
    Exit;
  end;
  mConditional.FileIndex := FFileIndex;
  mConditional.Range := TTextRange.Create(AState.Start, AToken.StartPos);
  if AState.Outer = '' then
  begin
    mConditional.Condition := AState.Text;
  end
  else
  begin
    mConditional.Condition := AState.Outer + cTexts[TPreprocessorText.AndText].Text + AState.Text;
  end;
  mConditional.Active := AState.Active;
  mConditional.Uncertain := AState.Active and AState.Uncertain;
  FRun.FConditionals.Add(mConditional);
end;

function TPreprocessorFileScan.OuterText: string;
var
  mTop: TBranchState;
begin
  Result := '';
  if FStack.Count = 0 then
  begin
    Exit;
  end;
  mTop := FStack.Peek;
  if mTop.Outer = '' then
  begin
    Result := mTop.Text;
  end
  else if mTop.Text = '' then
  begin
    Result := mTop.Outer;
  end
  else
  begin
    Result := mTop.Outer + cTexts[TPreprocessorText.AndText].Text + mTop.Text;
  end;
end;

function TPreprocessorFileScan.IfText(const AName, AArgument: string): string;
begin
  if AName = 'IFDEF' then
  begin
    Result := UpperCase(FirstWord(AArgument));
  end
  else if AName = 'IFNDEF' then
  begin
    Result := 'not ' + UpperCase(FirstWord(AArgument));
  end
  else if AName = 'IF' then
  begin
    Result := Trim(AArgument);
  end
  else
  begin
    Result := '';
  end;
end;

function TPreprocessorFileScan.IfCondition(const AName, AArgument: string;
  const AToken: TPascalToken): TConditionValue;
begin
  if AName = 'IFDEF' then
  begin
    Result := ConditionOf(FRun.FDefines.ContainsKey(UpperCase(FirstWord(AArgument))));
  end
  else if AName = 'IFNDEF' then
  begin
    Result := ConditionOf(not FRun.FDefines.ContainsKey(UpperCase(FirstWord(AArgument))));
  end
  else if AName = 'IF' then
  begin
    Result := FRun.EvaluateCondition(AArgument, AName, FFileIndex, AToken);
  end
  else
  begin
    Result := FRun.EvaluateSwitch(AArgument, FFileIndex, AToken);
  end;
end;

procedure TPreprocessorFileScan.OpenIf(const AName, AArgument: string; const AToken: TPascalToken);
var
  mState: TBranchState;
  mCondition: TConditionValue;
begin
  mState.ParentActive := FActive;
  mState.InElse := False;
  mState.Outer := OuterText;
  mState.IfText := IfText(AName, AArgument);
  mState.Text := mState.IfText;
  mState.Start := AToken.EndPos;
  mCondition := TConditionValue.No;
  if FActive then
  begin
    mCondition := IfCondition(AName, AArgument, AToken);
  end;
  // Unbekannt gilt als aktiv, ohne den Zweig zu „nehmen“: ein {$ELSE} gilt dann auch (#847).
  mState.Active := FActive and (mCondition <> TConditionValue.No);
  mState.Taken := FActive and (mCondition = TConditionValue.Yes);
  mState.ParentUncertain := FUncertain;
  mState.Doubt := mCondition = TConditionValue.Unknown;
  mState.Uncertain := FUncertain or mState.Doubt;
  FStack.Push(mState);
  FOpening.Push(AToken);
  FActive := mState.Active;
  FUncertain := mState.Active and mState.Uncertain;
end;

/// <summary>Ist ACondition ein einzelner Operand (Name, Aufruf oder Klammer), ohne Operator außerhalb von Klammern?
/// </summary>
function IsOperand(const ACondition: string): Boolean;
var
  mToken: TPascalToken;
  mDepth: Integer;
begin
  Result := True;
  mDepth := 0;
  for mToken in TPascalLexer.Tokenize(ACondition) do
  begin
    if mToken.IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if mToken.IsSymbol(')') then
    begin
      Dec(mDepth);
    end
    else if (mDepth = 0) and not mToken.IsSymbol('.') and
      (mToken.Kind in [TPascalTokenKind.Keyword, TPascalTokenKind.Symbol]) then
    begin
      Exit(False);
    end;
  end;
end;

function TPreprocessorFileScan.ElseText(const AState: TBranchState): string;
const
  cNot = 'not ';
var
  mPositive: string;
begin
  mPositive := Copy(AState.IfText, Length(cNot) + 1, MaxInt);
  if AState.IfText = '' then
  begin
    Result := '';
  end
  else if StartsText(cNot, AState.IfText) and IsOperand(mPositive) then
  begin
    Result := mPositive;
  end
  else if not IsOperand(AState.IfText) then
  begin
    // not bindet stärker als jeder andere Operator: ohne Klammern verneint es nur den ersten Teil.
    Result := cNot + '(' + AState.IfText + ')';
  end
  else
  begin
    Result := cNot + AState.IfText;
  end;
end;

procedure TPreprocessorFileScan.NextBranch(const AName, AArgument: string; const AToken: TPascalToken);
var
  mState: TBranchState;
  mCondition: TConditionValue;
begin
  if FStack.Count = 0 then
  begin
    FRun.AddIssue(FFileIndex, AToken, cTexts[TPreprocessorText.WithoutIF].Fmt([AName]));
    Exit;
  end;
  mState := FStack.Pop;
  if mState.InElse then
  begin
    FRun.AddIssue(FFileIndex, AToken, cTexts[TPreprocessorText.AfterELSE].Fmt([AName]));
  end;
  CloseBranch(mState, AToken);
  mState.Start := AToken.EndPos;
  // Nach einem unbekannten Zweig gilt jeder weitere nur vielleicht (#3133).
  mState.Uncertain := mState.ParentUncertain or mState.Doubt;
  if AName = 'ELSE' then
  begin
    mState.Text := ElseText(mState);
    mState.Active := mState.ParentActive and not mState.Taken;
    mState.InElse := True;
  end
  else
  begin
    mState.Text := Trim(AArgument);
    mState.Active := False;
    if mState.ParentActive and not mState.Taken then
    begin
      mCondition := FRun.EvaluateCondition(AArgument, AName, FFileIndex, AToken);
      mState.Active := mCondition <> TConditionValue.No;
      mState.Taken := mCondition = TConditionValue.Yes;
      mState.Uncertain := mState.Uncertain or (mCondition = TConditionValue.Unknown);
      mState.Doubt := mState.Doubt or (mCondition = TConditionValue.Unknown);
    end;
  end;
  FStack.Push(mState);
  FActive := mState.Active;
  FUncertain := mState.Active and mState.Uncertain;
end;

procedure TPreprocessorFileScan.EndIf(const AName: string; const AToken: TPascalToken);
var
  mState: TBranchState;
begin
  if FStack.Count = 0 then
  begin
    FRun.AddIssue(FFileIndex, AToken, cTexts[TPreprocessorText.WithoutIF].Fmt([AName]));
    Exit;
  end;
  mState := FStack.Pop;
  CloseBranch(mState, AToken);
  FActive := mState.ParentActive;
  FUncertain := mState.ParentUncertain;
  FOpening.Pop;
end;

procedure TPreprocessorFileScan.ActiveDirective(const AName, AArgument: string; const AToken: TPascalToken);
var
  mSymbol: string;
begin
  mSymbol := UpperCase(FirstWord(AArgument));
  if AName = 'DEFINE' then
  begin
    FRun.FDefines.AddOrSetValue(mSymbol, True);
    FRun.AddDefineSite(FFileIndex, AToken, mSymbol, False);
  end
  else if AName = 'UNDEF' then
  begin
    FRun.FDefines.Remove(mSymbol);
    FRun.AddDefineSite(FFileIndex, AToken, mSymbol, True);
  end
  else if ((AName = 'I') and not IsSwitch(AArgument)) or (AName = 'INCLUDE') then
  begin
    FRun.Include(IncludeName(AArgument), FFileIndex, FDepth, AToken);
  end
  else
  begin
    SwitchDirective(AName, AToken);
  end;
end;

procedure TPreprocessorFileScan.SwitchDirective(const AName: string; const AToken: TPascalToken);
begin
  // Schalterstände für $IFOPT (#847); {$PUSHOPT}/{$POPOPT} sichern bzw. stellen sie wieder her.
  if AName = 'PUSHOPT' then
  begin
    FRun.FSwitchStack.Push(CopySwitches(FRun.FSwitches));
  end
  else if (AName = 'POPOPT') and (FRun.FSwitchStack.Count = 0) then
  begin
    FRun.AddIssue(FFileIndex, AToken, cTexts[TPreprocessorText.POPOPTWithoutPUSHOPT].Text);
  end
  else if AName = 'POPOPT' then
  begin
    FRun.FSwitches.Free;
    FRun.FSwitches := FRun.FSwitchStack.Extract;
  end
  else
  begin
    FRun.ApplySwitches(DirectiveBody(AToken.Text), FFileIndex, AToken);
  end;
  // Für die Compiler-Schalter an einer Stelle (#558).
  FRun.AddDirectiveSite(FFileIndex, AToken);
  // Andere Direktiven bleiben für spätere Auswertungen erhalten.
  AddToken(AToken);
end;

procedure TPreprocessorFileScan.Directive(const AToken: TPascalToken);
var
  mName, mArgument: string;
  mWasActive: Boolean;
begin
  SplitDirective(DirectiveBody(AToken.Text), mName, mArgument);
  mWasActive := FActive;
  if MatchStr(mName, ['IFDEF', 'IFNDEF', 'IF', 'IFOPT']) then
  begin
    OpenIf(mName, mArgument, AToken);
  end
  else if (mName = 'ELSEIF') or (mName = 'ELSE') then
  begin
    NextBranch(mName, mArgument, AToken);
  end
  else if (mName = 'ENDIF') or (mName = 'IFEND') then
  begin
    EndIf(mName, AToken);
  end
  else if FActive then
  begin
    ActiveDirective(mName, mArgument, AToken);
  end;
  if mWasActive and not FActive then
  begin
    FInactiveStart := AToken.EndPos;
  end
  else if not mWasActive and FActive then
  begin
    AddInactive(AToken.StartPos);
  end;
end;

procedure TPreprocessorFileScan.Scan(const AText: string);
var
  mToken: TPascalToken;
  mLastEnd: TTextPosition;
begin
  FActive := True;
  FUncertain := False;
  FInactiveStart := TTextPosition.Create(0, 0);
  mLastEnd := FInactiveStart;
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    mLastEnd := mToken.EndPos;
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      Directive(mToken);
    end
    else if FActive then
    begin
      AddToken(mToken);
    end;
  end;
  while FOpening.Count > 0 do
  begin
    FRun.AddIssue(FFileIndex, FOpening.Pop, cTexts[TPreprocessorText.ENDIFMissing].Text);
  end;
  if not FActive then
  begin
    AddInactive(mLastEnd);
  end;
end;

function TPreprocessorRun.Run(const AText: string): TPreprocessorResult;
var
  mDefines: TList<string>;
  mKey: string;
begin
  FFiles.Add(FOptions.FileName);
  FIncludeStack.Add(FOptions.FileName);
  ProcessText(AText, 0, 0);
  Result.Tokens := FTokens.ToArray;
  Result.FileIndexes := FFileIndexes.ToArray;
  Result.Files := FFiles.ToArray;
  Result.InactiveRanges := FInactive.ToArray;
  Result.Conditionals := FConditionals.ToArray;
  Result.Issues := FIssues.ToArray;
  Result.DefineSites := FDefineSites.ToArray;
  Result.DirectiveSites := FDirectiveSites.ToArray;
  Result.IncludeSites := FIncludeSites.ToArray;
  Result.Checks := FChecks.ToArray;
  mDefines := TList<string>.Create;
  try
    for mKey in FDefines.Keys do
    begin
      mDefines.Add(mKey);
    end;
    mDefines.Sort;
    Result.Defines := mDefines.ToArray;
  finally
    mDefines.Free;
  end;
end;

function RunPreprocessor(const AText: string;
  const AOptions: TPreprocessorOptions): TPreprocessorResult;
var
  mRun: TPreprocessorRun;
begin
  mRun := TPreprocessorRun.Create(AOptions);
  try
    Result := mRun.Run(AText);
  finally
    mRun.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Pascal.Preprocessor.Run', cTexts);

end.

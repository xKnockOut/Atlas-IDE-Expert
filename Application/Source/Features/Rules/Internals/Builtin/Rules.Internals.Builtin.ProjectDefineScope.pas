/// <summary>Regel project-define-scope: {$DEFINE} in der .dpr gilt nicht für die Units.</summary>
/// <remarks>
/// Geltungsbereich von Direktiven in der .dpr (project-define-scope, #3482): {$DEFINE X} in der Projektquelle gilt
/// nur für die .dpr selbst, nicht für die Units des Projekts. Fälle (Option cases, Vorgabe beide):
///   define    {$DEFINE X} in der .dpr, und eine eingetragene Unit (X in 'X.pas') prüft X mit {$IFDEF X},
///             {$IFNDEF X} oder Defined(X) in {$IF}/{$ELSEIF}, ohne dass X in DCC_Define der .dproj steht (Basis
///             oder eine Konfiguration). Der Zweig ist dort nie aktiv. Die Meldung nennt bis zu drei Units. Korrektur:
///             X in DCC_Define der Basiskonfiguration der .dproj aufnehmen und die Direktive aus der .dpr entfernen.
///   switches  Compilerschalter in der .dpr ({$R+}, {$Q+}, {$O-}, {$C+} und die Langformen RANGECHECKS,
///             OVERFLOWCHECKS, OPTIMIZATION, ASSERTIONS), die ebenfalls nur für die .dpr gelten; als Hinweis.
/// Nur Programme und Bibliotheken; Direktiven in inaktiven Zweigen zählen nicht. Units liest die Regel über ReadFile;
/// ohne lesbare Unit schweigt sie für sie.
/// </remarks>
unit Rules.Internals.Builtin.ProjectDefineScope;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cProjectDefineScopeRuleId = 'project-define-scope';

type
  TProjectDefineScopeRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet project-define-scope in ARegistry an.</summary>
procedure RegisterProjectDefineScopeRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DprojEditor,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.PackageReader,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.ProjectFiles,
  Rules.Internals.Builtin.Unresolved,
  Rules.Internals.Builtin.Unresolved.UsesUnitNotFound,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TDefineScopeText = (Title, DefineOnlyHere, Switch, MoveFix);

const
  cTexts: array[TDefineScopeText] of TAtlasText = (
    (De: '{$DEFINE} in der .dpr gilt nicht für die Units'; En: '{$DEFINE} in the .dpr does not apply to the units'),
    (De: '%s ist nur für %s definiert, aber %s prüfen es mit {$IFDEF}. In den Projektoptionen definieren.';
     En: '%s is defined only for %s, but %s test it with {$IFDEF}. Define it in the project options.'),
    (De: '%s gilt nur für %s, nicht für die Units des Projekts; in den Projektoptionen einstellen.';
     En: '%s applies only to %s, not to the units of the project; set it in the project options.'),
    (De: '%s in die Projektoptionen (DCC_Define in %s) verschieben';
     En: 'Move %s to the project options (DCC_Define in %s)'));

{$SCOPEDENUMS OFF}

/// <summary>Höchstens so viele Units nennt die Meldung.</summary>
const
  cMaxNamed = 3;

/// <summary>Wort hinter dem Direktivnamen ({$DEFINE X} → X), in Großschreibung.</summary>
function DirectiveArgument(const AText: string): string;
var
  mText: string;
  mParts: TArray<string>;
begin
  mText := AText;
  if StartsText('{$', mText) then
  begin
    mText := Copy(mText, 3, Length(mText) - 3);
  end
  else
  begin
    mText := Copy(mText, 4, Length(mText) - 5);
  end;
  mParts := Trim(mText).Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
  Result := '';
  if Length(mParts) >= 2 then
  begin
    Result := UpperCase(mParts[1]);
  end;
end;

/// <summary>Symbole, die die Direktive ATokenText prüft: IFDEF/IFNDEF X, Defined(X) in IF/ELSEIF.</summary>
function TestedSymbols(const AText: string): TArray<string>;
var
  mName, mUpper: string;
  mPos, mStop: Integer;
begin
  Result := nil;
  mName := TPascalLexer.DirectiveName(AText);
  if (mName = 'IFDEF') or (mName = 'IFNDEF') then
  begin
    Result := [DirectiveArgument(AText)];
    Exit;
  end;
  if (mName <> 'IF') and (mName <> 'ELSEIF') then
  begin
    Exit;
  end;
  mUpper := UpperCase(AText);
  mPos := Pos('DEFINED(', mUpper);
  while mPos > 0 do
  begin
    mStop := mPos + Length('DEFINED(');
    while (mStop <= Length(mUpper)) and (mUpper[mStop] <> ')') do
    begin
      Inc(mStop);
    end;
    Result := Result + [Trim(Copy(mUpper, mPos + Length('DEFINED('), mStop - mPos - Length('DEFINED(')))];
    mPos := PosEx('DEFINED(', mUpper, mStop);
  end;
end;

/// <summary>Ist die Direktive ein Schalter, der nur für die .dpr gilt ({$R+}, {$RANGECHECKS ON} …)?</summary>
function IsLocalSwitch(const AText: string): Boolean;
var
  mName, mUpper: string;
begin
  mName := TPascalLexer.DirectiveName(AText);
  mUpper := UpperCase(AText.Replace(' ', ''));
  Result := MatchText(mName, ['RANGECHECKS', 'OVERFLOWCHECKS', 'OPTIMIZATION', 'ASSERTIONS']) or
    (MatchText(mName, ['R', 'Q', 'O', 'C']) and (ContainsText(mUpper, mName + '+') or
    ContainsText(mUpper, mName + '-')));
end;

type
  /// <summary>Ein Lauf über die .dpr und ihre Units.</summary>
  TDefineScopeCheck = record
    Context: TRuleContext;
    Report: IRuleReport;
    Entries: TArray<TPackageEntry>;
    UnitSymbols: TArray<TArray<string>>;
    HasProject: Boolean;
    Project: TProjectInfo;
    /// <summary>DCC_Define der .dproj über die Basis und alle Konfigurationen.</summary>
    ProjectDefines: TArray<string>;
    ProjectText: string;
    ProjectFile: string;
    procedure Load;
    function UnitsTesting(const ASymbol: string): TArray<string>;
    function Fixes(const AToken: TPascalToken; const ASymbol: string): TArray<TRuleFix>;
    procedure CheckDefine(const AToken: TPascalToken);
  end;

procedure TDefineScopeCheck.Load;
var
  mSource: TPackageSource;
  mEntry: TPackageEntry;
  mBytes: TBytes;
  mFormat: TFileFormat;
  mToken: TPascalToken;
  mSymbols: TArray<string>;
  mConfig: string;
  mOptions: TDprojOptions;
begin
  HasProject := ReadProjectFiles(Context, mSource, ProjectText, ProjectFile, Project);
  ProjectDefines := nil;
  if HasProject then
  begin
    ProjectDefines := Project.Defines;
    for mConfig in TArray<string>.Create('Base') + Project.Configs do
    begin
      mOptions := Default(TDprojOptions);
      mOptions.Config := mConfig;
      ProjectDefines := ProjectDefines + TDprojReader.Read(ProjectFile, ProjectText, mOptions).Defines;
    end;
  end;
  Entries := nil;
  UnitSymbols := nil;
  for mEntry in TPackageReader.Read(Context.Text).ProjectEntries do
  begin
    if TTextRange.AnyContains(Context.InactiveRanges, mEntry.Range.StartPos) or
      not Context.ReadFile(mEntry.Path, mBytes) then
    begin
      Continue;
    end;
    mSymbols := nil;
    for mToken in TPascalLexer.Tokenize(TFileEncoding.Decode(mBytes, mFormat)) do
    begin
      if mToken.Kind = TPascalTokenKind.Directive then
      begin
        mSymbols := mSymbols + TestedSymbols(mToken.Text);
      end;
    end;
    Entries := Entries + [mEntry];
    UnitSymbols := UnitSymbols + [mSymbols];
  end;
end;

function TDefineScopeCheck.UnitsTesting(const ASymbol: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(Entries) do
  begin
    if MatchText(ASymbol, UnitSymbols[mIndex]) then
    begin
      Result := Result + [ExtractFileName(Entries[mIndex].Path)];
    end;
  end;
end;

/// <summary>Direktive entfernen (samt Zeile, wenn sie allein steht) und X in DCC_Define der Basis aufnehmen.
/// </summary>
function TDefineScopeCheck.Fixes(const AToken: TPascalToken; const ASymbol: string): TArray<TRuleFix>;
var
  mLines: TArray<string>;
  mLine: Integer;
  mRange: TTextRange;
  mKey, mNewText: string;
  mFix: TRuleFix;
  mFile: TRuleFileEdits;
begin
  Result := nil;
  if not HasProject then
  begin
    Exit;
  end;
  mKey := TDprojEditor.ConfigKey(ProjectText, 'Base');
  if (mKey = '') or (TDprojEditor.AddToList(ProjectText, mKey, 'DCC_Define', ASymbol, mNewText) <>
    TDprojEditResult.Added) then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(Context.Text);
  mLine := AToken.StartPos.Line;
  mRange := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  if (AToken.EndPos.Line = mLine) and (mLine < High(mLines)) and (Trim(mLines[mLine]) = AToken.Text) then
  begin
    mRange := TTextRange.Create(mLine, 0, mLine + 1, 0);
  end;
  mFix := TRuleFix.Create(cTexts[TDefineScopeText.MoveFix].Fmt([ASymbol, ExtractFileName(ProjectFile)]),
    [TTextEdit.Create(mRange, '')]);
  mFile := Default(TRuleFileEdits);
  mFile.FileName := ProjectFile;
  mFile.Edits := [TUsesUnitNotFoundRule.DiffEdit(ProjectText, mNewText)];
  mFix.OtherFiles := [mFile];
  Result := [mFix];
end;

procedure TDefineScopeCheck.CheckDefine(const AToken: TPascalToken);
var
  mSymbol: string;
  mUnits: TArray<string>;
  mNames: string;
begin
  mSymbol := DirectiveArgument(AToken.Text);
  if (mSymbol = '') or MatchText(mSymbol, ProjectDefines) then
  begin
    Exit;
  end;
  mUnits := UnitsTesting(mSymbol);
  if Length(mUnits) = 0 then
  begin
    Exit;
  end;
  mNames := string.Join(', ', Copy(mUnits, 0, cMaxNamed));
  if Length(mUnits) > cMaxNamed then
  begin
    mNames := mNames + ' …';
  end;
  Report.Add(TTextRange.Create(AToken.StartPos, AToken.EndPos), cTexts[TDefineScopeText.DefineOnlyHere].Fmt([
    mSymbol, ExtractFileName(Context.FileName), mNames]), TRuleConfidence.Medium, Fixes(AToken, mSymbol));
end;

{ TProjectDefineScopeRule }

function TProjectDefineScopeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectDefineScopeRuleId, TRuleSeverity.Warning,
    cTexts[TDefineScopeText.Title].Text);
end;

/// <summary>Vorgabe der Option cases.</summary>
function DefaultCases: TArray<string>;
begin
  Result := TArray<string>.Create('define', 'switches');
end;

procedure TProjectDefineScopeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TDefineScopeCheck;
  mCases: TArray<string>;
  mToken: TPascalToken;
  mLoaded: Boolean;
begin
  if not Assigned(AContext.ReadFile) or (AContext.Tree = nil) or
    not SameText(ExtractFileExt(AContext.FileName), '.dpr') or not TPackageReader.Read(AContext.Text).IsProgram then
  begin
    Exit;
  end;
  mCases := TRuleOptions.Strings(AContext.Options, 'cases', DefaultCases);
  mCheck := Default(TDefineScopeCheck);
  mCheck.Context := AContext;
  mCheck.Report := AReport;
  mLoaded := False;
  for mToken in AContext.Tree.Tokens do
  begin
    if (mToken.Kind <> TPascalTokenKind.Directive) or TTextRange.AnyContains(AContext.InactiveRanges,
      mToken.StartPos) then
    begin
      Continue;
    end;
    if (IndexText('define', mCases) >= 0) and (TPascalLexer.DirectiveName(mToken.Text) = 'DEFINE') then
    begin
      if not mLoaded then
      begin
        mCheck.Load;
        mLoaded := True;
      end;
      mCheck.CheckDefine(mToken);
    end
    else if (IndexText('switches', mCases) >= 0) and IsLocalSwitch(mToken.Text) then
    begin
      AReport.AddWithSeverity(TTextRange.Create(mToken.StartPos, mToken.EndPos), cTexts[TDefineScopeText.Switch].Fmt(
        [mToken.Text, ExtractFileName(AContext.FileName)]), TRuleSeverity.Hint, nil);
    end;
  end;
end;

procedure RegisterProjectDefineScopeRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectDefineScopeRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.ProjectDefineScope', cTexts);

end.

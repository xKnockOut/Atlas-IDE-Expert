/// <summary>Regel uses-unit-not-found: Unit aus uses nicht gefunden.</summary>
/// <remarks>
/// Regel uses-unit-not-found aus Rules.Internals.Builtin.Unresolved (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unresolved.UsesUnitNotFound;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract,
  Rules.Contract;

{$SCOPEDENUMS ON}

type
  TUsesListKind = (UsedUnit, ContainedUnit, RequiredPackage);

{$SCOPEDENUMS OFF}

type
  /// <summary>Eintrag einer uses-, contains- oder requires-Liste (#1016).</summary>
  TUsesListEntry = record
    Kind: TUsesListKind;
    Name: string;
    /// <summary>Pfad aus "in '…'" ohne Hochkommas; '' ohne.</summary>
    InPath: string;
    /// <summary>Alle Namensteile.</summary>
    Range: TTextRange;
  end;
  TUsesUnitNotFoundRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Alle Einträge aus uses, contains und requires in Quelltextreihenfolge.</summary>
    class function Entries(const ATokens: TArray<TPascalToken>): TArray<TUsesListEntry>; static;
    /// <summary>Bekannte Units, die AName meinen könnten: zuerst mit Namespace davor (Forms → Vcl.Forms),
    /// dann ähnlich geschriebene (Editierabstand höchstens 2), höchstens drei.</summary>
    class function Suggestions(const AName: string; const AKnown: TArray<string>): TArray<string>; static;
    /// <summary>Kleinste Ersetzung, die AOld in ANew verwandelt (gemeinsamer Anfang und Schluss bleiben).</summary>
    class function DiffEdit(const AOld, ANew: string): TTextEdit; static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Configuration.RuleOptions,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Text.Lines,
  Atlas.Text.Fuzzy,
  Atlas.Common.Projects.DprojEditor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Unresolved.Shared,
  System.Generics.Collections,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Severity.Contract;

/// <summary>Beginnt der Quelltext mit "package"? contains und requires gibt es nur dort. In einer Unit sind es
/// Bezeichner, etwa Felder eines Records ("Requires: TArray&lt;TPackageEntry&gt;;" nach einem Semikolon).
/// </summary>
function IsPackageSource(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if IsCode(mToken) then
    begin
      Exit(SameText(mToken.Text, 'package'));
    end;
  end;
  Result := False;
end;

/// <summary>Quelle der Suche aus der Option searchPaths: project (Vorgabe), atlas oder both.</summary>
function SourcesOf(const AOptions: string): TUnitSources;
var
  mValue: string;
begin
  mValue := TRuleOptions.Text(AOptions, 'searchPaths', 'project');
  if SameText(mValue, 'atlas') then
  begin
    Result := [TUnitSource.Atlas];
  end
  else if SameText(mValue, 'both') then
  begin
    Result := [TUnitSource.Project, TUnitSource.Atlas];
  end
  else
  begin
    Result := [TUnitSource.Project];
  end;
end;

{ TUsesUnitNotFoundRule }
function TUsesUnitNotFoundRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('uses-unit-not-found', TRuleSeverity.Error,
    cTexts[TUnresolvedText.UsesTitle].Text);
end;

type
  /// <summary>Eintrag einer Liste, der gerade gelesen wird.</summary>
  TUsesEntryDraft = record
    Name: string;
    InPath: string;
    First: Integer;
    Last: Integer;
    AfterIn: Boolean;
    procedure Reset;
  end;
  /// <summary>Liest die Einträge aus uses, contains und requires.</summary>
  TUsesListScanner = class
  private
    FTokens: TArray<TPascalToken>;
    FIndex: Integer;
    FPrevious: Integer;
    FIsPackage: Boolean;
    FDraft: TUsesEntryDraft;
    FEntries: TArray<TUsesListEntry>;
    function StartsStatement(const AWord: string): Boolean;
    function ListKind(out AKind: TUsesListKind): Boolean;
    procedure Flush(AKind: TUsesListKind);
    procedure ReadToken(AIndex: Integer);
    procedure ReadList(AKind: TUsesListKind);
  public
    constructor Create(const ATokens: TArray<TPascalToken>);
    function Scan: TArray<TUsesListEntry>;
  end;

{ TUsesEntryDraft }
procedure TUsesEntryDraft.Reset;
begin
  Name := '';
  InPath := '';
  First := -1;
  Last := -1;
  AfterIn := False;
end;

{ TUsesListScanner }
constructor TUsesListScanner.Create(const ATokens: TArray<TPascalToken>);
begin
  inherited Create;
  FTokens := ATokens;
end;

/// <summary>Steht AWord in einem Package am Anfang einer Anweisung (sonst ein Bezeichner)?</summary>
function TUsesListScanner.StartsStatement(const AWord: string): Boolean;
begin
  Result := FIsPackage and (FTokens[FIndex].Kind = TPascalTokenKind.Identifier) and (FPrevious >= 0);
  Result := Result and FTokens[FPrevious].IsSymbol(';') and SameText(FTokens[FIndex].Text, AWord);
end;

function TUsesListScanner.ListKind(out AKind: TUsesListKind): Boolean;
begin
  Result := True;
  // uses überall; contains und requires nur in Packages am Anfang einer Anweisung.
  if FTokens[FIndex].IsKeyword('uses') then
  begin
    AKind := TUsesListKind.UsedUnit;
  end
  else if StartsStatement('contains') then
  begin
    AKind := TUsesListKind.ContainedUnit;
  end
  else if StartsStatement('requires') then
  begin
    AKind := TUsesListKind.RequiredPackage;
  end
  else
  begin
    Result := False;
  end;
end;

procedure TUsesListScanner.Flush(AKind: TUsesListKind);
var
  mEntry: TUsesListEntry;
begin
  if FDraft.Name <> '' then
  begin
    mEntry.Kind := AKind;
    mEntry.Name := FDraft.Name;
    mEntry.InPath := FDraft.InPath;
    mEntry.Range := TTextRange.Create(FTokens[FDraft.First].StartPos, FTokens[FDraft.Last].EndPos);
    FEntries := FEntries + [mEntry];
  end;
  FDraft.Reset;
end;

procedure TUsesListScanner.ReadToken(AIndex: Integer);
var
  mToken: TPascalToken;
begin
  mToken := FTokens[AIndex];
  // Ein reserviertes Wort hinter dem Punkt (Kunden.Inline) gehört zum Namen; unit-name-conflict meldet es.
  if not FDraft.AfterIn and (mToken.Kind = TPascalTokenKind.Keyword) and EndsStr('.', FDraft.Name) then
  begin
    FDraft.Last := AIndex;
    FDraft.Name := FDraft.Name + mToken.Text;
  end
  else if mToken.IsKeyword('in') then
  begin
    FDraft.AfterIn := True;
  end
  else if FDraft.AfterIn and (mToken.Kind = TPascalTokenKind.StringLiteral) then
  begin
    FDraft.InPath := TPascalLexer.UnquotedString(mToken.Text);
  end
  else if not FDraft.AfterIn and ((mToken.Kind = TPascalTokenKind.Identifier) or mToken.IsSymbol('.')) then
  begin
    if FDraft.First < 0 then
    begin
      FDraft.First := AIndex;
    end;
    FDraft.Last := AIndex;
    FDraft.Name := FDraft.Name + mToken.Text;
  end;
end;

/// <summary>Liest die Liste hinter dem Schlüsselwort bei FIndex bis zum Semikolon (FIndex steht danach dort).
/// </summary>
procedure TUsesListScanner.ReadList(AKind: TUsesListKind);
begin
  FDraft.Reset;
  Inc(FIndex);
  while FIndex <= High(FTokens) do
  begin
    if FTokens[FIndex].IsSymbol(';') or FTokens[FIndex].IsSymbol(',') then
    begin
      Flush(AKind);
      if FTokens[FIndex].IsSymbol(';') then
      begin
        Break;
      end;
    end
    else
    begin
      ReadToken(FIndex);
    end;
    Inc(FIndex);
  end;
end;

function TUsesListScanner.Scan: TArray<TUsesListEntry>;
var
  mKind: TUsesListKind;
begin
  FEntries := nil;
  FIsPackage := IsPackageSource(FTokens);
  FIndex := 0;
  FPrevious := -1;
  while FIndex <= High(FTokens) do
  begin
    if IsCode(FTokens[FIndex]) then
    begin
      if ListKind(mKind) then
      begin
        ReadList(mKind);
      end;
      FPrevious := FIndex;
    end;
    Inc(FIndex);
  end;
  Result := FEntries;
end;

class function TUsesUnitNotFoundRule.Entries(const ATokens: TArray<TPascalToken>): TArray<TUsesListEntry>;
var
  mScanner: TUsesListScanner;
begin
  mScanner := TUsesListScanner.Create(ATokens);
  try
    Result := mScanner.Scan;
  finally
    mScanner.Free;
  end;
end;

type
  TScoredName = record
    Score: Integer;
    Name: string;
  end;

const
  cMaxSuggestions = 3;
  cMaxDistance = 2;

function Scored(AScore: Integer; const AName: string): TScoredName;
begin
  Result.Score := AScore;
  Result.Name := AName;
end;

/// <summary>Teilt die bekannten Units in solche mit Namespace vor AName und ähnlich geschriebene.</summary>
procedure CollectSuggestions(const AName: string; const AKnown: TArray<string>; AQualified: TList<string>;
  ASimilar: TList<TScoredName>);
var
  mKnown: string;
  mScore: Integer;
begin
  for mKnown in AKnown do
  begin
    if SameText(mKnown, AName) then
    begin
      Continue;
    end;
    if EndsText('.' + AName, mKnown) then
    begin
      AQualified.Add(mKnown);
    end
    else
    begin
      mScore := TTextFuzzy.EditDistance(AName, mKnown, cMaxDistance);
      if mScore <= cMaxDistance then
      begin
        ASimilar.Add(Scored(mScore, mKnown));
      end;
    end;
  end;
end;

/// <summary>Nach Abstand, bei Gleichstand nach Namen.</summary>
function ScoredOrder: IComparer<TScoredName>;
begin
  Result := TComparer<TScoredName>.Construct(
    function(const ALeft, ARight: TScoredName): Integer
    begin
      Result := ALeft.Score - ARight.Score;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Name, ARight.Name);
      end;
    end);
end;

procedure AppendSuggestion(var AResult: TArray<string>; const AName: string);
begin
  if Length(AResult) < cMaxSuggestions then
  begin
    AResult := AResult + [AName];
  end;
end;

class function TUsesUnitNotFoundRule.Suggestions(const AName: string; const AKnown: TArray<string>): TArray<string>;
var
  mQualified: TList<string>;
  mSimilar: TList<TScoredName>;
  mKnown: string;
  mItem: TScoredName;
begin
  Result := nil;
  mQualified := TList<string>.Create;
  mSimilar := TList<TScoredName>.Create;
  try
    CollectSuggestions(AName, AKnown, mQualified, mSimilar);
    mQualified.Sort;
    mSimilar.Sort(ScoredOrder);
    for mKnown in mQualified do
    begin
      AppendSuggestion(Result, mKnown);
    end;
    for mItem in mSimilar do
    begin
      AppendSuggestion(Result, mItem.Name);
    end;
  finally
    mSimilar.Free;
    mQualified.Free;
  end;
end;

/// <summary>Position des Zeichens AOffset (ab 0) in AText.</summary>
function PositionOf(const AText: string; AOffset: Integer): TTextPosition;
var
  mIndex: Integer;
begin
  Result := TTextPosition.Create(0, 0);
  for mIndex := 1 to AOffset do
  begin
    if AText[mIndex] = #10 then
    begin
      Result := TTextPosition.Create(Result.Line + 1, 0);
    end
    else
    begin
      Result := TTextPosition.Create(Result.Line, Result.Character + 1);
    end;
  end;
end;

class function TUsesUnitNotFoundRule.DiffEdit(const AOld, ANew: string): TTextEdit;
var
  mPrefix, mSuffix: Integer;
begin
  mPrefix := 0;
  while (mPrefix < Length(AOld)) and (mPrefix < Length(ANew)) and (AOld[mPrefix + 1] = ANew[mPrefix + 1]) do
  begin
    Inc(mPrefix);
  end;
  mSuffix := 0;
  while (mSuffix < Length(AOld) - mPrefix) and (mSuffix < Length(ANew) - mPrefix) and
    (AOld[Length(AOld) - mSuffix] = ANew[Length(ANew) - mSuffix]) do
  begin
    Inc(mSuffix);
  end;
  Result := TTextEdit.Create(TTextRange.Create(PositionOf(AOld, mPrefix), PositionOf(AOld, Length(AOld) - mSuffix)),
    Copy(ANew, mPrefix + 1, Length(ANew) - mPrefix - mSuffix));
end;

type
  /// <summary>Ein Lauf von uses-unit-not-found über eine Datei.</summary>
  TUsesUnitCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FEntries: TArray<TUsesListEntry>;
    FLines: TArray<Boolean>;
    FOwn: string;
    FSources: TUnitSources;
    FKnown: TArray<string>;
    FHasKnown: Boolean;
    function Known: TArray<string>;
    procedure ReportSelfUse;
    procedure ReportMissingFiles;
    function LibraryMissing: Boolean;
    procedure AddSearchPathFix(const AFolder: string; var AFixes: TArray<TRuleFix>);
    procedure ReportMissingUnit(const AEntry: TUsesListEntry);
    procedure CheckEntry(const AEntry: TUsesListEntry);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TUsesUnitCheck }
constructor TUsesUnitCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

/// <summary>Bekannte Units, erst bei Bedarf gelesen.</summary>
function TUsesUnitCheck.Known: TArray<string>;
begin
  if not FHasKnown then
  begin
    FKnown := FContext.Units.KnownUnits(FSources);
    FHasKnown := True;
  end;
  Result := FKnown;
end;

/// <summary>F2092: eine Unit, die sich selbst einbindet; braucht keine Pfade.</summary>
procedure TUsesUnitCheck.ReportSelfUse;
var
  mEntry: TUsesListEntry;
begin
  for mEntry in FEntries do
  begin
    if (mEntry.Kind <> TUsesListKind.RequiredPackage) and (FOwn <> '') and SameText(mEntry.Name, FOwn) then
    begin
      FReport.Add(mEntry.Range, cTexts[TUnresolvedText.UsesItself].Fmt([mEntry.Name]));
    end;
  end;
end;

/// <summary>F1026 auch ohne Projekt (#1379, Fall CmF1026): "in '…'" gilt nur relativ zur verwendenden Datei,
/// dafür braucht es keine Suchpfade.</summary>
procedure TUsesUnitCheck.ReportMissingFiles;
var
  mEntry: TUsesListEntry;
begin
  if not Assigned(FContext.FileExists) then
  begin
    Exit;
  end;
  for mEntry in FEntries do
  begin
    if (mEntry.Kind <> TUsesListKind.RequiredPackage) and (mEntry.InPath <> '') and
      not InCondition(FLines, mEntry.Range.StartPos.Line) and not FContext.FileExists(mEntry.InPath) then
    begin
      FReport.Add(mEntry.Range, cTexts[TUnresolvedText.FileNotFound].Fmt([mEntry.InPath,
        mEntry.Name]));
    end;
  end;
end;

/// <summary>F1027: Ohne System fehlt der Bibliothekspfad; dann eine Meldung statt einer je Unit.</summary>
function TUsesUnitCheck.LibraryMissing: Boolean;
begin
  Result := FContext.Units.Find('System', '', FContext.FileName, [TUnitSource.Project]) =
    TUnitAnswer.Missing;
  if Result and (Length(FEntries) > 0) then
  begin
    FReport.Add(FEntries[0].Range, cTexts[TUnresolvedText.SystemNotFound].Text);
  end;
end;

/// <summary>Ordner unter dem Projekt, der in keinem Suchpfad steht: in DCC_UnitSearchPath der Basis aufnehmen.
/// </summary>
procedure TUsesUnitCheck.AddSearchPathFix(const AFolder: string; var AFixes: TArray<TRuleFix>);
var
  mProjectFile, mProjectText, mNewText, mKey: string;
  mFix: TRuleFix;
begin
  if (AFolder = '') or not FContext.Units.ReadProject(mProjectFile, mProjectText) then
  begin
    Exit;
  end;
  mKey := TDprojEditor.ConfigKey(mProjectText, 'Base');
  if (mKey <> '') and (TDprojEditor.AddToList(mProjectText, mKey, 'DCC_UnitSearchPath', AFolder, mNewText) =
    TDprojEditResult.Added) then
  begin
    mFix := TRuleFix.Create(cTexts[TUnresolvedText.AddSearchPath].Fmt([AFolder]),
      [TUsesUnitNotFoundRule.DiffEdit(mProjectText, mNewText)]);
    mFix.FileName := mProjectFile;
    mFix.FileBaseText := mProjectText;
    AFixes := [mFix] + AFixes;
  end;
end;

procedure TUsesUnitCheck.ReportMissingUnit(const AEntry: TUsesListEntry);
var
  mSuggested: TArray<string>;
  mSuggestion, mFolder: string;
  mFixes: TArray<TRuleFix>;
begin
  mSuggested := TUsesUnitNotFoundRule.Suggestions(AEntry.Name, Known);
  mFixes := nil;
  for mSuggestion in mSuggested do
  begin
    mFixes := mFixes + [TRuleFix.Create(cTexts[TUnresolvedText.UseName].Fmt([mSuggestion]),
      [TTextEdit.Create(AEntry.Range, mSuggestion)])];
  end;
  mFolder := FContext.Units.FolderOutsidePaths(AEntry.Name);
  AddSearchPathFix(mFolder, mFixes);
  MarkAlternatives(mFixes);
  if mFolder <> '' then
  begin
    FReport.Add(AEntry.Range, cTexts[TUnresolvedText.OutsidePaths].Fmt([AEntry.Name, mFolder]), TRuleConfidence.High,
      mFixes);
  end
  else if Length(mSuggested) > 0 then
  begin
    FReport.Add(AEntry.Range, cTexts[TUnresolvedText.Similar].Fmt(
      [AEntry.Name, Alternatives(mSuggested)]), TRuleConfidence.High, mFixes);
  end
  else
  begin
    FReport.Add(AEntry.Range, cTexts[TUnresolvedText.UnitNotFound].Fmt([AEntry.Name]));
  end;
end;

procedure TUsesUnitCheck.CheckEntry(const AEntry: TUsesListEntry);
begin
  if InCondition(FLines, AEntry.Range.StartPos.Line) or ((FOwn <> '') and SameText(AEntry.Name, FOwn)) then
  begin
    Exit;
  end;
  if AEntry.Kind = TUsesListKind.RequiredPackage then
  begin
    if FContext.Units.FindPackage(AEntry.Name) = TUnitAnswer.Missing then
    begin
      FReport.Add(AEntry.Range, cTexts[TUnresolvedText.PackageNotFound].Fmt([AEntry.Name]));
    end;
    Exit;
  end;
  if FContext.Units.Find(AEntry.Name, AEntry.InPath, FContext.FileName, FSources) <> TUnitAnswer.Missing then
  begin
    Exit;
  end;
  if AEntry.InPath <> '' then
  begin
    FReport.Add(AEntry.Range, cTexts[TUnresolvedText.FileNotFound].Fmt([AEntry.InPath, AEntry.Name]));
  end
  else
  begin
    ReportMissingUnit(AEntry);
  end;
end;

procedure TUsesUnitCheck.Run;
var
  mEntry: TUsesListEntry;
begin
  FEntries := TUsesUnitNotFoundRule.Entries(FContext.Tree.Tokens);
  FLines := ConditionalLines(FContext.Tree.Tokens);
  FOwn := TPascalUses.OwnName(FContext.Tree.Tokens);
  ReportSelfUse;
  if FContext.Units = nil then
  begin
    ReportMissingFiles;
    Exit;
  end;
  FSources := SourcesOf(FContext.Options);
  if LibraryMissing then
  begin
    Exit;
  end;
  for mEntry in FEntries do
  begin
    CheckEntry(mEntry);
  end;
end;

procedure TUsesUnitNotFoundRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TUsesUnitCheck;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mCheck := TUsesUnitCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

end.

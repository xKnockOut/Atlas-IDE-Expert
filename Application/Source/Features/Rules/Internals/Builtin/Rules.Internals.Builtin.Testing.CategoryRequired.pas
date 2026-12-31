/// <summary>Regel dunitx-category-required: Testklasse ohne Kategorie ihres Moduls.</summary>
/// <remarks>
/// Regel aus Rules.Internals.Builtin.Testing (#2747); angemeldet wird sie dort:
///   dunitx-category-required  Testklasse ([TestFixture]) ohne die Kategorie ihres Moduls oder mit der Kategorie
///                             eines anderen Bereichs. Ohne Kategorie lassen sich die Tests eines Moduls nicht allein
///                             starten (--include:Atlas.IDE.Debugger). Getestete Unit ist der Name der Testunit ohne
///                             ".Tests"; hat die Testunit keinen solchen Namen, zählen die Units ihrer uses-Klausel.
///                             Die Kategorie je Unit steht in der Option "categories" ([{"units":
///                             "Atlas.IDE.Debugger.*",
///                             "category": "Atlas.IDE.Debugger"}], erste passende Zeile gewinnt). Ohne Option ist die
///                             Regel stumm, ebenso für Units, auf die keine Zeile passt. Treffer: Kategorie fehlt
///                             (Korrektur: [Category('…')] einfügen) bzw. Kategorie eines anderen Bereichs der Tabelle
///                             (Korrektur: durch die richtige ersetzen). Mehrere [Category] und kommagetrennte Namen
///                             in einer Klammer zählen zusammen.
/// </remarks>
unit Rules.Internals.Builtin.Testing.CategoryRequired;

interface

uses
  Rules.Contract;

const
  cDUnitXCategoryRequiredRuleId = 'dunitx-category-required';

type
  TDUnitXCategoryRequiredRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.ConsideredUsed,
  Atlas.Common.Testing.Classes,
  Atlas.Common.Testing.TestCases,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TCategoryText = (Title, Missing, Foreign, InsertCategory, ReplaceCategory, NoModule);

const
  cTexts: array[TCategoryText] of TAtlasText = (
    (De: 'Testklasse ohne Kategorie ihres Moduls'; En: 'Test class without the category of its module'),
    (De: '%s ohne [Category(''%s'')]: Ohne Kategorie lassen sich die Tests des Moduls nicht allein starten ' +
      '(--include:%s).';
     En: '%s without [Category(''%s'')]: without a category the tests of the module cannot be run on their own ' +
      '(--include:%s).'),
    (De: '%s trägt [Category(''%s'')], gehört aber zu %s.';
     En: '%s carries [Category(''%s'')] but belongs to %s.'),
    (De: '[Category(''%s'')] einfügen'; En: 'Insert [Category(''%s'')]'),
    (De: 'Kategorie durch %s ersetzen'; En: 'Replace the category with %s'),
    (De: 'keinem Modul (keine Kategorie)'; En: 'no module (no category)'));

{$SCOPEDENUMS OFF}

const
  cTestsSuffix = '.Tests';

type
  /// <summary>Eine Zeile der Tabelle: Muster der Units und ihre Kategorie.</summary>
  TCategoryRow = record
    Units: string;
    Category: string;
  end;

  /// <summary>Eine Kategorie an der Klasse mit dem Eintrag, an dem sie steht.</summary>
  TCarried = record
    Name: string;
    Item: TSyntaxNode;
    /// <summary>Das Attribut trägt nur diesen einen Namen (Ersetzen ist sicher).</summary>
    Single: Boolean;
  end;

  /// <summary>Eine Prüfung einer Datei.</summary>
  TCategoryCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FRows: TArray<TCategoryRow>;
    FTested: TArray<string>;
    procedure ReadRows;
    procedure CollectTested;
    function CategoryOf(const AUnit: string): string;
    function Expected: TArray<string>;
    function IsTableCategory(const AName: string): Boolean;
    function Carried(const AClass: TDUnitXClass): TArray<TCarried>;
    function InsertFix(const AClass: TDUnitXClass; const ACategory: string): TRuleFix;
    function ReplaceFix(const ACarried: TCarried; const ACategory: string): TRuleFix;
    procedure CheckClass(const AClass: TDUnitXClass);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

/// <summary>Trägt die Klasse die Kategorie AName?</summary>
function IsCarried(const ACarried: TArray<TCarried>; const AName: string): Boolean;
var
  mEntry: TCarried;
begin
  Result := False;
  for mEntry in ACarried do
  begin
    if SameText(mEntry.Name, AName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Ist AName in ANames (ohne Groß-/Kleinschreibung)?</summary>
function Contains(const ANames: TArray<string>; const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in ANames do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
end;

{ TCategoryCheck }

constructor TCategoryCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

procedure TCategoryCheck.ReadRows;
var
  mValue, mList: TJSONValue;
  mItem: TJSONValue;
  mRow: TCategoryRow;
begin
  FRows := nil;
  if Trim(FContext.Options) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(FContext.Options);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mList := TJSONObject(mValue).GetValue('categories');
    if not (mList is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mList) do
    begin
      if (mItem is TJSONObject) and TJSONObject(mItem).TryGetValue<string>('units', mRow.Units) and
        TJSONObject(mItem).TryGetValue<string>('category', mRow.Category) and (Trim(mRow.Units) <> '') and
        (Trim(mRow.Category) <> '') then
      begin
        mRow.Units := Trim(mRow.Units);
        mRow.Category := Trim(mRow.Category);
        FRows := FRows + [mRow];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

procedure TCategoryCheck.CollectTested;
var
  mOwn: string;
begin
  mOwn := TPascalUses.OwnName(FContext.Tree.Tokens);
  if EndsText(cTestsSuffix, mOwn) then
  begin
    FTested := [Copy(mOwn, 1, Length(mOwn) - Length(cTestsSuffix))];
  end
  else
  begin
    FTested := TPascalUses.UsedUnits(FContext.Tree.Tokens);
  end;
end;

function TCategoryCheck.CategoryOf(const AUnit: string): string;
var
  mRow: TCategoryRow;
begin
  Result := '';
  for mRow in FRows do
  begin
    if TConsideredUsed.Matches(mRow.Units, AUnit) then
    begin
      Exit(mRow.Category);
    end;
  end;
end;

function TCategoryCheck.Expected: TArray<string>;
var
  mUnit, mCategory: string;
begin
  Result := nil;
  for mUnit in FTested do
  begin
    mCategory := CategoryOf(mUnit);
    if (mCategory <> '') and not Contains(Result, mCategory) then
    begin
      Result := Result + [mCategory];
    end;
  end;
end;

function TCategoryCheck.IsTableCategory(const AName: string): Boolean;
var
  mRow: TCategoryRow;
begin
  Result := False;
  for mRow in FRows do
  begin
    if SameText(mRow.Category, AName) then
    begin
      Exit(True);
    end;
  end;
end;

function TCategoryCheck.Carried(const AClass: TDUnitXClass): TArray<TCarried>;
var
  mItem: TSyntaxNode;
  mArguments: TArray<TSyntaxNode>;
  mText, mName: string;
  mEntry: TCarried;
begin
  Result := nil;
  for mItem in AClass.Attributes do
  begin
    mArguments := TDUnitXClasses.Arguments(mItem);
    if not SameText(TDUnitXClasses.ItemName(mItem), 'Category') or (mArguments = nil) or
      (mArguments[0].Kind <> TSyntaxKind.Literal) or not TDUnitXTestCases.Decode(mArguments[0].Name, mText) then
    begin
      Continue;
    end;
    for mName in SplitString(mText, ',') do
    begin
      mEntry.Name := Trim(mName);
      mEntry.Item := mArguments[0];
      mEntry.Single := Pos(',', mText) = 0;
      if mEntry.Name <> '' then
      begin
        Result := Result + [mEntry];
      end;
    end;
  end;
end;

function TCategoryCheck.InsertFix(const AClass: TDUnitXClass; const ACategory: string): TRuleFix;
var
  mLast: TSyntaxNode;
  mText: string;
begin
  mLast := AClass.Attributes[High(AClass.Attributes)].Parent;
  mText := TTextLines.LineBreakOf(FContext.Text) + StringOfChar(' ', mLast.StartPos.Character) + '[Category(''' + ACategory + ''')]';
  Result := TRuleFix.Create(cTexts[TCategoryText.InsertCategory].Fmt([ACategory]),
    [TTextEdit.Create(TTextRange.Create(mLast.EndPos, mLast.EndPos), mText)]);
end;

function TCategoryCheck.ReplaceFix(const ACarried: TCarried; const ACategory: string): TRuleFix;
begin
  Result := TRuleFix.Create(cTexts[TCategoryText.ReplaceCategory].Fmt([ACategory]),
    [TTextEdit.Create(TTextRange.Create(ACarried.Item.StartPos, ACarried.Item.EndPos), '''' + ACategory + '''')]);
end;

procedure TCategoryCheck.CheckClass(const AClass: TDUnitXClass);
var
  mExpected, mMissing: TArray<string>;
  mForeign: TArray<TCarried>;
  mCarried: TArray<TCarried>;
  mEntry: TCarried;
  mName, mAllowed: string;
  mIndex: Integer;
  mFixes: TArray<TRuleFix>;
  mStart: TTextPosition;
begin
  mExpected := Expected;
  mCarried := Carried(AClass);
  mMissing := nil;
  for mName in mExpected do
  begin
    if not IsCarried(mCarried, mName) then
    begin
      mMissing := mMissing + [mName];
    end;
  end;
  mForeign := nil;
  for mEntry in mCarried do
  begin
    if IsTableCategory(mEntry.Name) and not Contains(mExpected, mEntry.Name) then
    begin
      mForeign := mForeign + [mEntry];
    end;
  end;
  if Length(mExpected) > 0 then
  begin
    mAllowed := string.Join(', ', mExpected);
  end
  else
  begin
    mAllowed := cTexts[TCategoryText.NoModule].Text;
  end;
  // Falsche und fehlende Kategorie paarweise: ein Ersetzen.
  mIndex := 0;
  for mEntry in mForeign do
  begin
    mFixes := nil;
    if (mIndex < Length(mMissing)) and mEntry.Single then
    begin
      mFixes := [ReplaceFix(mEntry, mMissing[mIndex])];
      Inc(mIndex);
    end;
    FReport.Add(TTextRange.Create(mEntry.Item.StartPos, mEntry.Item.EndPos),
      cTexts[TCategoryText.Foreign].Fmt([AClass.Name, mEntry.Name, mAllowed]), TRuleConfidence.High, mFixes);
  end;
  mStart := AClass.Decl.StartPos;
  while mIndex < Length(mMissing) do
  begin
    FReport.Add(TTextRange.Create(mStart, TTextPosition.Create(mStart.Line, mStart.Character + Length(AClass.Name))),
      cTexts[TCategoryText.Missing].Fmt([AClass.Name, mMissing[mIndex], mMissing[mIndex]]), TRuleConfidence.High,
      [InsertFix(AClass, mMissing[mIndex])]);
    Inc(mIndex);
  end;
end;

procedure TCategoryCheck.Run;
var
  mClass: TDUnitXClass;
begin
  ReadRows;
  if FRows = nil then
  begin
    Exit;
  end;
  CollectTested;
  for mClass in TDUnitXClasses.Collect(FContext.Tree.Root) do
  begin
    if mClass.HasAttribute('TestFixture') and (Length(mClass.Attributes) > 0) then
    begin
      CheckClass(mClass);
    end;
  end;
end;

{ TDUnitXCategoryRequiredRule }

function TDUnitXCategoryRequiredRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDUnitXCategoryRequiredRuleId, TRuleSeverity.Hint,
    cTexts[TCategoryText.Title].Text);
end;

procedure TDUnitXCategoryRequiredRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TCategoryCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'TestFixture') or
    not TPascalUses.IsTestUnit(AContext.Tree.Tokens) then
  begin
    Exit;
  end;
  mCheck := TCategoryCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Testing.CategoryRequired', cTexts);

end.

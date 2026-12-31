/// <summary>Regel unit-without-test: Unit mit Logik ohne Testunit.</summary>
/// <remarks>
/// Regel aus Rules.Internals.Builtin.Testing (#2748); angemeldet wird sie dort:
///   unit-without-test  Unit mit Logik ohne Testunit, Testunit nicht im Testprogramm. Nur mit der Option "sources";
///                      ohne sie schweigt die Regel. Gemeldet am Unit-Kopf.
///     A. Unit ohne Test: Eine Unit, deren Pfad auf "sources" passt (Muster mit * und ?, relativ zur atlas.json),
///        hat Logik (eine Routine mit Rumpf, die nicht nur ein Feld liest oder setzt; Verträge aus Interfaces, Records,
///        Aufzählungen und Konstanten zählen nicht) und weder nennt eine Unit unter "tests" (Vorgabe Tests/**) sie in
///        ihrer uses-Klausel noch gibt es eine Unit &lt;Unit>.Tests. Gelesen wird der Symbolindex des Projekts; ohne
///        Index
///        schweigt die Regel (nur projektweit sinnvoll, nicht bei jedem Tastendruck).
///     B. Testunit läuft nie: Eine Unit unter "tests" mit [TestFixture] steht in keiner der Projektdateien von
///        "testProject" (.dpr: &lt;Unit> in '…', .dproj: DCCReference …\&lt;Unit>.pas). Ohne testProject schweigt
///        dieser Teil;
///        eine nicht lesbare Projektdatei zählt nicht.
///     Ausnahmen: "exceptions" nennt Units mit Begründung ([{"unit": "Shell.Monitor", "reason": "…"}]); eine Ausnahme,
///     die
///     inzwischen Tests hat, meldet die Regel als überflüssig.
/// </remarks>
unit Rules.Internals.Builtin.Testing.UnitWithoutTest;

interface

uses
  Rules.Contract;

const
  cUnitWithoutTestRuleId = 'unit-without-test';

type
  TUnitWithoutTestRule = class(TInterfacedObject, IRule)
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
  System.Classes,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Semantics.ConsideredUsed,
  Atlas.Common.Testing.Classes,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TWithoutTestText = (Title, NoTest, NotInProject, UselessExclusion);

const
  cTexts: array[TWithoutTestText] of TAtlasText = (
    (De: 'Unit mit Logik ohne Testunit'; En: 'Unit with logic without a test unit'),
    (De: 'Die Unit %s hat Logik, aber keine Testunit: Keine Unit unter %s nennt sie in uses und %s.Tests gibt es ' +
      'nicht.';
     En: 'The unit %s has logic but no test unit: no unit under %s names it in uses and %s.Tests does not exist.'),
    (De: 'Die Testunit %s steht nicht in %s und läuft deshalb nie.';
     En: 'The test unit %s is not in %s and therefore never runs.'),
    (De: 'Die Ausnahme für %s ist überflüssig: Die Unit hat inzwischen Tests.';
     En: 'The exclusion for %s is unnecessary: the unit has tests now.'));

{$SCOPEDENUMS OFF}

const
  cTestsSuffix = '.Tests';
  cDefaultTests = 'Tests/**';

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TWithoutTestCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FSources: TArray<string>;
    FTests: TArray<string>;
    FTestProjects: TArray<string>;
    FExceptions: TDictionary<string, Boolean>;
    FRoot: string;
    function Path(const AFileName: string): string;
    function Matches(const APatterns: TArray<string>; const APath: string): Boolean;
    procedure ReadOptions;
    function RootFrom(const AFileName: string): Boolean;
    function HasLogic: Boolean;
    function IsTested(const AUnit: string): Boolean;
    function HeadRange(out ARange: TTextRange): Boolean;
    function IsFixtureUnit: Boolean;
    function InProject(const AUnit, AProject: string; out AReadable: Boolean): Boolean;
    function InAnyProject(const AUnit: string): Boolean;
    procedure CheckSource(const ARange: TTextRange);
    procedure CheckTestUnit(const ARange: TTextRange);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TWithoutTestCheck }

constructor TWithoutTestCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FExceptions := TDictionary<string, Boolean>.Create;
end;

destructor TWithoutTestCheck.Destroy;
begin
  FExceptions.Free;
  inherited Destroy;
end;

/// <summary>Pfad mit / statt \ .</summary>
function TWithoutTestCheck.Path(const AFileName: string): string;
begin
  Result := StringReplace(AFileName, '\', '/', [rfReplaceAll]);
end;

function TWithoutTestCheck.Matches(const APatterns: TArray<string>; const APath: string): Boolean;
var
  mPattern: string;
begin
  Result := False;
  for mPattern in APatterns do
  begin
    if TConsideredUsed.Matches(Path(mPattern), APath) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TWithoutTestCheck.ReadOptions;
var
  mValue, mList, mItem: TJSONValue;
  mName: string;
begin
  FSources := TRuleOptions.Strings(FContext.Options, 'sources', nil);
  FTests := TRuleOptions.Strings(FContext.Options, 'tests', TArray<string>.Create(cDefaultTests));
  FTestProjects := TRuleOptions.Strings(FContext.Options, 'testProject', nil);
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
    mList := TJSONObject(mValue).GetValue('exceptions');
    if mList is TJSONArray then
    begin
      for mItem in TJSONArray(mList) do
      begin
        if (mItem is TJSONObject) and TJSONObject(mItem).TryGetValue<string>('unit', mName) and
          (Trim(mName) <> '') then
        begin
          FExceptions.AddOrSetValue(LowerCase(Trim(mName)), True);
        end;
      end;
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Ordner der atlas.json aus dem Pfad der Datei und ihrem relativen Pfad.</summary>
function TWithoutTestCheck.RootFrom(const AFileName: string): Boolean;
var
  mFile, mRelative: string;
begin
  mFile := Path(AFileName);
  mRelative := Path(FContext.RelativePath);
  Result := (mRelative <> '') and EndsText(mRelative, mFile);
  if Result then
  begin
    FRoot := Copy(mFile, 1, Length(mFile) - Length(mRelative));
  end;
end;

function TWithoutTestCheck.HasLogic: Boolean;
var
  mRoutine, mBlock: TSyntaxNode;
begin
  Result := False;
  for mRoutine in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.RoutineDecl) do
  begin
    mBlock := TSyntaxNodes.BlockOf(mRoutine);
    if (mBlock = nil) or (mBlock.ChildCount = 0) then
    begin
      Continue;
    end;
    // Ein Zugriff liest oder setzt nur ein Feld: eine einzige Zuweisung.
    if not ((mBlock.ChildCount = 1) and (mBlock[0].Kind = TSyntaxKind.AssignStatement)) then
    begin
      Exit(True);
    end;
  end;
end;

function TWithoutTestCheck.IsTested(const AUnit: string): Boolean;
var
  mUnit: TUnitIndex;
  mName: string;
  mTestUnit: TUnitIndex;
begin
  Result := FContext.Index.FindUnit(AUnit + cTestsSuffix, mTestUnit);
  if Result then
  begin
    Exit;
  end;
  for mUnit in FContext.Index.Units do
  begin
    // Das Testprogramm (.dpr) nennt jede Unit in uses; das ist kein Test.
    if mUnit.Library_ or not SameText(ExtractFileExt(mUnit.FileName), '.pas') or
      not Matches(FTests, Copy(Path(mUnit.FileName), Length(FRoot) + 1, MaxInt)) then
    begin
      Continue;
    end;
    for mName in mUnit.InterfaceUses + mUnit.ImplementationUses do
    begin
      if SameText(mName, AUnit) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function TWithoutTestCheck.HeadRange(out ARange: TTextRange): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mFirst, mLast: Integer;
begin
  Result := False;
  mTokens := FContext.Tree.Tokens;
  mFirst := 0;
  while (mFirst <= High(mTokens)) and (mTokens[mFirst].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    Inc(mFirst);
  end;
  if (mFirst >= High(mTokens)) or not SameText(mTokens[mFirst].Text, 'unit') then
  begin
    Exit;
  end;
  mLast := mFirst + 1;
  while (mLast < High(mTokens)) and not mTokens[mLast + 1].IsSymbol(';') do
  begin
    Inc(mLast);
  end;
  ARange := TTextRange.Create(mTokens[mFirst].StartPos, mTokens[mLast].EndPos);
  Result := True;
end;

function TWithoutTestCheck.IsFixtureUnit: Boolean;
var
  mClass: TDUnitXClass;
begin
  Result := False;
  for mClass in TDUnitXClasses.Collect(FContext.Tree.Root) do
  begin
    if mClass.HasAttribute('TestFixture') then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Steht AUnit in der Projektdatei AProject (.dpr: Name in '…', .dproj: …\Name.pas)? AReadable: Die Datei ließ
/// sich lesen; sonst gibt es keine Aussage.</summary>
function TWithoutTestCheck.InProject(const AUnit, AProject: string; out AReadable: Boolean): Boolean;
var
  mData: TBytes;
  mFormat: TFileFormat;
  mText: string;
  mPosition: Integer;
begin
  Result := False;
  AReadable := Assigned(FContext.ReadFile) and FContext.ReadFile(FRoot + Path(AProject), mData);
  if not AReadable then
  begin
    Exit;
  end;
  mText := TFileEncoding.Decode(mData, mFormat);
  if EndsText('.dproj', AProject) then
  begin
    Result := ContainsText(mText, '\' + AUnit + '.pas"') or ContainsText(mText, '"' + AUnit + '.pas"');
    Exit;
  end;
  mPosition := PosEx(AUnit, mText, 1);
  while mPosition > 0 do
  begin
    if ((mPosition = 1) or not CharInSet(mText[mPosition - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.'])) and
      StartsText(' in ', Copy(mText, mPosition + Length(AUnit), 4)) then
    begin
      Exit(True);
    end;
    mPosition := PosEx(AUnit, mText, mPosition + 1);
  end;
end;

/// <summary>Steht AUnit in einem der Testprogramme? Ohne lesbares Testprogramm keine Aussage (True).</summary>
function TWithoutTestCheck.InAnyProject(const AUnit: string): Boolean;
var
  mProject: string;
  mReadable, mAnyReadable: Boolean;
begin
  mAnyReadable := False;
  for mProject in FTestProjects do
  begin
    if InProject(AUnit, mProject, mReadable) then
    begin
      Exit(True);
    end;
    mAnyReadable := mAnyReadable or mReadable;
  end;
  Result := not mAnyReadable;
end;

procedure TWithoutTestCheck.CheckSource(const ARange: TTextRange);
var
  mTested: Boolean;
begin
  if (FContext.Index = nil) or (FContext.UnitName = '') then
  begin
    Exit;
  end;
  if FExceptions.ContainsKey(LowerCase(FContext.UnitName)) then
  begin
    if IsTested(FContext.UnitName) then
    begin
      FReport.Add(ARange, cTexts[TWithoutTestText.UselessExclusion].Fmt([FContext.UnitName]), TRuleConfidence.High);
    end;
    Exit;
  end;
  if not HasLogic then
  begin
    Exit;
  end;
  mTested := IsTested(FContext.UnitName);
  if not mTested then
  begin
    FReport.Add(ARange, cTexts[TWithoutTestText.NoTest].Fmt([FContext.UnitName, string.Join(', ', FTests),
      FContext.UnitName]), TRuleConfidence.High);
  end;
end;

procedure TWithoutTestCheck.CheckTestUnit(const ARange: TTextRange);
begin
  if (FTestProjects <> nil) and IsFixtureUnit and not InAnyProject(FContext.UnitName) then
  begin
    FReport.Add(ARange, cTexts[TWithoutTestText.NotInProject].Fmt([FContext.UnitName,
      string.Join(', ', FTestProjects)]),
      TRuleConfidence.High);
  end;
end;

procedure TWithoutTestCheck.Run;
var
  mRange: TTextRange;
  mRelative: string;
begin
  ReadOptions;
  if (FSources = nil) or (FContext.RelativePath = '') or not HeadRange(mRange) then
  begin
    Exit;
  end;
  if not RootFrom(FContext.FileName) then
  begin
    Exit;
  end;
  mRelative := Path(FContext.RelativePath);
  if Matches(FTests, mRelative) then
  begin
    CheckTestUnit(mRange);
  end
  else if Matches(FSources, mRelative) then
  begin
    CheckSource(mRange);
  end;
end;

{ TUnitWithoutTestRule }

function TUnitWithoutTestRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cUnitWithoutTestRuleId, TRuleSeverity.Hint, cTexts[TWithoutTestText.Title].Text);
end;

procedure TUnitWithoutTestRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TWithoutTestCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or (Trim(AContext.Options) = '') then
  begin
    Exit;
  end;
  mCheck := TWithoutTestCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Testing.UnitWithoutTest', cTexts);

end.

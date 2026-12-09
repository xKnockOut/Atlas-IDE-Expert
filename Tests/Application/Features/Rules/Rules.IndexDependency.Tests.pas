unit Rules.IndexDependency.Tests;

// Regeln, die bei einer fehlenden Unit aus uses schweigen (#2993, IRuleIndexDependency): die Liste der eingebauten
// Regeln und der Wächter, der jede Regeldatei mit TUnresolvedNames.UsesKnown auf die Schnittstelle prüft.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Coverage,
  Rules.Contract;

type
  [TestFixture]
  TRuleIndexDependencyTests = class
  private
    function DependentIds(const ARules: TArray<TIndexDependentRule>): string;
  public
    /// <summary>Genau diese eingebauten Regeln melden die Abhängigkeit: Kommt eine hinzu oder fällt eine weg, muss
    /// diese Liste (und docs/Regeln.md) bewusst angepasst werden.</summary>
    [Test]
    procedure BuiltinRulesReportTheirDependency;
    [Test]
    procedure PartialFlagFollowsTheRule;
    /// <summary>Wächter: Jede Datei unter Builtin, die TUnresolvedNames.UsesKnown aufruft, enthält eine Regel mit
    /// IRuleIndexDependency. Eine neue Regel, die bei fehlenden Units schweigt, fällt hier auf.</summary>
    [Test]
    procedure FilesGatingOnUsesKnownDeclareTheDependency;
    [Test]
    procedure RulesWithoutTheInterfaceAreSkipped;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Rules.Builtin,
  Rules.IndexDependency;

type
  /// <summary>Regel ohne Abhängigkeit.</summary>
  TPlainRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>Regel, die ganz oder teilweise schweigt.</summary>
  TQuietRule = class(TPlainRule, IRuleIndexDependency)
  private
    FPartial: Boolean;
  public
    constructor Create(APartial: Boolean);
    function IndexDependency: TRuleIndexDependency;
  end;

{ TPlainRule }

function TPlainRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('plain-rule', TRuleSeverity.Hint, 'ohne Abhängigkeit');
end;

procedure TPlainRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  // Prüft nichts.
end;

{ TQuietRule }

constructor TQuietRule.Create(APartial: Boolean);
begin
  inherited Create;
  FPartial := APartial;
end;

function TQuietRule.IndexDependency: TRuleIndexDependency;
begin
  Result := TRuleIndexDependency.Silent;
  if FPartial then
  begin
    Result := TRuleIndexDependency.Partial;
  end;
end;

/// <summary>Ordner unter dem Quellbaum, in dem die eingebauten Regeln liegen; '' ohne.</summary>
function BuiltinFolder: string;
var
  mDirectory: string;
begin
  Result := '';
  mDirectory := ExtractFileDir(ParamStr(0));
  while (mDirectory <> '') and (Result = '') do
  begin
    if TDirectory.Exists(TPath.Combine(mDirectory, 'Application' + PathDelim + 'Source' + PathDelim + 'Features' +
      PathDelim + 'Rules' + PathDelim + 'Builtin')) then
    begin
      Result := TPath.Combine(mDirectory, 'Application' + PathDelim + 'Source' + PathDelim + 'Features' + PathDelim +
        'Rules' + PathDelim + 'Builtin');
    end
    else if ExtractFileDir(mDirectory) = mDirectory then
    begin
      mDirectory := '';
    end
    else
    begin
      mDirectory := ExtractFileDir(mDirectory);
    end;
  end;
end;

{ TRuleIndexDependencyTests }

function TRuleIndexDependencyTests.DependentIds(const ARules: TArray<TIndexDependentRule>): string;
var
  mRule: TIndexDependentRule;
  mIds: TStringList;
begin
  mIds := TStringList.Create;
  try
    for mRule in ARules do
    begin
      mIds.Add(mRule.Id);
    end;
    mIds.Sort;
    mIds.Delimiter := ',';
    mIds.StrictDelimiter := True;
    Result := mIds.DelimitedText;
  finally
    mIds.Free;
  end;
end;

procedure TRuleIndexDependencyTests.BuiltinRulesReportTheirDependency;
begin
  Assert.AreEqual('overload-resolution,type-kind-required,unresolved-attribute,unresolved-identifier,' +
    'unresolved-type,xmldoc-mismatch', DependentIds(TRuleIndexDependencies.Collect(BuiltinRules)));
end;

procedure TRuleIndexDependencyTests.PartialFlagFollowsTheRule;
var
  mRules: TArray<TIndexDependentRule>;
  mRule: TIndexDependentRule;
begin
  mRules := TRuleIndexDependencies.Collect(BuiltinRules);
  for mRule in mRules do
  begin
    if mRule.Id = 'unresolved-type' then
    begin
      Assert.IsFalse(mRule.Partial, 'schweigt ganz');
    end
    else if mRule.Id = 'unresolved-identifier' then
    begin
      Assert.IsTrue(mRule.Partial, 'meldet Mitglieder freier Routinen weiter');
    end;
  end;
end;

procedure TRuleIndexDependencyTests.FilesGatingOnUsesKnownDeclareTheDependency;
var
  mFolder, mFileName, mText, mOffenders: string;
begin
  mFolder := BuiltinFolder;
  mOffenders := '';
  if mFolder <> '' then
  begin
    for mFileName in TDirectory.GetFiles(mFolder, '*.pas') do
    begin
      mText := TFile.ReadAllText(mFileName, TEncoding.UTF8);
      if (Pos('UsesKnown(', mText) > 0) and (Pos('IRuleIndexDependency', mText) = 0) then
      begin
        mOffenders := mOffenders + ' ' + ExtractFileName(mFileName);
      end;
    end;
  end;
  Assert.AreEqual('', mOffenders, 'Regeldateien mit UsesKnown ohne IRuleIndexDependency');
end;

procedure TRuleIndexDependencyTests.RulesWithoutTheInterfaceAreSkipped;
var
  mRules: TArray<TIndexDependentRule>;
  mPlain, mSilent, mPartial: IRule;
begin
  mPlain := TPlainRule.Create;
  mSilent := TQuietRule.Create(False);
  mPartial := TQuietRule.Create(True);
  mRules := TRuleIndexDependencies.Collect([mPlain, mSilent, mPartial]);
  Assert.AreEqual(2, Integer(Length(mRules)));
  Assert.IsFalse(mRules[0].Partial);
  Assert.IsTrue(mRules[1].Partial);
  Assert.AreEqual(0, Integer(Length(TRuleIndexDependencies.Collect(nil))));
end;

end.

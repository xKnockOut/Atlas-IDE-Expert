unit Rules.Internals.Builtin.UsesOnlyInImplementation.Tests;

// Tests der Regel uses-only-in-implementation (#1136): Treffer mit
// Korrektur, die das implementation-uses anlegt oder ergänzt; Units, deren
// Bezeichner der interface-Teil nennt, ungenutzte Units (meldet unused-uses)
// und Units mit initialization bleiben stumm; ebenso im Editor (Live), ohne
// Index, in Programmen, mit abgeschalteter Regel und unter lsp-ignore.
// Stumm auch, wenn das Verschieben einen Namen umlenkte (TBitmap aus
// Vcl.Graphics), und TArray<string> zählt nicht als Nutzung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUsesOnlyInImplementationTests = class
  public
    [Test]
    procedure ReportsEntryWithMoveFix;
    [Test]
    procedure FixAddsToExistingImplementationUses;
    [Test]
    procedure InterfaceUseIsQuiet;
    [Test]
    procedure UnusedUnitIsLeftToUnusedUses;
    [Test]
    procedure InitializationUnitStays;
    [Test]
    procedure ImplementationEntryIsQuiet;
    [Test]
    procedure LiveAndWithoutIndexAreQuiet;
    [Test]
    procedure ProgramIsQuiet;
    [Test]
    procedure RuleOffAndSuppressionAreQuiet;
    /// <summary>Winapi.Windows vor Vcl.Graphics im interface-uses, TBitmap im implementation-Teil: Im
    /// implementation-uses verdeckte Winapi.Windows.TBitmap die VCL-Klasse, der Eintrag bleibt.</summary>
    [Test]
    procedure MoveThatRedirectsNameIsQuiet;
    /// <summary>Nur TArray&lt;string&gt; (System.TArray&lt;T&gt;) im implementation-Teil: System.Generics.Collections
    /// ist ungenutzt (unused-uses), nicht nur im implementation-Teil gebraucht.</summary>
    [Test]
    procedure TArrayOfSystemIsUnusedNotOnlyImplementation;
    /// <summary>Eine lokale Variable namens TBitmap im implementation-Teil lenkt beim Verschieben nichts um:
    /// Winapi.Windows wird weiter gemeldet (#3871).</summary>
    [Test]
    procedure LocalRedeclarationDoesNotBlockMove;
    /// <summary>50 interface-uses-Einträge mit je großer, gemeinsamer Namensmenge: TopNames je Unit nur einmal
    /// aufbereitet, der Lauf bleibt unter 5 s (#3871).</summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyCandidatesStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Engine,
  Rules.Internals.Checker,
  Rules.Internals.Builtin.DeadCode,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cOther = 'unit Andere;'#13#10#13#10'interface'#13#10#13#10'procedure Mach;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Mach;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  cTypes = 'unit Typen;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TListe = class'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'end.'#13#10;
  cRegistry = 'unit Ablage;'#13#10#13#10'interface'#13#10#13#10'procedure Melde;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Melde;'#13#10'begin'#13#10'end;'#13#10#13#10'initialization'#13#10'  Melde;'#13#10#13#10'end.'#13#10;
  cHelper = 'unit Hilfe;'#13#10#13#10'interface'#13#10#13#10'procedure Tu;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Tu;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;

function Index: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cOther, 'Andere.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(cTypes, 'Typen.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(cRegistry, 'Ablage.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(cHelper, 'Hilfe.pas', nil, nil, True));
end;

/// <summary>Unit Bericht mit AUses im interface-Teil (leer: ohne uses), AImplementationUses im
/// implementation-Teil (leer: ohne uses) und einem Rumpf, der Mach, Melde und Tu aufruft.</summary>
function UnitText(const AUses, AImplementationUses: string): string;
begin
  Result := 'unit Bericht;'#13#10#13#10'interface'#13#10#13#10;
  if AUses <> '' then
  begin
    Result := Result + 'uses'#13#10'  ' + AUses + ';'#13#10#13#10;
  end;
  Result := Result + 'procedure X(AListe: TObject);'#13#10#13#10'implementation'#13#10#13#10;
  if AImplementationUses <> '' then
  begin
    Result := Result + 'uses'#13#10'  ' + AImplementationUses + ';'#13#10#13#10;
  end;
  Result := Result + 'procedure X(AListe: TObject);'#13#10'begin'#13#10'  Mach;'#13#10'  Melde;'#13#10'  Tu;'#13#10 +
    'end;'#13#10#13#10'end.'#13#10;
end;

function Project(const AIndex: ISymbolIndex): TCheckProject;
begin
  Result := Default(TCheckProject);
  Result.Services.Index := AIndex;
end;

function Check(const AText: string; const ASettings: TServerSettings; const AIndex: ISymbolIndex;
  const AFileName: string): TArray<TRuleFinding>; overload;
begin
  Result := TFileChecker.CheckText(TArray<IRule>.Create(TUsesOnlyInImplementationRule.Create), ASettings, AFileName,
    AText, Project(AIndex));
end;

function Check(const AText: string): TArray<TRuleFinding>; overload;
begin
  Result := Check(AText, TServerSettings.Default, Index, 'Bericht.pas');
end;

function Names(const AFindings: TArray<TRuleFinding>): string;
var
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFinding in AFindings do
  begin
    if mFinding.RuleId = cUsesOnlyInImplementationRuleId then
    begin
      Result := Result + mFinding.Message + ';';
    end;
  end;
end;

{ TUsesOnlyInImplementationTests }

procedure TUsesOnlyInImplementationTests.ReportsEntryWithMoveFix;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mText := UnitText('Andere', '');
  mFindings := Check(mText);
  Assert.AreEqual('Andere wird nur im implementation-Teil gebraucht;', Names(mFindings));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  // Nicht sicher: Im implementation-uses kann die Unit gleichnamige Bezeichner anderer Units verdecken.
  Assert.IsFalse(mFindings[0].Fixes[0].Safe);
  // Das leere interface-uses verschwindet ganz (Leerzeilen bleiben wie bei „uses aufräumen“), das
  // implementation-uses entsteht.
  Assert.AreEqual(StringReplace(UnitText('', 'Andere'), 'interface'#13#10#13#10, 'interface'#13#10#13#10#13#10#13#10,
    []), TTextChanges.Apply(mText, mFindings[0].Fixes[0].Edits));
end;

procedure TUsesOnlyInImplementationTests.FixAddsToExistingImplementationUses;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mText := UnitText('Andere, Typen', 'Hilfe');
  mFindings := Check(mText);
  Assert.AreEqual('Andere wird nur im implementation-Teil gebraucht;', Names(mFindings));
  Assert.AreEqual(UnitText('Typen', 'Hilfe, Andere'), TTextChanges.Apply(mText, mFindings[0].Fixes[0].Edits));
end;

procedure TUsesOnlyInImplementationTests.InterfaceUseIsQuiet;
begin
  // TListe aus Typen steht im interface-Teil: Typen bleibt im interface-uses.
  Assert.AreEqual('', Names(Check(StringReplace(UnitText('Typen', ''), 'AListe: TObject', 'AListe: TListe',
    [rfReplaceAll]))));
end;

procedure TUsesOnlyInImplementationTests.UnusedUnitIsLeftToUnusedUses;
begin
  // Aus Typen wird nichts verwendet: Das meldet unused-uses, nicht diese Regel.
  Assert.AreEqual('', Names(Check(UnitText('Typen', ''))));
end;

procedure TUsesOnlyInImplementationTests.InitializationUnitStays;
begin
  // Ablage hat initialization: Im implementation-uses liefe sie später.
  Assert.AreEqual('', Names(Check(UnitText('Ablage', ''))));
end;

procedure TUsesOnlyInImplementationTests.ImplementationEntryIsQuiet;
begin
  Assert.AreEqual('', Names(Check(UnitText('', 'Andere, Hilfe'))));
end;

procedure TUsesOnlyInImplementationTests.LiveAndWithoutIndexAreQuiet;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mText: string;
begin
  mText := UnitText('Andere', '');
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mContext := Default(TRuleContext);
    mContext.RelativePath := 'Bericht.pas';
    mContext.UnitName := 'Bericht';
    mContext.Text := mText;
    mContext.Tree := mTree;
    mContext.Index := Index;
    mContext.Live := True;
    // Im Editor zeigt der Server denselben Hinweis (TLspDiagnosticItems.AddUses).
    Assert.AreEqual('', Names(TRuleEngine.Run(TArray<IRule>.Create(TUsesOnlyInImplementationRule.Create),
      TServerSettings.Default, mContext)));
    mContext.Live := False;
    Assert.AreEqual('Andere wird nur im implementation-Teil gebraucht;', Names(TRuleEngine.Run(
      TArray<IRule>.Create(TUsesOnlyInImplementationRule.Create), TServerSettings.Default, mContext)));
    mContext.Index := nil;
  finally
    mTree.Free;
  end;
  Assert.AreEqual('', Names(Check(mText, TServerSettings.Default, nil, 'Bericht.pas')));
end;

procedure TUsesOnlyInImplementationTests.ProgramIsQuiet;
const
  cProgram = 'program P;'#13#10#13#10'uses'#13#10'  Andere in ''Andere.pas'';'#13#10#13#10'begin'#13#10'  Mach;'#13#10 +
    'end.'#13#10;
begin
  Assert.AreEqual('', Names(Check(cProgram, TServerSettings.Default, Index, 'P.dpr')));
end;

procedure TUsesOnlyInImplementationTests.RuleOffAndSuppressionAreQuiet;
begin
  Assert.AreEqual('', Names(Check(UnitText('Andere', ''), SettingsOf(
    '{"rules": {"uses-only-in-implementation": "off"}}'), Index, 'Bericht.pas')));
  Assert.AreEqual('', Names(Check(UnitText('Andere', ''), SettingsOf(
    '{"rules": {"uses-only-in-implementation": {"severity": "hint", "exclude": ["Bericht.pas"]}}}'), Index,
    'Bericht.pas')));
  Assert.AreEqual('', Names(Check(UnitText('// lsp-ignore: uses-only-in-implementation'#13#10'  Andere', ''))));
end;

procedure TUsesOnlyInImplementationTests.MoveThatRedirectsNameIsQuiet;
const
  cWindows = 'unit Winapi.Windows;'#13#10'interface'#13#10'type'#13#10'  TBitmap = record'#13#10 +
    '    bmWidth: Integer;'#13#10'  end;'#13#10'procedure Beep;'#13#10'implementation'#13#10'procedure Beep;'#13#10 +
    'begin'#13#10'end;'#13#10'end.'#13#10;
  cGraphics = 'unit Vcl.Graphics;'#13#10'interface'#13#10'type'#13#10'  TBitmap = class'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.'#13#10;
  cBericht = 'unit Bericht;'#13#10'interface'#13#10'uses'#13#10'  Winapi.Windows, Vcl.Graphics;'#13#10'type'#13#10 +
    '  TBild = class'#13#10'    FBild: TBitmap;'#13#10'  end;'#13#10'procedure X;'#13#10'implementation'#13#10 +
    'procedure X;'#13#10'var'#13#10'  mBild: TBitmap;'#13#10'begin'#13#10'  Beep;'#13#10'  mBild := nil;'#13#10 +
    '  if mBild = nil then'#13#10'    Exit;'#13#10'end;'#13#10'end.'#13#10;
var
  mIndex: ISymbolIndex;
begin
  mIndex := Index;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cWindows, 'Winapi.Windows.pas', nil, nil, True));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cGraphics, 'Vcl.Graphics.pas', nil, nil, True));
  // Monitor.Hosting.MainForm, Welcome.Page.Hosting.Discover: TBitmap meint heute Vcl.Graphics.TBitmap.
  Assert.AreEqual('', Names(Check(cBericht, TServerSettings.Default, mIndex, 'Bericht.pas')));
  // Ohne TBitmap im implementation-Teil ändert das Verschieben nichts: Winapi.Windows wird gemeldet.
  Assert.AreEqual('Winapi.Windows wird nur im implementation-Teil gebraucht;', Names(Check(
    StringReplace(cBericht, '  mBild: TBitmap;', '  mBild: TObject;', []), TServerSettings.Default, mIndex,
    'Bericht.pas')));
  // TBitmap nur in einem inaktiven Zweig: zählt nicht, Winapi.Windows wird weiter gemeldet.
  Assert.AreEqual('Winapi.Windows wird nur im implementation-Teil gebraucht;', Names(Check(
    StringReplace(cBericht, '  mBild: TBitmap;', '  mBild: TObject;'#13#10'{$IFDEF NIE_DEFINIERT}'#13#10 +
    '  mAlt: TBitmap;'#13#10'{$ENDIF}', []), TServerSettings.Default, mIndex, 'Bericht.pas')));
end;

procedure TUsesOnlyInImplementationTests.TArrayOfSystemIsUnusedNotOnlyImplementation;
const
  cCollections = 'unit System.Generics.Collections;'#13#10'interface'#13#10'type'#13#10'  TArray = class'#13#10 +
    '  public'#13#10'    class function Leer: Integer;'#13#10'  end;'#13#10'implementation'#13#10 +
    'class function TArray.Leer: Integer;'#13#10'begin'#13#10'  Result := 0;'#13#10'end;'#13#10'end.'#13#10;
  cBericht = 'unit Bericht;'#13#10'interface'#13#10'uses'#13#10'  System.Generics.Collections;'#13#10 +
    'procedure X;'#13#10'implementation'#13#10'procedure X;'#13#10'var'#13#10'  mNamen: TArray<string>;'#13#10 +
    'begin'#13#10'  mNamen := nil;'#13#10'  if mNamen = nil then'#13#10'    Exit;'#13#10'end;'#13#10'end.'#13#10;
var
  mIndex: ISymbolIndex;
  mFindings: TArray<TRuleFinding>;
  mFinding: TRuleFinding;
  mIds: string;
begin
  // Rules.Internals.Builtin.Inheritance: Die Klasse TArray verdeckt System.TArray<T> nicht.
  mIndex := Index;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cCollections, 'System.Generics.Collections.pas', nil, nil, True));
  mFindings := TFileChecker.CheckText(TArray<IRule>.Create(TUsesOnlyInImplementationRule.Create,
    TUnusedUsesRule.Create), TServerSettings.Default, 'Bericht.pas', cBericht, Project(mIndex));
  mIds := '';
  for mFinding in mFindings do
  begin
    mIds := mIds + mFinding.RuleId + ';';
  end;
  Assert.AreEqual(cUnusedUsesRuleId + ';', mIds);
end;

procedure TUsesOnlyInImplementationTests.LocalRedeclarationDoesNotBlockMove;
const
  cWindows = 'unit Winapi.Windows;'#13#10'interface'#13#10'type'#13#10'  TBitmap = record'#13#10 +
    '    bmWidth: Integer;'#13#10'  end;'#13#10'procedure Beep;'#13#10'implementation'#13#10'procedure Beep;'#13#10 +
    'begin'#13#10'end;'#13#10'end.'#13#10;
  cGraphics = 'unit Vcl.Graphics;'#13#10'interface'#13#10'type'#13#10'  TBitmap = class'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.'#13#10;
  cBericht = 'unit Bericht;'#13#10'interface'#13#10'uses'#13#10'  Winapi.Windows, Vcl.Graphics;'#13#10'type'#13#10 +
    '  TBild = class'#13#10'    FBild: TBitmap;'#13#10'  end;'#13#10'procedure X;'#13#10'implementation'#13#10 +
    'procedure X;'#13#10'var'#13#10'  TBitmap: Integer;'#13#10'begin'#13#10'  Beep;'#13#10'  TBitmap := 0;'#13#10 +
    '  if TBitmap = 0 then'#13#10'    Exit;'#13#10'end;'#13#10'end.'#13#10;
var
  mIndex: ISymbolIndex;
begin
  mIndex := Index;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cWindows, 'Winapi.Windows.pas', nil, nil, True));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cGraphics, 'Vcl.Graphics.pas', nil, nil, True));
  // TBitmap meint im implementation-Teil nur die lokale Variable: Verschieben lenkt nichts um.
  Assert.AreEqual('Winapi.Windows wird nur im implementation-Teil gebraucht;',
    Names(Check(cBericht, TServerSettings.Default, mIndex, 'Bericht.pas')));
  // Positivprobe: Neben der lokalen Variablen nutzt eine zweite Routine das echte TBitmap (Typ und Create):
  // Diese Verwendung würde umgelenkt, der Eintrag bleibt still.
  Assert.AreEqual('', Names(Check(StringReplace(cBericht, 'procedure X;'#13#10'var',
    'procedure Y;'#13#10'var'#13#10'  mBild: TBitmap;'#13#10'begin'#13#10'  mBild := TBitmap.Create;'#13#10 +
    '  mBild.Free;'#13#10'end;'#13#10'procedure X;'#13#10'var', []), TServerSettings.Default, mIndex,
    'Bericht.pas')));
end;

/// <summary>Unit Ux mit Routine PxRoutine und den gemeinsamen Typen TGemeinsam0..TGemeinsam(ACount-1).</summary>
function LargeUnit(AIndex, ACount: Integer): string;
var
  mBuilder: TStringBuilder;
  mType: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('unit U').Append(AIndex).Append(';'#13#10'interface'#13#10'type'#13#10);
    for mType := 0 to ACount - 1 do
    begin
      mBuilder.Append('  TGemeinsam').Append(mType).Append(' = record'#13#10'  end;'#13#10);
    end;
    mBuilder.Append('procedure P').Append(AIndex).Append('Routine;'#13#10'implementation'#13#10'procedure P')
      .Append(AIndex).Append('Routine;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

procedure TUsesOnlyInImplementationTests.ManyCandidatesStayFast;
const
  cUnits = 50;
  cTypes = 1000;
var
  mIndex: ISymbolIndex;
  mUnit: Integer;
  mUses, mCalls, mText: string;
  mWatch: TStopwatch;
  mFindings: TArray<TRuleFinding>;
begin
  mIndex := Index;
  mUses := '';
  mCalls := '';
  for mUnit := 0 to cUnits - 1 do
  begin
    mIndex.AddUnit(TIndexExtractor.ExtractText(LargeUnit(mUnit, cTypes), Format('U%d.pas', [mUnit]), nil, nil, True));
    if mUnit > 0 then
    begin
      mUses := mUses + ', ';
    end;
    mUses := mUses + Format('U%d', [mUnit]);
    mCalls := mCalls + Format('  P%dRoutine;'#13#10, [mUnit]);
  end;
  mText := 'unit Bericht;'#13#10'interface'#13#10'uses'#13#10'  ' + mUses + ';'#13#10'procedure X;'#13#10 +
    'implementation'#13#10'procedure X;'#13#10'begin'#13#10 + mCalls + 'end;'#13#10'end.'#13#10;
  mWatch := TStopwatch.StartNew;
  mFindings := Check(mText, TServerSettings.Default, mIndex, 'Bericht.pas');
  mWatch.Stop;
  Assert.IsTrue(Pos('U0 wird nur im implementation-Teil gebraucht;', Names(mFindings)) > 0, Names(mFindings));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  mFindings := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TUsesOnlyInImplementationTests);

end.

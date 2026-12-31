unit Rules.Internals.Builtin.UnusedUses.Tests;

// Tests der Regel unused-uses (#1352, #1135): ungenutzter Eintrag mit
// sicherer Korrektur, benutzte Units, initialization, usesKeep und Option
// keep, inaktive Zweige, Schweigen in Programmen, im Editor (Live) und ohne
// Index, lsp-ignore dort nicht als unnötig gemeldet, und die Sammelkorrektur
// mit zwei Einträgen derselben Liste. Mit Namensauflösung (#1925): Ein
// gleichnamiges Mitglied einer Klasse hält deren Unit nicht. Fehlalarme der
// Befundprüfung (12.12.2026): inline-Rümpfe von TJSONArray/TJSONObject und
// Point halten ihre Units (H2443), TArray<string> hält
// System.Generics.Collections nicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUnusedUsesTests = class
  public
    [Test]
    procedure ReportsUnusedEntryWithSafeFix;
    [Test]
    procedure UsedUnitIsQuiet;
    [Test]
    procedure InitializationKeepsUnit;
    [Test]
    procedure UsesKeepKeepsUnit;
    [Test]
    procedure KeepOptionKeepsUnit;
    [Test]
    procedure SuppressionWithoutCheckIsNotUnused;
    [Test]
    procedure InactiveBranchIsIgnored;
    [Test]
    procedure ProgramIsQuiet;
    [Test]
    procedure LiveIsQuiet;
    [Test]
    procedure WithoutIndexIsQuiet;
    [Test]
    procedure BulkFixRemovesAllUnusedEntries;
    [Test]
    procedure FormReferenceKeepsUnit;
    [Test]
    procedure FormComponentClassKeepsUnit;
    [Test]
    procedure MemberNameDoesNotKeepUnit;
    /// <summary>for-in über TJSONArray (Variable und Typumwandlung) braucht kein System.Generics.Collections
    /// (dcc-Probe Delphi 13 (#3872), Delphi 12 nicht geprüft).</summary>
    [Test]
    procedure JsonEnumerationLeavesGenericsCollectionsUnused;
    /// <summary>TJSONObject(...).Count braucht kein System.Generics.Collections (dcc-Probe Delphi 13 (#3872),
    /// Delphi 12 nicht geprüft).</summary>
    [Test]
    procedure JsonCountLeavesGenericsCollectionsUnused;
    /// <summary>System.Classes.Point liefert System.Types.TPoint: ohne System.Types H2443.</summary>
    [Test]
    procedure PointKeepsSystemTypes;
    /// <summary>Nur TArray&lt;string&gt; (System.TArray&lt;T&gt;) und keine JSON-Enumeration: System.Generics.Collections
    /// bleibt ungenutzt.</summary>
    [Test]
    procedure GenericsCollectionsWithoutUseStillUnused;
    /// <summary>Der Editor fragt unter denselben Kennungen wie die Regeln (Findings.Contract).</summary>
    [Test]
    procedure FindingIdsMatchRuleIds;
    /// <summary>Die Unit des Records, den eine inline-Routine liefert (UtcOffset: TTimeSpan), bleibt stehen
    /// (H2443).</summary>
    [Test]
    procedure RecordResultOfInlineRoutineKeepsUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Findings.Contract,
  Atlas.Tests.SourceText,
  Rules.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Engine,
  Rules.Internals.Checker,
  Rules.Internals.Catalog,
  Atlas.Common.Findings.BulkFix,
  Rules.Internals.Builtin.DeadCode,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Checks.Contract,
  Rules.Internals.BulkFixRules,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Severity.Contract;

const
  cHelper = 'unit Hilfe;'#13#10#13#10'interface'#13#10#13#10'procedure Tu;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Tu;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  cOther = 'unit Andere;'#13#10#13#10'interface'#13#10#13#10'procedure Mach;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure Mach;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  cThird = 'unit Dritte;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  Wert = 1;'#13#10#13#10 +
    'implementation'#13#10#13#10'end.'#13#10;
  cStart = 'unit Start;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'initialization'#13#10 +
    'end.'#13#10;

function Index: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cHelper, 'Hilfe.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(cOther, 'Andere.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(cStart, 'Start.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(cThird, 'Dritte.pas', nil, nil, True));
end;

function UnitText(const AUses: string): string;
begin
  Result := 'unit Bericht;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  ' + AUses + ';'#13#10#13#10 +
    'procedure X;'#13#10#13#10'implementation'#13#10#13#10'procedure X;'#13#10'begin'#13#10'  Mach;'#13#10 +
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
  Result := TFileChecker.CheckText(TArray<IRule>.Create(TUnusedUsesRule.Create), ASettings, AFileName, AText,
    Project(AIndex));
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
    if mFinding.RuleId = cUnusedUsesRuleId then
    begin
      Result := Result + mFinding.Message + ';';
    end;
  end;
end;

{ TUnusedUsesTests }

procedure TUnusedUsesTests.ReportsUnusedEntryWithSafeFix;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mText := UnitText('Hilfe, Andere');
  mFindings := Check(mText);
  Assert.AreEqual('Aus Hilfe wird nichts verwendet;', Names(mFindings));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.IsTrue(mFindings[0].Fixes[0].Safe);
  Assert.AreEqual(UnitText('Andere'), TTextChanges.Apply(mText, mFindings[0].Fixes[0].Edits));
end;

procedure TUnusedUsesTests.UsedUnitIsQuiet;
begin
  Assert.AreEqual('', Names(Check(UnitText('Andere'))));
end;

procedure TUnusedUsesTests.InitializationKeepsUnit;
begin
  Assert.AreEqual('', Names(Check(UnitText('Start, Andere'))));
end;

procedure TUnusedUsesTests.UsesKeepKeepsUnit;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.Parse('{"usesKeep": ["Hilfe"]}', mIssues);
  Assert.AreEqual('', Names(Check(UnitText('Hilfe, Andere'), mSettings, Index, 'Bericht.pas')));
end;

procedure TUnusedUsesTests.KeepOptionKeepsUnit;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.Parse('{"rules": {"unused-uses": {"severity": "hint", "keep": ["Hilfe"]}}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('', Names(Check(UnitText('Hilfe, Andere'), mSettings, Index, 'Bericht.pas')));
  Assert.AreEqual('Hilfe;Andere;', string.Join(';', TUnusedUsesRule.Keep('{"keep": ["Andere"]}', ['Hilfe'])) + ';');
end;

procedure TUnusedUsesTests.SuppressionWithoutCheckIsNotUnused;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mText: string;
begin
  // Im Editor und ohne Index prüft die Regel nicht: Ihr lsp-ignore darf nicht als unused-suppression gelten,
  // dessen sichere Korrektur den Kommentar beim Speichern entfernte (#1135).
  mText := UnitText('// lsp-ignore: unused-uses'#13#10'  Hilfe, Andere');
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mContext := Default(TRuleContext);
    mContext.RelativePath := 'Bericht.pas';
    mContext.UnitName := 'Bericht';
    mContext.Text := mText;
    mContext.Tree := mTree;
    mContext.Index := Index;
    mContext.Live := True;
    Assert.AreEqual(0, Integer(Length(TRuleEngine.Run(TArray<IRule>.Create(TUnusedUsesRule.Create),
      TServerSettings.Default, mContext))));
    mContext.Live := False;
    mContext.Index := nil;
    Assert.AreEqual(0, Integer(Length(TRuleEngine.Run(TArray<IRule>.Create(TUnusedUsesRule.Create),
      TServerSettings.Default, mContext))));
    // Mit Index unterdrückt der Kommentar den Treffer und ist damit genutzt.
    mContext.Index := Index;
    Assert.AreEqual(0, Integer(Length(TRuleEngine.Run(TArray<IRule>.Create(TUnusedUsesRule.Create),
      TServerSettings.Default, mContext))));
    mContext.Index := nil;
  finally
    mTree.Free;
  end;
end;

procedure TUnusedUsesTests.InactiveBranchIsIgnored;
begin
  // Der Eintrag im inaktiven Zweig zählt nicht; der aktive bleibt geprüft.
  Assert.AreEqual('', Names(Check(UnitText('Andere{$IFDEF NIE_DEFINIERT}, Hilfe{$ENDIF}'))));
  Assert.AreEqual('Aus Hilfe wird nichts verwendet;',
    Names(Check(UnitText('Andere{$IFNDEF NIE_DEFINIERT}, Hilfe{$ENDIF}'))));
end;

procedure TUnusedUsesTests.ProgramIsQuiet;
const
  cProgram = 'program P;'#13#10#13#10'uses'#13#10'  Hilfe in ''Hilfe.pas'', Andere in ''Andere.pas'';'#13#10#13#10 +
    'begin'#13#10'end.'#13#10;
begin
  // Das uses eines Programms zählt die Units des Projekts auf.
  Assert.AreEqual('', Names(Check(cProgram, TServerSettings.Default, Index, 'P.dpr')));
end;

procedure TUnusedUsesTests.LiveIsQuiet;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mText: string;
begin
  mText := UnitText('Hilfe, Andere');
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mContext := Default(TRuleContext);
    mContext.RelativePath := 'Bericht.pas';
    mContext.UnitName := 'Bericht';
    mContext.Text := mText;
    mContext.Tree := mTree;
    mContext.Index := Index;
    mContext.Live := True;
    Assert.AreEqual('', Names(TRuleEngine.Run(TArray<IRule>.Create(TUnusedUsesRule.Create),
      TServerSettings.Default, mContext)));
    mContext.Live := False;
    Assert.AreEqual('Aus Hilfe wird nichts verwendet;', Names(TRuleEngine.Run(
      TArray<IRule>.Create(TUnusedUsesRule.Create), TServerSettings.Default, mContext)));
    mContext.Index := nil;
  finally
    mTree.Free;
  end;
end;

procedure TUnusedUsesTests.WithoutIndexIsQuiet;
begin
  Assert.AreEqual('', Names(Check(UnitText('Hilfe, Andere'), TServerSettings.Default, nil, 'Bericht.pas')));
end;

procedure TUnusedUsesTests.BulkFixRemovesAllUnusedEntries;
var
  mIndex: ISymbolIndex;
  mResult: TBulkFixFile;
  mSettings: TServerSettings;
begin
  mIndex := Index;
  mSettings := TServerSettings.Default;
  // Hilfe und Dritte stehen nebeneinander: Ihre Korrekturen überlappen am Komma, die zweite folgt im nächsten
  // Durchgang.
  mResult := TBulkFix.Run('Bericht.pas', UnitText('Hilfe, Dritte, Andere, Start'), TBulkFixOptions.Create(
    TArray<string>.Create(cUnusedUsesRuleId), mSettings.FixMinConfidence,
    TRuleBulkFix.SafeRulesOf(TRuleCatalog.Shared.Entries)),
    TRuleBulkFix.CheckWith(TArray<IRule>.Create(TUnusedUsesRule.Create), mSettings, 'Bericht.pas', Project(mIndex),
    TPascalSource.Default), TBulkFix.SyntaxErrorsWith(TPascalSource.Default));
  Assert.AreEqual(UnitText('Andere, Start'), mResult.NewText);
  Assert.AreEqual(2, mResult.FixCount);
  Assert.AreEqual('', Names(Check(mResult.NewText)));
end;

procedure TUnusedUsesTests.FormReferenceKeepsUnit;
const
  cFormUnit = 'unit Haupt;'#13#10'interface'#13#10'type'#13#10'  THauptForm = class'#13#10'  end;'#13#10'var'#13#10 +
    '  HauptForm: THauptForm;'#13#10'implementation'#13#10'end.'#13#10;
  cFormText = 'object BerichtForm: TBerichtForm'#13#10'  object Query: TFDQuery'#13#10 +
    '    Connection = HauptForm.Connection'#13#10'  end'#13#10'end'#13#10;
var
  mIndex: ISymbolIndex;
  mContext: TRuleContext;
begin
  // Die Formulardatei verweist auf HauptForm.Connection: Der Eintrag Haupt bleibt (dfm-reference-unit-missing).
  mIndex := Index;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cFormUnit, 'Haupt.pas', nil, nil, True));
  mContext := Default(TRuleContext);
  mContext.Text := UnitText('Andere, Haupt');
  mContext.Index := mIndex;
  mContext.FormText := cFormText;
  Assert.AreEqual('', Names(TRuleAssert.ContextFindings(TUnusedUsesRule.Create, mContext, '')));
  mContext.FormText := StringReplace(cFormText, 'HauptForm.', 'Query2.', []);
  Assert.AreEqual('Aus Haupt wird nichts verwendet;', Names(TRuleAssert.ContextFindings(TUnusedUsesRule.Create,
    mContext, '')));
end;

procedure TUnusedUsesTests.FormComponentClassKeepsUnit;
const
  cPicker = 'unit Picker;'#13#10'interface'#13#10'type'#13#10'  TJvDateTimePicker = class'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.'#13#10;
  cFormText = 'object BerichtForm: TBerichtForm'#13#10'  object dtpVon: TJvDateTimePicker'#13#10'  end'#13#10 +
    'end'#13#10;
var
  mIndex: ISymbolIndex;
  mContext: TRuleContext;
begin
  // Die Formulardatei legt einen TJvDateTimePicker an, das Feld dazu steht im interface-Teil: Picker bleibt dort,
  // auch wenn die Unit die Klasse nicht nennt.
  mIndex := Index;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cPicker, 'Picker.pas', nil, nil, True));
  mContext := Default(TRuleContext);
  mContext.Text := UnitText('Andere, Picker');
  mContext.Index := mIndex;
  mContext.FormText := cFormText;
  Assert.AreEqual('', Names(TRuleAssert.ContextFindings(TUnusedUsesRule.Create, mContext, '')));
  mContext.FormText := StringReplace(cFormText, 'TJvDateTimePicker', 'TDateTimePicker', []);
  Assert.AreEqual('Aus Picker wird nichts verwendet;', Names(TRuleAssert.ContextFindings(TUnusedUsesRule.Create,
    mContext, '')));
end;

procedure TUnusedUsesTests.MemberNameDoesNotKeepUnit;
const
  cListe = 'unit Liste;'#13#10'interface'#13#10'type'#13#10'  TListe = class'#13#10'    function Count: Integer;'#13#10 +
    '  end;'#13#10'implementation'#13#10'function TListe.Count: Integer;'#13#10'begin'#13#10'  Result := 0;'#13#10 +
    'end;'#13#10'end.'#13#10;
  cBericht = 'unit Bericht;'#13#10'interface'#13#10'uses'#13#10'  Liste, Andere;'#13#10'implementation'#13#10 +
    'procedure X;'#13#10'var'#13#10'  Count: Integer;'#13#10'begin'#13#10'  Count := 1;'#13#10'  Mach;'#13#10 +
    'end;'#13#10'end.'#13#10;
var
  mIndex: ISymbolIndex;
begin
  // Count ist eine lokale Variable, TListe.Count ist nicht gemeint: Liste wird gemeldet (#1925).
  mIndex := Index;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cListe, 'Liste.pas', nil, nil, True));
  Assert.AreEqual('Aus Liste wird nichts verwendet;', Names(Check(cBericht, TServerSettings.Default, mIndex,
    'Bericht.pas')));
end;

/// <summary>Index mit nachgebauten RTL-Units: System.Generics.Collections (Klasse TArray, TList&lt;T&gt;), System.JSON
/// (inline-Rümpfe über Felder vom Typ TList&lt;T&gt; wie in Delphi 13), System.Types und System.Classes (Point inline).
/// </summary>
function RtlIndex: ISymbolIndex;
var
  mCollections, mJson, mTypes, mClasses: string;
begin
  mCollections := TTestSource.Lines(['unit System.Generics.Collections;', 'interface', 'type',
    '  TArray = class', '  public', '    class function Leer: Integer;', '  end;',
    '  TList<T> = class', '  private', '    FCount: Integer;', '    function GetItem(AIndex: Integer): T;',
    '  public', '    property Count: Integer read FCount;', '    property Items[AIndex: Integer]: T read GetItem; default;',
    '  end;', 'implementation', 'class function TArray.Leer: Integer;', 'begin', '  Result := 0;', 'end;',
    'function TList<T>.GetItem(AIndex: Integer): T;', 'begin', '  Result := Default(T);', 'end;', 'end.']);
  mJson := TTestSource.Lines(['unit System.JSON;', 'interface', 'uses', '  System.Generics.Collections;', 'type',
    '  TJSONValue = class', '  end;',
    '  TJSONArray = class(TJSONValue)', '  public type', '    TEnumerator = class', '    private',
    '      FIndex: Integer;', '      FArray: TJSONArray;', '    public',
    '      function GetCurrent: TJSONValue; inline;', '      function MoveNext: Boolean; inline;',
    '      property Current: TJSONValue read GetCurrent;', '    end;', '  private',
    '    FElements: TList<TJSONValue>;', '    function GetCount: Integer; inline;', '  public',
    '    function GetEnumerator: TEnumerator; inline;', '    property Count: Integer read GetCount;', '  end;',
    '  TJSONObject = class(TJSONValue)', '  private', '    FMembers: TList<TJSONValue>;',
    '    function GetCount: Integer; inline;', '  public', '    property Count: Integer read GetCount;', '  end;',
    'implementation',
    'function TJSONArray.TEnumerator.GetCurrent: TJSONValue;', 'begin', '  Result := FArray.FElements[FIndex];',
    'end;',
    'function TJSONArray.TEnumerator.MoveNext: Boolean;', 'begin',
    '  Result := FIndex < FArray.FElements.Count - 1;', '  if Result then', '    Inc(FIndex);', 'end;',
    'function TJSONArray.GetCount: Integer;', 'begin', '  Result := FElements.Count;', 'end;',
    'function TJSONArray.GetEnumerator: TEnumerator;', 'begin', '  Result := TEnumerator.Create;', 'end;',
    'function TJSONObject.GetCount: Integer;', 'begin', '  Result := FMembers.Count;', 'end;', 'end.']);
  mTypes := TTestSource.Lines(['unit System.Types;', 'interface', 'type', '  TPoint = record', '    X, Y: Integer;', '  end;',
    'implementation', 'end.']);
  mClasses := TTestSource.Lines(['unit System.Classes;', 'interface', 'uses', '  System.Types;',
    'function Point(AX, AY: Integer): TPoint; inline;', 'implementation', 'function Point(AX, AY: Integer): TPoint;',
    'begin', '  Result.X := AX;', '  Result.Y := AY;', 'end;', 'end.']);
  Result := Index;
  Result.AddUnit(TIndexExtractor.ExtractText(mCollections, 'System.Generics.Collections.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(mJson, 'System.JSON.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(mTypes, 'System.Types.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText(mClasses, 'System.Classes.pas', nil, nil, True));
end;

/// <summary>Unit Bericht mit AUses im implementation-Teil, lokalen Variablen AVar und Rumpf ABody.</summary>
function RtlUnit(const AUses: string; const AVar, ABody: array of string): string;
begin
  Result := TTestSource.Lines(['unit Bericht;', 'interface', 'procedure X;', 'implementation', 'uses', '  ' + AUses + ';',
    'procedure X;', 'var']) + TTestSource.Lines(AVar) + TTestSource.Lines(['begin']) + TTestSource.Lines(ABody) +
    TTestSource.Lines(['end;', 'end.']);
end;

procedure TUnusedUsesTests.JsonEnumerationLeavesGenericsCollectionsUnused;
begin
  // Lsp.Adapters.ExpressionCompletion: for-in über eine Variable vom Typ TJSONArray.
  Assert.AreEqual('Aus System.Generics.Collections wird nichts verwendet;', Names(Check(RtlUnit('System.Generics.Collections, System.JSON',
    ['  mListe: TJSONArray;', '  mWert: TJSONValue;'],
    ['  mListe := nil;', '  for mWert in mListe do', '  begin', '  end;']),
    TServerSettings.Default, RtlIndex, 'Bericht.pas')));
  // UnitRelations.InterfaceCost: for-in über eine Typumwandlung.
  Assert.AreEqual('Aus System.Generics.Collections wird nichts verwendet;', Names(Check(RtlUnit('System.Generics.Collections, System.JSON',
    ['  mRoh: TJSONValue;', '  mWert: TJSONValue;'],
    ['  mRoh := nil;', '  for mWert in TJSONArray(mRoh) do', '  begin', '  end;']),
    TServerSettings.Default, RtlIndex, 'Bericht.pas')));
end;

procedure TUnusedUsesTests.JsonCountLeavesGenericsCollectionsUnused;
begin
  // Atlas.IDE.Base.Settings.Hosting.RuleChecksHint: TJSONObject(mValue).Count.
  Assert.AreEqual('Aus System.Generics.Collections wird nichts verwendet;', Names(Check(RtlUnit('System.Generics.Collections, System.JSON',
    ['  mWert: TJSONValue;', '  mAnzahl: Integer;'],
    ['  mWert := nil;', '  mAnzahl := TJSONObject(mWert).Count;', '  if mAnzahl > 0 then', '    Exit;']),
    TServerSettings.Default, RtlIndex, 'Bericht.pas')));
end;

procedure TUnusedUsesTests.PointKeepsSystemTypes;
begin
  // Debug.Hosting.NextStatementColumn: Point(...) aus System.Classes, das Ergebnis TPoint aus System.Types.
  Assert.AreEqual('', Names(Check(RtlUnit('System.Types, System.Classes',
    ['  mX: Integer;'],
    ['  mX := Point(1, 2).X;', '  if mX > 0 then', '    Exit;']),
    TServerSettings.Default, RtlIndex, 'Bericht.pas')));
end;

procedure TUnusedUsesTests.GenericsCollectionsWithoutUseStillUnused;
begin
  // TArray<string> meint System.TArray<T>; TJSONValue ohne Count und ohne for-in braucht die Unit nicht.
  Assert.AreEqual('Aus System.Generics.Collections wird nichts verwendet;', Names(Check(RtlUnit(
    'System.Generics.Collections, System.JSON',
    ['  mNamen: TArray<string>;', '  mWert: TJSONValue;'],
    ['  mNamen := nil;', '  mWert := nil;', '  if (mNamen = nil) and (mWert = nil) then', '    Exit;']),
    TServerSettings.Default, RtlIndex, 'Bericht.pas')));
end;

procedure TUnusedUsesTests.FindingIdsMatchRuleIds;
begin
  Assert.AreEqual(cUnusedUsesRuleId, cUnusedUsesFindingId);
  Assert.AreEqual(cUsesOnlyInImplementationRuleId, cUsesOnlyInImplementationFindingId);
end;

procedure TUnusedUsesTests.RecordResultOfInlineRoutineKeepsUnit;
const
  cSpan = 'unit System.TimeSpan;'#10'interface'#10'type'#10'  TTimeSpan = record'#10'  private'#10 +
    '    FTicks: Int64;'#10 +
    '  public'#10'    property Ticks: Int64 read FTicks;'#10'  end;'#10'implementation'#10'end.';
  cZone = 'unit System.DateUtils;'#10'interface'#10'uses'#10'  System.TimeSpan;'#10'type'#10'  TZone = class'#10 +
    '  private'#10'    class function GetOffset: TTimeSpan; static;%s'#10'  public'#10 +
    '    class property UtcOffset: TTimeSpan read GetOffset;'#10'  end;'#10'function Basis: TTimeSpan;'#10 +
    'implementation'#10'function Basis: TTimeSpan;'#10'begin'#10'end;'#10 +
    'class function TZone.GetOffset: TTimeSpan;'#10 +
    'begin'#10'  Result := Basis;'#10'end;'#10'end.';

  /// <summary>Befunde einer Unit, die nur UtcOffset.Ticks liest; AInline: Direktive des Getters.</summary>
  function Unused(const AInline: string): string;
  var
    mIndex: ISymbolIndex;
  begin
    mIndex := RtlIndex;
    mIndex.AddUnit(TIndexExtractor.ExtractText(cSpan, 'System.TimeSpan.pas', nil, nil, True));
    mIndex.AddUnit(TIndexExtractor.ExtractText(Format(cZone, [AInline]), 'System.DateUtils.pas', nil, nil, True));
    Result := Names(Check(RtlUnit('System.DateUtils, System.TimeSpan', ['  mZahl: Int64;'],
      ['  mZahl := TZone.UtcOffset.Ticks;', '  if mZahl > 0 then', '    Exit;']), TServerSettings.Default, mIndex,
      'Bericht.pas'));
  end;

begin
  Assert.AreEqual('', Unused(' inline;'));
  Assert.AreEqual('Aus System.TimeSpan wird nichts verwendet;', Unused(''), 'ohne inline');
end;

initialization
  TDUnitX.RegisterTestFixture(TUnusedUsesTests);

end.

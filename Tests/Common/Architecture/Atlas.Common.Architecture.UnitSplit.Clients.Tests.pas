unit Atlas.Common.Architecture.UnitSplit.Clients.Tests;

// Tests der uses-Ergänzung von „Unit aufteilen“ (#2154, Stufe 2) in Units, die die Ausgangsunit einbinden.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Architecture.UnitSplit.Writer;

type
  [TestFixture]
  TUnitSplitClientsTests = class
  private
    FFiles: TArray<TUnitSplitFile>;
    function Apply(const AText: string; out AResult: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AddsNewUnitBehindOriginal;
    [Test]
    procedure AddsSeveralUnitsInOneEdit;
    [Test]
    procedure LeavesUnitsThatUseNoMovedName;
    [Test]
    procedure LeavesUnitsWithoutOriginal;
    [Test]
    procedure SkipsUnitAlreadyIncluded;
    [Test]
    procedure IgnoresQualifiedNames;
    [Test]
    procedure RewritesQualifierOfMovedName;
    [Test]
    procedure KeepsQualifierOfKeptName;
    [Test]
    procedure RewritesDottedQualifierAndAddsTheUnit;
    [Test]
    procedure RewritesOnlyTheQualifierNotTheName;
    [Test]
    procedure TestUnitGetsEveryNewUnitWithoutUsingTheirNames;
    [Test]
    procedure TestUnitSkipsUnitsItAlreadyIncludes;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Architecture.UnitSplit.Clients;

const
  cBreak = #13#10;

function SplitFile(const AUnitName: string; AKeeps: Boolean; const ADeclared: TArray<string>): TUnitSplitFile;
begin
  Result := Default(TUnitSplitFile);
  Result.UnitName := AUnitName;
  Result.Keeps := AKeeps;
  Result.Declared := ADeclared;
end;

function ClientText(const AUses, ABody: string): string;
begin
  Result := 'unit Client;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'implementation' + cBreak + cBreak +
    'uses' + cBreak + AUses + ';' + cBreak + cBreak + 'procedure Run;' + cBreak + 'begin' + cBreak + ABody + cBreak +
    'end;' + cBreak + cBreak + 'end.' + cBreak;
end;

{ TUnitSplitClientsTests }

procedure TUnitSplitClientsTests.Setup;
begin
  FFiles := [SplitFile('Probe', True, ['TAlpha']), SplitFile('Probe.Beta', False, ['TBeta', 'MakeBeta']),
    SplitFile('Probe.Gamma', False, ['TGamma'])];
end;

procedure TUnitSplitClientsTests.TearDown;
begin
  FFiles := nil;
end;

function TUnitSplitClientsTests.Apply(const AText: string; out AResult: string): Boolean;
var
  mEdits: TArray<TTextEdit>;
begin
  Result := TUnitSplitClients.Edits(TPascalLexer.Tokenize(AText), 'Probe', FFiles, cBreak, mEdits);
  AResult := TTextChanges.Apply(AText, mEdits);
end;

procedure TUnitSplitClientsTests.AddsNewUnitBehindOriginal;
var
  mText: string;
begin
  Assert.IsTrue(Apply(ClientText('  Other,' + cBreak + '  Probe', '  MakeBeta;'), mText));
  Assert.IsTrue(Pos('uses' + cBreak + '  Other,' + cBreak + '  Probe,' + cBreak + '  Probe.Beta;', mText) > 0, mText);
end;

procedure TUnitSplitClientsTests.AddsSeveralUnitsInOneEdit;
var
  mText: string;
begin
  Assert.IsTrue(Apply(ClientText('  Probe', '  TBeta.Create(TGamma.Create);'), mText));
  Assert.IsTrue(Pos('uses' + cBreak + '  Probe, Probe.Beta, Probe.Gamma;', mText) > 0, mText);
end;

procedure TUnitSplitClientsTests.LeavesUnitsThatUseNoMovedName;
var
  mText: string;
begin
  Assert.IsFalse(Apply(ClientText('  Probe', '  TAlpha.Create;'), mText));
end;

procedure TUnitSplitClientsTests.LeavesUnitsWithoutOriginal;
var
  mText: string;
begin
  Assert.IsFalse(Apply(ClientText('  Other', '  MakeBeta;'), mText));
end;

procedure TUnitSplitClientsTests.SkipsUnitAlreadyIncluded;
var
  mText: string;
begin
  Assert.IsTrue(Apply(ClientText('  Probe,' + cBreak + '  Probe.Beta', '  MakeBeta;' + cBreak + '  TGamma.Create;'),
    mText));
  Assert.IsTrue(Pos('  Probe.Beta,' + cBreak + '  Probe.Gamma;', mText) > 0, mText);
end;

procedure TUnitSplitClientsTests.IgnoresQualifiedNames;
var
  mText: string;
begin
  Assert.IsFalse(Apply(ClientText('  Probe', '  Other.MakeBeta;'), mText));
end;

procedure TUnitSplitClientsTests.RewritesQualifierOfMovedName;
var
  mText: string;
begin
  Assert.IsTrue(Apply(ClientText('  Probe', '  Probe.MakeBeta;' + cBreak + '  Probe.TGamma.Create;'), mText));
  Assert.IsTrue(Pos('  Probe.Beta.MakeBeta;', mText) > 0, mText);
  Assert.IsTrue(Pos('  Probe.Gamma.TGamma.Create;', mText) > 0, mText);
  Assert.IsTrue(Pos('uses' + cBreak + '  Probe, Probe.Beta, Probe.Gamma;', mText) > 0, mText);
end;

procedure TUnitSplitClientsTests.KeepsQualifierOfKeptName;
var
  mText: string;
begin
  Assert.IsFalse(Apply(ClientText('  Probe', '  Probe.TAlpha.Create;'), mText));
end;

procedure TUnitSplitClientsTests.RewritesDottedQualifierAndAddsTheUnit;
var
  mText: string;
  mEdits: TArray<TTextEdit>;
  mFiles: TArray<TUnitSplitFile>;
begin
  mFiles := [SplitFile('Atlas.Probe', True, ['TAlpha']), SplitFile('Atlas.Probe.Beta', False, ['MakeBeta'])];
  mText := ClientText('  Atlas.Probe', '  Atlas.Probe.MakeBeta;');
  Assert.IsTrue(TUnitSplitClients.Edits(TPascalLexer.Tokenize(mText), 'Atlas.Probe', mFiles, cBreak, mEdits));
  mText := TTextChanges.Apply(mText, mEdits);
  Assert.IsTrue(Pos('  Atlas.Probe.Beta.MakeBeta;', mText) > 0, mText);
  Assert.IsTrue(Pos('  Atlas.Probe, Atlas.Probe.Beta;', mText) > 0, mText);
end;

procedure TUnitSplitClientsTests.RewritesOnlyTheQualifierNotTheName;
var
  mText: string;
begin
  // Other.Probe.MakeBeta nennt eine fremde Unit; Probe-Variable.MakeBeta hat ein anderes Muster.
  Assert.IsFalse(Apply(ClientText('  Probe', '  Other.Probe.MakeBeta;'), mText));
end;

procedure TUnitSplitClientsTests.TestUnitGetsEveryNewUnitWithoutUsingTheirNames;
var
  mText: string;
  mEdits: TArray<TTextEdit>;
begin
  mText := ClientText('  Probe', '  TAlpha.Create;');
  Assert.IsTrue(TUnitSplitClients.EditsAll(TPascalLexer.Tokenize(mText), 'Probe', FFiles, cBreak, mEdits));
  Assert.IsTrue(Pos('uses' + cBreak + '  Probe, Probe.Beta, Probe.Gamma;', TTextChanges.Apply(mText, mEdits)) > 0,
    TTextChanges.Apply(mText, mEdits));
end;

procedure TUnitSplitClientsTests.TestUnitSkipsUnitsItAlreadyIncludes;
var
  mText: string;
  mEdits: TArray<TTextEdit>;
begin
  mText := ClientText('  Probe, Probe.Beta, Probe.Gamma', '  TAlpha.Create;');
  Assert.IsFalse(TUnitSplitClients.EditsAll(TPascalLexer.Tokenize(mText), 'Probe', FFiles, cBreak, mEdits));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSplitClientsTests);

end.

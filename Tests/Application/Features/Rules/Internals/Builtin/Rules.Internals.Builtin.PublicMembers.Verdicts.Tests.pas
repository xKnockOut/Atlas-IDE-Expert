unit Rules.Internals.Builtin.PublicMembers.Verdicts.Tests;

// Antworten von unused-public-member außerhalb der geprüften Datei
// (TPublicMemberVerdicts) und ihr Fingerabdruck: gleiche Teile geben denselben
// Abdruck, ein anderer Stand einer Datei oder des interface-Teils einen
// anderen, verschobene Positionen nicht; Dateien ohne Hash und Zeitstempel
// lassen nichts merken; Überladungen haben eigene Schlüssel.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPublicMemberVerdictsTests = class
  public
    [Test]
    procedure SamePartsSameFingerprint;
    [Test]
    procedure OtherFileStateOtherFingerprint;
    [Test]
    procedure FileWithoutStateSpoils;
    [Test]
    procedure InterfaceChangeCountsPositionsDoNot;
    [Test]
    procedure OverloadsHaveOwnKeys;
    [Test]
    procedure VerdictsKeepAnswers;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Rules.Internals.Builtin.PublicMembers.Verdicts;

const
  cOwnFile = 'C:\P\Eigen.pas';
  cOtherFile = 'C:\P\Andere.pas';

/// <summary>Unit Eigen mit ADeclarations im interface-Teil und ABody im implementation-Teil.</summary>
function OwnText(const ADeclarations, ABody: string): string;
begin
  Result := 'unit Eigen;'#10'interface'#10'type'#10'  TEigen = class'#10'  public'#10 + ADeclarations +
    '  end;'#10'implementation'#10 + ABody + 'end.';
end;

function UnitOf(const AText, AFileName, AHash: string; AStamp: Int64): TUnitIndex;
begin
  Result := TIndexExtractor.ExtractText(AText, AFileName, nil);
  Result.Hash := AHash;
  Result.Stamp := AStamp;
end;

function IndexOf(const AOtherHash: string; AOtherStamp: Int64): ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(UnitOf(OwnText('    procedure Lauf;'#10, ''), cOwnFile, 'e1', 0));
  Result.AddUnit(UnitOf('unit Andere;'#10'interface'#10'implementation'#10'end.', cOtherFile, AOtherHash,
    AOtherStamp));
end;

function PrintOf(const AIndex: ISymbolIndex): string;
var
  mPrint: TPublicMemberFingerprint;
begin
  mPrint := TPublicMemberFingerprint.Start;
  mPrint.Add('optionen');
  mPrint.AddFile(AIndex, cOtherFile);
  Result := mPrint.Value;
end;

function InterfacePrint(const AText: string): string;
var
  mPrint: TPublicMemberFingerprint;
begin
  mPrint := TPublicMemberFingerprint.Start;
  mPrint.AddInterface(TIndexExtractor.ExtractText(AText, cOwnFile, nil));
  Result := mPrint.Value;
end;

{ TPublicMemberVerdictsTests }

procedure TPublicMemberVerdictsTests.SamePartsSameFingerprint;
var
  mFirst, mSecond: TPublicMemberFingerprint;
begin
  Assert.AreEqual(PrintOf(IndexOf('h1', 0)), PrintOf(IndexOf('h1', 0)));
  Assert.AreNotEqual('', PrintOf(IndexOf('h1', 0)));
  // Grenzen zwischen Teilen zählen.
  mFirst := TPublicMemberFingerprint.Start;
  mFirst.Add('ab');
  mFirst.Add('c');
  mSecond := TPublicMemberFingerprint.Start;
  mSecond.Add('a');
  mSecond.Add('bc');
  Assert.AreNotEqual(mFirst.Value, mSecond.Value);
end;

procedure TPublicMemberVerdictsTests.OtherFileStateOtherFingerprint;
begin
  Assert.AreNotEqual(PrintOf(IndexOf('h1', 0)), PrintOf(IndexOf('h2', 0)));
  // Ohne Hash zählt der Zeitstempel.
  Assert.AreNotEqual(PrintOf(IndexOf('', 10)), PrintOf(IndexOf('', 11)));
  Assert.AreNotEqual('', PrintOf(IndexOf('', 10)));
end;

procedure TPublicMemberVerdictsTests.FileWithoutStateSpoils;
var
  mPrint: TPublicMemberFingerprint;
begin
  Assert.AreEqual('', PrintOf(IndexOf('', 0)));
  // Eine Datei ohne Eintrag im Index steht als '?' im Abdruck und verdirbt ihn nicht.
  mPrint := TPublicMemberFingerprint.Start;
  mPrint.AddFile(IndexOf('h1', 0), 'C:\P\Fehlt.pas');
  Assert.AreNotEqual('', mPrint.Value);
  mPrint.Spoil;
  Assert.AreEqual('', mPrint.Value);
end;

procedure TPublicMemberVerdictsTests.InterfaceChangeCountsPositionsDoNot;
var
  mBase: string;
begin
  mBase := InterfacePrint(OwnText('    procedure Lauf;'#10, ''));
  // Getippt im implementation-Teil: Die anderen Dateien sehen dasselbe.
  Assert.AreEqual(mBase, InterfacePrint(OwnText('    procedure Lauf;'#10,
    'procedure TEigen.Lauf;'#10'begin'#10'  Writeln(1);'#10'end;'#10)));
  // Verschoben (Leerzeilen davor), sonst gleich.
  Assert.AreEqual(mBase, InterfacePrint(#10#10 + OwnText('    procedure Lauf;'#10, '')));
  // Neues Mitglied, andere Parameter, andere Sichtbarkeit: anders.
  Assert.AreNotEqual(mBase, InterfacePrint(OwnText('    procedure Lauf;'#10'    procedure Halt;'#10, '')));
  Assert.AreNotEqual(mBase, InterfacePrint(OwnText('    procedure Lauf(A: Integer);'#10, '')));
  Assert.AreNotEqual(mBase, InterfacePrint(StringReplace(OwnText('    procedure Lauf;'#10, ''), 'public',
    'protected', [])));
end;

procedure TPublicMemberVerdictsTests.OverloadsHaveOwnKeys;
var
  mUnit: TUnitIndex;
  mKeys: TArray<string>;
  mSymbol: TIndexSymbol;
begin
  mUnit := TIndexExtractor.ExtractText(OwnText('    procedure Lauf; overload;'#10 +
    '    procedure Lauf(A: Integer); overload;'#10, ''), cOwnFile, nil);
  mKeys := nil;
  for mSymbol in mUnit.Symbols do
  begin
    if SameText(mSymbol.Name, 'Lauf') and mSymbol.InInterface then
    begin
      mKeys := mKeys + [TPublicMemberVerdicts.KeyOf(mSymbol)];
    end;
  end;
  Assert.AreEqual(2, Integer(Length(mKeys)));
  Assert.AreNotEqual(mKeys[0], mKeys[1]);
end;

procedure TPublicMemberVerdictsTests.VerdictsKeepAnswers;
var
  mVerdicts: TPublicMemberVerdicts;
  mSymbol: TIndexSymbol;
  mVerdict: TPublicMemberVerdict;
  mRegistered: Boolean;
begin
  mSymbol := Default(TIndexSymbol);
  mSymbol.Name := 'Lauf';
  mSymbol.Container := 'TEigen';
  mSymbol.Kind := TIndexSymbolKind.Method;
  mVerdicts := TPublicMemberVerdicts.Create;
  try
    Assert.IsFalse(mVerdicts.TryUsage(mSymbol, mVerdict));
    mVerdicts.AddUsage(mSymbol, TPublicMemberVerdict.Create(TPublicMemberUsage.OnlyTests, 'Tests'));
    Assert.IsTrue(mVerdicts.TryUsage(mSymbol, mVerdict));
    Assert.AreEqual<TPublicMemberUsage>(TPublicMemberUsage.OnlyTests, mVerdict.Usage);
    Assert.AreEqual('Tests', mVerdict.TestProject);
    Assert.IsFalse(mVerdicts.TryRegistered('TEigen', mRegistered));
    mVerdicts.AddRegistered('TEigen', True);
    Assert.IsTrue(mVerdicts.TryRegistered('teigen', mRegistered));
    Assert.IsTrue(mRegistered);
    Assert.AreEqual(0, mVerdicts.FormsState);
  finally
    mVerdicts.Free;
  end;
  mVerdict := Default(TPublicMemberVerdict);
  mSymbol := Default(TIndexSymbol);
end;

initialization
  TDUnitX.RegisterTestFixture(TPublicMemberVerdictsTests);

end.

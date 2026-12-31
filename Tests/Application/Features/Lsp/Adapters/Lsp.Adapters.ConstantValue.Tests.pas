unit Lsp.Adapters.ConstantValue.Tests;

// Tests des Befehls atlas.server.constantValue (#2642): Textwert einer Konstanten aus dem Index nach ihrem Pfad
// (Unit.Typ.Name, Unit.Name, Typ.Name, Name), Fehler bei unbekannter, mehrdeutiger oder nicht textlicher Konstanten.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TLspConstantValueTests = class
  private
    FIndex: ISymbolIndex;
    /// <summary>Antwort auf den Pfad APath als JSON-Objekt-Text.</summary>
    function Run(const APath: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsConstantOfUnit;
    [Test]
    procedure ReadsConstantOfType;
    [Test]
    procedure NameAloneIsEnoughWhenUnique;
    [Test]
    procedure JoinsTextParts;
    [Test]
    procedure UnknownConstantIsReported;
    [Test]
    procedure AmbiguousNameIsReported;
    [Test]
    procedure QualifiedNameResolvesAmbiguity;
    [Test]
    procedure NumberIsNoText;
    [Test]
    procedure EmptyPathAndMissingIndex;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Lsp.Adapters.ConstantValue;

const
  cVersionUnit =
    'unit App.Version;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TAppVersion = class'#10 +
    '  public const'#10 +
    '    cText = ''1.2.3'';'#10 +
    '  end;'#10 +
    'const'#10 +
    '  cProduct = ''2.0.1'';'#10 +
    '  cJoined = ''3.'' + ''4'' + ''.5'';'#10 +
    '  cMax = 100;'#10 +
    'implementation'#10 +
    'end.';

  cOtherUnit =
    'unit Other;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cProduct = ''9.9'';'#10 +
    '  cOnly = ''5.5'';'#10 +
    'implementation'#10 +
    'end.';

{ TLspConstantValueTests }

procedure TLspConstantValueTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cVersionUnit, 'C:\P\App.Version.pas', nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cOtherUnit, 'C:\P\Other.pas', nil));
end;

procedure TLspConstantValueTests.TearDown;
begin
  FIndex := nil;
end;

function TLspConstantValueTests.Run(const APath: string): string;
var
  mCommand: TLspConstantValue;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mCommand := TLspConstantValue.Create(FIndex);
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(APath);
    mAnswer := mCommand.Execute(mArguments);
    try
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

procedure TLspConstantValueTests.ReadsConstantOfUnit;
var
  mAnswer: string;
begin
  mAnswer := Run('App.Version.cProduct');
  Assert.IsTrue(mAnswer.Contains('"found":true'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"value":"2.0.1"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"constant":"App.Version.cProduct"'), mAnswer);
end;

procedure TLspConstantValueTests.ReadsConstantOfType;
var
  mAnswer: string;
begin
  mAnswer := Run('App.Version.TAppVersion.cText');
  Assert.IsTrue(mAnswer.Contains('"value":"1.2.3"'), mAnswer);
  mAnswer := Run('TAppVersion.cText');
  Assert.IsTrue(mAnswer.Contains('"value":"1.2.3"'), mAnswer);
end;

procedure TLspConstantValueTests.NameAloneIsEnoughWhenUnique;
var
  mAnswer: string;
begin
  mAnswer := Run('cOnly');
  Assert.IsTrue(mAnswer.Contains('"value":"5.5"'), mAnswer);
  // Groß-/Kleinschreibung zählt nicht.
  mAnswer := Run('other.CONLY');
  Assert.IsTrue(mAnswer.Contains('"value":"5.5"'), mAnswer);
end;

procedure TLspConstantValueTests.JoinsTextParts;
var
  mAnswer: string;
begin
  mAnswer := Run('App.Version.cJoined');
  Assert.IsTrue(mAnswer.Contains('"value":"3.4.5"'), mAnswer);
end;

procedure TLspConstantValueTests.UnknownConstantIsReported;
var
  mAnswer: string;
begin
  mAnswer := Run('App.Version.cMissing');
  Assert.IsTrue(mAnswer.Contains('"found":false'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"error":"'), mAnswer);
  Assert.IsFalse(mAnswer.Contains('"value"'), mAnswer);
end;

procedure TLspConstantValueTests.AmbiguousNameIsReported;
var
  mAnswer: string;
begin
  mAnswer := Run('cProduct');
  Assert.IsTrue(mAnswer.Contains('"found":false'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"error":"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('App.Version.cProduct'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('Other.cProduct'), mAnswer);
end;

procedure TLspConstantValueTests.QualifiedNameResolvesAmbiguity;
var
  mAnswer: string;
begin
  mAnswer := Run('Other.cProduct');
  Assert.IsTrue(mAnswer.Contains('"value":"9.9"'), mAnswer);
  // Der Pfad endet an einer Namensgrenze: "ersion.cProduct" ist keine Unit.
  mAnswer := Run('ersion.cProduct');
  Assert.IsTrue(mAnswer.Contains('"found":false'), mAnswer);
end;

procedure TLspConstantValueTests.NumberIsNoText;
var
  mAnswer: string;
begin
  mAnswer := Run('App.Version.cMax');
  Assert.IsTrue(mAnswer.Contains('"found":false'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('cMax'), mAnswer);
end;

procedure TLspConstantValueTests.EmptyPathAndMissingIndex;
var
  mCommand: TLspConstantValue;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  Assert.IsTrue(Run('  ').Contains('"found":false'));
  FIndex := nil;
  Assert.IsTrue(Run('cOnly').Contains('"found":false'));
  mCommand := TLspConstantValue.Create(nil);
  mArguments := TJSONArray.Create;
  try
    // Ohne Argument.
    mAnswer := mCommand.Execute(mArguments);
    try
      Assert.IsTrue(mAnswer.ToJSON([]).Contains('"found":false'));
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspConstantValueTests);

end.

unit Atlas.Common.Pascal.Preprocessor.FileDeclarations.Tests;

// Tests der Sammlung von Konstanten und Aufzählungen der Datei für $IF (#3133) ohne den Präprozessor: Der
// Auswerter liest nur Zahlen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFileDeclarationsTests = class
  public
    [Test]
    procedure CollectsUnitConstants;
    [Test]
    procedure SkipsTypedAndLocalConstants;
    [Test]
    procedure SkipsMembersOfTypes;
    [Test]
    procedure EnumSizeFollowsRangeAndSwitch;
    [Test]
    procedure UnknownValueStaysUnknown;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Preprocessor.FileDeclarations;

function NumberValue(const AExpression: string; out AValue: Double): Boolean;
var
  mSettings: TFormatSettings;
begin
  mSettings := TFormatSettings.Invariant;
  Result := TryStrToFloat(AExpression.Replace(' ', ''), AValue, mSettings);
end;

/// <summary>Sammlung über alle Token von AText; der Aufrufer gibt sie frei.</summary>
function Collect(const AText: string): TFileDeclarations;
var
  mToken: TPascalToken;
begin
  Result := TFileDeclarations.Create(NumberValue);
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    Result.Feed(mToken);
  end;
end;

function ConstantOf(const AText, AName: string): string;
var
  mDeclarations: TFileDeclarations;
  mValue: Double;
begin
  mDeclarations := Collect(AText);
  try
    Result := '?';
    if mDeclarations.TryConstant(AName, mValue) then
    begin
      Result := FloatToStr(mValue, TFormatSettings.Invariant);
    end;
  finally
    mDeclarations.Free;
  end;
end;

function SizeOfEnum(const AText, AName: string): string;
var
  mDeclarations: TFileDeclarations;
  mValue: Double;
begin
  mDeclarations := Collect(AText);
  try
    Result := '?';
    if mDeclarations.TrySize(AName, mValue) then
    begin
      Result := FloatToStr(mValue, TFormatSettings.Invariant);
    end;
  finally
    mDeclarations.Free;
  end;
end;

procedure TFileDeclarationsTests.CollectsUnitConstants;
const
  cSource = 'unit U; interface const cA = 32; { Kommentar } cB = 7; implementation const cC = 1; end.';
begin
  Assert.AreEqual('32', ConstantOf(cSource, 'cA'));
  Assert.AreEqual('7', ConstantOf(cSource, 'CB'));
  Assert.AreEqual('1', ConstantOf(cSource, 'cC'));
  Assert.AreEqual('?', ConstantOf(cSource, 'cD'));
end;

procedure TFileDeclarationsTests.SkipsTypedAndLocalConstants;
const
  cSource = 'unit U; interface procedure Q(const A: Integer); const cT: Integer = 1; cU = 2; ' +
    'implementation procedure Q(const A: Integer); const cL = 3; ' +
    'procedure Inner; const cI = 4; begin end; begin try case A of 1: ; end; finally end; end; const cAfter = 5;';
begin
  Assert.AreEqual('?', ConstantOf(cSource, 'cT'));
  Assert.AreEqual('2', ConstantOf(cSource, 'cU'));
  Assert.AreEqual('?', ConstantOf(cSource, 'cL'));
  Assert.AreEqual('?', ConstantOf(cSource, 'cI'));
  Assert.AreEqual('5', ConstantOf(cSource, 'cAfter'));
end;

procedure TFileDeclarationsTests.SkipsMembersOfTypes;
const
  cSource = 'type TFoo = class(TObject) const cK = 1; procedure X; end; TFwd = class; TRef = class of TFoo; ' +
    'TRec = record case Integer of 0: (a: Integer); end; IBar = interface [''{0}''] procedure Y; end; ' +
    'TProc = procedure(A: Integer) of object; TFunc = reference to function: Integer; ' +
    'const cU = 2; type TE = (eA, eB);';
begin
  Assert.AreEqual('?', ConstantOf(cSource, 'cK'));
  Assert.AreEqual('2', ConstantOf(cSource, 'cU'));
  Assert.AreEqual('1', SizeOfEnum(cSource, 'TE'));
  Assert.AreEqual('?', SizeOfEnum(cSource, 'TRec'));
end;

procedure TFileDeclarationsTests.EnumSizeFollowsRangeAndSwitch;
begin
  Assert.AreEqual('1', SizeOfEnum('type TE = (a, b, c);', 'TE'));
  Assert.AreEqual('2', SizeOfEnum('type TE = (a, b = 256);', 'TE'));
  Assert.AreEqual('4', SizeOfEnum('type TE = (a = 70000);', 'TE'));
  Assert.AreEqual('1', SizeOfEnum('type TE = (a = -5, b);', 'TE'));
  Assert.AreEqual('4', SizeOfEnum('{$Z4} type TE = (a);', 'TE'));
  Assert.AreEqual('4', SizeOfEnum('{$Z+} type TE = (a);', 'TE'));
  Assert.AreEqual('2', SizeOfEnum('(*$MINENUMSIZE 2*) type TE = (a);', 'TE'));
  Assert.AreEqual('1', SizeOfEnum('{$R-,Z4} {$Z1} type TE = (a);', 'TE'));
  // Der Stand an der Deklaration zählt, nicht der spätere.
  Assert.AreEqual('1', SizeOfEnum('type TE = (a); {$Z4}', 'TE'));
end;

procedure TFileDeclarationsTests.UnknownValueStaysUnknown;
begin
  Assert.AreEqual('?', ConstantOf('const cS = ''abc'';', 'cS'));
  Assert.AreEqual('?', SizeOfEnum('type TE = (a = cX);', 'TE'));
  Assert.AreEqual('?', SizeOfEnum('type TE<T> = (a);', 'TE'));
end;

initialization
  TDUnitX.RegisterTestFixture(TFileDeclarationsTests);

end.

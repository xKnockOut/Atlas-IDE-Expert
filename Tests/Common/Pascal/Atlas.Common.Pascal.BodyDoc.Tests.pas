unit Atlas.Common.Pascal.BodyDoc.Tests;

// Tests für den Kommentar über dem Methodenrumpf (#2426).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBodyDocTests = class
  strict private
    FLine: Integer;
    function Find(const AText, AQualified: string; const AParamTypes: TArray<string>): string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsBlockAboveBody;
    [Test]
    procedure OverloadPicksByParamTypes;
    [Test]
    procedure BodyWithoutParamsOnlyWhenSingle;
    [Test]
    procedure NestedClassMethod;
    [Test]
    procedure ClassMethod;
    [Test]
    procedure NoBodyReturnsEmpty;
    [Test]
    procedure BodyWithoutBlockReturnsEmpty;
    [Test]
    procedure TreeOverloadReusesTree;
    [Test]
    procedure IndexMatchesFind;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.BodyDoc;

const
  cHeadClass =
    'unit U;'#13#10'interface'#13#10'type'#13#10'  TFoo = class'#13#10'    procedure Bar;'#13#10'  end;'#13#10;

function TBodyDocTests.Find(const AText, AQualified: string; const AParamTypes: TArray<string>): string;
begin
  Result := TBodyDoc.Find(AText, AQualified, AParamTypes, FLine);
end;

procedure TBodyDocTests.TreeOverloadReusesTree;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  // Ein Baum für mehrere Suchen; Ergebnis wie mit dem Text allein.
  mText := cHeadClass + 'implementation'#13#10 +
    '/// <summary>Eins.</summary>'#13#10'procedure TFoo.Bar(A: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    '/// <summary>Zwei.</summary>'#13#10'procedure TFoo.Bar(A: string);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    Assert.IsTrue(Pos('Eins', TBodyDoc.Find(mTree, mText, 'TFoo.Bar', TArray<string>.Create('Integer'), FLine)) > 0);
    Assert.AreEqual(8, FLine);
    Assert.IsTrue(Pos('Zwei', TBodyDoc.Find(mTree, mText, 'TFoo.Bar', TArray<string>.Create('string'), FLine)) > 0);
    Assert.AreEqual(12, FLine);
  finally
    mTree.Free;
  end;
end;

procedure TBodyDocTests.IndexMatchesFind;
const
  cNames: array[0..5] of string = ('TFoo.Bar', 'tfoo.bar', 'TFoo.Baz', 'TFoo.Ohne', 'TFoo.Leer', 'TFoo.Fehlt');
var
  mText: string;
  mTree: TSyntaxTree;
  mIndex: TBodyDocIndex;
  mName: string;
  mTypes: TArray<TArray<string>>;
  mTyp: Integer;
  mLine: Integer;
begin
  // Mehrere Mitglieder und Rümpfe mit Überladung: der Index liefert dasselbe wie die Einzelsuche.
  mText := 'unit U;'#13#10'interface'#13#10'type'#13#10'  TFoo = class'#13#10 +
    '    procedure Bar(A: Integer); overload;'#13#10'    procedure Bar(A: string); overload;'#13#10 +
    '    procedure Baz(A: Integer);'#13#10'    procedure Ohne(A: Integer);'#13#10'    procedure Leer;'#13#10 +
    '  end;'#13#10'implementation'#13#10 +
    '/// <summary>Eins.</summary>'#13#10'procedure TFoo.Bar(A: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    '/// <summary>Zwei.</summary>'#13#10'procedure TFoo.Bar(A: string);'#13#10'begin'#13#10'end;'#13#10 +
    '/// <summary>Drei.</summary>'#13#10'procedure TFoo.Baz(A: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    '/// <summary>Vier.</summary>'#13#10'procedure TFoo.Ohne;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TFoo.Leer;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  SetLength(mTypes, 4);
  mTypes[0] := TArray<string>.Create('Integer');
  mTypes[1] := TArray<string>.Create('string');
  mTypes[2] := nil;
  mTypes[3] := TArray<string>.Create('Double');
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mIndex := TBodyDocIndex.Create(mTree, mText);
    try
      for mName in cNames do
      begin
        for mTyp := 0 to High(mTypes) do
        begin
          Assert.AreEqual(TBodyDoc.Find(mText, mName, mTypes[mTyp], FLine),
            mIndex.Find(mName, mTypes[mTyp], mLine), mName);
          Assert.AreEqual(FLine, mLine, mName);
        end;
      end;
      Assert.IsTrue(Pos('Zwei', mIndex.Find('TFoo.Bar', TArray<string>.Create('string'), mLine)) > 0);
      Assert.IsTrue(Pos('Vier', mIndex.Find('TFoo.Ohne', TArray<string>.Create('Integer'), mLine)) > 0);
      Assert.AreEqual('', mIndex.Find('TFoo.Bar', TArray<string>.Create('Double'), mLine));
      Assert.AreEqual(-1, mLine);
    finally
      mIndex.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TBodyDocTests.TearDown;
begin
  FLine := 0;
end;

procedure TBodyDocTests.FindsBlockAboveBody;
var
  mText: string;
begin
  mText := cHeadClass + 'implementation'#13#10#13#10'/// <summary>Tut Bar.</summary>'#13#10 +
    'procedure TFoo.Bar;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  Assert.AreEqual('<summary>Tut Bar.</summary>', Trim(Find(mText, 'tfoo.bar', nil)));
  Assert.AreEqual(9, FLine);
end;

procedure TBodyDocTests.OverloadPicksByParamTypes;
var
  mText: string;
begin
  mText := 'unit U;'#13#10'interface'#13#10'implementation'#13#10 +
    '/// <summary>Eins.</summary>'#13#10'procedure TFoo.Bar(A: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    '/// <summary>Zwei.</summary>'#13#10'procedure TFoo.Bar(A: string);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  Assert.IsTrue(Pos('Eins', Find(mText, 'TFoo.Bar', TArray<string>.Create('Integer'))) > 0);
  Assert.IsTrue(Pos('Zwei', Find(mText, 'TFoo.Bar', TArray<string>.Create('string'))) > 0);
  Assert.AreEqual('', Find(mText, 'TFoo.Bar', nil));
  Assert.AreEqual(-1, FLine);
end;

procedure TBodyDocTests.BodyWithoutParamsOnlyWhenSingle;
var
  mSingle, mTwo: string;
begin
  mSingle := 'unit U;'#13#10'interface'#13#10'implementation'#13#10 +
    '/// <summary>Allein.</summary>'#13#10'procedure TFoo.Bar;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  mTwo := 'unit U;'#13#10'interface'#13#10'implementation'#13#10 +
    '/// <summary>Eins.</summary>'#13#10'procedure TFoo.Bar;'#13#10'begin'#13#10'end;'#13#10 +
    '/// <summary>Zwei.</summary>'#13#10'procedure TFoo.Bar(A: string);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  Assert.IsTrue(Pos('Allein', Find(mSingle, 'TFoo.Bar', TArray<string>.Create('Integer'))) > 0);
  Assert.AreEqual('', Find(mTwo, 'TFoo.Bar', TArray<string>.Create('Integer')));
end;

procedure TBodyDocTests.NestedClassMethod;
var
  mText: string;
begin
  mText := 'unit U;'#13#10'interface'#13#10'implementation'#13#10 +
    '/// <summary>Innen.</summary>'#13#10'procedure TAussen.TInnen.Tu;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  Assert.IsTrue(Pos('Innen', Find(mText, 'TAussen.TInnen.Tu', nil)) > 0);
end;

procedure TBodyDocTests.ClassMethod;
var
  mText: string;
begin
  mText := 'unit U;'#13#10'interface'#13#10'implementation'#13#10 +
    '/// <summary>Neu.</summary>'#13#10'class function TFoo.Neu: TFoo;'#13#10'begin'#13#10'  Result := nil;'#13#10 +
    'end;'#13#10'end.'#13#10;
  Assert.IsTrue(Pos('Neu', Find(mText, 'TFoo.Neu', nil)) > 0);
  Assert.AreEqual(4, FLine);
end;

procedure TBodyDocTests.NoBodyReturnsEmpty;
begin
  Assert.AreEqual('', Find(cHeadClass + 'implementation'#13#10'end.'#13#10, 'TFoo.Bar', nil));
  Assert.AreEqual(-1, FLine);
end;

procedure TBodyDocTests.BodyWithoutBlockReturnsEmpty;
var
  mText: string;
begin
  mText := 'unit U;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure TFoo.Bar;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  Assert.AreEqual('', Find(mText, 'TFoo.Bar', nil));
  Assert.AreEqual(-1, FLine);
end;

initialization
  TDUnitX.RegisterTestFixture(TBodyDocTests);

end.

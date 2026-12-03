unit Editing.WithQualify.Protocol.Tests;

// with-Variable ergänzen über die echte Namensauflösung: Mitglieder von
// Form1 und verschachtelt von Form1.Edit1, lokale Namen bleiben, ein with
// mit unbekanntem Typ lässt den Ausdruck unverändert.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TWithQualifyProtocolTests = class
  private
    FIndex: ISymbolIndex;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MemberGetsWithVariable;
    [Test]
    procedure NestedMemberGetsBothVariables;
    [Test]
    procedure OuterMemberInsideInnerWith;
    [Test]
    procedure LocalNameStays;
    [Test]
    procedure UnknownTypeLeavesExpression;
    [Test]
    procedure WithoutResolverUnchanged;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Editing.WithQualify.Protocol;

const
  cFile = 'C:\P\Haupt.pas';
  cSource =
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TEingabe = class'#10 +
    '    Text: string;'#10 +
    '  end;'#10 +
    '  THauptForm = class'#10 +
    '    Caption: string;'#10 +
    '    Edit1: TEingabe;'#10 +
    '  end;'#10 +
    'var'#10 +
    '  Form1: THauptForm;'#10 +
    'implementation'#10 +
    'procedure Zeige(Wert: Integer);'#10 +
    'begin'#10 +
    '  with Form1 do'#10 +
    '  begin'#10 +
    '    Caption := ''x'';'#10 +
    '    Wert := 1;'#10 +
    '    with Edit1 do'#10 +
    '      Text := Caption + ''y'';'#10 +
    '  end;'#10 +
    '  with Unbekannt do'#10 +
    '    Breite := 2;'#10 +
    'end;'#10 +
    'end.'#10;

/// <summary>AOccurrence-tes Vorkommen (ab 1) von AMarker in cSource als Offset ab 0.</summary>
function OffsetOf(const AMarker: string; AOccurrence: Integer): Integer;
var
  mFrom, mCount: Integer;
begin
  mFrom := 1;
  mCount := 0;
  repeat
    Result := Pos(AMarker, cSource, mFrom);
    Assert.IsTrue(Result > 0, AMarker);
    Inc(mCount);
    mFrom := Result + 1;
  until mCount = AOccurrence;
  Dec(Result);
end;

function QualifyAt(const AIndex: ISymbolIndex; const AExpression, AMarker: string; AOccurrence: Integer): string;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
begin
  mTree := TPascalParser.Parse(cSource);
  mResolver := TNameResolver.Create(AIndex);
  try
    mResolver.PinTree(mTree, cFile);
    try
      Result := TWithQualifyProtocol.Execute(mResolver, mTree, cFile, cSource, AExpression,
        OffsetOf(AMarker, AOccurrence));
    finally
      mResolver.UnpinTree;
    end;
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

{ TWithQualifyProtocolTests }

procedure TWithQualifyProtocolTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cSource, cFile, nil));
end;

procedure TWithQualifyProtocolTests.TearDown;
begin
  FIndex := nil;
end;

procedure TWithQualifyProtocolTests.MemberGetsWithVariable;
begin
  Assert.AreEqual('Form1.Caption', QualifyAt(FIndex, 'Caption', 'Caption :=', 1));
end;

procedure TWithQualifyProtocolTests.NestedMemberGetsBothVariables;
begin
  Assert.AreEqual('Form1.Edit1.Text', QualifyAt(FIndex, 'Text', 'Text :=', 1));
end;

procedure TWithQualifyProtocolTests.OuterMemberInsideInnerWith;
begin
  // TEingabe hat kein Caption: Es gehört zum äußeren with.
  Assert.AreEqual('Form1.Caption', QualifyAt(FIndex, 'Caption', 'Caption +', 1));
end;

procedure TWithQualifyProtocolTests.LocalNameStays;
begin
  Assert.AreEqual('Wert', QualifyAt(FIndex, 'Wert', 'Wert :=', 1));
end;

procedure TWithQualifyProtocolTests.UnknownTypeLeavesExpression;
begin
  Assert.AreEqual('Breite', QualifyAt(FIndex, 'Breite', 'Breite :=', 1));
end;

procedure TWithQualifyProtocolTests.WithoutResolverUnchanged;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    Assert.AreEqual('Caption', TWithQualifyProtocol.Execute(nil, mTree, cFile, cSource, ' Caption ',
      OffsetOf('Caption :=', 1)));
  finally
    mTree.Free;
  end;
end;

end.

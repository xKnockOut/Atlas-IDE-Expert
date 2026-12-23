unit Atlas.Common.History.StructuredMatching.Tests;

// Zuordnung der Teile zweier Zerlegungen, innerhalb einer Unit und zwischen verschiedenen Units.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStructuredMatchingTests = class
  private
    /// <summary>Gegenstücke der Teile von ANew (Deklarationen hinter interface) in AOld: „TNeu.A=TAlt.A“, mit
    /// Leerzeichen getrennt; ohne Gegenstück fehlen sie.</summary>
    function Pairs(const AOld, ANew: TArray<string>; AAcross: Boolean): string;
  public
    /// <summary>Unter einer umbenannten Klasse finden sich die Mitglieder nach ihrem Namen.</summary>
    [Test]
    procedure RenamedTypeKeepsMembers;
    /// <summary>Eine Konstante mit anderem Wert ist zwischen Units eine andere, in derselben Unit eine geänderte.
    /// </summary>
    [Test]
    procedure ValueAcrossUnitsNeedsSameText;
    /// <summary>Ein Feld gleichen Namens in einer anderen Klasse ist nicht umgezogen.</summary>
    [Test]
    procedure FieldAcrossUnitsStaysInItsClass;
    /// <summary>Eine umbenannte Tabelle mit einem geänderten Wert findet ihr Gegenstück nach dem Inhalt.</summary>
    [Test]
    procedure RenamedTableIsFoundByItsText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.ComparedParts,
  Atlas.Common.History.StructuredMatching,
  Atlas.Common.History.StructuredParts;

/// <summary>Unit mit den Zeilen AInterface.</summary>
function UnitOf(const AInterface: TArray<string>): string;
begin
  Result := string.Join(#10, TArray<string>.Create('unit U;', 'interface') + AInterface +
    TArray<string>.Create('implementation', 'end.'));
end;

{ TStructuredMatchingTests }

function TStructuredMatchingTests.Pairs(const AOld, ANew: TArray<string>; AAcross: Boolean): string;
var
  mOld, mNew: TComparedStand;
  mMatching: TStructuredMatching;
  mFound: TArray<string>;
  mIndex: Integer;
begin
  mFound := nil;
  mNew := nil;
  mMatching := nil;
  mOld := TComparedStand.Create(UnitOf(AOld));
  try
    mNew := TComparedStand.Create(UnitOf(ANew));
    mMatching := TStructuredMatching.Create(mOld.Parts, mNew.Parts, AAcross);
    for mIndex := 0 to High(mNew.Parts) do
    begin
      if (mMatching.Matches[mIndex].Old >= 0) and (mNew.Parts[mIndex].Kind <> TStructuredPartKind.Rest) then
      begin
        Assert.IsTrue(mMatching.Taken[mMatching.Matches[mIndex].Old]);
        mFound := mFound + [mNew.Parts[mIndex].FullName + '=' + mOld.Parts[mMatching.Matches[mIndex].Old].FullName];
      end;
    end;
  finally
    mMatching.Free;
    mNew.Free;
    mOld.Free;
  end;
  Result := string.Join(' ', mFound);
end;

procedure TStructuredMatchingTests.RenamedTypeKeepsMembers;
const
  cMembers: array[0..5] of string = ('    FName: string;', '    FCount: Integer;', '    procedure Save(A: Integer);',
    '    procedure Load(const B: string);', '    property Name: string read FName;', '  end;');
var
  mMembers: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mMembers, Length(cMembers));
  for mIndex := 0 to High(cMembers) do
  begin
    mMembers[mIndex] := cMembers[mIndex];
  end;
  Assert.AreEqual('TNeu=TAlt TNeu.FName=TAlt.FName TNeu.FCount=TAlt.FCount TNeu.Save(Integer)=TAlt.Save(Integer) ' +
    'TNeu.Load(string)=TAlt.Load(string) TNeu.Name=TAlt.Name',
    Pairs(TArray<string>.Create('type', '  TAlt = class') + mMembers,
    TArray<string>.Create('type', '  TNeu = class') + mMembers, False));
end;

procedure TStructuredMatchingTests.ValueAcrossUnitsNeedsSameText;
begin
  Assert.AreEqual('cA=cA cB=cB', Pairs(['const', '  cA = 1;', '  cB = 2;'], ['const', '  cA = 1;', '  cB = 3;'],
    False));
  Assert.AreEqual('cA=cA', Pairs(['const', '  cA = 1;', '  cB = 2;'], ['const', '  cA = 1;', '  cB = 3;'], True));
end;

procedure TStructuredMatchingTests.FieldAcrossUnitsStaysInItsClass;
begin
  Assert.AreEqual('', Pairs(['type', '  TA = class', '    FName: string;', '  end;'],
    ['type', '  TB = class(TObject, IB)', '    FName: string;', '  end;'], True));
  Assert.AreEqual('TA=TA TA.FName=TA.FName', Pairs(['type', '  TA = class', '    FName: string;', '  end;'],
    ['type', '  TA = class(TObject, IB)', '    FName: string;', '  end;'], True));
end;

procedure TStructuredMatchingTests.RenamedTableIsFoundByItsText;
const
  cTable = ': array[0..11] of string = (''Anna'', ''Bert'', ''Carl'', ''Dora'', ''Emil'', ''%s'', ''Gerd'', ' +
    '''Hans'', ''Ida'', ''Jan'', ''Karl'', ''Lena'');';
begin
  Assert.AreEqual('cNeu=cAlt', Pairs(['const', '  cAlt' + Format(cTable, ['Fritz']), '  cWeg = 1;'],
    ['const', '  cNeu' + Format(cTable, ['Frida']), '  cDazu = ''x'';'], False));
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredMatchingTests);

end.

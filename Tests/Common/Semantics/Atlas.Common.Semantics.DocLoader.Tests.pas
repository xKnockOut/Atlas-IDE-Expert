unit Atlas.Common.Semantics.DocLoader.Tests;

// Tests für TDocLoader: Doku am Rumpf und Anmerkung zur Umsetzung (#2426).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocLoaderTests = class
  public
    [Test]
    procedure BodyDocWithOrigin;
    [Test]
    procedure DeclarationDocGetsImplementationNote;
    [Test]
    procedure AtBodyOffIgnoresBody;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Semantics.DocLoader;

const
  cFile = 'C:\P\Lader.pas';

function UnitText(const ADeclDoc: string): string;
begin
  Result :=
    'unit Lader;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TLader = class'#10 +
    ADeclDoc +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    '/// <summary>Am Rumpf.</summary>'#10 +
    'procedure TLader.Lade;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
end;

/// <summary>Doku von TLader.Lade in UnitText(ADeclDoc).</summary>
function DocOf(const ADeclDoc: string; AAtBody: Boolean): TXmlDoc;
var
  mText: string;
  mIndex: ISymbolIndex;
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mResolver: TNameResolver;
  mLoader: TDocLoader;
begin
  Result := Default(TXmlDoc);
  mText := UnitText(ADeclDoc);
  mUnit := TIndexExtractor.ExtractText(mText, cFile, nil);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(mUnit);
  mResolver := TNameResolver.Create(mIndex);
  mLoader := TDocLoader.Create(mResolver,
    function(const AName: string; out AText: string): Boolean
    begin
      AText := mText;
      Result := SameText(AName, cFile);
    end);
  try
    for mSymbol in mUnit.Symbols do
    begin
      if SameText(mSymbol.Name, 'Lade') and (mSymbol.Container = 'TLader') then
      begin
        Result := mLoader.Load(TResolvedSymbol.FromIndex(mUnit, mSymbol), TTextLines.SplitLines(mText),
          mSymbol.Range.StartPos.Line, AAtBody);
        Break;
      end;
    end;
  finally
    mLoader.Free;
    mResolver.Free;
  end;
end;

procedure TDocLoaderTests.BodyDocWithOrigin;
var
  mDoc: TXmlDoc;
begin
  mDoc := DocOf('', True);
  Assert.AreEqual('Am Rumpf.', mDoc.ToPlainText);
  Assert.AreEqual(cFile, mDoc.BodyFile);
  Assert.AreEqual(8, mDoc.BodyLine);
end;

procedure TDocLoaderTests.DeclarationDocGetsImplementationNote;
var
  mDoc: TXmlDoc;
begin
  mDoc := DocOf('    /// <summary>Oben.</summary>'#10, True);
  Assert.AreEqual('Oben.', mDoc.ToPlainText);
  Assert.AreEqual('', mDoc.BodyFile);
  Assert.IsTrue(mDoc.IndexOf(TXmlDocSectionKind.ImplementationNote) >= 0);
end;

procedure TDocLoaderTests.AtBodyOffIgnoresBody;
begin
  Assert.IsTrue(DocOf('', False).IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TDocLoaderTests);

end.

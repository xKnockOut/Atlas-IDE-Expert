unit Atlas.Common.Scip.Internals.Names.Tests;

// Tests von TScipNames (#4336): wann gleichnamige Routinen eine Unterscheidung bekommen, Rumpf und Deklaration mit
// demselben Namen, die eine Deklaration je Name.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TScipNamesTests = class
  private
    /// <summary>Symbole der Unit W mit dem Text AText ab interface: je Routine ihr Symbolname ohne Paket und Unit,
    /// davor "D " an der Deklaration, dahinter |.</summary>
    function RoutinesOf(const AText: string): string;
  public
    /// <summary>overload an einer Deklaration genügt: Der Rumpf ohne overload heißt genauso, auch in anderer
    /// Groß-/Kleinschreibung.</summary>
    [Test]
    procedure BodyTakesOverDirectiveAndSpelling;
    /// <summary>Eine Routine ohne Überladung bleibt ohne Unterscheidung, auch wenn der Rumpf seine Parameter weglässt
    /// oder anders schreibt.</summary>
    [Test]
    procedure SingleRoutineHasNoSignature;
    /// <summary>Anders qualifizierter Parametertyp im Rumpf, auch als Typargument; passen zwei Deklarationen, behält
    /// der Rumpf seine Schreibweise.</summary>
    [Test]
    procedure QualifiedTypesFindTheirDeclaration;
    /// <summary>Freie Routine: überladen im interface-Abschnitt und eine weitere nur im implementation-Abschnitt.
    /// </summary>
    [Test]
    procedure OverloadOnlyInImplementation;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Scip.Internals.Names;

function TScipNamesTests.RoutinesOf(const AText: string): string;
var
  mUnit: TUnitIndex;
  mNames: TScipNames;
  mIndex: Integer;
begin
  Result := '';
  mUnit := TIndexExtractor.ExtractText('unit W;'#10'interface'#10 + AText + 'end.', 'C:\P\W.pas', nil);
  mNames := TScipNames.Create(mUnit, '');
  try
    for mIndex := 0 to High(mUnit.Symbols) do
    begin
      if mUnit.Symbols[mIndex].Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine] then
      begin
        if mNames.IsDeclaration(mIndex) then
        begin
          Result := Result + 'D ';
        end;
        Result := Result + mNames.Names[mIndex].Replace('atlas delphi . . W/', '') + '|';
      end;
    end;
  finally
    mNames.Free;
  end;
end;

procedure TScipNamesTests.BodyTakesOverDirectiveAndSpelling;
begin
  Assert.AreEqual('D T#Geh(Integer).|D T#Geh(string).|T#Geh(Integer).|T#Geh(string).|', RoutinesOf('type'#10 +
    '  T = class'#10'    procedure Geh(A: Integer); overload;'#10'    procedure Geh(A: string); overload;'#10 +
    '  end;'#10 +
    'implementation'#10'procedure t.GEH(a: INTEGER);'#10'begin'#10'end;'#10'procedure T.Geh(A: String);'#10'begin'#10 +
    'end;'#10));
end;

procedure TScipNamesTests.SingleRoutineHasNoSignature;
begin
  Assert.AreEqual('D T#Geh().|D T#Lauf().|T#Geh().|T#Lauf().|', RoutinesOf('type'#10'  T = class'#10 +
    '    procedure Geh(A: TInner);'#10'    procedure Lauf(A: Integer);'#10'  end;'#10'implementation'#10 +
    'procedure T.Geh(A: T.TInner);'#10'begin'#10'end;'#10'procedure T.Lauf;'#10'begin'#10'end;'#10));
end;

procedure TScipNamesTests.QualifiedTypesFindTheirDeclaration;
begin
  Assert.AreEqual('D T#Geh(TList$TInner$).|D T#Geh(string).|T#Geh(TList$TInner$).|T#Geh(string).|',
    RoutinesOf('type'#10'  T = class'#10'    procedure Geh(A: TList<TInner>); overload;'#10 +
    '    procedure Geh(A: string); overload;'#10'  end;'#10'implementation'#10 +
    'procedure T.Geh(A: Gen.TList<T.TInner>);'#10'begin'#10'end;'#10'procedure T.Geh(A: System.string);'#10'begin'#10 +
    'end;'#10));
  Assert.AreEqual('D T#Geh(A$TItem).|D T#Geh(B$TItem).|D T#Geh(W$B$TItem).|', RoutinesOf('type'#10'  T = class'#10 +
    '    procedure Geh(A: A.TItem); overload;'#10'    procedure Geh(A: B.TItem); overload;'#10'  end;'#10 +
    'implementation'#10'procedure T.Geh(A: W.B.TItem);'#10'begin'#10'end;'#10));
end;

procedure TScipNamesTests.OverloadOnlyInImplementation;
begin
  Assert.AreEqual('D Geh(Integer).|Geh(Integer).|D Geh(string).|', RoutinesOf(
    'procedure Geh(A: Integer); overload;'#10 +
    'implementation'#10'procedure Geh(A: Integer);'#10'begin'#10'end;'#10'procedure Geh(A: string); overload;'#10 +
    'begin'#10'end;'#10));
end;

initialization
  TDUnitX.RegisterTestFixture(TScipNamesTests);

end.

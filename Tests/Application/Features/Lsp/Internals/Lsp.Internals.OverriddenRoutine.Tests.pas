unit Lsp.Internals.OverriddenRoutine.Tests;

// Überschriebene Routine eines Vorfahren (Code Lens, Marken am Rand #768): nächster Vorfahr mit der Deklaration, auch
// über mehrere Units; ohne ihn oder ohne Vorfahren im Index kein Fund.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.LspRequests;

type
  [TestFixture]
  TOverriddenRoutineTests = class
  private
    FBench: TLspRequestBench;
    /// <summary>„Vorfahr Datei:Zeile“ (Zeile ab 0) der Routine, die TKind.AName überschreibt; '' ohne.</summary>
    function Overridden(const AName: string): string;
  public
    [Test]
    procedure UnitOfFilePrefersCurrent;
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Deklarieren zwei Vorfahren die Routine, gilt der nächste.</summary>
    [Test]
    procedure NearestAncestorWins;
    /// <summary>Der direkte Vorfahr deklariert sie nicht, dessen Vorfahr in einer anderen Unit schon.</summary>
    [Test]
    procedure SearchesFurtherAncestors;
    [Test]
    procedure UnknownRoutineIsNotFound;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.OverriddenRoutine;

const
  cBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBasis = class'#10 +
    '    procedure Lade; virtual;'#10 +
    '    procedure Sichere; virtual;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.'#10;
  cKind =
    'unit Kind;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  TMitte = class(TBasis)'#10 +
    '    procedure Lade; override;'#10 +
    '  end;'#10 +
    '  TKind = class(TMitte)'#10 +
    '    procedure Lade; override;'#10 +
    '    procedure Sichere; override;'#10 +
    '    procedure Eigen;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.'#10;

{ TOverriddenRoutineTests }

procedure TOverriddenRoutineTests.UnitOfFilePrefersCurrent;
var
  mCurrent, mUnit: TUnitIndex;
begin
  mCurrent := Default(TUnitIndex);
  mCurrent.FileName := 'C:\P\Haupt.pas';
  mCurrent.UnitName := 'Haupt';
  // Die eigene Datei kommt aus dem Editor-Stand, ohne den Index zu fragen.
  Assert.IsTrue(TOverriddenRoutine.UnitOfFile(nil, mCurrent, 'c:\p\haupt.pas', mUnit));
  Assert.AreEqual('Haupt', mUnit.UnitName);
  mCurrent := Default(TUnitIndex);
  mUnit := Default(TUnitIndex);
end;

function TOverriddenRoutineTests.Overridden(const AName: string): string;
var
  mResolver: TNameResolver;
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mFound: TCodeLensOverride;
begin
  Result := '';
  Assert.IsTrue(FBench.Index.FindUnit('Kind', mUnit), 'Unit im Index');
  mResolver := TNameResolver.Create(FBench.Index, nil);
  try
    for mSymbol in mUnit.Symbols do
    begin
      if SameText(mSymbol.Name, 'TKind') and
        TOverriddenRoutine.Find(mResolver, FBench.Index, mUnit, mSymbol, AName, mFound) then
      begin
        Result := Format('%s %s:%d', [mFound.Owner, ExtractFileName(mFound.Target.FileName),
          mFound.Target.Range.StartPos.Line]);
      end;
    end;
  finally
    mResolver.Free;
  end;
end;

procedure TOverriddenRoutineTests.Setup;
begin
  FBench := TLspRequestBench.Create;
  FBench.AddUnit('Basis.pas', cBasis);
  FBench.AddUnit('Kind.pas', cKind);
end;

procedure TOverriddenRoutineTests.TearDown;
begin
  FBench.Free;
end;

procedure TOverriddenRoutineTests.NearestAncestorWins;
begin
  Assert.AreEqual('TMitte Kind.pas:5', Overridden('Lade'));
end;

procedure TOverriddenRoutineTests.SearchesFurtherAncestors;
begin
  Assert.AreEqual('TBasis Basis.pas:5', Overridden('Sichere'));
end;

procedure TOverriddenRoutineTests.UnknownRoutineIsNotFound;
begin
  Assert.AreEqual('', Overridden('Eigen'));
end;

initialization
  TDUnitX.RegisterTestFixture(TOverriddenRoutineTests);

end.

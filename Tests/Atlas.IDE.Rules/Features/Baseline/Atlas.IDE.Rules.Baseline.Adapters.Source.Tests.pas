unit Atlas.IDE.Rules.Baseline.Adapters.Source.Tests;

// Baseline-Beitrag des Moduls Prüfregeln (#759): reicht Projekt, Rückruf und Grund unverändert durch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesBaselineSourceTests = class
  public
    [Test]
    procedure PassesProjectCallbackAndReason;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.Baseline.Contract,
  Atlas.IDE.Rules.Baseline.Adapters.Source;

type
  /// <summary>Befehle zum Schein: meldet sofort Erfolg mit der Länge des Projektnamens und gibt einen Grund
  /// zurück.</summary>
  TFakeCommands = class(TInterfacedObject, IAtlasBaselineCommands)
  public
    function Enabled: Boolean;
    function StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string;
    procedure UpdateActiveProject;
    procedure AddCompilerMessages;
  end;

{ TFakeCommands }

function TFakeCommands.Enabled: Boolean;
begin
  Result := True;
end;

function TFakeCommands.StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string;
begin
  ADone(True, Length(AProject), 1, '');
  Result := 'Grund ' + AProject;
end;

procedure TFakeCommands.UpdateActiveProject;
begin
  // Der Beitrag ruft das nie.
end;

procedure TFakeCommands.AddCompilerMessages;
begin
  // Der Beitrag ruft das nie.
end;

{ TAtlasRulesBaselineSourceTests }

procedure TAtlasRulesBaselineSourceTests.PassesProjectCallbackAndReason;
var
  mCommands: IAtlasBaselineCommands;
  mSource: IAtlasBaselineSource;
  mTotal: Integer;
begin
  mTotal := 0;
  mCommands := TFakeCommands.Create;
  mSource := TAtlasRulesBaselineSource.Create(mCommands);
  Assert.AreEqual('Grund A.dproj', mSource.StartUpdate('A.dproj',
    procedure(ASucceeded: Boolean; ATotal, AFiles: Integer; const AReason: string)
    begin
      mTotal := ATotal;
    end));
  Assert.AreEqual(7, mTotal);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesBaselineSourceTests);

end.

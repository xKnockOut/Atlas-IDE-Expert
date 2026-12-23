unit Atlas.Common.History.StructuredTargets.Tests;

// Wohin das Entfernte im selben Commit umgezogen ist: Klassen als Ganzes, einzelne Methoden, geänderte Rümpfe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStructuredTargetsTests = class
  private
    /// <summary>Ziele der Teile von AOld, die in ANew fehlen und in AOther neu sind: „TA.Run→TB.Run 9“, dahinter
    /// „geändert“ und „für sich“; mit Semikolon getrennt.</summary>
    function Targets(const AOld, ANew, AOther: string): string;
  public
    /// <summary>Eine Klasse nimmt ihre Mitglieder mit; eine gleich benannte Unit davor stört nicht.</summary>
    [Test]
    procedure ClassTakesItsMembers;
    /// <summary>Ein geänderter Rumpf zählt auch für seine Klasse.</summary>
    [Test]
    procedure ChangedBodyCountsForItsClass;
    /// <summary>Geht eine Methode in eine andere Klasse als der Rest, steht sie für sich.</summary>
    [Test]
    procedure MethodThatWentElsewhereStandsAlone;
    [Test]
    procedure NothingRemovedNeedsNoUnits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.ComparedStands,
  Atlas.Common.History.StructuredTargets;

/// <summary>Lange genug, um den Rumpf an seinem Inhalt zu erkennen.</summary>
const
  cLines = '  Open(FName);'#10'  if FCount > 0 then'#10'    Write(FCount, FName);'#10'  Total := Total + FCount;'#10;

/// <summary>Methode AName mit den Zeilen ABody.</summary>
function Method(const AName, ABody: string): string;
begin
  Result := 'procedure ' + AName + ';'#10'begin'#10 + ABody + 'end;'#10;
end;

/// <summary>Klasse AName mit den Methoden AMethods.</summary>
function ClassOf(const AName: string; const AMethods: TArray<string>): string;
begin
  Result := 'type'#10'  ' + AName + ' = class'#10'    procedure ' + string.Join(';'#10'    procedure ', AMethods) +
    ';'#10'  end;'#10;
end;

/// <summary>Unit aus Deklarationen und Rümpfen.</summary>
function UnitOf(const AInterface, AImplementation: string): string;
begin
  Result := 'unit U;'#10'interface'#10 + AInterface + 'implementation'#10 + AImplementation + 'end.'#10;
end;

{ TStructuredTargetsTests }

function TStructuredTargetsTests.Targets(const AOld, ANew, AOther: string): string;
const
  cChanged = ' geändert';
  cAlone = ' für sich';
var
  mStands: TComparedStands;
  mTargets: TStructuredTargets;
  mUnit: TStructuredUnitText;
  mFound: TArray<TStructuredTarget>;
  mAlone: TArray<Boolean>;
  mLines: TArray<string>;
  mLine: string;
  mIndex: Integer;
begin
  mLines := nil;
  mUnit.FileName := 'B.pas';
  mUnit.OldText := '';
  mUnit.NewText := AOther;
  mTargets := nil;
  mStands := TComparedStands.Create(AOld, ANew);
  try
    mTargets := TStructuredTargets.Create(mStands, [mUnit]);
    mTargets.Read(mFound, mAlone);
    for mIndex := 0 to High(mFound) do
    begin
      if mFound[mIndex].FileName <> '' then
      begin
        mLine := mStands.Old.Parts[mIndex].FullName + '→' + mFound[mIndex].Name + ' ' + mFound[mIndex].Line.ToString;
        if mFound[mIndex].BodyChanged then
        begin
          mLine := mLine + cChanged;
        end;
        if mAlone[mIndex] then
        begin
          mLine := mLine + cAlone;
        end;
        mLines := mLines + [mLine];
      end;
    end;
  finally
    mTargets.Free;
    mStands.Free;
  end;
  Result := string.Join('; ', mLines);
end;

procedure TStructuredTargetsTests.ClassTakesItsMembers;
begin
  Assert.AreEqual('TA→TA 3; TA.Run→TA.Run 7', Targets(UnitOf(ClassOf('TA', ['Run']), Method('TA.Run', cLines)),
    UnitOf('', ''), UnitOf(ClassOf('TA', ['Run']), Method('TA.Run', cLines))));
end;

procedure TStructuredTargetsTests.ChangedBodyCountsForItsClass;
begin
  Assert.AreEqual('TA→TA 3 geändert; TA.Run→TA.Run 7 geändert', Targets(UnitOf(ClassOf('TA', ['Run']),
    Method('TA.Run', cLines)), UnitOf('', ''), UnitOf(ClassOf('TA', ['Run']),
    Method('TA.Run', cLines + '  Close;'#10))));
end;

procedure TStructuredTargetsTests.MethodThatWentElsewhereStandsAlone;
begin
  Assert.AreEqual('TA→TA 3 geändert; TA.Go→TA.Go 11; TA.Run→TB.Run 15 für sich',
    Targets(UnitOf(ClassOf('TA', ['Go', 'Run']), Method('TA.Go', '  X;'#10) + Method('TA.Run', cLines)),
    UnitOf('', ''), UnitOf(ClassOf('TA', ['Go']) + ClassOf('TB', ['Run']),
    Method('TA.Go', '  X;'#10) + Method('TB.Run', cLines))));
end;

procedure TStructuredTargetsTests.NothingRemovedNeedsNoUnits;
begin
  Assert.AreEqual('', Targets(UnitOf('', Method('Run', cLines)), UnitOf('', Method('Run', cLines)),
    UnitOf('', Method('Run', cLines))));
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredTargetsTests);

end.

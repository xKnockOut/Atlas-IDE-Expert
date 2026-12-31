unit Atlas.IDE.Welcome.Page.Internals.WorkOrder.Tests;

// Reihenfolge der Arbeitsstände unter „Weiterarbeiten“: neueste zuerst, bei Gleichstand stabil.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWorkOrderTests = class
  public
    [Test]
    procedure PutsNewestFirstAndKeepsTies;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Internals.WorkOrder;

{ TAtlasWorkOrderTests }

procedure TAtlasWorkOrderTests.PutsNewestFirstAndKeepsTies;
var
  mFound: TArray<string>;
  mStateOf: TAtlasWorkStateOf<string>;
begin
  // Name "Zeit:Kennung": Zeit ist der Zeitpunkt des Arbeitsstands.
  mStateOf :=
    function(const AEntry: string): TAtlasWorkState
    begin
      Result := Default(TAtlasWorkState);
      Result.Known := True;
      Result.At := StrToInt(Copy(AEntry, 1, Pos(':', AEntry) - 1));
    end;
  mFound := nil;
  TAtlasWorkOrder.InsertNewestFirst<string>(mFound, '2:a', mStateOf);
  TAtlasWorkOrder.InsertNewestFirst<string>(mFound, '5:b', mStateOf);
  TAtlasWorkOrder.InsertNewestFirst<string>(mFound, '2:c', mStateOf);
  TAtlasWorkOrder.InsertNewestFirst<string>(mFound, '9:d', mStateOf);
  Assert.AreEqual('9:d,5:b,2:a,2:c', string.Join(',', mFound));
  mFound := nil;
  mStateOf := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWorkOrderTests);

end.

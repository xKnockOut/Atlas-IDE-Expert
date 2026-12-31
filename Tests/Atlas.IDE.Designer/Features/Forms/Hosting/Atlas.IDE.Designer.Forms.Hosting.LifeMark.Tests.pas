unit Atlas.IDE.Designer.Forms.Hosting.LifeMark.Tests;

// Marke „lebt noch“: gültig bis Finish, auch wenn nur noch die eingereihte Arbeit sie hält.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasLifeMarkTests = class
  public
    [Test]
    procedure AliveUntilFinished;
    [Test]
    procedure FinishTwiceIsAllowed;
    [Test]
    procedure QueuedWorkSeesTheEndOfItsOwner;
    [Test]
    procedure LaterRunsAfterTheCurrentEvent;
    [Test]
    procedure LaterSkipsFinishedMark;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Designer.Forms.Hosting.LifeMark;

type
  /// <summary>Besitzer wie die Werkzeuge des Designers: beendet seine Marke beim Freigeben.</summary>
  TOwner = class
  private
    FLife: IAtlasLifeMark;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Arbeit, die erst später läuft; True, wenn sie noch etwas täte.</summary>
    function Work: TFunc<Boolean>;
  end;

{ TOwner }

constructor TOwner.Create;
begin
  inherited Create;
  FLife := TAtlasLifeMark.Create;
end;

destructor TOwner.Destroy;
begin
  FLife.Finish;
  inherited Destroy;
end;

function TOwner.Work: TFunc<Boolean>;
var
  mLife: IAtlasLifeMark;
begin
  mLife := FLife;
  Result :=
    function: Boolean
    begin
      Result := mLife.Alive;
    end;
end;

{ TAtlasLifeMarkTests }

procedure TAtlasLifeMarkTests.AliveUntilFinished;
var
  mLife: IAtlasLifeMark;
begin
  mLife := TAtlasLifeMark.Create;
  Assert.IsTrue(mLife.Alive, 'neu');
  mLife.Finish;
  Assert.IsFalse(mLife.Alive, 'beendet');
end;

procedure TAtlasLifeMarkTests.FinishTwiceIsAllowed;
var
  mLife: IAtlasLifeMark;
begin
  mLife := TAtlasLifeMark.Create;
  mLife.Finish;
  mLife.Finish;
  Assert.IsFalse(mLife.Alive);
end;

procedure TAtlasLifeMarkTests.QueuedWorkSeesTheEndOfItsOwner;
var
  mOwner: TOwner;
  mWork: TFunc<Boolean>;
begin
  mOwner := TOwner.Create;
  try
    mWork := mOwner.Work();
    Assert.IsTrue(mWork(), 'Besitzer lebt');
  finally
    mOwner.Free;
  end;
  Assert.IsFalse(mWork(), 'Besitzer freigegeben');
end;

/// <summary>Reiht eine Arbeit unter AMark ein, die ACount^ erhöht (eigene Routine: kein gemeinsamer Rahmen).</summary>
procedure CountLater(const AMark: IAtlasLifeMark; ACount: PInteger);
begin
  TAtlasLifeMark.Later(AMark,
    procedure
    begin
      Inc(ACount^);
    end);
end;

procedure TAtlasLifeMarkTests.LaterRunsAfterTheCurrentEvent;
var
  mLife: IAtlasLifeMark;
  mCount: Integer;
begin
  mCount := 0;
  mLife := TAtlasLifeMark.Create;
  CountLater(mLife, @mCount);
  Assert.AreEqual(0, mCount, 'nicht sofort');
  CheckSynchronize;
  Assert.AreEqual(1, mCount, 'danach einmal');
end;

procedure TAtlasLifeMarkTests.LaterSkipsFinishedMark;
var
  mLife: IAtlasLifeMark;
  mCount: Integer;
begin
  mCount := 0;
  mLife := TAtlasLifeMark.Create;
  CountLater(mLife, @mCount);
  mLife.Finish;
  CheckSynchronize;
  Assert.AreEqual(0, mCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLifeMarkTests);

end.

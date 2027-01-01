unit Atlas.IDE.Debugger.Debug.Composition.Owner.Tests;

// Tests des Besitzers der Teile: Freigabe rückwärts, jedes Teil genau einmal.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugOwnerTests = class
  public
    [Test]
    procedure FreesInReverseOrder;
    [Test]
    procedure EmptyOwnerFreesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Composition.Owner;

type
  /// Teil, das seine Freigabe meldet.
  TPart = class
  private
    FName: string;
    FOnFree: TProc<string>;
  public
    constructor Create(const AName: string; const AOnFree: TProc<string>);
    destructor Destroy; override;
  end;

constructor TPart.Create(const AName: string; const AOnFree: TProc<string>);
begin
  inherited Create;
  FName := AName;
  FOnFree := AOnFree;
end;

destructor TPart.Destroy;
begin
  FOnFree(FName);
  inherited Destroy;
end;

{ TAtlasDebugOwnerTests }

procedure TAtlasDebugOwnerTests.FreesInReverseOrder;
var
  mOwner: TAtlasDebugOwner;
  mFreed: string;
  mNote: TProc<string>;
begin
  mFreed := '';
  mNote :=
    procedure(AName: string)
    begin
      mFreed := mFreed + AName;
    end;
  mOwner := TAtlasDebugOwner.Create;
  try
    mOwner.Own([TPart.Create('a', mNote), TPart.Create('b', mNote)]);
    mOwner.Own([TPart.Create('c', mNote)]);
    Assert.AreEqual('', mFreed);
  finally
    mOwner.Free;
  end;
  Assert.AreEqual('cba', mFreed, 'wer spät kommt, benutzt die früheren');
end;

procedure TAtlasDebugOwnerTests.EmptyOwnerFreesNothing;
var
  mOwner: TAtlasDebugOwner;
begin
  mOwner := TAtlasDebugOwner.Create;
  mOwner.Own([]);
  Assert.WillNotRaise(
    procedure
    begin
      mOwner.Free;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugOwnerTests);

end.

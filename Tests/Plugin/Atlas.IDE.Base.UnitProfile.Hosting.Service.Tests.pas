unit Atlas.IDE.Base.UnitProfile.Hosting.Service.Tests;

// Reiter „Atlas“ unter dem Editor (#2654) ohne IDE: hört ab dem Anlegen auf die Abschnitte, meldet sich mit der
// Freigabe ab und reagiert auf eine späte Meldung der Registry nicht mehr.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.UnitProfile.Hosting.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TUnitProfileServiceTests = class
  private
    FService: TAtlasIdeUnitProfile;
    FChanged: TProc;
    FRevoked: Integer;
    /// <summary>Merkt sich den Hörer und liefert eine Anmeldung, die ihr Ende zählt.</summary>
    function Subscribe(const AOnChange: TProc): IAtlasRegistration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListensUntilFreed;
    [Test]
    procedure LateChangeReachesNobody;
    [Test]
    procedure FreedServiceLeavesItsFrames;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Base.UnitProfile.Hosting.Frame;

type
  /// <summary>Anmeldung, die nur ihr Ende zählt.</summary>
  TFakeRegistration = class(TInterfacedObject, IAtlasRegistration)
  private
    FOnRevoked: TProc;
    FRevoked: Boolean;
  public
    /// <summary>ARevoked läuft bei Revoke.</summary>
    constructor Create(const ARevoked: TProc);
    procedure Revoke;
    function IsRevoked: Boolean;
  end;

{ TFakeRegistration }

constructor TFakeRegistration.Create(const ARevoked: TProc);
begin
  inherited Create;
  FOnRevoked := ARevoked;
end;

procedure TFakeRegistration.Revoke;
begin
  if not FRevoked then
  begin
    FRevoked := True;
    FOnRevoked();
  end;
end;

function TFakeRegistration.IsRevoked: Boolean;
begin
  Result := FRevoked;
end;

{ TUnitProfileServiceTests }

function TUnitProfileServiceTests.Subscribe(const AOnChange: TProc): IAtlasRegistration;
begin
  FChanged := AOnChange;
  Result := TFakeRegistration.Create(
    procedure
    begin
      Inc(FRevoked);
    end);
end;

procedure TUnitProfileServiceTests.Setup;
var
  mHooks: TAtlasUnitProfileHooks;
begin
  FRevoked := 0;
  mHooks := Default(TAtlasUnitProfileHooks);
  mHooks.Subscribe := Subscribe;
  FService := TAtlasIdeUnitProfile.Create(mHooks);
end;

procedure TUnitProfileServiceTests.TearDown;
begin
  FreeAndNil(FService);
  FChanged := nil;
end;

procedure TUnitProfileServiceTests.ListensUntilFreed;
begin
  Assert.IsTrue(Assigned(FChanged));
  FChanged();
  Assert.AreEqual(0, FRevoked);
  FreeAndNil(FService);
  Assert.AreEqual(1, FRevoked);
end;

procedure TUnitProfileServiceTests.LateChangeReachesNobody;
begin
  FreeAndNil(FService);
  Assert.WillNotRaise(
    procedure
    begin
      FChanged();
    end);
end;

procedure TUnitProfileServiceTests.FreedServiceLeavesItsFrames;
var
  mForm: TForm;
  mFrame: TAtlasUnitProfileFrame;
begin
  mForm := TForm.CreateNew(nil);
  try
    mFrame := TAtlasUnitProfileFrame.Create(mForm);
    FService.Adopt(mFrame);
    Assert.IsTrue(Assigned(mFrame.OnRefresh));
    FreeAndNil(FService);
    Assert.IsFalse(Assigned(mFrame.OnRefresh));
    Assert.IsFalse(Assigned(mFrame.OnJump));
    Assert.IsFalse(Assigned(mFrame.OnAct));
  finally
    mForm.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitProfileServiceTests);

end.

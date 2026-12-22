/// <summary>GDI- und USER-Objekte der IDE (#4010): Grenze aus der Registry mit gefälschtem Leser, Anteil, Text für
/// Protokoll und Diagnosepaket.</summary>
unit Atlas.Plugin.Diagnostics.GuiHandles.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.GuiHandles;

type
  [TestFixture]
  TAtlasGuiHandlesTests = class
  private
    /// <summary>Werte aus dem Entwurf des Issues.</summary>
    function Sample: TAtlasGuiHandles;
  public
    /// <summary>Kein Eintrag in der Registry (Leser liefert 0): Vorgabe von Windows.</summary>
    [Test]
    procedure MissingQuotaMeansTenThousand;
    [Test]
    procedure QuotasComeFromTheReader;
    /// <summary>Werte außerhalb des von Windows erlaubten Bereichs gelten als kein Eintrag.</summary>
    [Test]
    procedure ImpossibleQuotaMeansTenThousand;
    [Test]
    procedure PercentIsRoundedDown;
    [Test]
    procedure PercentWithoutLimitIsZero;
    [Test]
    procedure WorstPercentTakesTheHigherOne;
    [Test]
    procedure LogTextNamesHandlesAndAddressSpace;
    /// <summary>64-Bit-IDE: ohne die Grenze von 128 TB.</summary>
    [Test]
    procedure LogTextWithoutLimitInTheSixtyFourBitIde;
    [Test]
    procedure LogTextWithoutMeasurementIsEmpty;
    [Test]
    procedure NumbersFollowTheLanguage;
  end;

  [TestFixture]
  TAtlasHandleEventsTests = class
  private
    FEvents: TArray<string>;
    FThrow: Boolean;
    /// <summary>Hört auf die Meldungen und schreibt sie nach FEvents.</summary>
    procedure Listen;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReportsOpeningAndClosing;
    [Test]
    procedure WithoutListenerNothingHappens;
    /// <summary>Ein Fehler beim Messen darf das Fenster nicht verhindern.</summary>
    [Test]
    procedure FailureOfTheListenerStaysInside;
    /// <summary>Mit abgeschaltetem Statusfeld läuft ein Befehl, der ein Fenster öffnet, ohne die Warnung, er laufe
    /// nicht; die Beobachtung läuft weiter.</summary>
    [Test]
    procedure SwitchedOffStatusFieldWarnsNoCommand;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard;

const
  cRaisedGdi = 18000;
  cRaisedUser = 15000;

{ TAtlasGuiHandlesTests }

function TAtlasGuiHandlesTests.Sample: TAtlasGuiHandles;
begin
  Result := Default(TAtlasGuiHandles);
  Result.Gdi := 9412;
  Result.User := 2455;
  Result.GdiLimit := TAtlasGuiHandles.cDefaultLimit;
  Result.UserLimit := TAtlasGuiHandles.cDefaultLimit;
  Result.UsedMb := 3174;
  Result.TotalMb := 4096;
  Result.LargestFreeMb := 212;
end;

procedure TAtlasGuiHandlesTests.MissingQuotaMeansTenThousand;
var
  mHandles: TAtlasGuiHandles;
begin
  mHandles := Default(TAtlasGuiHandles);
  mHandles.ReadLimits(
    function(AName: string): Integer
    begin
      Result := 0;
    end);
  Assert.AreEqual(10000, mHandles.GdiLimit);
  Assert.AreEqual(10000, mHandles.UserLimit);
end;

procedure TAtlasGuiHandlesTests.QuotasComeFromTheReader;
var
  mHandles: TAtlasGuiHandles;
begin
  mHandles := Default(TAtlasGuiHandles);
  mHandles.ReadLimits(
    function(AName: string): Integer
    begin
      Result := 0;
      if AName = 'GDIProcessHandleQuota' then
      begin
        Result := cRaisedGdi;
      end
      else if AName = 'USERProcessHandleQuota' then
      begin
        Result := cRaisedUser;
      end;
    end);
  Assert.AreEqual(cRaisedGdi, mHandles.GdiLimit);
  Assert.AreEqual(cRaisedUser, mHandles.UserLimit);
end;

procedure TAtlasGuiHandlesTests.ImpossibleQuotaMeansTenThousand;
var
  mHandles: TAtlasGuiHandles;
begin
  mHandles := Default(TAtlasGuiHandles);
  mHandles.ReadLimits(
    function(AName: string): Integer
    begin
      Result := -1;
    end);
  Assert.AreEqual(10000, mHandles.GdiLimit);
  mHandles.ReadLimits(
    function(AName: string): Integer
    begin
      Result := 100000;
    end);
  Assert.AreEqual(10000, mHandles.UserLimit);
end;

procedure TAtlasGuiHandlesTests.PercentIsRoundedDown;
var
  mHandles: TAtlasGuiHandles;
begin
  mHandles := Sample;
  mHandles.Gdi := 7999;
  Assert.AreEqual(79, mHandles.GdiPercent);
  Assert.AreEqual(24, mHandles.UserPercent);
end;

procedure TAtlasGuiHandlesTests.PercentWithoutLimitIsZero;
var
  mHandles: TAtlasGuiHandles;
begin
  mHandles := Sample;
  mHandles.GdiLimit := 0;
  Assert.AreEqual(0, mHandles.GdiPercent);
end;

procedure TAtlasGuiHandlesTests.WorstPercentTakesTheHigherOne;
var
  mHandles: TAtlasGuiHandles;
begin
  mHandles := Sample;
  Assert.AreEqual(94, mHandles.WorstPercent);
  mHandles.User := 9900;
  Assert.AreEqual(99, mHandles.WorstPercent);
end;

procedure TAtlasGuiHandlesTests.LogTextNamesHandlesAndAddressSpace;
begin
  Assert.AreEqual('GDI 9 412/10 000 · USER 2 455/10 000 · Adressraum 3,1/4,0 GB', Sample.LogText);
end;

procedure TAtlasGuiHandlesTests.LogTextWithoutLimitInTheSixtyFourBitIde;
var
  mHandles: TAtlasGuiHandles;
begin
  mHandles := Sample;
  mHandles.TotalMb := 134217728;
  Assert.AreEqual('GDI 9 412/10 000 · USER 2 455/10 000 · Adressraum 3,1 GB', mHandles.LogText);
end;

procedure TAtlasGuiHandlesTests.LogTextWithoutMeasurementIsEmpty;
begin
  Assert.AreEqual('', Default(TAtlasGuiHandles).LogText);
end;

procedure TAtlasGuiHandlesTests.NumbersFollowTheLanguage;
begin
  Assert.AreEqual('8 214', TAtlasGuiHandles.Number(8214, False));
  Assert.AreEqual('8,214', TAtlasGuiHandles.Number(8214, True));
  Assert.AreEqual('46', TAtlasGuiHandles.Number(46, False));
  Assert.AreEqual('2,9', TAtlasGuiHandles.Gigabytes(2970, False));
  Assert.AreEqual('2.9', TAtlasGuiHandles.Gigabytes(2970, True));
end;

{ TAtlasHandleEventsTests }

procedure TAtlasHandleEventsTests.Setup;
begin
  FEvents := nil;
  FThrow := False;
  TAtlasGuard.EnableAll;
end;

procedure TAtlasHandleEventsTests.TearDown;
begin
  TAtlasHandleEvents.OnEvent := nil;
  TAtlasGuard.EnableAll;
  FEvents := nil;
end;

procedure TAtlasHandleEventsTests.Listen;
begin
  TAtlasHandleEvents.OnEvent :=
    procedure(AOwner: TAtlasHandleOwner; AName: string; AOpening: Boolean)
    begin
      FEvents := FEvents + [Format('%d %s %d', [Ord(AOwner), AName, Ord(AOpening)])];
      if FThrow then
      begin
        raise EInvalidOpException.Create('Messung');
      end;
    end;
end;

procedure TAtlasHandleEventsTests.ReportsOpeningAndClosing;
begin
  Listen;
  TAtlasHandleEvents.Opening(TAtlasHandleOwner.Window, 'TAtlasDialog');
  TAtlasHandleEvents.Closed(TAtlasHandleOwner.Module, 'Atlas.IDE.Tests');
  Assert.AreEqual('0 TAtlasDialog 1|1 Atlas.IDE.Tests 0', string.Join('|', FEvents));
end;

procedure TAtlasHandleEventsTests.WithoutListenerNothingHappens;
begin
  TAtlasHandleEvents.Opening(TAtlasHandleOwner.Window, 'TAtlasDialog');
  TAtlasHandleEvents.Closed(TAtlasHandleOwner.Window, 'TAtlasDialog');
  Assert.AreEqual(0, Integer(Length(FEvents)));
end;

procedure TAtlasHandleEventsTests.FailureOfTheListenerStaysInside;
begin
  Listen;
  FThrow := True;
  TAtlasHandleEvents.Opening(TAtlasHandleOwner.Window, 'TAtlasDialog');
  Assert.AreEqual(1, Integer(Length(FEvents)));
end;

procedure TAtlasHandleEventsTests.SwitchedOffStatusFieldWarnsNoCommand;
var
  mWarned: Boolean;
begin
  Listen;
  mWarned := False;
  TAtlasGuard.Fuse.Trip(TAtlasFeature.Status);
  TAtlasCommandScope.OnFailed :=
    procedure
    begin
      mWarned := True;
    end;
  try
    TAtlasCommandScope.Run(TAtlasFeature.Menu, 'Dialog öffnen',
      procedure
      begin
        TAtlasHandleEvents.Opening(TAtlasHandleOwner.Window, 'TAtlasDialog');
      end);
  finally
    TAtlasCommandScope.OnFailed := nil;
  end;
  Assert.IsFalse(mWarned);
  Assert.AreEqual(1, Integer(Length(FEvents)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGuiHandlesTests);
  TDUnitX.RegisterTestFixture(TAtlasHandleEventsTests);

end.

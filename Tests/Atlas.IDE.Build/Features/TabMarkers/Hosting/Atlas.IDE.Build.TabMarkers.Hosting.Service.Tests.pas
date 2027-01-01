unit Atlas.IDE.Build.TabMarkers.Hosting.Service.Tests;

// Dienst der Marken an den Reitern (#563), ohne IDE: Er hängt einen Haken in das Reiter-Steuerelement, solange die
// Einstellung nicht „Aus“ ist; ein Steuerelement in unbekannter Bauart lässt er in Ruhe und sagt das einmal im
// Protokoll; „Aus“ und Freigeben hängen alle Haken aus. Der Zeitgeber selbst läuft in den Tests nicht (keine
// Nachrichtenschleife); Poll löst denselben Takt aus.

interface

uses
  DUnitX.TestFramework,
  System.Classes,
  Atlas.IDE.Build.TabMarkers.Hosting.Service,
  Atlas.IDE.Build.TabMarkers.Contract.Marks,
  Atlas.IDE.Build.TabMarkers.Contract,
  Atlas.IDE.Build.TabMarkers.Hosting.Strip.Tests;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTabMarkersServiceTests = class
  private
    FMarkers: TAtlasIdeTabMarkers;
    FControl: TComponent;
    FMode: TAtlasTabMarkMode;
    FLog: TStringList;
    function Services: TAtlasTabMarkerServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TickHooksTheTabControl;
    [Test]
    procedure TickHooksEachControlOnlyOnce;
    [Test]
    procedure OffModeHooksNothingAndUnhooksWhatIsThere;
    [Test]
    procedure UnknownControlIsLeftAloneAndLoggedOnce;
    [Test]
    procedure WithoutEditorWindowNothingHappens;
    [Test]
    procedure FreeingUnhooks;
    [Test]
    procedure FreedControlIsReaped;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTabMarkersServiceTests }

procedure TAtlasTabMarkersServiceTests.Setup;
begin
  FControl := TFakeTabControl.Create(nil);
  TFakeTabControl(FControl).Tabs.Add('A.pas');
  FMode := TAtlasTabMarkMode.All;
  FLog := TStringList.Create;
end;

procedure TAtlasTabMarkersServiceTests.TearDown;
begin
  FreeAndNil(FMarkers);
  FreeAndNil(FControl);
  FreeAndNil(FLog);
end;

function TAtlasTabMarkersServiceTests.Services: TAtlasTabMarkerServices;
begin
  Result := Default(TAtlasTabMarkerServices);
  Result.TabControl :=
    function: TComponent
    begin
      Result := FControl;
    end;
  Result.CountsFor :=
    function(const ACaptions: TArray<string>; AMode: TAtlasTabMarkMode): TArray<TAtlasTabCounts>
    begin
      SetLength(Result, Length(ACaptions));
    end;
  Result.Version :=
    function: Integer
    begin
      Result := 1;
    end;
  Result.Mode :=
    function: TAtlasTabMarkMode
    begin
      Result := FMode;
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      FLog.Add(AText);
    end;
end;

procedure TAtlasTabMarkersServiceTests.TickHooksTheTabControl;
begin
  FMarkers := TAtlasIdeTabMarkers.Create(Services);
  Assert.AreEqual(0, FMarkers.HookCount, 'vor dem ersten Takt');
  FMarkers.Poll;
  Assert.AreEqual(1, FMarkers.HookCount);
  Assert.AreEqual(0, Integer(FLog.Count));
end;

procedure TAtlasTabMarkersServiceTests.TickHooksEachControlOnlyOnce;
begin
  FMarkers := TAtlasIdeTabMarkers.Create(Services);
  FMarkers.Poll;
  FMarkers.Poll;
  FMarkers.Poll;
  Assert.AreEqual(1, FMarkers.HookCount);
end;

procedure TAtlasTabMarkersServiceTests.OffModeHooksNothingAndUnhooksWhatIsThere;
begin
  FMode := TAtlasTabMarkMode.Off;
  FMarkers := TAtlasIdeTabMarkers.Create(Services);
  FMarkers.SettingsChanged;
  Assert.AreEqual(0, FMarkers.HookCount, 'ausgeschaltet');
  FMode := TAtlasTabMarkMode.Compiler;
  FMarkers.SettingsChanged;
  Assert.AreEqual(1, FMarkers.HookCount, 'eingeschaltet');
  FMode := TAtlasTabMarkMode.Off;
  FMarkers.SettingsChanged;
  Assert.AreEqual(0, FMarkers.HookCount, 'wieder ausgeschaltet');
end;

procedure TAtlasTabMarkersServiceTests.UnknownControlIsLeftAloneAndLoggedOnce;
var
  mOther: TFakeTabControlWithoutRect;
begin
  mOther := TFakeTabControlWithoutRect.Create(nil);
  try
    FreeAndNil(FControl);
    FControl := mOther;
    FMarkers := TAtlasIdeTabMarkers.Create(Services);
    FMarkers.Poll;
    FMarkers.Poll;
    FMarkers.Poll;
    Assert.AreEqual(0, FMarkers.HookCount);
    Assert.AreEqual(1, Integer(FLog.Count), 'jeder Takt allein sagt es nicht noch einmal');
    Assert.IsTrue(Pos('ItemRect', FLog[0]) > 0, 'Grund im Protokoll: ' + FLog[0]);
    // Eine geänderte Einstellung gibt der Bauart eine neue Chance (etwa nach einem Update der IDE).
    FMarkers.SettingsChanged;
    Assert.AreEqual(2, Integer(FLog.Count));
  finally
    FreeAndNil(FMarkers);
    FControl := nil;
    mOther.Free;
  end;
end;

procedure TAtlasTabMarkersServiceTests.WithoutEditorWindowNothingHappens;
var
  mControl: TComponent;
begin
  mControl := FControl;
  FControl := nil;
  try
    FMarkers := TAtlasIdeTabMarkers.Create(Services);
    FMarkers.Poll;
    Assert.AreEqual(0, FMarkers.HookCount);
    Assert.AreEqual(0, Integer(FLog.Count));
  finally
    FControl := mControl;
  end;
end;

procedure TAtlasTabMarkersServiceTests.FreeingUnhooks;
var
  mBefore, mAfter: TWndMethod;
begin
  mBefore := TFakeTabControl(FControl).WindowProc;
  FMarkers := TAtlasIdeTabMarkers.Create(Services);
  FMarkers.Poll;
  FreeAndNil(FMarkers);
  mAfter := TFakeTabControl(FControl).WindowProc;
  Assert.AreEqual(Int64(NativeInt(TMethod(mBefore).Data)), Int64(NativeInt(TMethod(mAfter).Data)),
    'die Kette des Steuerelements ist wie vorher');
end;

procedure TAtlasTabMarkersServiceTests.FreedControlIsReaped;
begin
  FMarkers := TAtlasIdeTabMarkers.Create(Services);
  FMarkers.Poll;
  Assert.AreEqual(1, FMarkers.HookCount);
  // Die IDE gibt das Steuerelement frei (Editorfenster geschlossen): der nächste Takt räumt den Haken ab.
  FreeAndNil(FControl);
  FMarkers.Poll;
  Assert.AreEqual(0, FMarkers.HookCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTabMarkersServiceTests);

end.

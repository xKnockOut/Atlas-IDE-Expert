unit Atlas.IDE.Build.Shell.ScopedPart.Tests;

// Teil mit eigenem Scope (#4556), gegen die echte Modul-Registry und die echten ausstehenden Antworten von Base: Nach
// dem Stoppen erreicht den Teil keine Antwort und keine verzögerte Aktion mehr, obwohl das Modul angemeldet bleibt; ein
// neuer Start bekommt einen neuen Scope, und mit dem Modul enden auch die Scopes seiner Teile.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasScopedPartTests = class
  private
    FRegistry: IAtlasModuleRegistry;
    FModule: IAtlasModuleScope;
    FPart: IAtlasFeaturePart;
    /// <summary>Scope des laufenden Teils, wie ihn die Shell-Unit hält.</summary>
    FScope: IAtlasModuleScope;
    FStopFails: Boolean;
    FReceived: string;
    /// <summary>Antwort, die FReceived setzt, über den Scope des Teils.</summary>
    function Answer: IAtlasRegistration;
    /// <summary>Liefert AText an die ausstehende Antwort AAnswer, wie es Base im Hauptthread tut.</summary>
    function Deliver(const AAnswer: IAtlasRegistration; const AText: string): Boolean;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildingThePartStartsNothing;
    [Test]
    procedure RunningPartGetsItsAnswer;
    [Test]
    procedure StoppedPartGetsNoAnswer;
    [Test]
    procedure FailedStopClosesTheScopeToo;
    [Test]
    procedure RestartGetsAnOpenScope;
    [Test]
    procedure StopRevokesWhatThePartProvided;
    [Test]
    procedure LeavingModuleClosesTheScopeOfThePart;
    [Test]
    procedure GuardedActionRunsOnlyWhileThePartRuns;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Answer,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Build.Shell.ScopedPart;

const
  cModuleId = 'atlas.probe';

type
  EStopFailed = class(Exception);

  /// <summary>Angemeldetes Modul ohne eigenes Tun; dient zugleich als bereitgestelltes Objekt.</summary>
  TProbeModule = class(TInterfacedObject, IAtlasModule)
  public
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

{ TProbeModule }

function TProbeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := cModuleId;
  Result.Name := 'Probe';
end;

procedure TProbeModule.Start;
begin
end;

procedure TProbeModule.Stop;
begin
end;

function TProbeModule.IsActive: Boolean;
begin
  Result := False;
end;

{ TAtlasScopedPartTests }

procedure TAtlasScopedPartTests.SetUp;
var
  mModule: IAtlasModule;
begin
  FStopFails := False;
  FReceived := '';
  FScope := nil;
  FRegistry := TAtlasModuleRegistry.Create;
  mModule := TProbeModule.Create;
  FModule := FRegistry.RegisterModule(mModule);
  FPart := TAtlasScopedPart.When('Probe',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := True;
    end,
    function: Boolean
    begin
      Result := FScope <> nil;
    end,
    procedure(const AScope: IAtlasModuleScope)
    begin
      FScope := AScope;
    end,
    procedure
    begin
      FScope := nil;
      if FStopFails then
      begin
        raise EStopFailed.Create('Stop');
      end;
    end, FModule);
end;

procedure TAtlasScopedPartTests.TearDown;
begin
  FPart := nil;
  FScope := nil;
  FRegistry.UnregisterModule(cModuleId);
  FModule := nil;
  FRegistry := nil;
  FReceived := '';
end;

function TAtlasScopedPartTests.Answer: IAtlasRegistration;
begin
  Result := TAtlasModuleAnswer.Open(FScope,
    procedure(AText: string)
    begin
      FReceived := FReceived + AText;
    end);
end;

function TAtlasScopedPartTests.Deliver(const AAnswer: IAtlasRegistration; const AText: string): Boolean;
begin
  Result := (AAnswer as IAtlasModuleAnswer).Deliver(AText);
end;

procedure TAtlasScopedPartTests.BuildingThePartStartsNothing;
begin
  Assert.IsFalse(FPart.IsActive);
  FPart.Start;
  Assert.IsTrue(FPart.IsActive);
  Assert.AreEqual(cModuleId, FScope.ModuleId);
end;

procedure TAtlasScopedPartTests.RunningPartGetsItsAnswer;
begin
  FPart.Start;
  Assert.IsTrue(Deliver(Answer, 'da'));
  Assert.AreEqual('da', FReceived);
end;

procedure TAtlasScopedPartTests.StoppedPartGetsNoAnswer;
var
  mAnswer: IAtlasRegistration;
begin
  FPart.Start;
  mAnswer := Answer;
  FPart.Stop;
  Assert.IsFalse(Deliver(mAnswer, 'spät'), 'Der Teil ist weg');
  Assert.AreEqual('', FReceived);
  Assert.IsTrue(FModule.IsOpen, 'Das Modul bleibt angemeldet');
end;

procedure TAtlasScopedPartTests.FailedStopClosesTheScopeToo;
var
  mAnswer: IAtlasRegistration;
begin
  FPart.Start;
  mAnswer := Answer;
  FStopFails := True;
  Assert.WillRaise(
    procedure
    begin
      FPart.Stop;
    end, EStopFailed);
  Assert.IsFalse(Deliver(mAnswer, 'spät'));
end;

procedure TAtlasScopedPartTests.RestartGetsAnOpenScope;
var
  mOld: IAtlasRegistration;
begin
  FPart.Start;
  mOld := Answer;
  FPart.Stop;
  FPart.Start;
  Assert.IsTrue(FScope.IsOpen);
  Assert.IsTrue(Deliver(Answer, 'neu'));
  Assert.IsFalse(Deliver(mOld, 'alt'), 'gehört zum vorigen Lauf');
  Assert.AreEqual('neu', FReceived);
end;

procedure TAtlasScopedPartTests.StopRevokesWhatThePartProvided;
var
  mObject: IAtlasModule;
begin
  mObject := TProbeModule.Create;
  FPart.Start;
  FScope.Provide(IAtlasModule, mObject);
  Assert.AreEqual(1, Integer(Length(FRegistry.FindAll(IAtlasModule))));
  FPart.Stop;
  Assert.AreEqual(0, Integer(Length(FRegistry.FindAll(IAtlasModule))));
end;

procedure TAtlasScopedPartTests.LeavingModuleClosesTheScopeOfThePart;
var
  mAnswer: IAtlasRegistration;
begin
  FPart.Start;
  mAnswer := Answer;
  FRegistry.UnregisterModule(cModuleId);
  Assert.IsFalse(FScope.IsOpen);
  Assert.IsFalse(Deliver(mAnswer, 'spät'));
end;

procedure TAtlasScopedPartTests.GuardedActionRunsOnlyWhileThePartRuns;
var
  mAction: TProc;
begin
  FPart.Start;
  mAction := TAtlasScopedPart.Guarded(FScope,
    procedure
    begin
      FReceived := FReceived + 'x';
    end);
  mAction();
  FPart.Stop;
  mAction();
  Assert.AreEqual('x', FReceived);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScopedPartTests);

end.

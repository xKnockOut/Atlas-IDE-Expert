unit Atlas.IDE.Debugger.Debug.Providers.Watches.Tests;

// Tests der Composition für Daten-, Objekt-, Datenzugriffs- und Ereignishaltepunkte (#3990): Die Logik, die das
// Hosting bekommt, ruft die passende Funktion der Internals; gleich gebaute Felder (Ausdrücke, Bedingungen) liefern
// unterschiedliche Ergebnisse.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProvidersWatchesTests = class
  public
    /// <summary>Datenhaltepunkt: Ausdrücke, Größe, Plan, Art und Wert wie TAtlasDataBreakpoint.</summary>
    [Test]
    procedure DataBreakpointFollowsInternals;
    /// <summary>Objekthaltepunkt: Adresse, Bedingungen, Self und Felder wie TAtlasInstanceBreakpoint.</summary>
    [Test]
    procedure InstanceBreakpointFollowsInternals;
    /// <summary>Datenzugriffe: Abfrage, Antwort, Zählen, Ort, Texte und Urteil wie TAtlasDataBreak.</summary>
    [Test]
    procedure DataBreakFollowsInternals;
    /// <summary>Ereignisse: Abfrage, Antwort, Handler, Formulare und Ablauf wie TAtlasEventBreak.</summary>
    [Test]
    procedure EventBreakFollowsInternals;
    /// <summary>Ablauf beim Scharfschalten der Ereignishaltepunkte wie TAtlasEventBreakWatch.</summary>
    [Test]
    procedure EventWatchFollowsInternals;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Debugger.Debug.Contract.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Contract.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Contract.DataBreak,
  Atlas.IDE.Debugger.Debug.Contract.EventBreak,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Internals.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Internals.DataBreak,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakWatch,
  Atlas.IDE.Debugger.Debug.Internals.EventBreak,
  Atlas.IDE.Debugger.Debug.Internals.EventBreakWatch,
  Atlas.IDE.Debugger.Debug.Providers.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Providers.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Providers.DataBreak,
  Atlas.IDE.Debugger.Debug.Providers.EventBreak;

function NoValue(const AExpression: string; out AValue: string): Boolean;
begin
  AValue := '';
  Result := False;
end;

procedure TAtlasDebugProvidersWatchesTests.DataBreakpointFollowsInternals;
var
  mLogic: IAtlasDataBreakpointLogic;
  mSize: Integer;
  mOld, mNew: TBytes;
begin
  mLogic := TAtlasDataBreakpointLogic.Create;
  Assert.AreEqual(TAtlasDataBreakpoint.ExpressionAt('  Kunde.Name := X;', 5),
    mLogic.ExpressionAt('  Kunde.Name := X;', 5));
  Assert.AreEqual(TAtlasDataBreakpoint.AddressExpression('Kunde.Name'), mLogic.AddressExpression('Kunde.Name'));
  Assert.AreEqual(TAtlasDataBreakpoint.SizeExpression('Kunde.Name'), mLogic.SizeExpression('Kunde.Name'));
  Assert.AreNotEqual(mLogic.AddressExpression('Kunde.Name'), mLogic.SizeExpression('Kunde.Name'));
  mOld := TBytes.Create(2, 0);
  Assert.AreEqual(TAtlasDataBreakpoint.TextExpression(TAtlasDataValueKind.Text, $1000, mOld),
    mLogic.TextExpression(TAtlasDataValueKind.Text, $1000, mOld));
  mOld := TBytes.Create(0, $10, 0, 0);
  Assert.AreEqual(TAtlasDataBreakpoint.ElementSizeAddress(mOld), mLogic.ElementSizeAddress(mOld));
  Assert.IsTrue(mLogic.TryParseSize('4', mSize));
  Assert.AreEqual(4, mSize);
  Assert.IsFalse(mLogic.TryParseSize('vier', mSize));
  Assert.AreEqual(TAtlasDataBreakpoint.MaxLength(8), mLogic.MaxLength(8));
  Assert.AreEqual(TAtlasDataBreakpoint.Plan($1000, 4, 8).Length, mLogic.Plan($1000, 4, 8).Length);
  Assert.AreEqual(UInt64($1000), mLogic.Plan($1000, 4, 8).Address);
  mOld := TBytes.Create(1, 0, 0, 0);
  mNew := TBytes.Create(2, 0, 0, 0);
  Assert.IsTrue(mLogic.KindOf('1', mOld, False) = TAtlasDataBreakpoint.KindOf('1', mOld, False));
  Assert.AreEqual(TAtlasDataBreakpoint.ValueText(TAtlasDataValueKind.Signed, mNew),
    mLogic.ValueText(TAtlasDataValueKind.Signed, mNew));
  Assert.IsTrue(mLogic.Changed(mOld, mNew));
  Assert.IsFalse(mLogic.Changed(mOld, Copy(mOld)));
end;

procedure TAtlasDebugProvidersWatchesTests.InstanceBreakpointFollowsInternals;
var
  mLogic: IAtlasInstanceBreakpointLogic;
  mAddress: UInt64;
  mCondition: string;
begin
  mLogic := TAtlasInstanceBreakpointLogic.Create;
  Assert.IsTrue(mLogic.TryParseAddress('$02A3F2C0', mAddress));
  Assert.AreEqual(UInt64($02A3F2C0), mAddress);
  Assert.IsFalse(mLogic.TryParseAddress('kein', mAddress));
  Assert.AreEqual(TAtlasInstanceBreakpoint.FieldCondition('Name', '''Meier'''),
    mLogic.FieldCondition('Name', '''Meier'''));
  Assert.AreEqual(TAtlasInstanceBreakpoint.Combine('A > 1', 'B < 2'), mLogic.Combine('A > 1', 'B < 2'));
  Assert.AreNotEqual(mLogic.FieldCondition('A', 'B'), mLogic.Combine('A', 'B'));
  mCondition := mLogic.RestrictToObject('A > 1', $1000);
  Assert.AreEqual(TAtlasInstanceBreakpoint.RestrictToObject('A > 1', $1000), mCondition);
  Assert.IsTrue(mLogic.HasAddressCondition(mCondition));
  Assert.IsFalse(mLogic.HasAddressCondition('A > 1'));
  Assert.AreEqual(TAtlasInstanceBreakpoint.WithoutAddress(mCondition), mLogic.WithoutAddress(mCondition));
  Assert.AreEqual(TAtlasInstanceBreakpoint.ReplaceAddress(mCondition, '$2000'),
    mLogic.ReplaceAddress(mCondition, '$2000'));
  Assert.AreEqual(mCondition, mLogic.ResolveAddress(mCondition, TAtlasOrphanAnswer.Cancelled, ''));
  Assert.AreEqual('A > 1', mLogic.ResolveAddress(mCondition, TAtlasOrphanAnswer.NoFields, ''));
  Assert.AreEqual(TAtlasInstanceBreakpoint.RoutineHasSelf(['procedure TKunde.Lies;', 'begin'], 1),
    mLogic.RoutineHasSelf(['procedure TKunde.Lies;', 'begin'], 1));
  Assert.AreEqual(Integer(Length(TAtlasInstanceBreakpoint.FieldChoices('(FName: ''Meier''; FAlter: 3)'))),
    Integer(Length(mLogic.FieldChoices('(FName: ''Meier''; FAlter: 3)'))));
end;

procedure TAtlasDebugProvidersWatchesTests.DataBreakFollowsInternals;
var
  mLogic: IAtlasDataBreakLogic;
  mJson: TJSONValue;
  mAnswer: TAtlasDataAnswer;
  mSites: TArray<TAtlasDataSite>;
  mLocation: TAtlasDataLocation;
begin
  mLogic := TAtlasDataBreakLogic.Create;
  Assert.AreEqual(TAtlasDataBreak.Arguments('file:///C:/P/App.dpr', nil),
    mLogic.Arguments('file:///C:/P/App.dpr', nil));
  mJson := TJsonRead.Parse('{"format":1,"sites":[],"unresolved":2}');
  try
    Assert.AreEqual(TAtlasDataBreak.ReadAnswer(mJson, mAnswer), mLogic.ReadAnswer(mJson, mAnswer));
  finally
    mJson.Free;
  end;
  SetLength(mSites, 2);
  mSites[0].FileName := 'C:\P\Kunden.pas';
  mSites[0].Line := 5;
  mSites[0].Kind := TAtlasDataKind.Sql;
  mSites[0].Method := 'Open';
  mSites[1].Kind := TAtlasDataKind.Http;
  Assert.AreEqual(1, mLogic.CountOf(mSites, TAtlasDataKind.Sql));
  mLocation := Default(TAtlasDataLocation);
  mLocation.FileName := 'C:\P\Kunden.pas';
  mLocation.Line := 5;
  Assert.AreEqual(0, mLogic.LocationAt([mLocation], 'C:\P\Kunden.pas', 5));
  Assert.AreEqual(-1, mLogic.LocationAt([mLocation], 'C:\P\Kunden.pas', 6));
  Assert.AreEqual(TAtlasDataBreak.Place(mSites[0]), mLogic.Place(mSites[0]));
  Assert.AreEqual(TAtlasDataBreak.Detail(mSites[0], Default(TAtlasDataValues), '?'),
    mLogic.Detail(mSites[0], Default(TAtlasDataValues), '?'));
  Assert.AreEqual(TAtlasDataBreak.LogLine(mSites[0], Default(TAtlasDataValues), '?'),
    mLogic.LogLine(mSites[0], Default(TAtlasDataValues), '?'));
  Assert.IsTrue(mLogic.Judge(TAtlasDataChoice.Defaults, mSites, nil, mLocation, NoValue).Outcome =
    TAtlasDataBreakWatch.Judge(TAtlasDataChoice.Defaults, mSites, nil, mLocation, NoValue).Outcome);
end;

procedure TAtlasDebugProvidersWatchesTests.EventBreakFollowsInternals;
var
  mLogic: IAtlasEventBreakLogic;
  mJson: TJSONValue;
  mAnswer: TAtlasEventAnswer;
  mHandlers: TArray<TAtlasEventHandler>;
  mLocation: TAtlasEventLocation;
begin
  mLogic := TAtlasEventBreakLogic.Create;
  Assert.AreEqual(TAtlasEventBreak.Arguments('file:///C:/P/App.dpr'), mLogic.Arguments('file:///C:/P/App.dpr'));
  mJson := TJsonRead.Parse('{"format":1,"handlers":[],"unresolved":0}');
  try
    Assert.AreEqual(TAtlasEventBreak.ReadAnswer(mJson, mAnswer), mLogic.ReadAnswer(mJson, mAnswer));
  finally
    mJson.Free;
  end;
  mLocation := Default(TAtlasEventLocation);
  mLocation.FileName := 'C:\P\Haupt.pas';
  mLocation.Line := 12;
  mLocation.Items := [0];
  Assert.AreEqual(0, mLogic.LocationAt([mLocation], 'C:\P\Haupt.pas', 12));
  Assert.AreEqual(-1, mLogic.LocationAt([mLocation], 'C:\P\Haupt.pas', 13));
  SetLength(mHandlers, 1);
  mHandlers[0].Form := 'TForm1';
  mHandlers[0].Component := 'Button1';
  mHandlers[0].Event := 'OnClick';
  mHandlers[0].Handler := 'Button1Click';
  mHandlers[0].FileName := 'C:\P\Haupt.pas';
  mHandlers[0].Line := 12;
  Assert.AreEqual(TAtlasEventBreak.Identify(mHandlers, mLocation, 'Button1'),
    mLogic.Identify(mHandlers, mLocation, 'Button1'));
  Assert.AreEqual(TAtlasEventBreak.Caption(mHandlers, mLocation, 0), mLogic.Caption(mHandlers, mLocation, 0));
  Assert.AreEqual(Integer(Length(TAtlasEventBreak.Forms(mHandlers))), Integer(Length(mLogic.Forms(mHandlers))));
  Assert.AreEqual(TAtlasEventBreak.FormClassExpression(2), mLogic.FormClassExpression(2));
  Assert.AreEqual(TAtlasEventBreak.FormVisibleExpression(2), mLogic.FormVisibleExpression(2));
  Assert.AreNotEqual(mLogic.FormClassExpression(2), mLogic.FormVisibleExpression(2));
end;

procedure TAtlasDebugProvidersWatchesTests.EventWatchFollowsInternals;
var
  mLogic: IAtlasEventBreakLogic;
  mCount: Integer;
  mLocation: TAtlasEventLocation;
begin
  mLogic := TAtlasEventBreakLogic.Create;
  Assert.IsTrue(mLogic.ArmWay(TAtlasEventScope.AllForms, False) =
    TAtlasEventBreakWatch.ArmWay(TAtlasEventScope.AllForms, False));
  Assert.IsTrue(mLogic.ArmWay(TAtlasEventScope.VisibleForms, False) =
    TAtlasEventBreakWatch.ArmWay(TAtlasEventScope.VisibleForms, False));
  Assert.IsTrue(mLogic.PauseOutcome(True, 10, 1000) = TAtlasEventPauseOutcome.Stopped);
  Assert.IsTrue(mLogic.PauseOutcome(False, 5000, 1000) = TAtlasEventPauseOutcome.TimedOut);
  Assert.IsTrue(mLogic.PauseOutcome(False, 10, 1000) = TAtlasEventPauseOutcome.Waiting);
  Assert.IsTrue(mLogic.MayResume(TAtlasEventWatchPhase.Pausing, False));
  Assert.IsFalse(mLogic.MayResume(TAtlasEventWatchPhase.Pausing, True));
  Assert.IsTrue(mLogic.ArmCount(0) = TAtlasEventArmCount.Empty);
  Assert.IsTrue(mLogic.ArmCount(3) = TAtlasEventBreakWatch.ArmCount(3));
  Assert.AreEqual(TAtlasEventBreakWatch.CountChoice(TAtlasEventChoice.Defaults).Frequent,
    mLogic.CountChoice(TAtlasEventChoice.Defaults).Frequent);
  mLocation := Default(TAtlasEventLocation);
  mLocation.Items := [0, 1];
  Assert.AreEqual(TAtlasEventBreakWatch.NeedsSender(mLocation), mLogic.NeedsSender(mLocation));
  Assert.IsTrue(mLogic.FormCount('3', mCount));
  Assert.AreEqual(3, mCount);
  Assert.IsFalse(mLogic.FormCount('drei', mCount));
  Assert.IsTrue(mLogic.IsTrue('True'));
  Assert.IsFalse(mLogic.IsTrue('False'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProvidersWatchesTests);

end.

unit Rules.Builtin.OpenTools.WindowsHook.Tests;

// Tests für windows-hook-unsafe (#4011): Hook-Prozedur ohne Exception-Grenze, ohne CallNextHookEx und ohne
// UnhookWindowsHookEx beim Abbau; Fensterprozeduren über SetWindowLongPtr und WindowProc eines fremden
// Steuerelements; Gegenbeispiele (in derselben Routine gelöst, eigenes Steuerelement mit inherited, Schutzroutine,
// try … except, gezielt verschluckte Nachricht), Abbau über aufgerufene Routinen und die Option teardown sowie die
// Korrektur für fehlende Grenzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TWindowsHookUnsafeRuleTests = class
  public
    [Test]
    procedure IssueExampleReportsAllThree;
    [Test]
    procedure FixedExampleIsSilent;
    [Test]
    procedure UnhookInSameRoutineIsSilent;
    [Test]
    procedure TryExceptAndGuardAreBoundaries;
    [Test]
    procedure SwallowedMessageWithForwardingIsSilent;
    [Test]
    procedure TeardownThroughCalledRoutines;
    [Test]
    procedure TeardownOption;
    [Test]
    procedure RawWindowProcedure;
    [Test]
    procedure ForeignWindowProcAssignment;
    [Test]
    procedure OwnControlIsSilent;
    [Test]
    procedure GuardFixWrapsBody;
    [Test]
    procedure PointerCastIsNoRisk;
    [Test]
    procedure ReleaseInFinallyCountsAsTeardown;
    [Test]
    procedure LocalControlIsSilent;
    /// <summary>Die gemerkte alte Fensterprozedur zählt auch aus GetWindowLong(Ptr)A und -W.</summary>
    [Test]
    procedure OldProcedureFromAnsiAndWideGetter;
    /// <summary>In einer .dpr oder Bibliothek stehen Routinen und Hauptblock ohne implementation.</summary>
    [Test]
    procedure HookInProgramFile;
    /// <summary>Exit(Wert) und die Zuweisung an den Funktionsnamen setzten in der Schutzroutine keinen Wert mehr.
    /// </summary>
    [Test]
    procedure GuardFixKeepsReturnValue;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Rules.Builtin.OpenTools.WindowsHook,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cGuardConfig = '{"rules": {"windows-hook-unsafe": {"guards": ["TAtlasGuard.Run(TAtlasFeature.Tracker, "]}}}';

/// <summary>Unit mit der Hook-Prozedur PickMouse (Rumpf AProc), TPicker.Start (Rumpf AStart) und weiteren
/// Routinen ARest; AFields kommen in die Klasse.</summary>
function PickerUnit(const AProc, AStart, AFields, ARest: string): string;
begin
  Result := 'unit U;'#10'interface'#10'uses'#10'  Winapi.Windows, Winapi.Messages;'#10'type'#10 +
    '  TPicker = class'#10'  private'#10'    FHook: HHOOK;'#10 + AFields + '  public'#10 +
    '    procedure Start;'#10'    procedure Pick(const APoint: TPoint);'#10'  end;'#10'var'#10 +
    '  GPicker: TPicker;'#10'implementation'#10 +
    'function PickMouse(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 +
    AProc + 'end;'#10'procedure TPicker.Pick(const APoint: TPoint);'#10'begin'#10'end;'#10 +
    'procedure TPicker.Start;'#10'begin'#10 + AStart + 'end;'#10 + ARest + 'end.';
end;

const
  cIssueProc = '  if ACode = HC_ACTION then'#10'    GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);'#10'  Result := 1;'#10;
  cStart = '  FHook := SetWindowsHookEx(WH_MOUSE_LL, @PickMouse, HInstance, 0);'#10;
  cDestroyDecl = '    destructor Destroy; override;'#10;
  cDestroy = 'destructor TPicker.Destroy;'#10'begin'#10'  if FHook <> 0 then'#10'    UnhookWindowsHookEx(FHook);'#10 +
    '  inherited;'#10'end;'#10;
  cGoodProc = '  if ACode = HC_ACTION then'#10'    TAtlasGuard.Run(TAtlasFeature.Tracker,'#10'      procedure'#10 +
    '      begin'#10'        GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);'#10'      end);'#10 +
    '  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;

function Count(const ASource: string; const AConfig: string = ''): Integer;
begin
  Result := Length(TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, ASource, AConfig));
end;

/// <summary>Befunde als Zeile: Meldung|…; '' ohne.</summary>
function Found(const ASource: string; const AConfig: string = ''): string;
begin
  Result := TRuleAssert.LineMessages(TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, ASource, AConfig));
end;

{ TWindowsHookUnsafeRuleTests }

procedure TWindowsHookUnsafeRuleTests.IssueExampleReportsAllThree;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, PickerUnit(cIssueProc, cStart, '', ''));
  Assert.AreEqual(3, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('windows-hook-unsafe', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Hook-Prozedur „PickMouse“ (WH_MOUSE_LL) ruft „GPicker.Pick“ außerhalb einer Exception-Grenze; ' +
    'eine Ausnahme läuft durch Windows zurück und kann die IDE beenden.', mFindings[0].Message);
  Assert.AreEqual(15, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('Hook-Prozedur „PickMouse“ ruft CallNextHookEx auf keinem Weg; andere Hooks der IDE bekommen ' +
    'die Nachricht nicht.', mFindings[1].Message);
  Assert.AreEqual(15, mFindings[1].Range.StartPos.Line);
  Assert.AreEqual('Hook „FHook“ aus SetWindowsHookEx wird beim Abbau von TPicker (Destruktor, BeforeDestruction, ' +
    'finalization) nicht mit UnhookWindowsHookEx gelöst; nach dem Entladen springt Windows in freigegebenen ' +
    'Speicher.', mFindings[2].Message);
  Assert.AreEqual(26, mFindings[2].Range.StartPos.Line);
end;

procedure TWindowsHookUnsafeRuleTests.FixedExampleIsSilent;
var
  mSource: string;
begin
  mSource := PickerUnit(cGoodProc, cStart, cDestroyDecl, cDestroy);
  Assert.AreEqual(0, Count(mSource, cGuardConfig));
  // Ohne die Option ist TAtlasGuard.Run ein gewöhnlicher Aufruf: nur die fehlende Grenze.
  Assert.AreEqual(1, Count(mSource));
end;

procedure TWindowsHookUnsafeRuleTests.UnhookInSameRoutineIsSilent;
const
  cLocal = 'procedure Messen;'#10'var'#10'  mHook: HHOOK;'#10'begin'#10 +
    '  mHook := SetWindowsHookEx(WH_KEYBOARD, @KeyProc, 0, GetCurrentThreadId);'#10'  try'#10'    Zaehlen;'#10 +
    '  finally'#10'    UnhookWindowsHookEx(mHook);'#10'  end;'#10'end;'#10;
  cKeyProc = 'function KeyProc(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 +
    '  Result := CallNextHookEx(0, ACode, AWParam, ALParam);'#10'end;'#10;
var
  mSource: string;
begin
  mSource := PickerUnit(cGoodProc, '', '', cKeyProc + cLocal);
  Assert.AreEqual(0, Count(mSource, cGuardConfig));
  // Feld, das dieselbe Routine wieder löst, ebenfalls still.
  mSource := PickerUnit(cGoodProc, cStart + '  try'#10'    Zaehlen;'#10'  finally'#10 +
    '    UnhookWindowsHookEx(FHook);'#10'  end;'#10, '', '');
  Assert.AreEqual(0, Count(mSource, cGuardConfig));
end;

procedure TWindowsHookUnsafeRuleTests.TryExceptAndGuardAreBoundaries;
const
  cTryAll = '  try'#10'    GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);'#10'  except'#10'    on E: Exception do'#10 +
    '      Log(E.Message);'#10'  end;'#10'  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;
  cTryConvert = '  try'#10'    GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);'#10'  except'#10 +
    '    on E: EConvertError do'#10'      Log(E.Message);'#10'  end;'#10 +
    '  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;
  cRaise = '  if ACode < 0 then'#10'    raise Exception.Create(''x'');'#10 +
    '  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;
begin
  Assert.AreEqual(0, Count(PickerUnit(cTryAll, cStart, cDestroyDecl, cDestroy)));
  // Nur EConvertError gefangen: Andere Ausnahmen laufen durch Windows.
  Assert.AreEqual(1, Count(PickerUnit(cTryConvert, cStart, cDestroyDecl, cDestroy)));
  Assert.AreEqual(1, Count(PickerUnit(cRaise, cStart, cDestroyDecl, cDestroy)));
  // Nur sichere Aufrufe (CallNextHookEx, eingebaute Routinen): still.
  Assert.AreEqual(0, Count(PickerUnit('  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10,
    cStart, cDestroyDecl, cDestroy)));
end;

procedure TWindowsHookUnsafeRuleTests.SwallowedMessageWithForwardingIsSilent;
const
  cSwallow = '  if (ACode = HC_ACTION) and (AWParam = WM_LBUTTONDOWN) then'#10'    Exit(1);'#10 +
    '  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;
begin
  Assert.AreEqual(0, Count(PickerUnit(cSwallow, cStart, cDestroyDecl, cDestroy)));
  // Kein Weg leitet weiter: gemeldet.
  Assert.AreEqual(1, Count(PickerUnit('  Result := 1;'#10, cStart, cDestroyDecl, cDestroy)));
end;

procedure TWindowsHookUnsafeRuleTests.TeardownThroughCalledRoutines;
const
  cUnitVar = 'var'#10'  PickHook: HHOOK;'#10;
  cUnhook = 'procedure Unhook;'#10'begin'#10'  if PickHook <> 0 then'#10'    UnhookWindowsHookEx(PickHook);'#10 +
    '  PickHook := 0;'#10'end;'#10;
  cCancel = 'procedure TPicker.Cancel;'#10'begin'#10'  Unhook;'#10'end;'#10;
  cDestroyCancel = 'destructor TPicker.Destroy;'#10'begin'#10'  Cancel;'#10'  inherited;'#10'end;'#10;
  cStartVar = '  PickHook := SetWindowsHookEx(WH_MOUSE_LL, @PickMouse, HInstance, 0);'#10;
  cDecls = '    destructor Destroy; override;'#10'    procedure Cancel;'#10;
var
  mSource: string;
begin
  // Destroy → Cancel → Unhook → UnhookWindowsHookEx(PickHook): gelöst.
  mSource := PickerUnit(cGoodProc, cStartVar, cDecls, cUnitVar + cUnhook + cCancel + cDestroyCancel);
  Assert.AreEqual('', Found(mSource, cGuardConfig));
  // Ohne Destruktor, aber über finalization (nur mit initialization erlaubt).
  mSource := PickerUnit(cGoodProc, cStartVar, '', cUnitVar + cUnhook + 'initialization'#10'finalization'#10 +
    '  Unhook;'#10);
  Assert.AreEqual('', Found(mSource, cGuardConfig));
  // Unhook wird nur aus Start-fremden Routinen gerufen, die kein Abbau sind: gemeldet.
  mSource := PickerUnit(cGoodProc, cStartVar, '    procedure Cancel;'#10, cUnitVar + cUnhook + cCancel);
  Assert.AreEqual(1, Count(mSource, cGuardConfig));
end;

procedure TWindowsHookUnsafeRuleTests.TeardownOption;
const
  cStop = 'procedure TPicker.Stop;'#10'begin'#10'  UnhookWindowsHookEx(FHook);'#10'end;'#10;
var
  mSource: string;
begin
  mSource := PickerUnit(cGoodProc, cStart, '    procedure Stop;'#10, cStop);
  Assert.AreEqual(1, Count(mSource, cGuardConfig));
  Assert.AreEqual(0, Count(mSource,
    '{"rules": {"windows-hook-unsafe": {"guards": ["TAtlasGuard.Run"], "teardown": ["TPicker.Stop"]}}}'));
  Assert.AreEqual(0, Count(mSource,
    '{"rules": {"windows-hook-unsafe": {"guards": ["TAtlasGuard.Run"], "teardown": ["St*"]}}}'));
end;

procedure TWindowsHookUnsafeRuleTests.RawWindowProcedure;
const
  cHead = 'unit U;'#10'interface'#10'uses'#10'  Winapi.Windows, Winapi.Messages;'#10'type'#10 +
    '  TSub = class'#10'  private'#10'    FWnd: HWND;'#10'  public'#10'    procedure Attach(AWnd: HWND);'#10;
  cProcBad = 'function SubProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10 +
    'begin'#10'  Melden(AMsg);'#10'  Result := 0;'#10'end;'#10;
  cProcGood = 'function SubProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10 +
    'begin'#10'  Result := CallWindowProc(OldProc, AWnd, AMsg, AWParam, ALParam);'#10'end;'#10;
  cAttach = 'procedure TSub.Attach(AWnd: HWND);'#10'begin'#10'  FWnd := AWnd;'#10 +
    '  OldProc := Pointer(SetWindowLongPtr(AWnd, GWLP_WNDPROC, LONG_PTR(@SubProc)));'#10'end;'#10;
  cRestore = 'destructor TSub.Destroy;'#10'begin'#10 +
    '  SetWindowLongPtr(FWnd, GWLP_WNDPROC, LONG_PTR(OldProc));'#10'  inherited;'#10'end;'#10;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, cHead + '  end;'#10'implementation'#10 +
    'var'#10'  OldProc: Pointer;'#10 + cProcBad + cAttach + 'end.');
  Assert.AreEqual(3, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Fensterprozedur „SubProc“ (GWLP_WNDPROC) ruft „Melden“ außerhalb einer Exception-Grenze; ' +
    'eine Ausnahme läuft durch Windows zurück und kann die IDE beenden.', mFindings[0].Message);
  Assert.AreEqual('Fensterprozedur „SubProc“ gibt die Nachricht auf keinem Weg weiter (alte Fensterprozedur, ' +
    'CallWindowProc, DefWindowProc oder inherited); das Fenster und andere Erweiterungen bekommen sie nicht.',
    mFindings[1].Message);
  Assert.AreEqual('Fensterprozedur von „AWnd“ wird beim Abbau von TSub (Destruktor, BeforeDestruction, ' +
    'finalization) nicht zurückgesetzt; nach dem Entladen ruft Windows freigegebenen Code.', mFindings[2].Message);
  Assert.AreEqual(0, Count(cHead + '    destructor Destroy; override;'#10'  end;'#10'implementation'#10 +
    'var'#10'  OldProc: Pointer;'#10 + cProcGood + cAttach + cRestore + 'end.'));
end;

procedure TWindowsHookUnsafeRuleTests.ForeignWindowProcAssignment;
const
  cHead = 'unit U;'#10'interface'#10'uses'#10'  Winapi.Messages, Vcl.Controls, Vcl.StdCtrls;'#10'type'#10 +
    '  TWatcher = class'#10'  private'#10'    FEdit: TEdit;'#10'    FOld: TWndMethod;'#10 +
    '    procedure EditProc(var AMessage: TMessage);'#10'  public'#10'    constructor Create(AEdit: TEdit);'#10;
  cCreate = 'constructor TWatcher.Create(AEdit: TEdit);'#10'begin'#10'  inherited Create;'#10'  FEdit := AEdit;'#10 +
    '  FOld := FEdit.WindowProc;'#10'  FEdit.WindowProc := EditProc;'#10'end;'#10;
  cProcBad = 'procedure TWatcher.EditProc(var AMessage: TMessage);'#10'begin'#10'  Zaehlen(AMessage.Msg);'#10 +
    'end;'#10;
  cProcGood = 'procedure TWatcher.EditProc(var AMessage: TMessage);'#10'begin'#10'  Zaehlen(AMessage.Msg);'#10 +
    '  FOld(AMessage);'#10'end;'#10;
  cDestroy = 'destructor TWatcher.Destroy;'#10'begin'#10'  FEdit.WindowProc := FOld;'#10'  inherited;'#10'end;'#10;
var
  mFindings: TArray<TRuleFinding>;
begin
  // VCL fängt Ausnahmen aus WindowProc selbst (MainWndProc): keine Meldung zur Grenze, nur Kette und Abbau.
  mFindings := TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, cHead + '  end;'#10'implementation'#10 +
    cCreate + cProcBad + 'end.');
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.Contains(TRuleAssert.LineMessages(mFindings), 'Fensterprozedur „EditProc“ gibt die Nachricht auf keinem ' +
    'Weg weiter');
  Assert.Contains(TRuleAssert.LineMessages(mFindings), 'Fensterprozedur von „FEdit“ wird beim Abbau von TWatcher ' +
    '(Destruktor, BeforeDestruction, finalization) nicht zurückgesetzt');
  Assert.AreEqual(0, Count(cHead + '    destructor Destroy; override;'#10'  end;'#10'implementation'#10 +
    cCreate + cProcGood + cDestroy + 'end.'));
  // Weitergabe der Nachricht an eine andere Routine (die selbst weiterleitet) zählt als Weiterleitung.
  Assert.AreEqual(0, Count(cHead + '    destructor Destroy; override;'#10'  end;'#10'implementation'#10 +
    cCreate + StringReplace(cProcGood, '  FOld(AMessage);', '  CallOld(AMessage);', []) + cDestroy + 'end.'));
end;

procedure TWindowsHookUnsafeRuleTests.OwnControlIsSilent;
const
  cOwn = 'unit U;'#10'interface'#10'uses'#10'  Winapi.Messages, Vcl.Controls;'#10'type'#10 +
    '  TMyEdit = class(TWinControl)'#10'  protected'#10'    procedure WndProc(var AMessage: TMessage); override;'#10 +
    '    procedure MyProc(var AMessage: TMessage);'#10'  public'#10'    constructor Create(AOwner: TComponent); ' +
    'override;'#10'  end;'#10'implementation'#10'constructor TMyEdit.Create(AOwner: TComponent);'#10'begin'#10 +
    '  inherited;'#10'  WindowProc := MyProc;'#10'end;'#10 +
    'procedure TMyEdit.MyProc(var AMessage: TMessage);'#10'begin'#10'  Zaehlen;'#10'end;'#10 +
    'procedure TMyEdit.WndProc(var AMessage: TMessage);'#10'begin'#10'  Zaehlen;'#10'  inherited;'#10'end;'#10'end.';
begin
  TRuleAssert.Silent(TWindowsHookUnsafeRule.Create, cOwn);
end;

procedure TWindowsHookUnsafeRuleTests.GuardFixWrapsBody;
const
  cProc = '  if ACode = HC_ACTION then'#10'    GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);'#10 +
    '  CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := PickerUnit(cProc, cStart, cDestroyDecl, cDestroy);
  mFindings := TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, mSource,
    '{"rules": {"windows-hook-unsafe": {"guards": ["TAtlasGuard.Run(TAtlasFeature.Tracker, "]}}}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('Rumpf über TAtlasGuard.Run laufen lassen', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.Contains(mFixed, 'begin'#10'  TAtlasGuard.Run(TAtlasFeature.Tracker,'#10'    procedure'#10'    begin'#10 +
    '      if ACode = HC_ACTION then'#10'        GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);'#10 +
    '      CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10'    end);'#10'end;');
  Assert.AreEqual(0, Count(mFixed, cGuardConfig));
end;

procedure TWindowsHookUnsafeRuleTests.PointerCastIsNoRisk;
const
  cProc = '  if (ACode = HC_ACTION) and (PCWPStruct(ALParam).message = WM_SIZE) then'#10'    Inc(GCount);'#10 +
    '  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;
begin
  // PCWPStruct(…) ist eine Zeigerumwandlung (Name nach Konvention P…), kein Aufruf, der werfen kann.
  Assert.AreEqual('', Found(PickerUnit(cProc, cStart, cDestroyDecl, cDestroy)));
end;

procedure TWindowsHookUnsafeRuleTests.ReleaseInFinallyCountsAsTeardown;
const
  cHelpers = 'var'#10'  CountHook: HHOOK;'#10'procedure StartCounting;'#10'begin'#10 +
    '  CountHook := SetWindowsHookEx(WH_CALLWNDPROC, @PickMouse, 0, GetCurrentThreadId);'#10'end;'#10 +
    'procedure StopCounting;'#10'begin'#10'  UnhookWindowsHookEx(CountHook);'#10'  CountHook := 0;'#10'end;'#10;
  cGuarded = 'procedure Messen;'#10'begin'#10'  StartCounting;'#10'  try'#10'    Zaehlen;'#10'  finally'#10 +
    '    StopCounting;'#10'  end;'#10'end;'#10;
  cPlain = 'procedure Messen;'#10'begin'#10'  StartCounting;'#10'  Zaehlen;'#10'  StopCounting;'#10'end;'#10;
begin
  // StopCounting läuft in einem finally-Block: Der Hook wird sicher gelöst.
  Assert.AreEqual('', Found(PickerUnit(cGoodProc, '', '', cHelpers + cGuarded), cGuardConfig));
  // Ohne finally (und ohne Destruktor oder finalization) bleibt der Hook nach einer Ausnahme hängen.
  Assert.AreEqual(1, Count(PickerUnit(cGoodProc, '', '', cHelpers + cPlain), cGuardConfig));
end;

procedure TWindowsHookUnsafeRuleTests.LocalControlIsSilent;
const
  cSource = 'unit U;'#10'interface'#10'uses'#10'  Winapi.Messages, Vcl.Controls;'#10'type'#10 +
    '  TRecorder = class'#10'  public'#10'    Old: TWndMethod;'#10'    procedure Handle(var AMessage: TMessage);'#10 +
    '  end;'#10'implementation'#10'procedure TRecorder.Handle(var AMessage: TMessage);'#10'begin'#10 +
    '  Old(AMessage);'#10'end;'#10'procedure Pruefen(ARecorder: TRecorder);'#10'var'#10'  mControl: TControl;'#10 +
    'begin'#10'  mControl := TControl.Create(nil);'#10'  try'#10'    ARecorder.Old := mControl.WindowProc;'#10 +
    '    mControl.WindowProc := ARecorder.Handle;'#10'  finally'#10'    mControl.Free;'#10'  end;'#10'end;'#10'end.';
begin
  // Das Steuerelement lebt nur in der Routine: Zurücksetzen beim Abbau ist nicht nötig.
  Assert.AreEqual('', Found(cSource));
end;

procedure TWindowsHookUnsafeRuleTests.OldProcedureFromAnsiAndWideGetter;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TSub = class'#10'  private'#10'    FWnd: HWND;'#10 +
    '    FOld: Pointer;'#10'  public'#10'    constructor Create(AWnd: HWND);'#10 +
    '    destructor Destroy; override;'#10'  end;'#10'implementation'#10 +
    'function SubProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 +
    '  Result := DefWindowProc(AWnd, AMsg, AWParam, ALParam);'#10'end;'#10 +
    'constructor TSub.Create(AWnd: HWND);'#10'begin'#10'  FWnd := AWnd;'#10 +
    '  FOld := Pointer(GetWindowLong%0:s(FWnd, GWLP_WNDPROC));'#10 +
    '  SetWindowLong%0:s(FWnd, GWLP_WNDPROC, NativeInt(@SubProc));'#10'end;'#10'destructor TSub.Destroy;'#10 +
    'begin'#10'  SetWindowLong%0:s(FWnd, GWLP_WNDPROC, NativeInt(FOld));'#10'  inherited;'#10'end;'#10'end.';
var
  mSuffix: string;
begin
  for mSuffix in TArray<string>.Create('', 'A', 'W', 'Ptr', 'PtrA', 'PtrW') do
  begin
    Assert.AreEqual('', Found(Format(cSource, [mSuffix])), 'GetWindowLong' + mSuffix);
  end;
end;

procedure TWindowsHookUnsafeRuleTests.HookInProgramFile;
const
  cSource = '%0:s App;'#10'uses'#10'  Winapi.Windows;'#10'var'#10'  GHook: HHOOK;'#10'  GCount: Integer;'#10 +
    'procedure Zaehle;'#10'begin'#10'  Inc(GCount);'#10'end;'#10 +
    'function LowProc(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 +
    '  if ACode = HC_ACTION then'#10'    Zaehle;'#10'  Result := %1:s;'#10'end;'#10 +
    'begin'#10'  GHook := SetWindowsHookEx(WH_KEYBOARD_LL, @LowProc, 0, 0);'#10'  Loop;'#10'%2:send.';
  cNext = 'CallNextHookEx(GHook, ACode, AWParam, ALParam)';
  cRelease = '  UnhookWindowsHookEx(GHook);'#10;
var
  mKind: string;
begin
  for mKind in TArray<string>.Create('program', 'library') do
  begin
    // Zaehle wirft nicht: Auch Hilfsroutinen der Datei bewertet die Regel.
    Assert.AreEqual('', Found(Format(cSource, [mKind, cNext, cRelease])), mKind + ' gelöst');
    Assert.Contains(Found(Format(cSource, [mKind, '0', cRelease])), 'CallNextHookEx auf keinem Weg', mKind);
    Assert.Contains(Found(Format(cSource, [mKind, cNext, ''])), 'nicht mit UnhookWindowsHookEx', mKind);
  end;
end;

procedure TWindowsHookUnsafeRuleTests.GuardFixKeepsReturnValue;

  function FixCount(const AProc: string): Integer;
  var
    mFindings: TArray<TRuleFinding>;
  begin
    mFindings := TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, PickerUnit(AProc, cStart, cDestroyDecl,
      cDestroy), cGuardConfig);
    Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
    Result := Length(mFindings[0].Fixes);
  end;

const
  cNext = 'CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam)';
begin
  Assert.AreEqual(0, FixCount('  if HandleKey(ACode) then'#10'    Exit(1);'#10'  Exit(' + cNext + ');'#10),
    'Exit(Wert)');
  Assert.AreEqual(0, FixCount('  HandleKey(ACode);'#10'  PickMouse := ' + cNext + ';'#10), 'Funktionsname := Wert');
  // Exit ohne Wert und Exit(Wert) einer anonymen Funktion im Rumpf bleiben in der Schutzroutine richtig.
  Assert.AreEqual(1, FixCount('  if HandleKey(ACode, function: Integer begin Exit(1); end) then'#10'    Exit;'#10'  ' +
    cNext + ';'#10), 'Exit ohne Wert');
end;

initialization
  TDUnitX.RegisterTestFixture(TWindowsHookUnsafeRuleTests);

end.

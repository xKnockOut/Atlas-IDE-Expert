unit Rules.Internals.Builtin.OpenTools.WindowsHook.Tests;

// Tests für windows-hook-unsafe (#4011): Hook-Prozedur ohne Exception-Grenze, ohne CallNextHookEx und ohne
// UnhookWindowsHookEx beim Abbau; Fensterprozeduren über SetWindowLongPtr und WindowProc eines fremden
// Steuerelements; Gegenbeispiele (in derselben Routine gelöst, eigenes Steuerelement mit inherited, Schutzroutine,
// try … except, gezielt verschluckte Nachricht), Abbau über aufgerufene Routinen und die Option teardown, eigene
// Steuerelemente eines Formulars, Weiterleitung über Methoden der Unit, MakeObjectInstance über ein Feld, sichere
// Windows-Aufrufe, Texte je Projektart sowie die Korrektur für fehlende Grenzen.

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
    /// <summary>Komponenten des eigenen Formulars und mit Create(Self) angelegte Kinder sterben mit der Klasse.
    /// </summary>
    [Test]
    procedure OwnedControlNeedsNoRestore;
    /// <summary>Fremd bleibt, was von außen kommt oder dessen Prozedur zu einem anderen Objekt gehört.</summary>
    [Test]
    procedure ForeignControlInOwnFieldIsReported;
    /// <summary>Von der IDE und vom Entladen sprechen die Meldungen nur, wo es das gibt.</summary>
    [Test]
    procedure MessagesFollowApplicationKind;
    [Test]
    procedure ForwardingThroughMethodOfUnit;
    [Test]
    procedure ForwardingOutsideUnitNeedsAllParameters;
    [Test]
    procedure RawWindowProcedureHandsOver;
    /// <summary>FInstance := MakeObjectInstance(SubProc) führt zu SubProc, auch wenn mehrere Klassen das Feld so
    /// nennen.</summary>
    [Test]
    procedure ObjectInstanceInFieldIsChecked;
    /// <summary>Result := GHook.HandleHook(…) ist der ganze Rumpf: Der Aufruf braucht eine Grenze, hier oder in der
    /// Methode.</summary>
    [Test]
    procedure OnlyAssignmentNeedsBoundary;
    [Test]
    procedure WindowsCallsDoNotThrow;
    [Test]
    procedure SecondControlNotRestored;
    /// <summary>Umwandlungen in Ganzzahl- und Handle-Typen der Windows-API werfen nicht.</summary>
    [Test]
    procedure WindowsTypeCastsDoNotThrow;
    /// <summary>#4335: Komponenten eines Basisformulars aus einer anderen Unit sterben ebenso mit dem Formular.
    /// </summary>
    [Test]
    procedure InheritedControlNeedsNoRestore;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin.OpenTools.WindowsHook,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Severity.Contract;

const
  cGuardConfig = '{"rules": {"windows-hook-unsafe": {"guards": ["TAtlasGuard.Run(TAtlasFeature.Tracker, "]}}}';

/// <summary>Unit mit der Hook-Prozedur PickMouse (Rumpf AProc), TPicker.Start (Rumpf AStart) und weiteren
/// Routinen ARest; AFields kommen in die Klasse. TPicker.Pick ruft eine Routine einer anderen Unit, kann also
/// werfen.</summary>
function PickerUnit(const AProc, AStart, AFields, ARest: string): string;
begin
  Result := 'unit U;'#10'interface'#10'uses'#10'  Winapi.Windows, Winapi.Messages;'#10'type'#10 +
    '  TPicker = class'#10'  private'#10'    FHook: HHOOK;'#10 + AFields + '  public'#10 +
    '    procedure Start;'#10'    procedure Pick(const APoint: TPoint);'#10'  end;'#10'var'#10 +
    '  GPicker: TPicker;'#10'implementation'#10 +
    'function PickMouse(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 +
    AProc + 'end;'#10'procedure TPicker.Pick(const APoint: TPoint);'#10'begin Zaehlen;'#10'end;'#10 +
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

/// <summary>Formular mit den Deklarationen AFields, das in FormCreate (Rumpf AInstall) ein Steuerelement
/// abfängt.</summary>
function FormUnit(const AClass, AFields, AInstall: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TMainForm = ' + AClass + #10 + AFields +
    '    procedure FormCreate(Sender: TObject);'#10'  private'#10'    FOld: TWndMethod;'#10 +
    '    FHandler: TMemoHandler;'#10'    FMemo: TMemo;'#10'    procedure MemoProc(var Message: TMessage);'#10 +
    '  end;'#10'implementation'#10'procedure TMainForm.FormCreate(Sender: TObject);'#10'begin'#10 + AInstall +
    'end;'#10'procedure TMainForm.MemoProc(var Message: TMessage);'#10'begin'#10 +
    '  if Message.Msg <> WM_PASTE then'#10'    FOld(Message);'#10'end;'#10'end.';
end;

const
  cMemo = '    Memo1, Memo2: TMemo;'#10;
  cHookMemo = '  FOld := Memo1.WindowProc;'#10'  Memo1.WindowProc := MemoProc;'#10;
  cHookOwn = '  FOld := FMemo.WindowProc;'#10'  Self.FMemo.WindowProc := MemoProc;'#10;
  cNotRestored = 'nicht zurückgesetzt';

procedure TWindowsHookUnsafeRuleTests.OwnedControlNeedsNoRestore;
begin
  Assert.AreEqual('', Found(FormUnit('class(TForm)', cMemo, cHookMemo)), 'Abschnitt ohne Sichtbarkeit');
  Assert.AreEqual('', Found(FormUnit('class(TForm)', '  published'#10 + cMemo, cHookMemo)), 'published');
  Assert.AreEqual('', Found(FormUnit('class(TForm)', '', '  FMemo := TMemo.Create(Self);'#10 + cHookOwn)),
    'Create(Self)');
end;

/// <summary>Befunde des Formulars TMainForm = class(TBaseForm) mit dem Steuerelement Memo1 aus Base.pas; AVisibility
/// steht dort vor dem Feld.</summary>
function FoundInherited(const AVisibility, AAncestor: string; AReadable: Boolean = True): string;
var
  mContext: TRuleContext;
  mBase: string;
begin
  mBase := 'unit Base;'#10'interface'#10'type'#10'  TBaseForm = class' + AAncestor + #10 + AVisibility + cMemo +
    '  end;'#10'implementation'#10'end.';
  mContext := Default(TRuleContext);
  mContext.RelativePath := 'U.pas';
  mContext.Index := TSymbolIndex.Create;
  mContext.Index.AddUnit(TIndexExtractor.ExtractText(mBase, 'Base.pas', nil, nil, True));
  mContext.Text := FormUnit('class(TBaseForm)', '', cHookMemo).Replace('interface'#10, 'interface'#10'uses'#10 +
    '  Base;'#10);
  if AReadable then
  begin
    mContext.ReadFile :=
      function(const AName: string; out AData: TBytes): Boolean
      begin
        Result := SameText(AName, 'Base.pas');
        AData := TEncoding.UTF8.GetBytes(mBase);
      end;
  end;
  Result := TRuleAssert.LineMessages(TRuleAssert.ContextFindings(TWindowsHookUnsafeRule.Create, mContext, ''));
end;

procedure TWindowsHookUnsafeRuleTests.InheritedControlNeedsNoRestore;
begin
  Assert.AreEqual('', FoundInherited('', '(TForm)'), 'Abschnitt ohne Sichtbarkeit');
  Assert.AreEqual('', FoundInherited('  published'#10, '(TForm)'), 'published');
  Assert.Contains(FoundInherited('  public'#10, '(TForm)'), cNotRestored, 'public');
  Assert.Contains(FoundInherited('', ''), cNotRestored, 'keine Komponente');
  Assert.AreEqual('', FoundInherited('  public'#10, '(TForm)', False), 'Unit des Vorfahren nicht lesbar');
  Assert.Contains(FoundInherited('  protected'#10, '(TForm)', False), cNotRestored, 'protected');
end;

procedure TWindowsHookUnsafeRuleTests.ForeignControlInOwnFieldIsReported;
begin
  // Eine Klasse ohne Streaming bekommt ihre Felder nicht aus einer .dfm, auch wenn sie vorn stehen.
  Assert.Contains(Found(FormUnit('class', cMemo, cHookMemo)), cNotRestored, 'keine Komponente');
  Assert.Contains(Found(FormUnit('class(TForm)', '  public'#10 + cMemo, cHookMemo)), cNotRestored, 'public');
  Assert.Contains(Found(FormUnit('class(TForm)', cMemo, '  Memo1 := Sender as TMemo;'#10 + cHookMemo)),
    cNotRestored, 'zugewiesen');
  Assert.Contains(Found(FormUnit('class(TForm)', '', '  FMemo := TMemo.Create(Self);'#10'  FMemo := GMemo;'#10 +
    cHookOwn)), cNotRestored, 'angelegt und ersetzt');
  Assert.Contains(Found(FormUnit('class(TForm)', '', '  FMemo := TMemo.Create(nil);'#10 + cHookOwn)), cNotRestored,
    'ohne Besitzer');
  // FHandler kann vor dem Steuerelement freigegeben werden.
  Assert.Contains(Found(FormUnit('class(TForm)', cMemo, '  FHandler.Old := Memo1.WindowProc;'#10 +
    '  Memo1.WindowProc := FHandler.Proc;'#10)), cNotRestored, 'Prozedur eines anderen Objekts');
  // Der Parameter verdeckt das Feld.
  Assert.Contains(Found(StringReplace(FormUnit('class(TForm)', cMemo, cHookMemo), 'Sender: TObject',
    'Memo1: TMemo', [rfReplaceAll])), cNotRestored, 'Parameter');
end;

procedure TWindowsHookUnsafeRuleTests.MessagesFollowApplicationKind;

  function FoundIn(const ASource: string; AKind: TApplicationKind): string;
  begin
    Result := TRuleAssert.LineMessages(TRuleAssert.ApplicationFindings(TWindowsHookUnsafeRule.Create, ASource,
      AKind));
  end;

var
  mSource, mText: string;
begin
  mSource := PickerUnit(cIssueProc, cStart, '', '');
  mText := FoundIn(mSource, TApplicationKind.Gui);
  Assert.Contains(mText, 'kann das Programm beenden');
  Assert.Contains(mText, 'andere Hooks bekommen die Nachricht nicht');
  Assert.Contains(mText, 'gelöst; der Hook ruft seine Prozedur weiter');
  Assert.IsFalse(mText.Contains('IDE'), mText);
  Assert.IsFalse(mText.Contains('Entladen'), mText);
  mText := FoundIn(FormUnit('class(TForm)', '', '  FMemo := GMemo;'#10 + cHookOwn), TApplicationKind.Gui);
  Assert.Contains(mText, 'zurückgesetzt; das Fenster ruft sie weiter');
  mText := FoundIn(mSource, TApplicationKind.Library_);
  Assert.Contains(mText, 'kann das Programm beenden');
  Assert.Contains(mText, 'nach dem Entladen springt Windows');
  // Package und unbekanntes Projekt: wie bisher.
  Assert.AreEqual(Found(mSource), FoundIn(mSource, TApplicationKind.Package));
  Assert.Contains(FoundIn(mSource, TApplicationKind.Package), 'andere Hooks der IDE');
end;

/// <summary>Unit mit der Hook-Prozedur KeyProc (Rumpf ABody), dem Objekt GHook: TKeyHook und weiteren Routinen
/// ARest; der Hook wird in finalization gelöst.</summary>
function KeyUnit(const ABody, ARest: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TKeyHook = class'#10'  public'#10 +
    '    function HandleHook(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT;'#10'  end;'#10 +
    '  TOther = class'#10'  public'#10 +
    '    function HandleHook(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT;'#10'  end;'#10 +
    'implementation'#10'var'#10'  GHandle: HHOOK;'#10'  GHook: TKeyHook;'#10 +
    'function KeyProc(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 + ABody +
    'end;'#10 + ARest + 'procedure Start;'#10'begin'#10 +
    '  GHandle := SetWindowsHookEx(WH_KEYBOARD, @KeyProc, 0, GetCurrentThreadId);'#10'end;'#10 +
    'initialization'#10'finalization'#10'  UnhookWindowsHookEx(GHandle);'#10'end.';
end;

/// <summary>Methode HandleHook der Klasse AClass mit dem Rumpf ABody.</summary>
function HandleHook(const AClass, ABody: string): string;
begin
  Result := 'function ' + AClass + '.HandleHook(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT;'#10 +
    'begin'#10 + ABody + 'end;'#10;
end;

const
  cHandOver = '  Result := GHook.HandleHook(ACode, AWParam, ALParam);'#10;
  cNextHook = '  Result := CallNextHookEx(GHandle, ACode, AWParam, ALParam);'#10;
  cNoForward = 'CallNextHookEx auf keinem Weg';
  cNoBoundary = 'außerhalb einer Exception-Grenze';

procedure TWindowsHookUnsafeRuleTests.ForwardingThroughMethodOfUnit;
const
  cSteps = 'function Next%0:d(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT;'#10'begin'#10 +
    '  Result := %1:s;'#10'end;'#10;
begin
  Assert.AreEqual('', Found(KeyUnit(cHandOver, HandleHook('TKeyHook', cNextHook))), 'Methode leitet weiter');
  Assert.Contains(Found(KeyUnit(cHandOver, HandleHook('TKeyHook', '  Result := 0;'#10))), cNoForward,
    'Methode leitet nicht weiter');
  // Der Typ von GHook steht in der Unit: Die gleichnamige Methode einer anderen Klasse zählt nicht.
  Assert.Contains(Found(KeyUnit(cHandOver, HandleHook('TKeyHook', '  Result := 0;'#10) + HandleHook('TOther',
    cNextHook))), cNoForward, 'andere Klasse');
  // Freie Routinen und Kreise.
  Assert.AreEqual('', Found(KeyUnit('  Result := Next1(ACode, AWParam, ALParam);'#10,
    Format(cSteps, [1, 'Next2(ACode, AWParam, ALParam)']) +
    Format(cSteps, [2, 'CallNextHookEx(GHandle, ACode, AWParam, ALParam)']))), 'zwei Ebenen');
  Assert.Contains(Found(KeyUnit('  Result := Next1(ACode, AWParam, ALParam);'#10,
    Format(cSteps, [1, 'Next2(ACode, AWParam, ALParam)']) +
    Format(cSteps, [2, 'Next1(ACode, AWParam, ALParam)']))), cNoForward, 'Kreis');
end;

procedure TWindowsHookUnsafeRuleTests.ForwardingOutsideUnitNeedsAllParameters;
begin
  // Rumpf in einer anderen Unit: Mit allen drei Werten kann sie weiterleiten, ohne sie nicht.
  Assert.IsFalse(Found(KeyUnit('  Result := GRemote.HandleHook(ACode, AWParam, ALParam);'#10, '')).Contains(
    cNoForward), 'alle Werte');
  Assert.Contains(Found(KeyUnit('  GRemote.KeyDown(AWParam);'#10'  Result := 0;'#10, '')), cNoForward, 'nur wParam');
  Assert.Contains(Found(KeyUnit('  PostMessage(GWnd, ACode, AWParam, ALParam);'#10'  Result := 0;'#10, '')),
    cNoForward, 'PostMessage gibt die Nachricht nicht an die Kette');
end;

procedure TWindowsHookUnsafeRuleTests.RawWindowProcedureHandsOver;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TSub = class'#10'  public'#10 +
    '    function Handle(AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT;'#10'  end;'#10'implementation'#10 +
    'var'#10'  OldProc: Pointer;'#10'  GSub: TSub;'#10 +
    'function SubProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 +
    '  Result := %0:s(%1:sAMsg, AWParam, ALParam);'#10'end;'#10 +
    'function TSub.Handle(AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT;'#10'begin'#10 +
    '  Result := %2:s;'#10'end;'#10'procedure Attach(AWnd: HWND);'#10'begin'#10 +
    '  OldProc := Pointer(SetWindowLongPtr(AWnd, GWLP_WNDPROC, LONG_PTR(@SubProc)));'#10'end;'#10'end.';
  cNoWindowForward = 'gibt die Nachricht auf keinem Weg weiter';
begin
  Assert.IsFalse(Found(Format(cSource, ['GSub.Handle', '', 'CallWindowProc(OldProc, GWnd, AMsg, AWParam, ALParam)']))
    .Contains(cNoWindowForward), 'Methode leitet weiter');
  Assert.Contains(Found(Format(cSource, ['GSub.Handle', '', '0'])), cNoWindowForward, 'Methode leitet nicht weiter');
  Assert.IsFalse(Found(Format(cSource, ['GRemote.Process', '', '0'])).Contains(cNoWindowForward), 'andere Unit');
  Assert.Contains(Found(Format(cSource, ['SendMessage', 'GWnd, ', '0'])), cNoWindowForward, 'anderes Fenster');
end;

procedure TWindowsHookUnsafeRuleTests.ObjectInstanceInFieldIsChecked;

  /// <summary>Klasse AName, deren Fensterprozedur AProc über das Feld FInstance eingesetzt wird.</summary>
  function SubClass(const AName, AProc, ABody: string): string;
  begin
    Result := 'constructor ' + AName + '.Create(AWnd: HWND);'#10'begin'#10'  FWnd := AWnd;'#10 +
      '  FInstance := MakeObjectInstance(' + AProc + ');'#10 +
      '  FOld := Pointer(SetWindowLongPtr(FWnd, GWLP_WNDPROC, NativeInt(FInstance)));'#10'end;'#10'destructor ' +
      AName + '.Destroy;'#10'begin'#10'  SetWindowLongPtr(FWnd, GWLP_WNDPROC, NativeInt(FOld));'#10 +
      '  FreeObjectInstance(FInstance);'#10'  inherited;'#10'end;'#10'procedure ' + AName + '.' + AProc +
      '(var AMessage: TMessage);'#10'begin'#10 + ABody + 'end;'#10;
  end;

  function InstanceUnit(const ARoutines: string): string;
  begin
    Result := 'unit U;'#10'interface'#10'type'#10'  TSub = class'#10'  private'#10'    FWnd: HWND;'#10 +
      '    FInstance, FOld: Pointer;'#10'  end;'#10'  TSecond = class'#10'  private'#10'    FWnd: HWND;'#10 +
      '    FInstance, FOld: Pointer;'#10'  end;'#10'implementation'#10 + ARoutines + 'end.';
  end;

const
  cGood = '  AMessage.Result := CallWindowProc(FOld, FWnd, AMessage.Msg, AMessage.WParam, AMessage.LParam);'#10;
var
  mText: string;
begin
  mText := Found(InstanceUnit(SubClass('TSub', 'SubProc', '  raise EAbort.Create(''x'');'#10)));
  Assert.Contains(mText, '„SubProc“ (GWLP_WNDPROC) löst ' + cNoBoundary, 'Grenze');
  Assert.Contains(mText, '„SubProc“ gibt die Nachricht auf keinem Weg weiter', 'Weiterleitung');
  Assert.AreEqual('', Found(InstanceUnit(SubClass('TSub', 'SubProc', cGood))), 'richtig gebaut');
  // Beide Klassen nennen ihr Feld FInstance: Jede führt zu ihrer eigenen Methode.
  mText := Found(InstanceUnit(SubClass('TSub', 'SubProc', cGood) + SubClass('TSecond', 'SecondProc',
    '  Zaehlen;'#10)));
  Assert.Contains(mText, '„SecondProc“');
  Assert.IsFalse(mText.Contains('„SubProc“'), mText);
end;

procedure TWindowsHookUnsafeRuleTests.OnlyAssignmentNeedsBoundary;
const
  cCaughtAll = '  try'#10'    Zaehlen;'#10'  except'#10'    GFailed := True;'#10'  end;'#10;
begin
  Assert.Contains(Found(KeyUnit('  Result := GRemote.HandleHook(ACode, AWParam, ALParam);'#10, '')),
    'ruft „GRemote.HandleHook“ ' + cNoBoundary, 'andere Unit');
  Assert.Contains(Found(KeyUnit(cHandOver, HandleHook('TKeyHook', '  Zaehlen;'#10 + cNextHook))),
    'ruft „GHook.HandleHook“ ' + cNoBoundary, 'Methode wirft');
  Assert.AreEqual('', Found(KeyUnit(cHandOver, HandleHook('TKeyHook', cNextHook))), 'Methode wirft nicht');
  // Die Grenze darf in der Methode stehen.
  Assert.AreEqual('', Found(KeyUnit(cHandOver, HandleHook('TKeyHook', cCaughtAll + cNextHook))), 'Methode fängt');
  // Ist der Typ des Empfängers unbekannt, sagt die gleichnamige Methode der Unit nichts.
  Assert.Contains(Found(KeyUnit('  Result := GRemote.HandleHook(ACode, AWParam, ALParam);'#10,
    HandleHook('TKeyHook', cCaughtAll + cNextHook))), 'ruft „GRemote.HandleHook“', 'Empfänger unbekannt');
end;

procedure TWindowsHookUnsafeRuleTests.WindowsCallsDoNotThrow;

  function Call(const ACall, ARest: string): string;
  begin
    Result := Found(KeyUnit('  if (ACode = HC_ACTION) and (GetKeyState(VK_CONTROL) < 0) then'#10'    ' + ACall +
      ';'#10 + cNextHook, ARest));
  end;

begin
  Assert.AreEqual('', Call('PostMessage(GWnd, WM_USER, AWParam, ALParam)', ''));
  Assert.AreEqual('', Call('Winapi.Windows.PostMessage(GWnd, WM_USER, AWParam, ALParam)', ''), 'mit Unit');
  Assert.AreEqual('', Found(KeyUnit('  GPressed := GetKeyState(VK_CONTROL) < 0;'#10 + cNextHook, '')),
    'nur Zuweisungen');
  // SendMessage läuft im Empfänger, meist im selben Thread; andere Ziele heißen nur gleich.
  Assert.Contains(Call('SendMessage(GWnd, WM_USER, AWParam, ALParam)', ''), 'ruft „SendMessage“');
  Assert.Contains(Call('GQueue.PostMessage(1)', ''), 'ruft „GQueue.PostMessage“');
  Assert.Contains(Call('SetEvent(1)', 'procedure SetEvent(AValue: Integer);'#10'begin'#10'  Zaehlen;'#10'end;'#10),
    'ruft „SetEvent“', 'eigene Routine');
end;

procedure TWindowsHookUnsafeRuleTests.SecondControlNotRestored;

  /// <summary>Zwei fremde Steuerelemente; AEditOld und AListOld nehmen die alten Prozeduren auf, ARestore steht im
  /// Destruktor.</summary>
  function WatcherUnit(const AEditOld, AListOld, ARestore: string): string;
  begin
    Result := 'unit U;'#10'interface'#10'type'#10'  TWatcher = class'#10'  private'#10 +
      '    FEdit, FList: TWinControl;'#10'    FOldEdit, FOldList: TWndMethod;'#10'  end;'#10'implementation'#10 +
      'constructor TWatcher.Create(AEdit, AList: TWinControl);'#10'begin'#10'  FEdit := AEdit;'#10 +
      '  FList := AList;'#10'  FOldEdit := ' + AEditOld + '.WindowProc;'#10'  FEdit.WindowProc := EditProc;'#10 +
      '  FOldList := ' + AListOld + '.WindowProc;'#10'  FList.WindowProc := ListProc;'#10'end;'#10 +
      'destructor TWatcher.Destroy;'#10'begin'#10 + ARestore + '  inherited;'#10'end;'#10 +
      'procedure TWatcher.EditProc(var AMessage: TMessage);'#10'begin'#10'  FOldEdit(AMessage);'#10'end;'#10 +
      'procedure TWatcher.ListProc(var AMessage: TMessage);'#10'begin'#10'  FOldList(AMessage);'#10'end;'#10'end.';
  end;

const
  cEditBack = '  FEdit.WindowProc := FOldEdit;'#10;
  cListBack = '  FList.WindowProc := FOldList;'#10;
  cRaw = 'unit U;'#10'interface'#10'implementation'#10'var'#10'  GOld1, GOld2: Pointer;'#10 +
    'function SubProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;'#10'begin'#10 +
    '  Result := DefWindowProc(AWnd, AMsg, AWParam, ALParam);'#10'end;'#10'procedure Attach;'#10'begin'#10 +
    '  GOld1 := Pointer(SetWindowLongPtr(GWnd1, GWLP_WNDPROC, LONG_PTR(@SubProc)));'#10 +
    '  GOld2 := Pointer(GetWindowLongPtr(GWnd2, GWLP_WNDPROC));'#10 +
    '  SetWindowLongPtr(GWnd2, GWLP_WNDPROC, LONG_PTR(@SubProc));'#10'end;'#10'initialization'#10'finalization'#10 +
    '  SetWindowLongPtr(GWnd1, GWLP_WNDPROC, LONG_PTR(%s));'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, WatcherUnit('FEdit', 'FList', cEditBack));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.Contains(mFindings[0].Message, '„FList“');
  Assert.AreEqual('', Found(WatcherUnit('FEdit', 'FList', cEditBack + cListBack)), 'beide zurückgesetzt');
  // Über den Parameter gemerkt: Welche Variable zu welchem Steuerelement gehört, ist nicht eindeutig.
  Assert.AreEqual('', Found(WatcherUnit('AEdit', 'AList', cEditBack)), 'nicht zuzuordnen');
  mFindings := TRuleAssert.Findings(TWindowsHookUnsafeRule.Create, Format(cRaw, ['GOld1']));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.Contains(mFindings[0].Message, '„GWnd2“');
  Assert.Contains(Found(Format(cRaw, ['GOld2'])), '„GWnd1“');
end;

procedure TWindowsHookUnsafeRuleTests.WindowsTypeCastsDoNotThrow;
var
  mType, mProc: string;
begin
  for mType in TArray<string>.Create('DWORD', 'UINT', 'LRESULT', 'WPARAM', 'LPARAM', 'HWND', 'LONG_PTR', 'UINT_PTR',
    'Longint', 'Int64', 'UInt64', 'THandle') do
  begin
    mProc := '  GLast := ' + mType + '(AWParam);'#10 +
      '  Result := CallNextHookEx(GPicker.FHook, ACode, AWParam, ALParam);'#10;
    Assert.AreEqual('', Found(PickerUnit(mProc, cStart, cDestroyDecl, cDestroy)), mType);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TWindowsHookUnsafeRuleTests);

end.

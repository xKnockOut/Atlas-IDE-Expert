unit Lsp.Adapters.Stepping.Tests;

// Befehle des Servers für den Debugger des Plugins, wie sie nach der Anmeldung laufen: Argumente (URI und Zeile ab 0),
// Antwort aus Dokument, Index und Dateien, Fehler bei falschen Argumenten. Die Regeln selbst prüfen die Tests der
// Features (Lsp.Internals.StepTargets, Lsp.Internals.StepFilter, …).

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.ShellPartBench;

type
  [TestFixture]
  TLspSteppingTests = class
  private
    FBench: TShellPartBench;
    /// <summary>Antwort von ACommand zur Zeile ALine von Kasse.pas; AMore sind weitere Argumente (",3") oder ''.
    /// </summary>
    function AtLine(const ACommand: string; ALine: Integer; const AMore: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StepTargetsNameCallsOfLine;
    /// <summary>Nach F7 steht der Halt oft in einer Datei, die der Editor noch nicht geöffnet hat.</summary>
    [Test]
    procedure StepFilterReadsUnopenedFile;
    [Test]
    procedure StepFilterCountsProjectUnits;
    [Test]
    procedure EnclosingConditionsExplainHalt;
    [Test]
    procedure UpcomingConditionsLookAhead;
    [Test]
    procedure ConditionBreakdownNamesPartsAndReasons;
    /// <summary>{$B+} gilt ab seiner Stelle, auch ohne Projekt.</summary>
    [Test]
    procedure ConditionBreakdownReadsLocalSwitch;
    [Test]
    procedure DebugVariablesNameLocalsAndClass;
    [Test]
    procedure RoutineParametersHaveTypes;
    [Test]
    procedure BreakpointCheckNamesReason;
    [Test]
    procedure WrongArgumentsAreErrors;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Internals.BreakpointCheck,
  Lsp.Internals.ConditionBreakdown,
  Lsp.Internals.DebugVariables,
  Lsp.Internals.EnclosingConditions,
  Lsp.Internals.RoutineParameters,
  Lsp.Internals.StepFilter,
  Lsp.Internals.StepTargets,
  Lsp.Internals.UpcomingConditions,
  Lsp.Adapters.Stepping,
  Shell.Composition.Refactorings.Services;

const
  cKasseFile = 'C:\P\Kasse.pas';
  cLagerFile = 'C:\P\Lager.pas';
  cLibraryFile = 'C:\Lib\Fremd.pas';
  cMissingFile = 'C:\P\Fehlt.pas';
  cGetterFile = 'C:\P\Getter.pas';
  cSchalterFile = 'C:\P\Schalter.pas';
  cGetterLine = 15;
  cConditionLine = 23;
  cCallLine = 25;

  // Zeilen ab 0; der Text gilt für jede Unit, %s ist ihr Name.
  cText =
    'unit %s;'#10 +                                            // 0
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '  private'#10 +
    '    FSumme: Integer;'#10 +                                // 5
    '    function GetSumme: Integer;'#10 +
    '  public'#10 +
    '    procedure Buche(AWert: Integer);'#10 +
    '    property Summe: Integer read GetSumme;'#10 +
    '  end;'#10 +                                              // 10
    'implementation'#10 +
    #10 +
    'function TKasse.GetSumme: Integer;'#10 +
    'begin'#10 +
    '  Result := FSumme;'#10 +                                 // 15
    'end;'#10 +
    #10 +
    'procedure TKasse.Buche(AWert: Integer);'#10 +
    'var'#10 +
    '  mNeu: Integer;'#10 +                                    // 20
    'begin'#10 +
    '  mNeu := 0;'#10 +
    '  if AWert > 0 then'#10 +
    '  begin'#10 +
    '    mNeu := Summe + AWert;'#10 +                          // 25
    '  end;'#10 +
    '  FSumme := mNeu;'#10 +
    'end;'#10 +
    'end.'#10;

{ TLspSteppingTests }

procedure TLspSteppingTests.Setup;
begin
  FBench := TShellPartBench.Create;
  FBench.OpenUnit(cKasseFile, Format(cText, ['Kasse']));
  FBench.AddUnit(cLagerFile, Format(cText, ['Lager']));
  FBench.UseFeature(TLspStepping.Create(BaseServices(FBench.Services)));
end;

procedure TLspSteppingTests.TearDown;
begin
  FreeAndNil(FBench);
end;

function TLspSteppingTests.AtLine(const ACommand: string; ALine: Integer; const AMore: string): string;
begin
  Result := FBench.Answer(ACommand, Format('%s,%d%s', [TShellPartBench.Uri(cKasseFile), ALine, AMore]));
end;

procedure TLspSteppingTests.StepTargetsNameCallsOfLine;
begin
  Assert.Contains(AtLine(TLspStepTargets.cCommand, cCallLine, ''), '"name":"GetSumme","container":"TKasse"');
  Assert.Contains(AtLine(TLspStepTargets.cCommand, cGetterLine, ''), '"calls":[]');
end;

procedure TLspSteppingTests.StepFilterReadsUnopenedFile;
var
  mOpened: string;
begin
  mOpened := AtLine(TLspStepFilter.cCommand, cGetterLine, '');
  Assert.Contains(mOpened, '"found":true,"name":"Kasse.TKasse.GetSumme","container":"TKasse"');
  Assert.Contains(mOpened, '"kinds":["getters","trivial"]');
  Assert.AreEqual(mOpened.Replace('Kasse.TKasse', 'Lager.TKasse'), FBench.Answer(TLspStepFilter.cCommand,
    Format('%s,%d', [TShellPartBench.Uri(cLagerFile), cGetterLine])));
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cRequestFailed), FBench.Answer(TLspStepFilter.cCommand,
    TShellPartBench.Uri(cMissingFile) + ',0'), 'nicht lesbar');
end;

procedure TLspSteppingTests.StepFilterCountsProjectUnits;
var
  mLibrary: TUnitIndex;
  mAnswer: string;
begin
  mLibrary := Default(TUnitIndex);
  mLibrary.UnitName := 'Fremd';
  mLibrary.FileName := cLibraryFile;
  mLibrary.Library_ := True;
  FBench.Index.AddUnit(mLibrary);
  mAnswer := FBench.Answer(TLspStepFilter.cCountsCommand, '["Kasse.*","Lager.TKasse.GetSumme"]');
  Assert.Contains(mAnswer, '"files":2,"routines":4');
  Assert.Contains(mAnswer, '"patterns":[2,1]', 'Treffer je Muster');
end;

procedure TLspSteppingTests.EnclosingConditionsExplainHalt;
begin
  Assert.Contains(AtLine(TLspEnclosingConditions.cCommand, cCallLine, ',3'), '"text":"AWert > 0"');
  Assert.Contains(AtLine(TLspEnclosingConditions.cCommand, cConditionLine, ',3'), '"blocks":[]');
end;

procedure TLspSteppingTests.UpcomingConditionsLookAhead;
begin
  Assert.Contains(AtLine(TLspUpcomingConditions.cCommand, cConditionLine - 1, ',5'), '"text":"AWert > 0"');
  Assert.Contains(AtLine(TLspUpcomingConditions.cCommand, cCallLine + 2, ',5'), '"blocks":[]');
end;

procedure TLspSteppingTests.ConditionBreakdownNamesPartsAndReasons;
const
  cPart = '{"kind":"%s","operator":"%s","text":"%s","parent":%d,"line":23,"character":%d,"expression":"%2:s",' +
    '"safe":%5:s,"reason":"%6:s","constant":%7:s}';
begin
  Assert.AreEqual('{"format":1,"condition":{"kind":"if","line":23,"endLine":23,"character":5,"fullEval":false,' +
    '"parts":[' + Format(cPart, ['compare', '>', 'AWert > 0', -1, 5, 'true', '', 'false']) + ',' +
    Format(cPart, ['value', '', 'AWert', 0, 5, 'true', '', 'false']) + ',' +
    Format(cPart, ['value', '', '0', 0, 13, 'true', '', 'true']) + ']}}',
    AtLine(TLspConditionBreakdown.cCommand, cConditionLine, ''));
  Assert.AreEqual('{"format":1}', AtLine(TLspConditionBreakdown.cCommand, cCallLine, ''));
  // Der Getter GetSumme liefe beim Auswerten.
  FBench.OpenUnit(cGetterFile, Format(cText, ['Getter']).Replace('if AWert > 0 then', 'if Summe > 0 then'));
  Assert.Contains(FBench.Answer(TLspConditionBreakdown.cCommand, Format('%s,%d', [TShellPartBench.Uri(cGetterFile),
    cConditionLine])), '"expression":"Summe","safe":false,"reason":"getter"');
end;

procedure TLspSteppingTests.ConditionBreakdownReadsLocalSwitch;
begin
  FBench.OpenUnit(cSchalterFile, Format(cText, ['Schalter']).Replace('mNeu := 0;', '{$B+}'));
  Assert.Contains(FBench.Answer(TLspConditionBreakdown.cCommand, Format('%s,%d', [TShellPartBench.Uri(cSchalterFile),
    cConditionLine])), '"fullEval":true');
end;

procedure TLspSteppingTests.DebugVariablesNameLocalsAndClass;
var
  mAnswer: string;
begin
  mAnswer := AtLine(TLspDebugVariables.cCommand, cCallLine, Format(',%d', [cConditionLine]));
  Assert.Contains(mAnswer, 'mNeu');
  Assert.Contains(mAnswer, 'AWert');
  Assert.Contains(mAnswer, '"class":"TKasse"');
end;

procedure TLspSteppingTests.RoutineParametersHaveTypes;
begin
  Assert.Contains(AtLine(TLspRoutineParameters.cCommand, cCallLine, ''),
    '"parameters":[{"name":"AWert","type":"Integer","modifier":""}]');
end;

procedure TLspSteppingTests.BreakpointCheckNamesReason;
const
  cFiles = '[{"uri":%s,"lines":[25,19]},{"uri":%s,"lines":[19]},{"uri":%s,"lines":[1]}]';
  cNoCode = '{"uri":%s,"items":[{"line":19,"reason":"noCode","nextLine":21}]}';
var
  mAnswer: string;
begin
  mAnswer := FBench.Answer(TLspBreakpointCheck.cCommand, Format(cFiles, [TShellPartBench.Uri(cKasseFile),
    TShellPartBench.Uri(cLagerFile), TShellPartBench.Uri(cMissingFile)]));
  // Zeile 25 greift und fehlt deshalb in der Antwort.
  Assert.Contains(mAnswer, Format(cNoCode, [TShellPartBench.Uri(cKasseFile)]));
  Assert.Contains(mAnswer, Format(cNoCode, [TShellPartBench.Uri(cLagerFile)]), 'nicht geöffnet, von der Platte');
  Assert.Contains(mAnswer, '"unreadable":true');
end;

procedure TLspSteppingTests.WrongArgumentsAreErrors;
begin
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cInvalidParams),
    FBench.Answer(TLspStepTargets.cCommand, TShellPartBench.Uri(cKasseFile)), 'ohne Zeile');
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cInvalidParams),
    FBench.Answer(TLspStepTargets.cCommand, TShellPartBench.Uri(cKasseFile) + ',"25"'), 'Zeile als Text');
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cRequestFailed),
    FBench.Answer(TLspStepTargets.cCommand, TShellPartBench.Uri(cLagerFile) + ',25'), 'nicht geöffnet');
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cInvalidParams),
    FBench.Answer(TLspConditionBreakdown.cCommand, TShellPartBench.Uri(cKasseFile)), 'Bedingung zerlegen ohne Zeile');
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cRequestFailed),
    FBench.Answer(TLspConditionBreakdown.cCommand, TShellPartBench.Uri(cLagerFile) + ',23'), 'nicht geöffnet');
end;

initialization
  TDUnitX.RegisterTestFixture(TLspSteppingTests);

end.

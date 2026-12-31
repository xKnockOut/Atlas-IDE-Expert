unit Rules.Internals.Builtin.SenderCasts.Tests;

// Tests der Regel sender-cast-mismatch (#3401): Beispiel aus dem Issue mit Meldung und Korrektur, harte Umwandlung als
// Fehler, Aktionen, Bindungen aus dem Code und aus geerbten Formularen, die Gegenbeispiele (Prüfung vor der
// Umwandlung, direkter Zugriff, gemeinsamer Vorfahr) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSenderCastTests = class
  public
    [Test]
    procedure IssueExampleReportsAsCastWithFix;
    [Test]
    procedure HardCastIsAnError;
    [Test]
    procedure GuardedAndDirectAccessIsSilent;
    [Test]
    procedure CommonAncestorIsSilent;
    [Test]
    procedure OnlyMismatchingBindingsCount;
    [Test]
    procedure UnknownTypesAndUnboundHandlersAreSilent;
    [Test]
    procedure ActionHandlerGetsTheAction;
    [Test]
    procedure BindingsFromCodeAssignments;
    [Test]
    procedure BindingsFromInheritedForms;
    [Test]
    procedure OtherParameterNameAndOtherFrameworks;
    [Test]
    procedure FieldTypeOfABaseClassCouldBeTheTarget;
    [Test]
    procedure OtherHandlerNamesAreNotBound;
    [Test]
    procedure FixOnlyForSingleLineStatementsInAList;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.SenderCasts,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cAsCast = '%s ist an %s (%s) gebunden: Sender ist dort kein %s, Sender as %s löst EInvalidCast aus.';
  cHardCast = '%s ist an %s (%s) gebunden: Sender ist dort kein %s, %s(Sender) greift auf ein fremdes Objekt zu.';
  cKundeDfm = 'object frmKunde: TfrmKunde'#10'  object btnSpeichern: TButton'#10'    OnClick = SpeichernClick'#10 +
    '  end'#10'  object mnuMain: TMainMenu'#10'    object mnuSpeichern: TMenuItem'#10 +
    '      OnClick = SpeichernClick'#10'    end'#10'  end'#10'end'#10;

/// <summary>Unit des Formulars TfrmKunde mit dem Handler SpeichernClick, dessen Parameter ASender heißt; ABody steht
/// im Rumpf.</summary>
function KundeUnit(const ASender, ABody: string): string;
begin
  Result := 'unit Kunde;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Menus;'#10 +
    'type'#10'  TfrmKunde = class(TForm)'#10'    btnSpeichern: TButton;'#10'    mnuSpeichern: TMenuItem;'#10 +
    '    procedure SpeichernClick(' + ASender + ': TObject);'#10'  end;'#10'implementation'#10 +
    'procedure TfrmKunde.SpeichernClick(' + ASender + ': TObject);'#10'begin'#10 + ABody + 'end;'#10'end.';
end;

function Body(const ABody: string): string;
begin
  Result := KundeUnit('Sender', ABody);
end;

function Findings(const ASource, AFormText: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.FormFindings(TSenderCastMismatchRule.Create, ASource, AFormText);
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

{ TSenderCastTests }

procedure TSenderCastTests.IssueExampleReportsAsCastWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Body('  (Sender as TButton).Enabled := False;'#10);
  mFound := Findings(mSource, cKundeDfm);
  Assert.AreEqual('13: ' + Format(cAsCast, ['SpeichernClick', 'mnuSpeichern', 'TMenuItem', 'TButton', 'TButton']),
    Messages(mFound));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[0].Severity));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsFalse(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, '  (Sender as TButton)', '  if Sender is TButton then'#10 +
    '    (Sender as TButton)', []), mFixed);
  Assert.AreEqual('', Messages(Findings(mFixed, cKundeDfm)));
  mFound := nil;
end;

procedure TSenderCastTests.HardCastIsAnError;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(Body('  TButton(Sender).Enabled := False;'#10), cKundeDfm);
  Assert.AreEqual('13: ' + Format(cHardCast, ['SpeichernClick', 'mnuSpeichern', 'TMenuItem', 'TButton', 'TButton']),
    Messages(mFound));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFound[0].Severity));
  mFound := nil;
end;

procedure TSenderCastTests.GuardedAndDirectAccessIsSilent;
begin
  // Prüfung vor der Umwandlung, Vergleich mit der Komponente, direkter Zugriff über das Feld.
  Assert.AreEqual('', Messages(Findings(Body('  if Sender is TButton then'#10 +
    '    TButton(Sender).Enabled := False;'#10), cKundeDfm)));
  Assert.AreEqual('', Messages(Findings(Body('  if Sender = btnSpeichern then'#10 +
    '    (Sender as TButton).Enabled := False;'#10), cKundeDfm)));
  Assert.AreEqual('', Messages(Findings(Body('  btnSpeichern.Enabled := False;'#10), cKundeDfm)));
  Assert.AreEqual('', Messages(Findings(Body('  if not (Sender is TButton) then'#10'    Exit;'#10 +
    '  (Sender as TButton).Enabled := False;'#10), cKundeDfm)));
end;

procedure TSenderCastTests.CommonAncestorIsSilent;
begin
  // TButton und TMenuItem erben beide von TComponent, TObject geht immer.
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TComponent).Tag := 1;'#10), cKundeDfm)));
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TObject).ToString;'#10), cKundeDfm)));
  Assert.AreEqual('', Messages(Findings(Body('  TPersistent(Sender).ClassName;'#10), cKundeDfm)));
end;

procedure TSenderCastTests.OnlyMismatchingBindingsCount;
const
  cTwoControls = 'object frmKunde: TfrmKunde'#10'  object btnSpeichern: TButton'#10'    OnClick = SpeichernClick'#10 +
    '  end'#10'  object chkSpeichern: TCheckBox'#10'    OnClick = SpeichernClick'#10'  end'#10'end'#10;
begin
  // Beide sind TControl und TButtonControl, aber nur einer ist ein TButton.
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TControl).Enabled := False;'#10), cTwoControls)));
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TButtonControl).Enabled := False;'#10), cTwoControls)));
  Assert.AreEqual('13: ' + Format(cAsCast, ['SpeichernClick', 'chkSpeichern', 'TCheckBox', 'TButton', 'TButton']),
    Messages(Findings(Body('  (Sender as TButton).Enabled := False;'#10), cTwoControls)));
  // Eine einzige Bindung desselben Typs.
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TButton).Enabled := False;'#10),
    'object frmKunde: TfrmKunde'#10'  object btnSpeichern: TButton'#10'    OnClick = SpeichernClick'#10 +
    '  end'#10'end'#10)));
end;

procedure TSenderCastTests.UnknownTypesAndUnboundHandlersAreSilent;
const
  cUnknown = 'object frmKunde: TfrmKunde'#10'  object btnSpeichern: TButton'#10'    OnClick = SpeichernClick'#10 +
    '  end'#10'  object xyz: TMeinDing'#10'    OnClick = SpeichernClick'#10'  end'#10'end'#10;
begin
  // Eine Bindung an eine unbekannte Klasse beweist nichts, eine Umwandlung in einen unbekannten Typ ebenso.
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TButton).Enabled := False;'#10), cUnknown)));
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TMeinDing).Tag := 1;'#10), cKundeDfm)));
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as IUnknown)._AddRef;'#10), cKundeDfm)));
  // Kein Formular, keine bekannte Bindung.
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TButton).Enabled := False;'#10), '')));
end;

procedure TSenderCastTests.ActionHandlerGetsTheAction;
const
  cActionDfm = 'object frmKunde: TfrmKunde'#10'  object actSpeichern: TAction'#10'    OnExecute = SpeichernClick'#10 +
    '  end'#10'end'#10;
begin
  // Handler an TAction.OnExecute bekommt die Aktion: Sender as TButton ist dort immer falsch.
  Assert.AreEqual('13: ' + Format(cAsCast, ['SpeichernClick', 'actSpeichern', 'TAction', 'TButton', 'TButton']),
    Messages(Findings(Body('  (Sender as TButton).Enabled := False;'#10), cActionDfm)));
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TAction).Enabled := False;'#10), cActionDfm)));
end;

procedure TSenderCastTests.BindingsFromCodeAssignments;
var
  mSource: string;
begin
  // Ohne Formulardatei: Zuweisungen im Code mit den Feldtypen der Klasse.
  mSource := 'unit Kunde;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Menus;'#10 +
    'type'#10'  TfrmKunde = class(TForm)'#10'    btnSpeichern: TButton;'#10'    mnuSpeichern: TMenuItem;'#10 +
    '    procedure SpeichernClick(Sender: TObject);'#10'    procedure FormCreate(Sender: TObject);'#10 +
    '  end;'#10'implementation'#10'procedure TfrmKunde.FormCreate(Sender: TObject);'#10'begin'#10 +
    '  btnSpeichern.OnClick := SpeichernClick;'#10'  mnuSpeichern.OnClick := SpeichernClick;'#10'end;'#10 +
    'procedure TfrmKunde.SpeichernClick(Sender: TObject);'#10'begin'#10'  (Sender as TButton).Enabled := False;'#10 +
    'end;'#10'end.';
  Assert.AreEqual('19: ' + Format(cAsCast, ['SpeichernClick', 'mnuSpeichern', 'TMenuItem', 'TButton', 'TButton']),
    Messages(Findings(mSource, '')));
end;

procedure TSenderCastTests.BindingsFromInheritedForms;
const
  cBaseDfm = 'object frmKunde: TfrmKunde'#10'  object btnSpeichern: TButton'#10'    OnClick = SpeichernClick'#10 +
    '  end'#10'  object mnuMain: TMainMenu'#10'    object mnuSpeichern: TMenuItem'#10 +
    '      OnClick = SpeichernClick'#10'    end'#10'  end'#10'end'#10;
var
  mContext: TRuleContext;
  mSource: string;
begin
  // Das Nachfolge-Formular überschreibt den Handler; die Bindungen stehen in der Formulardatei des Vorfahren.
  mSource := 'unit KundeNeu;'#10'interface'#10'uses'#10'  Kunde, Vcl.StdCtrls;'#10'type'#10 +
    '  TfrmKundeNeu = class(TfrmKunde)'#10'    procedure SpeichernClick(Sender: TObject); override;'#10'  end;'#10 +
    'implementation'#10'procedure TfrmKundeNeu.SpeichernClick(Sender: TObject);'#10'begin'#10 +
    '  (Sender as TButton).Enabled := False;'#10'end;'#10'end.';
  mContext := Default(TRuleContext);
  mContext.Text := mSource;
  mContext.FormText := 'inherited frmKundeNeu: TfrmKundeNeu'#10'end'#10;
  mContext.ReadFile := TRuleAssert.FileReader(TArray<string>.Create('Kunde.dfm'), TArray<string>.Create(cBaseDfm));
  Assert.AreEqual('11: ' + Format(cAsCast, ['SpeichernClick', 'mnuSpeichern', 'TMenuItem', 'TButton', 'TButton']),
    Messages(TRuleAssert.ContextFindings(TSenderCastMismatchRule.Create, mContext, '')));
  mContext.ReadFile := nil;
end;

procedure TSenderCastTests.OtherParameterNameAndOtherFrameworks;
begin
  // Der Parameter heißt nicht Sender.
  Assert.AreEqual('13: ' + Format(cAsCast, ['SpeichernClick', 'mnuSpeichern', 'TMenuItem', 'TButton', 'TButton']),
    Messages(Findings(KundeUnit('ASender', '  (ASender as TButton).Enabled := False;'#10), cKundeDfm)));
  // FMX: andere Klassen gleichen Namens.
  Assert.AreEqual('', Messages(Findings(StringReplace(Body('  (Sender as TButton).Enabled := False;'#10),
    'Vcl.Forms, Vcl.StdCtrls, Vcl.Menus', 'FMX.Forms, FMX.StdCtrls, FMX.Menus', []), cKundeDfm)));
end;

procedure TSenderCastTests.FieldTypeOfABaseClassCouldBeTheTarget;
var
  mSource: string;
begin
  // Das Feld ist nur als TControl deklariert: Die Komponente kann ein TButton sein, also schweigt die Regel. Ein
  // unverwandter Feldtyp (TMenuItem) meldet dagegen.
  mSource := 'unit Kunde;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, ' +
    'Vcl.Menus;'#10'type'#10'  TfrmKunde = class(TForm)'#10'    ctlAny: TControl;'#10 +
    '    procedure SpeichernClick(Sender: TObject);'#10'    procedure FormCreate(Sender: TObject);'#10'  end;'#10 +
    'implementation'#10 +
    'procedure TfrmKunde.FormCreate(Sender: TObject);'#10'begin'#10'  ctlAny.OnClick := SpeichernClick;'#10'end;'#10 +
    'procedure TfrmKunde.SpeichernClick(Sender: TObject);'#10'begin'#10'  (Sender as TButton).Enabled := False;'#10 +
    'end;'#10'end.';
  Assert.AreEqual('', Messages(Findings(mSource, '')));
  Assert.AreEqual(1, Integer(Length(Findings(StringReplace(mSource, 'ctlAny: TControl', 'ctlAny: TMenuItem', []),
    ''))));
end;

procedure TSenderCastTests.OtherHandlerNamesAreNotBound;
begin
  Assert.AreEqual('', Messages(Findings(Body('  (Sender as TButton).Enabled := False;'#10),
    StringReplace(cKundeDfm, 'OnClick = SpeichernClick', 'OnClick = AndererClick', [rfReplaceAll]))));
end;

procedure TSenderCastTests.FixOnlyForSingleLineStatementsInAList;
var
  mFound: TArray<TRuleFinding>;
begin
  // Mehrzeilige Anweisung und Anweisung ohne eigene Liste (then-Zweig eines Vergleichs mit anderer Komponente): kein
  // Angebot, die Meldung bleibt.
  mFound := Findings(Body('  Memo1.Text :='#10'    (Sender as TButton).Caption;'#10), cKundeDfm);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := Findings(Body('  if Memo1.Visible then'#10'    (Sender as TButton).Enabled := False;'#10), cKundeDfm);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TSenderCastTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cSenderCastMismatchRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TSenderCastTests);

end.

unit Rules.Internals.Builtin.ControlWithoutParent.Tests;

// Tests der Regel control-without-parent (#3390): Beispiel aus dem Issue, jedes fensterpflichtige Mitglied der
// Vorgabe, Einhängen vor dem Zugriff, Übergabe und Ablaufsteuerung (stille Fälle), lokale und Inline-Variablen,
// Felder, eigene Ableitungen, die Option needsWindow, der Konstruktor eines Rahmens oder eigenen Steuerelements
// (Kinder aus der Formulardatei, Parent := Self) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TControlWithoutParentTests = class
  public
    [Test]
    procedure IssueExampleReportsStyleAndItems;
    [Test]
    procedure ParentFirstIsSilent;
    [Test]
    procedure HandOverAndOtherPropertiesAreSilent;
    [Test]
    procedure LocalAndInlineVariables;
    [Test]
    procedure DefaultMembers;
    [Test]
    procedure ReadingAndOtherMembersAreSilent;
    [Test]
    procedure VirtualStyleOnlyForVirtualValues;
    [Test]
    procedure OwnerDataCount;
    [Test]
    procedure TabSheetPageControl;
    [Test]
    procedure FormsUnknownClassesAndOtherFrameworksAreSilent;
    [Test]
    procedure ControlFlowEndsTracking;
    [Test]
    procedure FieldsEndAtOwnMethodCalls;
    [Test]
    procedure OwnDescendantOfListBox;
    [Test]
    procedure OptionNeedsWindowReplacesDefaults;
    [Test]
    procedure OptionNeedsWindowMustBeAList;
    [Test]
    procedure FrameConstructorWithFormChildren;
    [Test]
    procedure FrameConstructorOwnerDataList;
    [Test]
    procedure ConstructorOfOwnControlWithChild;
    [Test]
    procedure ConstructorSilentCases;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.ControlWithoutParent,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cNoParent = '%s braucht ein Fenster, aber %s hat noch keinen Parent: löst EInvalidOperation aus. Erst Parent ' +
    'setzen oder in CreateWnd füllen.';
  cInConstructor = '%s braucht ein Fenster, aber %s hat im Konstruktor noch keinen Parent: löst EInvalidOperation ' +
    'aus. In CreateWnd füllen oder erst nach dem Einhängen.';
  cFrameDfm = 'object Rahmen: TRahmen'#10'  Left = 0'#10'  object Liste: TListBox'#10'    Left = 0'#10'  end'#10 +
    '  object Daten: TListView'#10'    OwnerData = True'#10'  end'#10'end'#10;

/// <summary>Unit mit den VCL-Units, den Variablen AVars und den Anweisungen AStatements in einer Prozedur.</summary>
function VclUnit(const AVars, AStatements: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10 +
    '  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Forms;'#10 +
    'procedure Baue(AOwner: TComponent; APanel: TPanel);'#10'var'#10'  mDummy: Integer;'#10 + AVars + 'begin'#10 +
    AStatements + 'end;'#10'end.';
end;

/// <summary>Unit des Rahmens TRahmen mit ABody nach inherited Create im Konstruktor.</summary>
function FrameUnit(const ABody: string): string;
begin
  Result := 'unit Rahmen;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls;'#10 +
    'type'#10'  TRahmen = class(TFrame)'#10'    Liste: TListBox;'#10'    Daten: TListView;'#10'  public'#10 +
    '    constructor Create(AOwner: TComponent); override;'#10'  end;'#10'implementation'#10 +
    'constructor TRahmen.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10 + ABody +
    'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TControlWithoutParentRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Meldungen für ASource mit der Formulardatei AFormText.</summary>
function FormMessages(const ASource, AFormText: string): string;
begin
  Result := Messages(TRuleAssert.FormFindings(TControlWithoutParentRule.Create, ASource, AFormText));
end;

/// <summary>Anzahl der Befunde, wenn eine Variable der Klasse AClass angelegt und AStatement ausgeführt wird;
/// AConfigJson: Einstellungen oder ''.</summary>
function CountFor(const AClass, AStatement, AConfigJson: string): Integer;
begin
  Result := Length(TRuleAssert.Findings(TControlWithoutParentRule.Create, VclUnit('  mX: ' + AClass + ';'#10,
    '  mX := ' + AClass + '.Create(AOwner);'#10 + '  ' + AStatement + #10), AConfigJson, 'Fall.pas'));
end;

{ TControlWithoutParentTests }

procedure TControlWithoutParentTests.IssueExampleReportsStyleAndItems;
begin
  // Beispiel aus dem Issue: Style und Items einer ListBox, die noch keinen Parent hat (Zeilen ab 0).
  Assert.AreEqual('8: ' + Format(cNoParent, ['TListBox.Style', 'Result']) + ' | 9: ' +
    Format(cNoParent, ['TListBox.Items', 'Result']),
    Messages(Findings('unit Fall;'#10'interface'#10'implementation'#10'uses'#10 +
    '  System.Classes, Vcl.Controls, Vcl.StdCtrls;'#10 +
    'function BaueListe(AOwner: TComponent; APanel: TWinControl): TListBox;'#10'begin'#10 +
    '  Result := TListBox.Create(AOwner);'#10'  Result.Style := lbVirtualOwnerDraw;'#10 +
    '  Result.Items.Add(''Erste Zeile'');'#10'end;'#10'end.')));
end;

procedure TControlWithoutParentTests.ParentFirstIsSilent;
begin
  Assert.AreEqual('', Messages(Findings(VclUnit('  mListe: TListBox;'#10, '  mListe := TListBox.Create(AOwner);'#10 +
    '  mListe.Parent := APanel;'#10'  mListe.Style := lbVirtualOwnerDraw;'#10'  mListe.Items.Add(''x'');'#10))));
  // Auch ParentWindow, und Result im Gegenstück zum Beispiel.
  Assert.AreEqual('', Messages(Findings('unit Fall;'#10'interface'#10'implementation'#10'uses'#10 +
    '  System.Classes, Vcl.Controls, Vcl.StdCtrls;'#10 +
    'function BaueListe(AOwner: TComponent; APanel: TWinControl): TListBox;'#10'begin'#10 +
    '  Result := TListBox.Create(AOwner);'#10'  Result.ParentWindow := APanel.Handle;'#10 +
    '  Result.Items.Add(''x'');'#10'end;'#10'end.')));
end;

procedure TControlWithoutParentTests.HandOverAndOtherPropertiesAreSilent;
begin
  // Ein Zugriff, der kein Fenster braucht, und die Übergabe an eine Routine (Einhaengen kann den Parent setzen).
  Assert.AreEqual('', Messages(Findings('unit Fall;'#10'interface'#10'implementation'#10'uses'#10 +
    '  System.Classes, Vcl.Controls, Vcl.StdCtrls;'#10 +
    'procedure Einhaengen(AControl: TControl);'#10'begin'#10'end;'#10 +
    'function BaueListe(AOwner: TComponent): TListBox;'#10'begin'#10 +
    '  Result := TListBox.Create(AOwner);'#10'  Result.Width := 100;'#10'  Einhaengen(Result);'#10 +
    '  Result.Items.Add(''x'');'#10'end;'#10'end.')));
  // Eine Methode des Steuerelements (Parent kann in ihr gesetzt werden) und die Zuweisung an eine andere Variable.
  Assert.AreEqual('', Messages(Findings(VclUnit('  mListe, mAndere: TListBox;'#10,
    '  mListe := TListBox.Create(AOwner);'#10'  mListe.BringToFront;'#10'  mListe.Items.Add(''x'');'#10 +
    '  mAndere := TListBox.Create(AOwner);'#10'  mListe := mAndere;'#10'  mAndere.Items.Add(''x'');'#10))));
end;

procedure TControlWithoutParentTests.LocalAndInlineVariables;
begin
  Assert.AreEqual('11: ' + Format(cNoParent, ['TListBox.Items', 'mListe']),
    Messages(Findings(VclUnit('  mListe: TListBox;'#10, '  mListe := TListBox.Create(AOwner);'#10 +
    '  mListe.Items.Add(''x'');'#10))));
  Assert.AreEqual('10: ' + Format(cNoParent, ['TListBox.Items', 'mListe']),
    Messages(Findings(VclUnit('', '  var mListe := TListBox.Create(AOwner);'#10'  mListe.Items.Add(''x'');'#10))));
  // Innerhalb von try … finally stehen die Anweisungen ebenfalls hintereinander.
  Assert.AreEqual(1, Integer(Length(Findings(VclUnit('  mListe: TListBox;'#10, '  try'#10 +
    '    mListe := TListBox.Create(AOwner);'#10'    mListe.Items.Add(''x'');'#10'  finally'#10'  end;'#10)))));
end;

procedure TControlWithoutParentTests.DefaultMembers;
begin
  Assert.AreEqual(1, CountFor('TListBox', 'mDummy := Integer(mX.Handle);', ''));
  Assert.AreEqual(1, CountFor('TListBox', 'mX.HandleNeeded;', ''));
  Assert.AreEqual(1, CountFor('TListBox', 'mX.SetFocus;', ''));
  Assert.AreEqual(1, CountFor('TListBox', 'mX.Items.Clear;', ''));
  Assert.AreEqual(1, CountFor('TTabControl', 'mX.Tabs.Add(''x'');', ''));
  Assert.AreEqual(1, CountFor('TPageControl', 'mX.ActivePage := nil;', ''));
  Assert.AreEqual(1, CountFor('TScrollBox', 'mDummy := mX.ClientWidth;', ''));
  Assert.AreEqual(1, CountFor('TScrollBox', 'mDummy := mX.ClientHeight;', ''));
  Assert.AreEqual(1, CountFor('TPanel', 'mX.HandleNeeded;', ''));
  Assert.AreEqual(1, CountFor('TEdit', 'mX.SetFocus;', ''));
end;

procedure TControlWithoutParentTests.ReadingAndOtherMembersAreSilent;
begin
  // Lesen der Anzahl ohne OwnerData, Eigenschaften ohne Fenster, Items einer Liste lesen.
  Assert.AreEqual(0, CountFor('TListBox', 'mDummy := mX.Items.Count;', ''));
  Assert.AreEqual(0, CountFor('TListBox', 'mX.Width := 100;', ''));
  Assert.AreEqual(0, CountFor('TPanel', 'mX.Caption := ''x'';', ''));
  Assert.AreEqual(0, CountFor('TEdit', 'mX.Text := ''x'';', ''));
  Assert.AreEqual(0, CountFor('TScrollBox', 'mX.Align := alClient;', ''));
  Assert.AreEqual(0, CountFor('TListBox', 'mDummy := mX.ItemIndex;', ''));
end;

procedure TControlWithoutParentTests.VirtualStyleOnlyForVirtualValues;
begin
  Assert.AreEqual(1, CountFor('TListBox', 'mX.Style := lbVirtual;', ''));
  Assert.AreEqual(1, CountFor('TListBox', 'mX.Style := lbVirtualOwnerDraw;', ''));
  Assert.AreEqual(0, CountFor('TListBox', 'mX.Style := lbOwnerDrawFixed;', ''));
  Assert.AreEqual(0, CountFor('TListBox', 'mX.Style := lbStandard;', ''));
end;

procedure TControlWithoutParentTests.OwnerDataCount;
begin
  Assert.AreEqual(1, Integer(Length(Findings(VclUnit('  mX: TListView;'#10, '  mX := TListView.Create(AOwner);'#10 +
    '  mX.OwnerData := True;'#10'  mX.Items.Count := 5;'#10)))));
  // Ohne OwnerData ist Items.Count kein Zugriff, der ein Fenster braucht.
  Assert.AreEqual(0, CountFor('TListView', 'mX.Items.Count := 5;', ''));
end;

procedure TControlWithoutParentTests.TabSheetPageControl;
var
  mVars: string;
begin
  mVars := '  mSeiten: TPageControl;'#10'  mSeite: TTabSheet;'#10;
  // Der Reiter trägt sich ins Fenster des Seitenreiters ein, der noch keinen Parent hat.
  Assert.AreEqual('13: ' + Format(cNoParent, ['TTabSheet.PageControl', 'mSeiten']),
    Messages(Findings(VclUnit(mVars, '  mSeiten := TPageControl.Create(AOwner);'#10 +
    '  mSeite := TTabSheet.Create(AOwner);'#10'  mSeite.PageControl := mSeiten;'#10))));
  // Mit unsichtbarem Reiter braucht die VCL das Fenster nicht.
  Assert.AreEqual('', Messages(Findings(VclUnit(mVars, '  mSeiten := TPageControl.Create(AOwner);'#10 +
    '  mSeite := TTabSheet.Create(AOwner);'#10'  mSeite.TabVisible := False;'#10 +
    '  mSeite.PageControl := mSeiten;'#10))));
  // Mit Parent des Seitenreiters ebenfalls.
  Assert.AreEqual('', Messages(Findings(VclUnit(mVars, '  mSeiten := TPageControl.Create(AOwner);'#10 +
    '  mSeiten.Parent := APanel;'#10'  mSeite := TTabSheet.Create(AOwner);'#10 +
    '  mSeite.PageControl := mSeiten;'#10))));
end;

procedure TControlWithoutParentTests.FormsUnknownClassesAndOtherFrameworksAreSilent;
begin
  // Formulare haben kein WS_CHILD, eine unbekannte Klasse bleibt unbeachtet.
  Assert.AreEqual(0, CountFor('TForm', 'mDummy := Integer(mX.Handle);', ''));
  Assert.AreEqual(0, CountFor('TMeinDing', 'mX.Items.Add(''x'');', ''));
  // FMX: andere Steuerelemente, gleiche Namen.
  Assert.AreEqual('', Messages(Findings('unit Fall;'#10'interface'#10'implementation'#10'uses'#10 +
    '  System.Classes, FMX.Types, FMX.ListBox;'#10'procedure Baue(AOwner: TComponent);'#10'var'#10 +
    '  mListe: TListBox;'#10'begin'#10'  mListe := TListBox.Create(AOwner);'#10'  mListe.Items.Add(''x'');'#10 +
    'end;'#10'end.')));
  // Ohne VCL-Unit in uses.
  Assert.AreEqual('', Messages(Findings('unit Fall;'#10'interface'#10'implementation'#10'uses'#10 +
    '  System.Classes;'#10'procedure Baue(AOwner: TComponent);'#10'var'#10'  mListe: TListBox;'#10'begin'#10 +
    '  mListe := TListBox.Create(AOwner);'#10'  mListe.Items.Add(''x'');'#10'end;'#10'end.')));
end;

procedure TControlWithoutParentTests.ControlFlowEndsTracking;
begin
  Assert.AreEqual('', Messages(Findings(VclUnit('  mListe: TListBox;'#10, '  mListe := TListBox.Create(AOwner);'#10 +
    '  if Assigned(APanel) then'#10'    mListe.Parent := APanel;'#10'  mListe.Items.Add(''x'');'#10))));
  Assert.AreEqual('', Messages(Findings(VclUnit('  mListe: TListBox;'#10, '  mListe := TListBox.Create(AOwner);'#10 +
    '  for mDummy := 1 to 2 do'#10'    mListe.Width := mDummy;'#10'  mListe.Items.Add(''x'');'#10))));
  // Die Anweisungsliste, in der das Steuerelement nicht angelegt wurde, wird nicht verfolgt.
  Assert.AreEqual('', Messages(Findings(VclUnit('  mListe: TListBox;'#10, '  mListe := TListBox.Create(AOwner);'#10 +
    '  mListe.Parent := APanel;'#10'  if Assigned(APanel) then'#10'  begin'#10'    mListe.Items.Add(''x'');'#10 +
    '  end;'#10))));
end;

procedure TControlWithoutParentTests.FieldsEndAtOwnMethodCalls;
begin
  // Haenge kann FListe.Parent setzen; ohne den Aufruf ist die ListBox in Baue ohne Fenster.
  Assert.AreEqual('20: ' + Format(cNoParent, ['TListBox.Items', 'FListe']),
    Messages(Findings('unit Fall;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.StdCtrls;'#10 +
    'type'#10'  TDemo = class'#10'  private'#10'    FListe: TListBox;'#10'    procedure Haenge;'#10'  public'#10 +
    '    procedure Baue(AOwner: TComponent);'#10'    procedure BaueUndHaenge(AOwner: TComponent);'#10'  end;'#10 +
    'implementation'#10'procedure TDemo.Haenge;'#10'begin'#10'end;'#10 +
    'procedure TDemo.Baue(AOwner: TComponent);'#10'begin'#10'  FListe := TListBox.Create(AOwner);'#10 +
    '  FListe.Items.Add(''x'');'#10'end;'#10 +
    'procedure TDemo.BaueUndHaenge(AOwner: TComponent);'#10'begin'#10'  FListe := TListBox.Create(AOwner);'#10 +
    '  Haenge;'#10'  FListe.Items.Add(''x'');'#10'end;'#10'end.')));
end;

procedure TControlWithoutParentTests.OwnDescendantOfListBox;
begin
  // Die Kette TMeineListe → TListBox kennt die Regel aus der Datei und ihrer VCL-Tabelle; genannt wird die Klasse
  // aus dem Quelltext.
  Assert.AreEqual('13: ' + Format(cNoParent, ['TMeineListe.Items', 'mListe']),
    Messages(Findings('unit Fall;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.StdCtrls;'#10 +
    'type'#10'  TMeineListe = class(TListBox)'#10'  end;'#10'implementation'#10 +
    'procedure Baue(AOwner: TComponent);'#10'var'#10'  mListe: TMeineListe;'#10'begin'#10 +
    '  mListe := TMeineListe.Create(AOwner);'#10'  mListe.Items.Add(''x'');'#10'end;'#10'end.')));
end;

procedure TControlWithoutParentTests.OptionNeedsWindowReplacesDefaults;
const
  cOnlyText = '{"rules": {"control-without-parent": {"needsWindow": ["TCustomEdit.Text"]}}}';
  cOnlyHandle = '{"rules": {"control-without-parent": {"needsWindow": ["TWinControl.Handle"]}}}';
begin
  // Ohne Option ist Text kein Zugriff, der ein Fenster braucht.
  Assert.AreEqual(0, CountFor('TEdit', 'mDummy := Length(mX.Text);', ''));
  Assert.AreEqual(1, CountFor('TEdit', 'mDummy := Length(mX.Text);', cOnlyText));
  // Die Option ersetzt die Vorgabe.
  Assert.AreEqual(0, CountFor('TListBox', 'mX.Items.Add(''x'');', cOnlyHandle));
  Assert.AreEqual(1, CountFor('TListBox', 'mDummy := Integer(mX.Handle);', cOnlyHandle));
  // Eine leere Liste schaltet alles ab.
  Assert.AreEqual(0, CountFor('TListBox', 'mX.Items.Add(''x'');',
    '{"rules": {"control-without-parent": {"needsWindow": []}}}'));
end;

procedure TControlWithoutParentTests.OptionNeedsWindowMustBeAList;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  TConfigurationParser.Parse('{"rules": {"control-without-parent": {"needsWindow": "TWinControl.Handle"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"needsWindow" muss eine Liste von Texten sein', mIssues[0].Message);
end;

procedure TControlWithoutParentTests.FrameConstructorWithFormChildren;
begin
  // Liste stammt aus der Formulardatei: Ihr Fenster setzt das Fenster des Rahmens voraus, der noch keinen Parent hat.
  Assert.AreEqual('15: ' + Format(cInConstructor, ['TListBox.Items', 'TRahmen']),
    FormMessages(FrameUnit('  Liste.Items.Add(''Erste Zeile'');'#10), cFrameDfm));
  // Der Rahmen selbst: Handle und SetFocus ohne Bezeichner davor.
  Assert.AreEqual('15: ' + Format(cInConstructor, ['TRahmen.SetFocus', 'TRahmen']),
    FormMessages(FrameUnit('  SetFocus;'#10), cFrameDfm));
  Assert.AreEqual('15: ' + Format(cInConstructor, ['TRahmen.Handle', 'TRahmen']),
    FormMessages(FrameUnit('  mDummy := Integer(Handle);'#10), cFrameDfm));
end;

procedure TControlWithoutParentTests.FrameConstructorOwnerDataList;
begin
  Assert.AreEqual('15: ' + Format(cInConstructor, ['TListView.Items', 'TRahmen']),
    FormMessages(FrameUnit('  Daten.Items.Count := 3;'#10), cFrameDfm));
  // Ohne die Formulardatei kennt die Regel die Kinder nicht.
  Assert.AreEqual('', FormMessages(FrameUnit('  Liste.Items.Add(''x'');'#10), ''));
  // Die Datei gehört zu einer anderen Klasse.
  Assert.AreEqual('', FormMessages(FrameUnit('  Liste.Items.Add(''x'');'#10),
    StringReplace(cFrameDfm, 'TRahmen', 'TAnderer', [])));
end;

procedure TControlWithoutParentTests.ConstructorOfOwnControlWithChild;
begin
  // Das Kind hängt im Konstruktor am Panel, das noch keinen Parent hat: Das Panel hat kein Fenster.
  Assert.AreEqual('17: ' + Format(cInConstructor, ['TListBox.Items', 'TMeinPanel']),
    Messages(Findings('unit Fall;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.StdCtrls, ' +
    'Vcl.ExtCtrls;'#10'type'#10'  TMeinPanel = class(TPanel)'#10'  private'#10'    FListe: TListBox;'#10 +
    '  public'#10'    constructor Create(AOwner: TComponent); override;'#10'  end;'#10'implementation'#10 +
    'constructor TMeinPanel.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10 +
    '  FListe := TListBox.Create(Self);'#10'  FListe.Parent := Self;'#10'  FListe.Items.Add(''x'');'#10 +
    'end;'#10'end.')));
end;

procedure TControlWithoutParentTests.ConstructorSilentCases;
begin
  // Eigenschaften ohne Fenster im Konstruktor des Rahmens.
  Assert.AreEqual('', FormMessages(FrameUnit('  Caption := ''x'';'#10'  Liste.Width := 10;'#10), cFrameDfm));
  // Nach der Zuweisung an Parent (hier an den Rahmen selbst und an die Liste) gibt es ein Fenster.
  Assert.AreEqual('', FormMessages(FrameUnit('  Parent := TWinControl(AOwner);'#10'  Liste.Items.Add(''x'');'#10),
    cFrameDfm));
  // Eine anonyme Methode läuft später.
  Assert.AreEqual('', FormMessages(FrameUnit('  TThread.Queue(nil, procedure'#10'    begin'#10 +
    '      Liste.Items.Add(''x'');'#10'    end);'#10), cFrameDfm));
  // Formulare haben kein WS_CHILD.
  Assert.AreEqual('', FormMessages('unit Haupt;'#10'interface'#10'uses'#10 +
    '  System.Classes, Vcl.Forms, Vcl.StdCtrls;'#10'type'#10'  TRahmen = class(TForm)'#10'    Liste: TListBox;'#10 +
    '  public'#10 +
    '    constructor Create(AOwner: TComponent); override;'#10'  end;'#10'implementation'#10 +
    'constructor TRahmen.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10 +
    '  Liste.Items.Add(''x'');'#10'end;'#10'end.', cFrameDfm));
  // CreateParams überschrieben: Die Klasse kann WS_CHILD abschalten.
  Assert.AreEqual('', FormMessages('unit Rahmen;'#10'interface'#10'uses'#10'  System.Classes, Vcl.Forms, ' +
    'Vcl.StdCtrls, Winapi.Windows;'#10'type'#10'  TRahmen = class(TFrame)'#10'    Liste: TListBox;'#10 +
    '  protected'#10'    procedure CreateParams(var AParams: TCreateParams); override;'#10'  public'#10 +
    '    constructor Create(AOwner: TComponent); override;'#10'  end;'#10'implementation'#10 +
    'procedure TRahmen.CreateParams(var AParams: TCreateParams);'#10'begin'#10'  inherited;'#10'end;'#10 +
    'constructor TRahmen.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10 +
    '  Liste.Items.Add(''x'');'#10'end;'#10'end.', cFrameDfm));
end;

procedure TControlWithoutParentTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cControlWithoutParentRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TControlWithoutParentTests);

end.

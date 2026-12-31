unit Atlas.IDE.Designer.Forms.Internals.Usages.Tests;

// Tests für „Verwendungen im Code“ ohne IDE (#750): Art des Zugriffs (liest,
// schreibt, übergibt, Ereignis), Felddeklaration, Handler aus der DFM und
// Suchbereich.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerUsagesTests = class
  public
    [Test]
    procedure KindOfAccess;
    [Test]
    procedure FindsFieldDeclaration;
    [Test]
    procedure FindsHandler;
    [Test]
    procedure ScopeFilters;
    [Test]
    procedure SortsByComponentFileLine;
    [Test]
    procedure FindsBindings;
    [Test]
    procedure ScopeFromSetting;
    [Test]
    procedure CountsOnlyInScope;
    [Test]
    procedure CaptionsAndParts;
    [Test]
    procedure WatchDebouncesOnce;
    [Test]
    procedure SortsTiesByLineAndCharacter;
    [Test]
    procedure FindsCodeForHosting;
    [Test]
    procedure NamesPartsForHosting;
    [Test]
    procedure UsageKnowsItsMethodAndPreview;
    [Test]
    procedure GroupsPerMethod;
    [Test]
    procedure CountsInWords;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Internals.Usages,
  Atlas.IDE.Designer.Forms.Contract.Usages;

/// <summary>Prüfling als IAtlasDesignerUsages.</summary>
function DesignerUsagesLogic: IAtlasDesignerUsages;
begin
  Result := TAtlasDesignerUsages.Create;
end;

type
  /// <summary>Unterobjekt ohne Namen mit einem Verweis (wie TDBGrid.Columns-Optionen).</summary>
  TBindingOptions = class(TPersistent)
  private
    FLink: TComponent;
  published
    property Link: TComponent read FLink write FLink;
  end;

  /// <summary>Komponente mit Verweis (wie PopupMenu) und Unterobjekt.</summary>
  TBindingHost = class(TComponent)
  private
    FMenu: TComponent;
    FOptions: TBindingOptions;
    FComputed: TComponent;
    function GetComputed: TComponent;
    procedure SetMenu(AValue: TComponent);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Menu: TComponent read FMenu write SetMenu;
    property Options: TBindingOptions read FOptions;
    property Computed: TComponent read GetComputed write FComputed;
  end;

{ TBindingHost }

constructor TBindingHost.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FOptions := TBindingOptions.Create;
end;

destructor TBindingHost.Destroy;
begin
  FOptions.Free;
  inherited Destroy;
end;

procedure TBindingHost.SetMenu(AValue: TComponent);
begin
  if FMenu = AValue then
  begin
    Exit;
  end;
  if FMenu <> nil then
  begin
    FMenu.RemoveFreeNotification(Self);
  end;
  FMenu := AValue;
  if FMenu <> nil then
  begin
    FMenu.FreeNotification(Self);
  end;
end;

function TBindingHost.GetComputed: TComponent;
begin
  Result := FComputed;
end;

procedure TBindingHost.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);
  if (AOperation = opRemove) and (AComponent = FMenu) then
  begin
    FMenu := nil;
  end;
end;

function KindOf(const ALine: string): TAtlasUsageKind;
begin
  Result := DesignerUsagesLogic.KindAt(ALine, Pos('edtRabatt', ALine) - 1);
end;

function UnitLines: TArray<string>;
begin
  Result := TArray<string>.Create(
    'type',
    '  TfrmAuftragAlt = class(TForm)',
    '    edtRabatt: TEdit;',
    '  end;',
    '  TfrmAuftrag = class;',
    '  TfrmAuftrag = class (TForm)',
    '    lblRabatt, edtRabatt: TEdit;',
    '    procedure edtRabattChange(Sender: TObject);',
    '  private',
    '    FRabatt: Integer;',
    '  end;',
    '',
    'implementation',
    '',
    'procedure TfrmAuftrag.edtRabattChangeAlt;',
    'begin end;',
    'procedure TfrmAuftrag.edtRabattChange(Sender: TObject);',
    'begin end;');
end;

{ TAtlasDesignerUsagesTests }

procedure TAtlasDesignerUsagesTests.KindOfAccess;
begin
  Assert.AreEqual(Ord(TAtlasUsageKind.Writes), Ord(KindOf('  edtRabatt.Text := ''0'';')), 'FormShow');
  Assert.AreEqual(Ord(TAtlasUsageKind.Writes), Ord(KindOf('  Self.edtRabatt.Font.Style:=[];')));
  Assert.AreEqual(Ord(TAtlasUsageKind.Writes), Ord(KindOf('  edtRabatt := nil;')), 'die Komponente selbst');
  Assert.AreEqual(Ord(TAtlasUsageKind.Reads), Ord(KindOf('  Result := StrToFloat(edtRabatt.Text) / 100;')),
    'Berechnen');
  Assert.AreEqual(Ord(TAtlasUsageKind.Reads), Ord(KindOf('  if edtRabatt.Text = '''' then')), 'Vergleich');
  Assert.AreEqual(Ord(TAtlasUsageKind.Reads), Ord(KindOf('  edtRabatt.SetFocus;')), 'Methode');
  Assert.AreEqual(Ord(TAtlasUsageKind.Reads), Ord(KindOf('  x := edtRabatt.Lines[0];')));
  Assert.AreEqual(Ord(TAtlasUsageKind.Passes), Ord(KindOf('  FelderSperren([edtRabatt, edtNr]);')),
    'FelderSperren');
  Assert.AreEqual(Ord(TAtlasUsageKind.Passes), Ord(KindOf('  if Sender = edtRabatt then')), 'Sender');
  Assert.AreEqual(Ord(TAtlasUsageKind.Passes), Ord(KindOf('  with edtRabatt do')), 'with');
  Assert.AreEqual(Ord(TAtlasUsageKind.Passes), Ord(KindOf('  mEdit := edtRabatt;')), 'rechte Seite');
  Assert.AreEqual(Ord(TAtlasUsageKind.Event), Ord(KindOf('  edtRabatt.OnChange := RabattGeaendert;')),
    'Handler');
  Assert.AreEqual(Ord(TAtlasUsageKind.Writes), Ord(KindOf('  edtRabatt.Once := 1;')), 'kein Ereignis');
  Assert.AreEqual(Ord(TAtlasUsageKind.Writes), Ord(KindOf('  edtRabatt.Items[2] := ''x'';')), 'Index');
end;

procedure TAtlasDesignerUsagesTests.FindsFieldDeclaration;
var
  mCharacter: Integer;
begin
  Assert.AreEqual(6, DesignerUsagesLogic.FieldLine(UnitLines, 'TfrmAuftrag', 'edtRabatt', mCharacter),
    'nicht in TfrmAuftragAlt, nicht in der Vorwärtsdeklaration');
  Assert.AreEqual(15, mCharacter, 'hinter „lblRabatt, “');
  Assert.AreEqual(6, DesignerUsagesLogic.FieldLine(UnitLines, 'tfrmauftrag', 'LBLRABATT', mCharacter));
  Assert.AreEqual(4, mCharacter);
  Assert.AreEqual(2, DesignerUsagesLogic.FieldLine(UnitLines, 'TfrmAuftragAlt', 'edtRabatt', mCharacter));
  Assert.AreEqual(-1, DesignerUsagesLogic.FieldLine(UnitLines, 'TfrmAuftrag', 'FRabatt2', mCharacter));
  Assert.AreEqual(-1, mCharacter);
  Assert.AreEqual(-1, DesignerUsagesLogic.FieldLine(UnitLines, 'TfrmFehlt', 'edtRabatt', mCharacter));
end;

procedure TAtlasDesignerUsagesTests.FindsHandler;
begin
  Assert.AreEqual(16, DesignerUsagesLogic.HandlerLine(UnitLines, 'TfrmAuftrag', 'edtRabattChange'),
    'nicht edtRabattChangeAlt');
  Assert.AreEqual(14, DesignerUsagesLogic.HandlerLine(UnitLines, 'tfrmauftrag', 'EDTRABATTCHANGEALT'));
  Assert.AreEqual(-1, DesignerUsagesLogic.HandlerLine(UnitLines, 'TfrmAuftrag', 'FormShow'));
end;

procedure TAtlasDesignerUsagesTests.ScopeFilters;
const
  cForm = 'C:\P\Auftrag.pas';
  cOther = 'C:\P\Lager.pas';
  cForeign = 'C:\Q\Fremd.pas';
var
  mProject: TArray<string>;
begin
  mProject := [cForm, cOther];
  Assert.IsTrue(DesignerUsagesLogic.InScope(TAtlasUsageScope.UnitOnly, 'c:\p\auftrag.pas', cForm, mProject));
  Assert.IsFalse(DesignerUsagesLogic.InScope(TAtlasUsageScope.UnitOnly, cOther, cForm, mProject),
    'frmAuftrag.edtRabatt aus einer anderen Unit nur ab „project“');
  Assert.IsTrue(DesignerUsagesLogic.InScope(TAtlasUsageScope.Project, cOther, cForm, mProject));
  Assert.IsFalse(DesignerUsagesLogic.InScope(TAtlasUsageScope.Project, cForeign, cForm, mProject));
  Assert.IsTrue(DesignerUsagesLogic.InScope(TAtlasUsageScope.ProjectGroup, cForeign, cForm, mProject));
end;

procedure TAtlasDesignerUsagesTests.SortsByComponentFileLine;
var
  mUsages: TArray<TAtlasUsage>;
begin
  SetLength(mUsages, 3);
  mUsages[0].Component := 'edtRabatt';
  mUsages[0].FileName := 'b.pas';
  mUsages[0].Line := 1;
  mUsages[1].Component := 'edtNr';
  mUsages[1].FileName := 'b.pas';
  mUsages[1].Line := 9;
  mUsages[2].Component := 'edtRabatt';
  mUsages[2].FileName := 'a.pas';
  mUsages[2].Line := 5;
  mUsages := TAtlasDesignerUsages.Sorted(mUsages);
  Assert.AreEqual('edtNr', mUsages[0].Component);
  Assert.AreEqual('a.pas', mUsages[1].FileName);
  Assert.AreEqual(1, mUsages[2].Line);
end;

procedure TAtlasDesignerUsagesTests.FindsBindings;
var
  mRoot: TBindingHost;
  mPanel, mGrid: TBindingHost;
  mPopup: TComponent;
  mBindings: TArray<string>;
begin
  mRoot := TBindingHost.Create(nil);
  try
    mRoot.Name := 'Form1';
    mPopup := TComponent.Create(mRoot);
    mPopup.Name := 'PopupMenu1';
    mPanel := TBindingHost.Create(mRoot);
    mPanel.Name := 'Panel1';
    mPanel.Menu := mPopup;
    mGrid := TBindingHost.Create(mRoot);
    mGrid.Name := 'Grid1';
    // Unterobjekte und Lesemethoden zählen nicht (in der IDE nicht sicher lesbar).
    mGrid.Options.Link := mPopup;
    mGrid.Computed := mPopup;
    mRoot.Menu := mPopup;
    mBindings := DesignerUsagesLogic.Bindings(mRoot, mPopup);
    Assert.AreEqual(2, Integer(Length(mBindings)));
    Assert.AreEqual('Form1.Menu', mBindings[0]);
    Assert.AreEqual('Panel1.Menu', mBindings[1]);
    Assert.AreEqual(0, Integer(Length(DesignerUsagesLogic.Bindings(mRoot, mPanel))));
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasDesignerUsagesTests.ScopeFromSetting;
begin
  Assert.AreEqual(Ord(TAtlasUsageScope.UnitOnly), Ord(DesignerUsagesLogic.ScopeOf('Unit', 'unit', 'projectGroup')));
  Assert.AreEqual(Ord(TAtlasUsageScope.ProjectGroup),
    Ord(DesignerUsagesLogic.ScopeOf('projectGroup', 'unit', 'projectGroup')));
  Assert.AreEqual(Ord(TAtlasUsageScope.Project), Ord(DesignerUsagesLogic.ScopeOf('project', 'unit', 'projectGroup')));
  Assert.AreEqual(Ord(TAtlasUsageScope.Project), Ord(DesignerUsagesLogic.ScopeOf('', 'unit', 'projectGroup')),
    'unbekannt ist Projekt');
end;

procedure TAtlasDesignerUsagesTests.CountsOnlyInScope;
var
  mFiles, mProject: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\P\Main.pas', 'C:\P\main.pas', 'C:\P\Hilfe.pas', 'C:\Fremd\X.pas');
  mProject := TArray<string>.Create('C:\P\Main.pas', 'C:\P\Hilfe.pas');
  Assert.AreEqual(2, DesignerUsagesLogic.CountInScope(TAtlasUsageScope.UnitOnly, mFiles, 'C:\P\Main.pas', mProject));
  Assert.AreEqual(3, DesignerUsagesLogic.CountInScope(TAtlasUsageScope.Project, mFiles, 'C:\P\Main.pas', mProject));
  Assert.AreEqual(4, DesignerUsagesLogic.CountInScope(TAtlasUsageScope.ProjectGroup, mFiles, 'C:\P\Main.pas',
    mProject));
end;

procedure TAtlasDesignerUsagesTests.CaptionsAndParts;
var
  mUsage: TAtlasUsage;
begin
  mUsage := Default(TAtlasUsage);
  mUsage.Component := 'edtRabatt';
  mUsage.FileName := 'Main.pas';
  mUsage.Method := 'TfrmAuftrag.FormShow';
  Assert.AreEqual('edtRabatt · Main.pas · TfrmAuftrag.FormShow', TAtlasDesignerUsages.GroupCaption(mUsage, '-'));
  mUsage.Method := '';
  Assert.AreEqual('edtRabatt · Main.pas · außerhalb', TAtlasDesignerUsages.GroupCaption(mUsage, 'außerhalb'));
  Assert.AreEqual('RabattGeaendert', DesignerUsagesLogic.HandlerOf('OnChange = RabattGeaendert'));
  Assert.AreEqual('Panel1', DesignerUsagesLogic.BindingOwner('Panel1.PopupMenu'));
  Assert.AreEqual('', DesignerUsagesLogic.BindingOwner('PopupMenu'));
end;

procedure TAtlasDesignerUsagesTests.WatchDebouncesOnce;
var
  mWatch: TAtlasUsageWatch;
  mKey: string;
begin
  mWatch := Default(TAtlasUsageWatch);
  mKey := TAtlasUsageWatch.KeyOf('Main.pas', 'edtRabatt');
  Assert.AreEqual('Main.pas|edtRabatt', mKey);
  Assert.IsFalse(mWatch.Ask(mKey, 1000), 'neue Auswahl');
  Assert.IsFalse(mWatch.Ask(mKey, 1000 + TAtlasUsageWatch.cDebounceMs - 1), 'zu früh');
  Assert.IsTrue(mWatch.Ask(mKey, 1000 + TAtlasUsageWatch.cDebounceMs), 'steht lange genug');
  Assert.AreEqual('Main.pas', mWatch.AskedUnit);
  Assert.IsFalse(mWatch.Ask(mKey, 5000), 'nur einmal');
  Assert.IsFalse(mWatch.Ask('Main.pas|edtNr', 5000), 'Wechsel beginnt neu');
  mWatch.Clear;
  Assert.IsFalse(mWatch.Ask(mKey, 6000));
  Assert.IsTrue(mWatch.Ask(mKey, 7000), 'nach Clear wieder');
end;

function UsageAt(ALine, ACharacter: Integer): TAtlasUsage;
begin
  Result := Default(TAtlasUsage);
  Result.Component := 'edtRabatt';
  Result.FileName := 'Main.pas';
  Result.Line := ALine;
  Result.Character := ACharacter;
end;

procedure TAtlasDesignerUsagesTests.SortsTiesByLineAndCharacter;
var
  mUsages: TArray<TAtlasUsage>;
begin
  mUsages := TAtlasDesignerUsages.Sorted([UsageAt(7, 9), UsageAt(3, 4), UsageAt(7, 2)]);
  Assert.AreEqual(3, mUsages[0].Line);
  Assert.AreEqual(2, mUsages[1].Character, 'gleiche Zeile: weiter links zuerst');
  Assert.AreEqual(9, mUsages[2].Character);
end;

procedure TAtlasDesignerUsagesTests.FindsCodeForHosting;
var
  mUsages: IAtlasDesignerUsages;
  mCharacter: Integer;
begin
  mUsages := TAtlasDesignerUsages.Create;
  Assert.AreEqual(Ord(TAtlasUsageKind.Reads), Ord(mUsages.KindAt('  edtRabatt.SetFocus;', 2)));
  Assert.AreEqual(2, mUsages.FieldLine(UnitLines, 'TfrmAuftragAlt', 'edtRabatt', mCharacter));
  Assert.AreEqual(4, mCharacter);
  Assert.AreEqual(16, mUsages.HandlerLine(UnitLines, 'TfrmAuftrag', 'edtRabattChange'));
  Assert.IsFalse(mUsages.InScope(TAtlasUsageScope.UnitOnly, 'C:\P\Lager.pas', 'C:\P\Auftrag.pas', nil));
  Assert.AreEqual(1, mUsages.CountInScope(TAtlasUsageScope.UnitOnly, ['C:\P\Main.pas', 'C:\P\X.pas'],
    'C:\P\Main.pas', nil));
end;

procedure TAtlasDesignerUsagesTests.NamesPartsForHosting;
var
  mUsages: IAtlasDesignerUsages;
  mRoot, mPopup: TComponent;
begin
  mUsages := TAtlasDesignerUsages.Create;
  mRoot := TBindingHost.Create(nil);
  try
    mRoot.Name := 'Form1';
    mPopup := TComponent.Create(mRoot);
    mPopup.Name := 'PopupMenu1';
    TBindingHost(mRoot).Menu := mPopup;
    Assert.AreEqual('Form1.Menu', string.Join(',', mUsages.Bindings(mRoot, mPopup)));
  finally
    mRoot.Free;
  end;
  Assert.AreEqual(Ord(TAtlasUsageScope.UnitOnly), Ord(mUsages.ScopeOf('unit', 'unit', 'projectGroup')));
  Assert.AreEqual('Klick', mUsages.HandlerOf('OnClick = Klick'));
  Assert.AreEqual('Grid1', mUsages.BindingOwner('Grid1.PopupMenu'));
end;

procedure TAtlasDesignerUsagesTests.UsageKnowsItsMethodAndPreview;
var
  mLines: TArray<string>;
  mUsage: TAtlasUsage;
begin
  mLines := TArray<string>.Create('procedure TfrmMain.FormShow(Sender: TObject);', 'begin', '  edtNr.Text := ''1'';',
    'end;');
  mUsage := DesignerUsagesLogic.UsageAt('edtNr', 'Main.pas', mLines, 2, 2);
  Assert.AreEqual('edtNr', mUsage.Component);
  Assert.AreEqual('Main.pas', mUsage.FileName);
  Assert.AreEqual(2, mUsage.Line);
  Assert.AreEqual(2, mUsage.Character);
  Assert.AreEqual(Ord(TAtlasUsageKind.Writes), Ord(mUsage.Kind));
  Assert.AreEqual('FormShow', mUsage.Method);
  Assert.AreEqual('edtNr.Text := ''1'';', mUsage.Preview);
  Assert.AreEqual('', DesignerUsagesLogic.UsageAt('edtNr', 'Main.pas', nil, 2, 2).Preview, 'Zeile fehlt');
end;

procedure TAtlasDesignerUsagesTests.GroupsPerMethod;
var
  mUsages: TArray<TAtlasUsage>;
  mGroups: TArray<TAtlasUsageGroup>;
begin
  mUsages := [UsageAt(9, 1), UsageAt(3, 1), UsageAt(20, 1)];
  mUsages[0].Method := 'TfrmMain.FormShow';
  mUsages[1].Method := 'TfrmMain.FormShow';
  mGroups := DesignerUsagesLogic.Groups(mUsages, 'außerhalb');
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.AreEqual('edtRabatt · Main.pas · TfrmMain.FormShow', mGroups[0].Caption);
  Assert.AreEqual('Main.pas', mGroups[0].FileName);
  Assert.AreEqual(2, Integer(Length(mGroups[0].Usages)));
  Assert.AreEqual(3, mGroups[0].Usages[0].Line, 'nach Zeilen geordnet');
  Assert.AreEqual('edtRabatt · Main.pas · außerhalb', mGroups[1].Caption);
  Assert.AreEqual(0, Integer(Length(DesignerUsagesLogic.Groups(nil, '-'))));
end;

procedure TAtlasDesignerUsagesTests.CountsInWords;
var
  mWords: TAtlasUsageWords;
begin
  mWords.Nothing := 'nichts';
  mWords.UsageOne := '1 V';
  mWords.UsageMany := '%d V';
  mWords.EventOne := '1 E';
  mWords.EventMany := '%d E';
  mWords.BindingOne := '1 B';
  mWords.BindingMany := '%d B';
  Assert.AreEqual('nichts', DesignerUsagesLogic.CountText(0, 0, 0, mWords));
  Assert.AreEqual('1 V', DesignerUsagesLogic.CountText(1, 0, 0, mWords));
  Assert.AreEqual('0 V, 1 E', DesignerUsagesLogic.CountText(0, 1, 0, mWords));
  Assert.AreEqual('3 V, 2 E, 1 B', DesignerUsagesLogic.CountText(3, 2, 1, mWords));
  Assert.AreEqual('1 V, 4 B', DesignerUsagesLogic.CountText(1, 0, 4, mWords));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerUsagesTests);

end.

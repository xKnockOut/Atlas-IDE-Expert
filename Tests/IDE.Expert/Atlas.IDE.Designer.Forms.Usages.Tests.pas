unit Atlas.IDE.Designer.Forms.Usages.Tests;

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
    procedure ServiceFindsCodeForHosting;
    [Test]
    procedure ServiceNamesPartsForHosting;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Usages,
  Atlas.IDE.Designer.Forms.Contract.Usages;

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
  Result := TAtlasDesignerUsages.KindAt(ALine, Pos('edtRabatt', ALine) - 1);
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
  Assert.AreEqual(6, TAtlasDesignerUsages.FieldLine(UnitLines, 'TfrmAuftrag', 'edtRabatt', mCharacter),
    'nicht in TfrmAuftragAlt, nicht in der Vorwärtsdeklaration');
  Assert.AreEqual(15, mCharacter, 'hinter „lblRabatt, “');
  Assert.AreEqual(6, TAtlasDesignerUsages.FieldLine(UnitLines, 'tfrmauftrag', 'LBLRABATT', mCharacter));
  Assert.AreEqual(4, mCharacter);
  Assert.AreEqual(2, TAtlasDesignerUsages.FieldLine(UnitLines, 'TfrmAuftragAlt', 'edtRabatt', mCharacter));
  Assert.AreEqual(-1, TAtlasDesignerUsages.FieldLine(UnitLines, 'TfrmAuftrag', 'FRabatt2', mCharacter));
  Assert.AreEqual(-1, mCharacter);
  Assert.AreEqual(-1, TAtlasDesignerUsages.FieldLine(UnitLines, 'TfrmFehlt', 'edtRabatt', mCharacter));
end;

procedure TAtlasDesignerUsagesTests.FindsHandler;
begin
  Assert.AreEqual(16, TAtlasDesignerUsages.HandlerLine(UnitLines, 'TfrmAuftrag', 'edtRabattChange'),
    'nicht edtRabattChangeAlt');
  Assert.AreEqual(14, TAtlasDesignerUsages.HandlerLine(UnitLines, 'tfrmauftrag', 'EDTRABATTCHANGEALT'));
  Assert.AreEqual(-1, TAtlasDesignerUsages.HandlerLine(UnitLines, 'TfrmAuftrag', 'FormShow'));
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
  Assert.IsTrue(TAtlasDesignerUsages.InScope(TAtlasUsageScope.UnitOnly, 'c:\p\auftrag.pas', cForm, mProject));
  Assert.IsFalse(TAtlasDesignerUsages.InScope(TAtlasUsageScope.UnitOnly, cOther, cForm, mProject),
    'frmAuftrag.edtRabatt aus einer anderen Unit nur ab „project“');
  Assert.IsTrue(TAtlasDesignerUsages.InScope(TAtlasUsageScope.Project, cOther, cForm, mProject));
  Assert.IsFalse(TAtlasDesignerUsages.InScope(TAtlasUsageScope.Project, cForeign, cForm, mProject));
  Assert.IsTrue(TAtlasDesignerUsages.InScope(TAtlasUsageScope.ProjectGroup, cForeign, cForm, mProject));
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
    mBindings := TAtlasDesignerUsages.Bindings(mRoot, mPopup);
    Assert.AreEqual(2, Integer(Length(mBindings)));
    Assert.AreEqual('Form1.Menu', mBindings[0]);
    Assert.AreEqual('Panel1.Menu', mBindings[1]);
    Assert.AreEqual(0, Integer(Length(TAtlasDesignerUsages.Bindings(mRoot, mPanel))));
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasDesignerUsagesTests.ScopeFromSetting;
begin
  Assert.AreEqual(Ord(TAtlasUsageScope.UnitOnly), Ord(TAtlasDesignerUsages.ScopeOf('Unit', 'unit', 'projectGroup')));
  Assert.AreEqual(Ord(TAtlasUsageScope.ProjectGroup),
    Ord(TAtlasDesignerUsages.ScopeOf('projectGroup', 'unit', 'projectGroup')));
  Assert.AreEqual(Ord(TAtlasUsageScope.Project), Ord(TAtlasDesignerUsages.ScopeOf('project', 'unit', 'projectGroup')));
  Assert.AreEqual(Ord(TAtlasUsageScope.Project), Ord(TAtlasDesignerUsages.ScopeOf('', 'unit', 'projectGroup')),
    'unbekannt ist Projekt');
end;

procedure TAtlasDesignerUsagesTests.CountsOnlyInScope;
var
  mFiles, mProject: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\P\Main.pas', 'C:\P\main.pas', 'C:\P\Hilfe.pas', 'C:\Fremd\X.pas');
  mProject := TArray<string>.Create('C:\P\Main.pas', 'C:\P\Hilfe.pas');
  Assert.AreEqual(2, TAtlasDesignerUsages.CountInScope(TAtlasUsageScope.UnitOnly, mFiles, 'C:\P\Main.pas', mProject));
  Assert.AreEqual(3, TAtlasDesignerUsages.CountInScope(TAtlasUsageScope.Project, mFiles, 'C:\P\Main.pas', mProject));
  Assert.AreEqual(4, TAtlasDesignerUsages.CountInScope(TAtlasUsageScope.ProjectGroup, mFiles, 'C:\P\Main.pas',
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
  Assert.AreEqual('RabattGeaendert', TAtlasDesignerUsages.HandlerOf('OnChange = RabattGeaendert'));
  Assert.AreEqual('Panel1', TAtlasDesignerUsages.BindingOwner('Panel1.PopupMenu'));
  Assert.AreEqual('', TAtlasDesignerUsages.BindingOwner('PopupMenu'));
  Assert.AreEqual(Ord(TAtlasUsageForm.None), Ord(TAtlasDesignerUsages.FormOf(0)));
  Assert.AreEqual(Ord(TAtlasUsageForm.One), Ord(TAtlasDesignerUsages.FormOf(1)));
  Assert.AreEqual(Ord(TAtlasUsageForm.Many), Ord(TAtlasDesignerUsages.FormOf(2)));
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

procedure TAtlasDesignerUsagesTests.ServiceFindsCodeForHosting;
var
  mUsages: IAtlasDesignerUsages;
  mCharacter: Integer;
  mSorted: TArray<TAtlasUsage>;
begin
  mUsages := TAtlasDesignerUsagesService.Create;
  Assert.AreEqual(Ord(TAtlasUsageKind.Reads), Ord(mUsages.KindAt('  edtRabatt.SetFocus;', 2)));
  Assert.AreEqual(2, mUsages.FieldLine(UnitLines, 'TfrmAuftragAlt', 'edtRabatt', mCharacter));
  Assert.AreEqual(4, mCharacter);
  Assert.AreEqual(16, mUsages.HandlerLine(UnitLines, 'TfrmAuftrag', 'edtRabattChange'));
  Assert.IsFalse(mUsages.InScope(TAtlasUsageScope.UnitOnly, 'C:\P\Lager.pas', 'C:\P\Auftrag.pas', nil));
  mSorted := mUsages.Sorted([UsageAt(7, 1), UsageAt(3, 1)]);
  Assert.AreEqual(3, mSorted[0].Line);
  Assert.AreEqual(1, mUsages.CountInScope(TAtlasUsageScope.UnitOnly, ['C:\P\Main.pas', 'C:\P\X.pas'],
    'C:\P\Main.pas', nil));
end;

procedure TAtlasDesignerUsagesTests.ServiceNamesPartsForHosting;
var
  mUsages: IAtlasDesignerUsages;
  mRoot, mPopup: TComponent;
begin
  mUsages := TAtlasDesignerUsagesService.Create;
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
  Assert.AreEqual('edtRabatt · Main.pas · -', mUsages.GroupCaption(UsageAt(1, 1), '-'));
  Assert.AreEqual('Klick', mUsages.HandlerOf('OnClick = Klick'));
  Assert.AreEqual('Grid1', mUsages.BindingOwner('Grid1.PopupMenu'));
  Assert.AreEqual(Ord(TAtlasUsageForm.Many), Ord(mUsages.FormOf(5)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerUsagesTests);

end.

unit Atlas.IDE.Designer.Forms.Internals.UndoApply.Tests;

// Tests für das Ausführen eines Rückgängig-Plans im Designer (TAtlasDesignerUndoApply, #1887, #3990) gegen die
// Fälschung des Designers: was nicht hergestellt werden kann, steht mit Grund in Failures bzw. MissingMethods, die
// übrigen Schritte laufen weiter. Abgedeckt sind fehlende und doppelte Namen beim Umbenennen, unbekannte Klassen,
// fehlende Eltern und scheiternde Konstruktoren beim Anlegen, unlesbare Werte, Vorgaben je Eigenschaftsart beim
// Zurücksetzen und Ereignisse mit und ohne Methode im Code.

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Internals.Undo,
  Atlas.IDE.Designer.Forms.Internals.UndoApply,
  Atlas.IDE.Designer.Forms.Internals.UndoFlow.Tests,
  Atlas.Tests.DesignSurfaceFake;

type
  /// <summary>Komponente mit Eigenschaften jeder Art, die das Zurücksetzen unterscheidet (ohne VCL).</summary>
  TAtlasUndoGauge = class(TComponent)
  private
    FRatio: Double;
    FBig: Int64;
    FMark: TComponent;
    FItems: TCollection;
    FInner: TPersistent;
    FFixed: Integer;
    procedure SetItems(AValue: TCollection);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Ratio: Double read FRatio write FRatio;
    property Big: Int64 read FBig write FBig;
    property Mark: TComponent read FMark write FMark;
    property Items: TCollection read FItems write SetItems;
    /// <summary>Eigenes Objekt ohne Liste: lässt sich nicht leeren.</summary>
    property Inner: TPersistent read FInner;
    /// <summary>Nur lesbar: lässt sich nicht zurücksetzen.</summary>
    property Fixed: Integer read FFixed;
  end;

  /// <summary>Klasse, deren Konstruktor scheitert (wie eine Komponente, die im Designer nicht entsteht).</summary>
  TAtlasUndoBroken = class(TComponent)
  public
    constructor Create(AOwner: TComponent); override;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerUndoApplyTests = class
  private
    FFake: TAtlasDesignSurfaceFake;
    FSurface: IAtlasDesignSurface;
    FWidget: TAtlasUndoWidget;
    FApply: TAtlasDesignerUndoApply;
    /// <summary>Führt APlan ohne Ziel aus (kein zweiter Abgleich); liefert die Fehler, mit „|“ verbunden.</summary>
    function Run(const APlan: TAtlasUndoPlan): string;
    function Change(const AKey: string): TAtlasUndoComponent;
    function Event(const APath, AHandler: string): TAtlasUndoEvent;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MissingAndSkippedAreReported;
    [Test]
    procedure RenameGivesNewName;
    [Test]
    procedure RenameFailuresKeepOldName;
    [Test]
    procedure CreateNamesAndFillsComponent;
    [Test]
    procedure CreateFailuresAreReported;
    [Test]
    procedure UnreadableValueSkippedOthersRead;
    [Test]
    procedure ResetsGoToDefaults;
    [Test]
    procedure ResetsByKindOfProperty;
    [Test]
    procedure ResetFailuresNamePath;
    [Test]
    procedure EventsNeedMethodInCode;
  end;

implementation

uses
  System.SysUtils;

type
  /// <summary>Eintrag für die Kollektion von TAtlasUndoGauge.</summary>
  TAtlasUndoGaugeItem = class(TCollectionItem);

{ TAtlasUndoGauge }

constructor TAtlasUndoGauge.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TCollection.Create(TAtlasUndoGaugeItem);
  FInner := TPersistent.Create;
  FFixed := 7;
end;

destructor TAtlasUndoGauge.Destroy;
begin
  FInner.Free;
  FItems.Free;
  inherited Destroy;
end;

procedure TAtlasUndoGauge.SetItems(AValue: TCollection);
begin
  FItems.Assign(AValue);
end;

{ TAtlasUndoBroken }

constructor TAtlasUndoBroken.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  raise EComponentError.Create('broken');
end;

{ TAtlasDesignerUndoApplyTests }

procedure TAtlasDesignerUndoApplyTests.Setup;
var
  mRoot: TDataModule;
begin
  mRoot := TDataModule.CreateNew(nil);
  mRoot.Name := 'Form1';
  FFake := TAtlasDesignSurfaceFake.Create(mRoot);
  FSurface := FFake;
  FWidget := TAtlasUndoWidget(FFake.CreateComponent(TAtlasUndoWidget, nil));
  FApply := TAtlasDesignerUndoApply.Create(FSurface, UndoTestReasons);
end;

procedure TAtlasDesignerUndoApplyTests.TearDown;
begin
  FreeAndNil(FApply);
  FWidget := nil;
  FFake := nil;
  FSurface := nil;
end;

function TAtlasDesignerUndoApplyTests.Run(const APlan: TAtlasUndoPlan): string;
begin
  FApply.Run(APlan, '');
  Result := string.Join('|', FApply.Failures);
end;

function TAtlasDesignerUndoApplyTests.Change(const AKey: string): TAtlasUndoComponent;
begin
  Result := Default(TAtlasUndoComponent);
  Result.Key := AKey;
end;

function TAtlasDesignerUndoApplyTests.Event(const APath, AHandler: string): TAtlasUndoEvent;
begin
  Result.Path := APath;
  Result.Handler := AHandler;
end;

procedure TAtlasDesignerUndoApplyTests.MissingAndSkippedAreReported;
var
  mPlan: TAtlasUndoPlan;
begin
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Skipped := ['', 'Geerbt1'];
  mPlan.Changes := [Change('Weg1')];
  // Ohne Schlüssel ist das Formular selbst gemeint.
  Assert.AreEqual('Form1 (inherited)|Geerbt1 (inherited)|Weg1 (missing)', Run(mPlan));
end;

procedure TAtlasDesignerUndoApplyTests.RenameGivesNewName;
var
  mPlan: TAtlasUndoPlan;
begin
  mPlan := Default(TAtlasUndoPlan);
  SetLength(mPlan.Renames, 1);
  mPlan.Renames[0].OldKey := FWidget.Name;
  mPlan.Renames[0].NewName := 'wdgNeu';
  Assert.AreEqual('', Run(mPlan));
  Assert.AreEqual('wdgNeu', FWidget.Name);
end;

procedure TAtlasDesignerUndoApplyTests.RenameFailuresKeepOldName;
var
  mPlan: TAtlasUndoPlan;
  mOther: TComponent;
begin
  mOther := FFake.CreateComponent(TAtlasUndoWidget, nil);
  mPlan := Default(TAtlasUndoPlan);
  SetLength(mPlan.Renames, 2);
  mPlan.Renames[0].OldKey := 'Weg1';
  mPlan.Renames[0].NewName := 'wdgNeu';
  mPlan.Renames[1].OldKey := FWidget.Name;
  mPlan.Renames[1].NewName := mOther.Name;
  FApply.Run(mPlan, '');
  Assert.AreEqual(2, Integer(Length(FApply.Failures)));
  Assert.AreEqual('Weg1 (missing)', FApply.Failures[0]);
  // Der Name ist schon vergeben: Die Meldung der Komponente steht als Grund da.
  Assert.StartsWith(FWidget.Name + ' (', FApply.Failures[1]);
  Assert.AreNotEqual(FWidget.Name + ' ()', FApply.Failures[1]);
  Assert.AreEqual('AtlasUndoWidget1', FWidget.Name);
end;

procedure TAtlasDesignerUndoApplyTests.CreateNamesAndFillsComponent;
var
  mPlan: TAtlasUndoPlan;
  mCreated: TComponent;
begin
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Creates := [Change('wdgNeu')];
  mPlan.Creates[0].Name := 'wdgNeu';
  mPlan.Creates[0].TypeName := 'TAtlasUndoWidget';
  mPlan.Creates[0].Text := 'object wdgNeu: TAtlasUndoWidget' + sLineBreak + '  Caption = ''Hallo''' + sLineBreak +
    '  Size = 3' + sLineBreak + 'end';
  Assert.AreEqual('', Run(mPlan));
  mCreated := FSurface.Root.FindComponent('wdgNeu');
  Assert.IsNotNull(mCreated, 'unter dem Namen aus dem Plan');
  Assert.AreEqual('Hallo', TAtlasUndoWidget(mCreated).Caption);
  Assert.AreEqual(3, TAtlasUndoWidget(mCreated).Size);
  Assert.IsFalse(csLoading in mCreated.ComponentState, 'Loaded gerufen');
end;

procedure TAtlasDesignerUndoApplyTests.CreateFailuresAreReported;
var
  mPlan: TAtlasUndoPlan;
begin
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Creates := [Change('wdgA'), Change('wdgB'), Change('wdgC'), Change('wdgD')];
  mPlan.Creates[0].TypeName := 'TAtlasGibtEsNicht';
  mPlan.Creates[1].TypeName := 'TAtlasUndoWidget';
  mPlan.Creates[1].ParentKey := 'pnlWeg';
  mPlan.Creates[2].TypeName := 'TAtlasUndoBroken';
  mPlan.Creates[3].TypeName := 'TCollectionItem';
  Assert.AreEqual('wdgA (class TAtlasGibtEsNicht)|wdgB (class TAtlasUndoWidget)|wdgC (broken)|'
    + 'wdgD (class TCollectionItem)', Run(mPlan), 'unbekannt, Eltern fehlt, Konstruktor scheitert, keine Komponente');
  Assert.AreEqual(1, FSurface.Root.ComponentCount, 'nichts angelegt');
end;

procedure TAtlasDesignerUndoApplyTests.UnreadableValueSkippedOthersRead;
var
  mPlan: TAtlasUndoPlan;
begin
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Changes := [Change(FWidget.Name)];
  mPlan.Changes[0].Text := 'object AtlasUndoWidget1: TAtlasUndoWidget' + sLineBreak + '  Gibts = 1' + sLineBreak +
    '  Caption = ''Neu''' + sLineBreak + 'end';
  FApply.Run(mPlan, '');
  Assert.AreEqual('Neu', FWidget.Caption, 'die übrigen Werte gelesen');
  Assert.AreEqual(1, Integer(Length(FApply.Failures)));
  Assert.StartsWith('AtlasUndoWidget1 (', FApply.Failures[0]);
end;

procedure TAtlasDesignerUndoApplyTests.ResetsGoToDefaults;
var
  mPlan: TAtlasUndoPlan;
begin
  FWidget.Caption := 'Eins';
  FWidget.Size := 5;
  FWidget.Lines.Text := 'a';
  FWidget.OnPing := TNotifyEvent(FFake.Handler('WidgetPing'));
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Changes := [Change(FWidget.Name)];
  mPlan.Changes[0].Resets := ['Caption', 'Size', 'Lines.Strings', 'OnPing', 'ExplicitLeft', 'DesignSize',
    'TextHeight'];
  Assert.AreEqual('', Run(mPlan), 'Hilfswerte der VCL übergangen');
  Assert.AreEqual('', FWidget.Caption);
  Assert.AreEqual(0, FWidget.Size);
  Assert.AreEqual(0, FWidget.Lines.Count);
  Assert.IsFalse(Assigned(FWidget.OnPing));
end;

procedure TAtlasDesignerUndoApplyTests.ResetsByKindOfProperty;
var
  mGauge: TAtlasUndoGauge;
  mPlan: TAtlasUndoPlan;
begin
  mGauge := TAtlasUndoGauge(FFake.CreateComponent(TAtlasUndoGauge, nil));
  mGauge.Ratio := 1.5;
  mGauge.Big := 1 shl 40;
  mGauge.Mark := FWidget;
  mGauge.Items.Add;
  FWidget.Lines.Text := 'a';
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Changes := [Change(mGauge.Name), Change(FWidget.Name)];
  mPlan.Changes[0].Resets := ['Ratio', 'Big', 'Mark', 'Items'];
  mPlan.Changes[1].Resets := ['Lines'];
  Assert.AreEqual('', Run(mPlan));
  Assert.IsTrue(mGauge.Ratio = 0, 'Gleitkomma auf 0');
  Assert.IsTrue(mGauge.Big = 0, 'Int64 auf 0');
  Assert.IsNull(mGauge.Mark, 'Verweis gelöst');
  Assert.AreEqual(0, mGauge.Items.Count, 'Kollektion geleert');
  Assert.AreEqual(0, FWidget.Lines.Count, 'Liste geleert');
end;

procedure TAtlasDesignerUndoApplyTests.ResetFailuresNamePath;
var
  mGauge: TAtlasUndoGauge;
  mPlan: TAtlasUndoPlan;
begin
  mGauge := TAtlasUndoGauge(FFake.CreateComponent(TAtlasUndoGauge, nil));
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Changes := [Change(mGauge.Name)];
  mPlan.Changes[0].Resets := ['Gibts', 'Ratio.Teil', 'Mark.Name', 'Inner', 'Fixed'];
  Assert.AreEqual('AtlasUndoGauge1 (value Gibts)|AtlasUndoGauge1 (value Ratio.Teil)|'
    + 'AtlasUndoGauge1 (value Mark.Name)|AtlasUndoGauge1 (value Inner)|AtlasUndoGauge1 (value Fixed)', Run(mPlan),
    'unbekannt, kein Objekt, Verweis leer, eigenes Objekt, nur lesbar');
  Assert.AreEqual(7, mGauge.Fixed);
end;

procedure TAtlasDesignerUndoApplyTests.EventsNeedMethodInCode;
var
  mPlan: TAtlasUndoPlan;
  mOther: TAtlasUndoWidget;
  mHandler: TNotifyEvent;
begin
  FFake.AddMethod('WidgetPing');
  mOther := TAtlasUndoWidget(FFake.CreateComponent(TAtlasUndoWidget, nil));
  mOther.OnPing := TNotifyEvent(FFake.Handler('WidgetPing'));
  mPlan := Default(TAtlasUndoPlan);
  mPlan.Changes := [Change(FWidget.Name), Change(mOther.Name)];
  mPlan.Changes[0].Events := [Event('OnPing', 'WidgetPing'), Event('Caption', 'WidgetPing'),
    Event('OnPing', 'WidgetFehlt')];
  mPlan.Changes[1].Events := [Event('OnPing', '')];
  Assert.AreEqual('AtlasUndoWidget1 (value Caption)', Run(mPlan), 'Caption ist kein Ereignis');
  mHandler := FWidget.OnPing;
  Assert.AreEqual('WidgetPing', FSurface.MethodName(TMethod(mHandler)), 'vorhandene Methode zugeordnet');
  Assert.AreEqual(1, Integer(Length(FApply.MissingMethods)));
  Assert.AreEqual('AtlasUndoWidget1', FApply.MissingMethods[0].Component);
  Assert.AreEqual('OnPing', FApply.MissingMethods[0].Path);
  Assert.AreEqual('WidgetFehlt', FApply.MissingMethods[0].Handler);
  Assert.IsFalse(Assigned(mOther.OnPing), 'leerer Handler leert das Ereignis');
end;

initialization
  RegisterClasses([TAtlasUndoBroken, TCollectionItem]);

end.

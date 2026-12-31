unit Rules.Internals.Builtin.Components.Tests;

// Tests für die Komponentenregeln (#55, Teil A) und missing-inherited (#919) sowie message-handler-without-inherited
// (#949).
// inherited-order (#1049): Destruktor mit Korrektur, Threads, Konstruktor mit geerbter Property, stille Fälle,
// Abschalten.
// inherited-wrong-method (#1050): Beispiel mit Korrektur, Argumente, Option allowed samt Parser, stille Fälle,
// Abschalten.
// getter-side-effect (#1052): Beispiel, Arten der Änderung, geerbte Felder, Lazy-Initialisierung mit Option
// allowLazyInit samt Parser, stille Fälle, Abschalten.
// equals-without-gethashcode (#1053): Beispiel mit Korrektur, Gegenrichtung, Vorfahren, Records als Schlüssel,
// Hashausdrücke, Abschalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TComponentRulesTests = class
  public
    [Test]
    procedure LoadedWithoutInheritedIsHigh;
    [Test]
    procedure PaintOnEmptyAncestorIsSilent;
    [Test]
    procedure PaintOnDrawingAncestorReports;
    [Test]
    procedure PaintOnFormWithoutOnPaintIsSilent;
    [Test]
    procedure DestroyGetsInheritedAtEnd;
    [Test]
    procedure InheritedPresentIsSilent;
    [Test]
    procedure NonComponentIsSilent;
    [Test]
    procedure DefaultMismatchReplacesValue;
    [Test]
    procedure DefaultMatchingIsSilent;
    [Test]
    procedure SetterWithoutFreeNotificationReports;
    [Test]
    procedure FreeNotificationAndSubcomponentAreSilent;
    [Test]
    procedure SetterWithoutInvalidateReports;
    [Test]
    procedure SetterWithInvalidateOrUnpaintedFieldIsSilent;
    [Test]
    procedure FixedPixelsOncePerCall;
    [Test]
    procedure OwnScalingHelperIsSilent;
    [Test]
    procedure ScaledAndTrivialPixelsAreSilent;
    [Test]
    procedure HexColorReportsSystemColorSilent;
    [Test]
    procedure FixedBoundsReportWithFix;
    [Test]
    procedure FixedBoundsSilentCases;
    [Test]
    procedure FixedBoundsSetBoundsAndEdges;
    /// <summary>Top := 9000 vor Align := alBottom (Reihenfolge), Width einer TBitmap und eine lokale Variable Left
    /// sind keine Pixelwerte eines Steuerelements.</summary>
    [Test]
    procedure FixedBoundsAlignGraphicsAndLocals;
    /// <summary>Alle sechs Regeln in einem Lauf teilen das Komponentenmodell.</summary>
    [Test]
    procedure AllComponentRulesShareModelInOneRun;
    [Test]
    procedure MissingInheritedIssueExample;
    [Test]
    procedure MissingInheritedConstructor;
    [Test]
    procedure MissingInheritedSilentCases;
    [Test]
    procedure MissingInheritedComponentsNoDoubleReport;
    [Test]
    procedure MissingInheritedMethodsOptionOffAndExclude;
    [Test]
    procedure MessageHandlerIssueExample;
    [Test]
    procedure MessageHandlerSilentCases;
    [Test]
    procedure MessageHandlerConsequences;
    [Test]
    procedure MessageHandlerSwallowOffAndExclude;
    /// <summary>Skalierhelfer, die nur am Namen zu erkennen sind (UiPx, Px, ToDpi), und ganzzahlige Aufrundung sind
    /// keine festen Pixel.</summary>
    [Test]
    procedure PixelHelperByNameIsSilent;
    /// <summary>Der Setter zeichnet über eine eigene Methode neu, auch über mehrere Stufen; ein Aufruf ohne Neuzeichnen
    /// zählt nicht.</summary>
    [Test]
    procedure SetterRepaintingThroughOwnMethodIsSilent;
    /// <summary>Eine Konstante der Datei zählt mit ihrem Wert; ein unbekannter Name gegen einen Zahlenwert gibt keine
    /// Aussage.</summary>
    [Test]
    procedure DefaultFromConstantIsCompared;
    /// <summary>message WM_APP + 7 direkt am Handler ist wie eine Konstante daraus eine eigene Nachricht.</summary>
    [Test]
    procedure OwnMessageAsExpressionIsSilent;
  end;

  [TestFixture]
  TInheritedOrderTests = class
  public
    [Test]
    procedure DestructorIssueExampleWithFix;
    [Test]
    procedure DestructorSilentCases;
    [Test]
    procedure ConstructorAccessBeforeInherited;
    [Test]
    procedure ConstructorSilentCases;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TInheritedWrongMethodTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure ArgumentsDecideFix;
    [Test]
    procedure SilentCases;
    [Test]
    procedure OwnReplacementBypassed;
    [Test]
    procedure AllowedOption;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TGetterSideEffectTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure KindsOfChange;
    [Test]
    procedure InheritedField;
    [Test]
    procedure LazyInitOption;
    [Test]
    procedure SilentCases;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TEqualsWithoutGetHashCodeTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure GetHashCodeWithoutEquals;
    [Test]
    procedure AncestorsAndSilentCases;
    [Test]
    procedure FixNeedsEqualsBodyWithFields;
    /// <summary>Vergleicht Equals den Inhalt eines Objekts, passt ein Hashwert seiner Adresse nicht (#4587).
    /// </summary>
    [Test]
    procedure NoFixForFieldsComparedByContent;
    [Test]
    procedure RecordKeys;
    [Test]
    procedure HashExpressions;
    [Test]
    procedure OffAndExclude;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Rules.Internals.Builtin.Components,
  Rules.Internals.Builtin.Components.InheritedCalls,
  Rules.Internals.Builtin.Components.Members,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cLowConfidence = '{"minConfidence": "low"}';

/// <summary>Unit mit TFoo = class(TCustomControl), den Mitgliedern AMembers und den
/// Implementierungen AImpl.</summary>
function ControlUnit(const AMembers, AImpl: string; const AHead: string): string; overload;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  ' + AHead + #10 + AMembers + #10'  end;'#10 +
    'implementation'#10 + AImpl + #10'end.';
end;

function ControlUnit(const AMembers, AImpl: string): string; overload;
begin
  Result := ControlUnit(AMembers, AImpl, 'TFoo = class(TCustomControl)');
end;

{ TComponentRulesTests }

procedure TComponentRulesTests.LoadedWithoutInheritedIsHigh;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ControlUnit('  protected'#10'    procedure Loaded; override;',
    'procedure TFoo.Loaded;'#10'begin'#10'  Layout;'#10'end;');
  mFindings := TRuleAssert.Findings(TComponentMissingInheritedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(ControlUnit('  protected'#10'    procedure Loaded; override;',
    'procedure TFoo.Loaded;'#10'begin'#10'  inherited;'#10'  Layout;'#10'end;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

const
  cPaintMember = '  protected'#10'    procedure Paint; override;';
  cPaintImpl = 'procedure TFoo.Paint;'#10'begin'#10'  Draw;'#10'end;';

/// <summary>Unit mit TBase = class(AParent) (Mitglieder ABaseMembers) und TFoo = class(TBase) mit Paint ohne
/// inherited.</summary>
function TwoLevelUnit(const AParent, ABaseMembers, ABaseImpl: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TBase = class(' + AParent + ')'#10 + ABaseMembers + #10'  end;'#10 +
    '  TFoo = class(TBase)'#10 + cPaintMember + #10'  end;'#10'implementation'#10 + ABaseImpl + cPaintImpl +
    #10'end.';
end;

/// <summary>Kein Treffer, auch nicht unter minConfidence low.</summary>
procedure AssertSilentAtLow(const ASource: string);
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TComponentMissingInheritedRule.Create, ASource,
    cLowConfidence))));
end;

procedure TComponentRulesTests.PaintOnEmptyAncestorIsSilent;
begin
  // TCustomControl.Paint und TGraphicControl.Paint sind leer: Paint ohne inherited ist dort üblich.
  AssertSilentAtLow(ControlUnit(cPaintMember, cPaintImpl));
  AssertSilentAtLow(ControlUnit(cPaintMember, cPaintImpl, 'TFoo = class(TGraphicControl)'));
  // Eigener Zwischenvorfahr ohne Paint (wie TAtlasPopupWindow, TAtlasEditorBar).
  AssertSilentAtLow(TwoLevelUnit('TCustomControl', '  protected'#10'    procedure PaintBorder;',
    'procedure TBase.PaintBorder;'#10'begin'#10'end;'#10));
  // Unbekannter Vorfahr: nicht zu entscheiden, also still.
  AssertSilentAtLow(ControlUnit(cPaintMember, cPaintImpl, 'TFoo = class(TFremdControl)'));
end;

procedure TComponentRulesTests.PaintOnDrawingAncestorReports;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ControlUnit(cPaintMember, cPaintImpl, 'TFoo = class(TCustomPanel)');
  mFindings := TRuleAssert.Findings(TComponentMissingInheritedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('TFoo.Paint ruft inherited nicht auf; TCustomPanel.Paint zeichnet dort selbst',
    mFindings[0].Message);
  Assert.AreEqual(ControlUnit(cPaintMember, 'procedure TFoo.Paint;'#10'begin'#10'  inherited;'#10'  Draw;'#10'end;',
    'TFoo = class(TCustomPanel)'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  // Eigener Vorfahr, der selbst zeichnet.
  mFindings := TRuleAssert.Findings(TComponentMissingInheritedRule.Create,
    TwoLevelUnit('TCustomControl', cPaintMember, 'procedure TBase.Paint;'#10'begin'#10'  Fill;'#10'end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TFoo.Paint ruft inherited nicht auf; TBase.Paint zeichnet dort selbst', mFindings[0].Message);
  // Zwischenvorfahr ohne Paint über TCustomForm: TForm.Paint löst nur OnPaint aus, das die Unit hier belegt.
  mFindings := TRuleAssert.Findings(TComponentMissingInheritedRule.Create,
    TwoLevelUnit('TForm', '  protected'#10'    procedure Layout;',
    'procedure TBase.Layout;'#10'begin'#10'  OnPaint := nil;'#10'end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TFoo.Paint ruft inherited nicht auf; TForm.Paint löst dort OnPaint aus', mFindings[0].Message);
end;

procedure TComponentRulesTests.PaintOnFormWithoutOnPaintIsSilent;
var
  mSource: string;
begin
  // TCustomForm.Paint und TPaintBox.Paint lösen zur Laufzeit nur OnPaint aus: Ohne OnPaint in der Unit und ohne
  // DFM fehlt ohne inherited nichts (selbst gezeichnete Fenster wie TAtlasStatusWindow).
  AssertSilentAtLow(ControlUnit(cPaintMember, cPaintImpl, 'TFoo = class(TForm)'));
  AssertSilentAtLow(ControlUnit(cPaintMember, cPaintImpl, 'TFoo = class(TPaintBox)'));
  // Mit DFM kann OnPaint dort belegt sein.
  mSource := ControlUnit(cPaintMember, cPaintImpl, 'TFoo = class(TForm)').Replace('implementation',
    'implementation'#10'{$R *.dfm}');
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TComponentMissingInheritedRule.Create, mSource))));
end;

procedure TComponentRulesTests.DestroyGetsInheritedAtEnd;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ControlUnit('  public'#10'    destructor Destroy; override;',
    'destructor TFoo.Destroy;'#10'begin'#10'  FList.Free'#10'end;');
  mFindings := TRuleAssert.Findings(TComponentMissingInheritedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(ControlUnit('  public'#10'    destructor Destroy; override;',
    'destructor TFoo.Destroy;'#10'begin'#10'  FList.Free;'#10'  inherited;'#10'end;'),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TComponentRulesTests.InheritedPresentIsSilent;
begin
  TRuleAssert.Silent(TComponentMissingInheritedRule.Create, ControlUnit(
    '  protected'#10'    procedure Notification(AComponent: TComponent; Operation: TOperation); override;',
    'procedure TFoo.Notification(AComponent: TComponent; Operation: TOperation);'#10'begin'#10 +
    '  inherited Notification(AComponent, Operation);'#10'end;'));
  // Ohne override (eigene, neue Methode) keine Aussage.
  TRuleAssert.Silent(TComponentMissingInheritedRule.Create, ControlUnit('  protected'#10'    procedure Loaded;',
    'procedure TFoo.Loaded;'#10'begin'#10'end;'));
end;

procedure TComponentRulesTests.NonComponentIsSilent;
begin
  TRuleAssert.Silent(TComponentMissingInheritedRule.Create, ControlUnit('  protected'#10'    procedure Loaded; override;',
    'procedure TFoo.Loaded;'#10'begin'#10'end;', 'TFoo = class(TUnbekannt)'));
end;

const
  cSizeMembers = '  private'#10'    FSize: Integer;'#10'  public'#10'    constructor Create(AOwner: TComponent); override;'#10 +
    '  published'#10'    property Size: Integer read FSize write FSize default 5;';

procedure TComponentRulesTests.DefaultMismatchReplacesValue;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ControlUnit(cSizeMembers, 'constructor TFoo.Create(AOwner: TComponent);'#10'begin'#10 +
    '  inherited Create(AOwner);'#10'  FSize := 10;'#10'end;');
  mFindings := TRuleAssert.Findings(TComponentDefaultMismatchRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('10', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Line);
end;

procedure TComponentRulesTests.DefaultMatchingIsSilent;
begin
  TRuleAssert.Silent(TComponentDefaultMismatchRule.Create, ControlUnit(cSizeMembers,
    'constructor TFoo.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10'  Self.FSize := $5;'#10'end;'));
  // Wert aus einer Berechnung: keine Aussage.
  TRuleAssert.Silent(TComponentDefaultMismatchRule.Create, ControlUnit(cSizeMembers,
    'constructor TFoo.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10 +
    '  FSize := Basis + 1;'#10'end;'));
end;

const
  cLinkMembers = '  private'#10'    FLink: TControl;'#10'    procedure SetLink(const Value: TControl);'#10 +
    '  published'#10'    property Link: TControl read FLink write SetLink;';

procedure TComponentRulesTests.SetterWithoutFreeNotificationReports;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ControlUnit(cLinkMembers, 'procedure TFoo.SetLink(const Value: TControl);'#10'begin'#10 +
    '  FLink := Value;'#10'end;');
  mFindings := TRuleAssert.Findings(TComponentMissingFreeNotificationRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(ControlUnit(cLinkMembers, 'procedure TFoo.SetLink(const Value: TControl);'#10'begin'#10 +
    '  FLink := Value;'#10'  if Value <> nil then Value.FreeNotification(Self);'#10'end;'),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TComponentRulesTests.FreeNotificationAndSubcomponentAreSilent;
begin
  TRuleAssert.Silent(TComponentMissingFreeNotificationRule.Create, ControlUnit(cLinkMembers,
    'procedure TFoo.SetLink(const Value: TControl);'#10'begin'#10'  FLink := Value;'#10 +
    '  if Value <> nil then Value.FreeNotification(Self);'#10'end;'));
  TRuleAssert.Silent(TComponentMissingFreeNotificationRule.Create, ControlUnit(cLinkMembers,
    'constructor TFoo.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10 +
    '  FLink := TControl.Create(Self);'#10'end;'#10'procedure TFoo.SetLink(const Value: TControl);'#10'begin'#10 +
    '  FLink.Assign(Value);'#10'end;'));
  // Kein Komponententyp
  TRuleAssert.Silent(TComponentMissingFreeNotificationRule.Create, ControlUnit(cSizeMembers, ''));
end;

const
  cColorMembers = '  private'#10'    FFill: TColor;'#10'    procedure SetFill(const Value: TColor);'#10 +
    '  protected'#10'    procedure Paint; override;'#10'  published'#10 +
    '    property Fill: TColor read FFill write SetFill;';
  cPaintFill = 'procedure TFoo.Paint;'#10'begin'#10'  inherited;'#10'  Canvas.Brush.Color := FFill;'#10'end;'#10;

procedure TComponentRulesTests.SetterWithoutInvalidateReports;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ControlUnit(cColorMembers, cPaintFill + 'procedure TFoo.SetFill(const Value: TColor);'#10'begin'#10 +
    '  FFill := Value;'#10'end;');
  mFindings := TRuleAssert.Findings(TComponentSetterWithoutInvalidateRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual('Invalidate;', Trim(mFindings[0].Fixes[0].Edits[0].NewText));
end;

procedure TComponentRulesTests.SetterWithInvalidateOrUnpaintedFieldIsSilent;
begin
  TRuleAssert.Silent(TComponentSetterWithoutInvalidateRule.Create, ControlUnit(cColorMembers, cPaintFill +
    'procedure TFoo.SetFill(const Value: TColor);'#10'begin'#10'  if FFill <> Value then'#10'  begin'#10 +
    '    FFill := Value;'#10'    Invalidate;'#10'  end;'#10'end;'));
  // Paint liest das Feld nicht.
  TRuleAssert.Silent(TComponentSetterWithoutInvalidateRule.Create, ControlUnit(cColorMembers,
    'procedure TFoo.Paint;'#10'begin'#10'  inherited;'#10'end;'#10 +
    'procedure TFoo.SetFill(const Value: TColor);'#10'begin'#10'  FFill := Value;'#10'end;'));
end;

const
  cPaintMembers = '  protected'#10'    procedure Paint; override;';

function PaintUnit(const ABody: string): string;
begin
  Result := ControlUnit(cPaintMembers, 'procedure TFoo.Paint;'#10'begin'#10'  inherited;'#10 + ABody + #10'end;');
end;

procedure TComponentRulesTests.FixedPixelsOncePerCall;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := PaintUnit('  Canvas.FillRect(Rect(0, 0, 16, 16));');
  mFindings := TRuleAssert.Findings(TComponentFixedPixelsRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(PaintUnit('  Canvas.FillRect(Rect(0, 0, ScaleValue(16), ScaleValue(16)));'),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TComponentRulesTests.OwnScalingHelperIsSilent;
const
  cMembers = '  private'#10'    function Px(AValue: Integer): Integer;'#10'    function Zoom(AValue: Double): Integer;' +
    #10'  protected'#10'    procedure Paint; override;';
  cHelpers = 'function TFoo.Px(AValue: Integer): Integer;'#10'begin'#10'  Result := MulDiv(AValue, CurrentPPI, 96);' +
    #10'end;'#10'function TFoo.Zoom(AValue: Double): Integer;'#10'begin'#10'  Result := Round(AValue);'#10'end;'#10;
begin
  // Px skaliert selbst (MulDiv mit CurrentPPI): Px(6) ist kein fester Pixelwert.
  TRuleAssert.Silent(TComponentFixedPixelsRule.Create, ControlUnit(cMembers, cHelpers +
    'procedure TFoo.Paint;'#10'begin'#10'  inherited;'#10'  Canvas.RoundRect(0, 0, Width, Height, Px(6), Px(6));' +
    #10'end;'));
  // Zoom rundet nur: weiter gemeldet.
  TRuleAssert.Reports(TComponentFixedPixelsRule.Create, ControlUnit(cMembers, cHelpers +
    'procedure TFoo.Paint;'#10'begin'#10'  inherited;'#10'  Canvas.FillRect(Rect(0, 0, Zoom(6), Height));' +
    #10'end;'));
end;

procedure TComponentRulesTests.ScaledAndTrivialPixelsAreSilent;
begin
  TRuleAssert.Silent(TComponentFixedPixelsRule.Create, PaintUnit(
    '  Canvas.Pen.Width := 1;'#10'  Canvas.FillRect(Rect(0, 0, ScaleValue(16), MulDiv(16, CurrentPPI, 96)));'#10 +
    '  X := Width div 2;'#10'  Canvas.Font.Size := 10;'#10'  Canvas.Brush.Color := $00FF8000;'#10 +
    // Eigene Skalierhelfer (#647).
    '  Canvas.FillRect(Rect(Scale(3), 0, ScaleDpi(16), Self.Scale(16)));'));
end;

/// <summary>Formular mit Build (Rumpf ABody) und Resize, das Width fest setzt; AUses: uses der Unit.</summary>
function BoundsUnit(const AUses, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'uses'#10'  ' + AUses + ';'#10'type'#10'  TFoo = class(TForm)'#10 +
    '    procedure Build;'#10'  protected'#10'    procedure Resize; override;'#10'  end;'#10'implementation'#10 +
    'procedure TFoo.Build;'#10'var'#10'  mEdit: TEdit;'#10'begin'#10 + ABody + #10'end;'#10 +
    'procedure TFoo.Resize;'#10'begin'#10'  inherited;'#10'  Width := 300;'#10'end;'#10'end.';
end;

procedure TComponentRulesTests.HexColorReportsSystemColorSilent;
begin
  TRuleAssert.Reports(TComponentHardcodedColorRule.Create, PaintUnit('  Canvas.Brush.Color := $00FF8000;'));
  TRuleAssert.Reports(TComponentHardcodedColorRule.Create, PaintUnit('  Canvas.Pen.Color := RGB(255, 128, 0);'));
  TRuleAssert.Silent(TComponentHardcodedColorRule.Create, PaintUnit('  Canvas.Brush.Color := clBtnFace;'));
  TRuleAssert.Reports(TComponentHardcodedColorRule.Create, PaintUnit('  Canvas.Pen.Color := TColor($00FF8000);'));
  // Farben des Themas, nur in TColor umgewandelt bzw. gemischt (#1109).
  TRuleAssert.Silent(TComponentHardcodedColorRule.Create, PaintUnit('  Canvas.Brush.Color := TColor(FColors.Surface);'#10 +
    '  Canvas.Pen.Color := RGB(R, G, B);'));
end;

procedure TComponentRulesTests.FixedBoundsReportWithFix;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Resize meldet component-fixed-pixels, nicht control-fixed-bounds. Skaliert wird über das Ziel selbst (bei
  // Margins über das Steuerelement davor), ohne Objekt über Self.
  mSource := BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.Width := 240;'#10'  Left := mEdit.Left + 8;'#10'  mEdit.Margins.Top := 7;');
  mFindings := TRuleAssert.Findings(TControlFixedBoundsRule.Create, mSource);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.Width := mEdit.ScaleValue(240);'#10'  Left := mEdit.Left + 8;'#10'  mEdit.Margins.Top := 7;'),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  Assert.AreEqual(BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.Width := 240;'#10'  Left := mEdit.Left + ScaleValue(8);'#10'  mEdit.Margins.Top := 7;'),
    TTestEdits.ApplyFix(mSource, mFindings[1].Fixes[0]));
  Assert.AreEqual(BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.Width := 240;'#10'  Left := mEdit.Left + 8;'#10'  mEdit.Margins.Top := mEdit.ScaleValue(7);'),
    TTestEdits.ApplyFix(mSource, mFindings[2].Fixes[0]));
  // Ein Aufruf als Ziel liefe doppelt: Self skaliert. Min und Max reichen den Pixelwert durch.
  mSource := BoundsUnit('Vcl.Forms, Vcl.StdCtrls', '  NewEdit(Self).Top := Max(80, Width);');
  mFindings := TRuleAssert.Findings(TControlFixedBoundsRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(BoundsUnit('Vcl.Forms, Vcl.StdCtrls', '  NewEdit(Self).Top := Max(ScaleValue(80), Width);'),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  // Konstanten mit Pixelwert wie Zahlen; cOrder liegt über der Grenze für Align und bleibt still.
  mSource := StringReplace(BoundsUnit('Vcl.Forms, Vcl.StdCtrls', '  mEdit.Height := cRow;'#10'  mEdit.Top := cOrder;'),
    'implementation'#10, 'implementation'#10'const'#10'  cRow = 24;'#10'  cOrder = 20000;'#10, []);
  mFindings := TRuleAssert.Findings(TControlFixedBoundsRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(StringReplace(mSource, 'mEdit.Height := cRow;', 'mEdit.Height := mEdit.ScaleValue(cRow);', []),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
end;

procedure TComponentRulesTests.FixedBoundsSilentCases;
begin
  TRuleAssert.Silent(TControlFixedBoundsRule.Create, BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.Width := ScaleValue(240);'#10'  mEdit.Top := 0;'#10'  mEdit.Left := 1;'#10 +
    '  Canvas.Pen.Width := 2;'#10'  mEdit.Height := MulDiv(20, CurrentPPI, 96);'#10'  mEdit.Width := Width div 2;' +
    #10'  mEdit.Font.Size := 12;'#10'  mEdit.Font.Height := 14;'#10 +
    // Reihenfolge für Align, kein Pixelwert; Zeilenzahl mal Höhe; Argument eines eigenen Helfers.
    '  mEdit.Top := 30000;'#10'  mEdit.Height := (Length(Caption) + 2) * ScaleValue(20);'#10 +
    '  mEdit.Top := AddRow(30);'));
  // Ohne VCL keine Steuerelemente.
  TRuleAssert.Silent(TControlFixedBoundsRule.Create, BoundsUnit('System.Types', '  mEdit.Width := 240;'));
end;

procedure TComponentRulesTests.FixedBoundsAlignGraphicsAndLocals;
const
  cGraphicUnit = 'unit U;'#10'interface'#10'uses'#10'  Vcl.Forms, Vcl.Graphics;'#10'type'#10 +
    '  TFoo = class(TForm)'#10'    procedure Build;'#10'  end;'#10'implementation'#10'var'#10 +
    '  GMeasure: TBitmap = nil;'#10'procedure TFoo.Build;'#10'var'#10'  mBild: TBitmap;'#10'  Left, X: Integer;'#10 +
    'begin'#10'  GMeasure := TBitmap.Create;'#10'  GMeasure.Width := 8;'#10'  mBild := TBitmap.Create;'#10 +
    '  mBild.Height := 8;'#10'  Left := 12;'#10'  X := Left;'#10'end;'#10'end.';
begin
  TRuleAssert.Silent(TControlFixedBoundsRule.Create, BoundsUnit('Vcl.Forms, Vcl.StdCtrls, Vcl.Controls',
    '  mEdit.Top := 9000;'#10'  mEdit.Align := alBottom;'#10'  mEdit.Left := 1000;'#10'  mEdit.Align := alRight;'));
  TRuleAssert.Silent(TControlFixedBoundsRule.Create, BoundsUnit('Vcl.Forms, Vcl.StdCtrls, Vcl.Controls',
    '  Align := alTop;'#10'  Top := 8000;'));
  // Ohne Align bzw. mit alNone oder an einem anderen Objekt zählt Top weiter.
  Assert.AreEqual(2, Integer(Length(TRuleAssert.Findings(TControlFixedBoundsRule.Create,
    BoundsUnit('Vcl.Forms, Vcl.StdCtrls, Vcl.Controls', '  mEdit.Top := 9000;'#10'  mEdit.Align := alNone;'#10 +
    '  mEdit.Left := 900;'#10'  Align := alBottom;')))));
  TRuleAssert.Silent(TControlFixedBoundsRule.Create, cGraphicUnit);
  // Width der Form selbst bleibt ein Pixelwert.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TControlFixedBoundsRule.Create,
    StringReplace(cGraphicUnit, '  X := Left;', '  X := Left;'#10'  Width := 300;', [])))));
end;

procedure TComponentRulesTests.FixedBoundsSetBoundsAndEdges;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // SetBounds wie vier Zuweisungen: ein Befund je Aufruf, skaliert über das Steuerelement (bei Margins über das
  // davor, ohne Objekt über Self); Breite aus einer Lage bleibt bis auf den festen Anteil.
  mSource := BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.SetBounds(8, 0, Width - 16, 23);'#10'  mEdit.Margins.SetBounds(4, 2, 4, 0);'#10 +
    '  Margins.Bottom := 6;');
  mFindings := TRuleAssert.Findings(TControlFixedBoundsRule.Create, mSource);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual(BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.SetBounds(mEdit.ScaleValue(8), 0, Width - mEdit.ScaleValue(16), mEdit.ScaleValue(23));'#10 +
    '  mEdit.Margins.SetBounds(4, 2, 4, 0);'#10'  Margins.Bottom := 6;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  Assert.AreEqual(BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.SetBounds(8, 0, Width - 16, 23);'#10 +
    '  mEdit.Margins.SetBounds(mEdit.ScaleValue(4), mEdit.ScaleValue(2), mEdit.ScaleValue(4), 0);'#10 +
    '  Margins.Bottom := 6;'), TTestEdits.ApplyFix(mSource, mFindings[1].Fixes[0]));
  Assert.AreEqual(BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.SetBounds(8, 0, Width - 16, 23);'#10'  mEdit.Margins.SetBounds(4, 2, 4, 0);'#10 +
    '  Margins.Bottom := ScaleValue(6);'), TTestEdits.ApplyFix(mSource, mFindings[2].Fixes[0]));
  // Skalierte Werte, 0 und 1, Right und Bottom außerhalb von Margins und Padding, SetBounds mit anderer Zahl von
  // Argumenten.
  TRuleAssert.Silent(TControlFixedBoundsRule.Create, BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.SetBounds(ScaleValue(8), 0, 1, ScaleValue(23));'#10'  mEdit.Margins.SetBounds(0, 1, 0, 1);'#10 +
    '  FArea.Right := 40;'#10'  FArea.Bottom := 40;'#10'  FBounds.SetBounds(40);'));
end;

procedure TComponentRulesTests.AllComponentRulesShareModelInOneRun;
var
  mSource: string;
  mCount: Integer;
begin
  mSource := ControlUnit(cSizeMembers + #10 + cLinkMembers + #10 +
    '  protected'#10'    procedure Loaded; override;'#10'    procedure Paint; override;',
    'constructor TFoo.Create(AOwner: TComponent);'#10'begin'#10'  inherited Create(AOwner);'#10 +
    '  FSize := 10;'#10'end;'#10 +
    'procedure TFoo.SetLink(const Value: TControl);'#10'begin'#10'  FLink := Value;'#10'end;'#10 +
    'procedure TFoo.Loaded;'#10'begin'#10'  Layout;'#10'end;'#10 +
    'procedure TFoo.Paint;'#10'begin'#10'  inherited;'#10'  Canvas.FillRect(Rect(0, 0, 16, 16));'#10 +
    '  Canvas.Brush.Color := $00FF8000;'#10'end;');
  mCount := TRuleAssert.SameAsSeparateRuns([TComponentMissingInheritedRule.Create,
    TComponentDefaultMismatchRule.Create, TComponentMissingFreeNotificationRule.Create,
    TComponentSetterWithoutInvalidateRule.Create, TComponentFixedPixelsRule.Create,
    TComponentHardcodedColorRule.Create], mSource, cLowConfidence);
  Assert.IsTrue(mCount >= 5, 'Treffer mehrerer Regeln: ' + IntToStr(mCount));
end;

const
  cExportUnit = 'unit U;'#10'interface'#10'type'#10'  TBasisExport = class'#10'  public'#10 +
    '    constructor Create;'#10'    destructor Destroy; override;'#10'  end;'#10 +
    '  TExport = class(TBasisExport)'#10'  public'#10'    destructor Destroy; override;'#10'  end;'#10 +
    'implementation'#10'constructor TBasisExport.Create;'#10'begin'#10'end;'#10 +
    'destructor TBasisExport.Destroy;'#10'begin'#10'  inherited;'#10'end;'#10 +
    'destructor TExport.Destroy;'#10'begin'#10'  FDatei.Free;'#10'end;'#10'end.';

procedure TComponentRulesTests.MissingInheritedIssueExample;
var
  mFindings: TArray<TRuleFinding>;
  mFixed: string;
begin
  mFindings := TRuleAssert.Findings(TMissingInheritedRule.Create, cExportUnit);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Destroy ruft inherited nicht auf; die Felder von TBasisExport werden nie freigegeben.',
    mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('"inherited;" einfügen', mFindings[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(cExportUnit, mFindings[0].Fixes[0]);
  Assert.IsTrue(mFixed.Contains('destructor TExport.Destroy;'#10'begin'#10'  FDatei.Free;'#10'  inherited;'#10'end;'),
    mFixed);
  TRuleAssert.Silent(TMissingInheritedRule.Create, mFixed);
end;

procedure TComponentRulesTests.MissingInheritedConstructor;
const
  cHead = 'unit U;'#10'interface'#10'type'#10'  TBasis = class'#10'  public'#10'    constructor Create;'#10 +
    '  end;'#10'  TKind = class(TBasis)'#10'  public'#10;
  cImpl = 'implementation'#10'constructor TBasis.Create;'#10'begin'#10'end;'#10;
var
  mFindings: TArray<TRuleFinding>;
  mSource: string;
begin
  mSource := cHead + '    constructor Create;'#10'  end;'#10 + cImpl +
    'constructor TKind.Create;'#10'begin'#10'  FWert := 1;'#10'end;'#10'end.';
  mFindings := TRuleAssert.Findings(TMissingInheritedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Create ruft inherited nicht auf; die Felder von TBasis werden nie angelegt.', mFindings[0].Message);
  Assert.IsTrue(TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]).Contains(
    'constructor TKind.Create;'#10'begin'#10'  inherited;'#10'  FWert := 1;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  // Eigener Konstruktor mit Parametern: inherited Create ohne Argumente.
  mSource := cHead + '    constructor Create(AWert: Integer);'#10'  end;'#10 + cImpl +
    'constructor TKind.Create(AWert: Integer);'#10'begin'#10'  FWert := AWert;'#10'end;'#10'end.';
  mFindings := TRuleAssert.Findings(TMissingInheritedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('"inherited Create;" einfügen', mFindings[0].Fixes[0].Title);
  // Ruft einen anderen eigenen Konstruktor: still.
  TRuleAssert.Silent(TMissingInheritedRule.Create, cHead + '    constructor Create;'#10 +
    '    constructor CreateLeer;'#10'  end;'#10 + cImpl +
    'constructor TKind.Create;'#10'begin'#10'  inherited;'#10'end;'#10 +
    'constructor TKind.CreateLeer;'#10'begin'#10'  Create;'#10'  FListe := TStringList.Create;'#10'end;'#10'end.');
  // AfterConstruction ohne inherited.
  mFindings := TRuleAssert.Findings(TMissingInheritedRule.Create, cHead +
    '    procedure AfterConstruction; override;'#10'  end;'#10 + cImpl +
    'procedure TKind.AfterConstruction;'#10'begin'#10'  Laden;'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('AfterConstruction ruft inherited nicht auf; die Arbeit von TBasis nach dem Erzeugen entfällt.',
    mFindings[0].Message);
end;

procedure TComponentRulesTests.MissingInheritedSilentCases;
begin
  // Vorfahr TObject: nichts aufzurufen.
  TRuleAssert.Silent(TMissingInheritedRule.Create, 'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10 +
    '  public'#10'    constructor Create;'#10'    destructor Destroy; override;'#10'  end;'#10'implementation'#10 +
    'constructor TFoo.Create;'#10'begin'#10'  FX := 1;'#10'end;'#10 +
    'destructor TFoo.Destroy;'#10'begin'#10'  FX := 0;'#10'end;'#10'end.');
  // Vorfahr ohne eigenen Konstruktor: der Konstruktor ist still.
  TRuleAssert.Silent(TMissingInheritedRule.Create, 'unit U;'#10'interface'#10'type'#10'  TBasis = class'#10 +
    '  end;'#10'  TKind = class(TBasis)'#10'  public'#10'    constructor Create;'#10'  end;'#10'implementation'#10 +
    'constructor TKind.Create;'#10'begin'#10'  FX := 1;'#10'end;'#10'end.');
  // Destroy ohne override meldet destroy-without-override, nicht diese Regel.
  TRuleAssert.Silent(TMissingInheritedRule.Create, StringReplace(cExportUnit,
    '  TExport = class(TBasisExport)'#10'  public'#10'    destructor Destroy; override;',
    '  TExport = class(TBasisExport)'#10'  public'#10'    destructor Destroy;', []));
  // Formular ohne DFM: CreateNew ruft selbst inherited Create (#1109).
  TRuleAssert.Silent(TMissingInheritedRule.Create, 'unit U;'#10'interface'#10'uses Vcl.Forms;'#10'type'#10 +
    '  TMaske = class(TForm)'#10'  public'#10'    constructor CreateMaske(AOwner: TComponent);'#10'  end;'#10 +
    'implementation'#10'constructor TMaske.CreateMaske(AOwner: TComponent);'#10'begin'#10'  CreateNew(AOwner);'#10 +
    '  Caption := ''x'';'#10'end;'#10'end.');
end;

procedure TComponentRulesTests.MissingInheritedComponentsNoDoubleReport;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ControlUnit('  public'#10'    constructor Create(AOwner: TComponent); override;'#10 +
    '    destructor Destroy; override;',
    'constructor TFoo.Create(AOwner: TComponent);'#10'begin'#10'  FSize := 10;'#10'end;'#10 +
    'destructor TFoo.Destroy;'#10'begin'#10'  FLink := nil;'#10'end;');
  mFindings := TRuleAssert.Findings(TMissingInheritedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'Destroy meldet component-missing-inherited');
  Assert.AreEqual('Create ruft inherited nicht auf; die Felder von TCustomControl werden nie angelegt.',
    mFindings[0].Message);
  Assert.AreEqual('"inherited;" einfügen', mFindings[0].Fixes[0].Title, 'override reicht AOwner weiter');
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TComponentMissingInheritedRule.Create, mSource))));
end;

procedure TComponentRulesTests.MissingInheritedMethodsOptionOffAndExclude;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TMissingInheritedRule.Create, cExportUnit,
    '{"rules": {"missing-inherited": {"methods": ["Create"]}}}', 'U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TMissingInheritedRule.Create, cExportUnit,
    '{"rules": {"missing-inherited": {"methods": ["Destroy"]}}}', 'U.pas'))));
  Assert.AreEqual(4, Integer(Length(TMissingInheritedRule.DefaultMethods)));
  TConfigurationParser.Parse('{"rules": {"missing-inherited": {"methods": "Destroy"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"methods" muss eine Liste von Texten sein', mIssues[0].Message);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TMissingInheritedRule.Create, cExportUnit,
    '{"rules": {"missing-inherited": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TMissingInheritedRule.Create, cExportUnit,
    '{"rules": {"missing-inherited": {"exclude": ["Alt/*.pas"]}}}', 'Alt/U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TMissingInheritedRule.Create, cExportUnit,
    '{"rules": {"missing-inherited": {"exclude": ["Alt/*.pas"]}}}', 'Neu/U.pas'))));
end;

function Haupt(const AMessage, ABody: string): string;
begin
  Result :=
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Winapi.Messages, Vcl.Forms;'#10 +
    'type'#10 +
    '  TfrmHaupt = class(TForm)'#10 +
    '  private'#10 +
    '    procedure WMSize(var Msg: TWMSize); message ' + AMessage + ';'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TfrmHaupt.WMSize(var Msg: TWMSize);'#10 +
    'begin'#10 +
    ABody +
    'end;'#10 +
    'end.';
end;

procedure TComponentRulesTests.MessageHandlerIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mSource := Haupt('WM_SIZE', '  AnordnungAnpassen;'#10);
  mFindings := TRuleAssert.Findings(TMessageHandlerWithoutInheritedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('message-handler-without-inherited', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('WMSize ruft inherited nicht auf; die VCL passt Ausrichtung und Anker nicht mehr an.',
    mFindings[0].Message);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(20, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('"inherited;" am Anfang einfügen', mFindings[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.AreEqual(Haupt('WM_SIZE', '  inherited;'#10'  AnordnungAnpassen;'#10), mFixed);
  mTree := TPascalParser.Parse(mFixed);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, mFixed);
end;

procedure TComponentRulesTests.MessageHandlerSilentCases;
begin
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create,
    Haupt('WM_SIZE', '  AnordnungAnpassen;'#10'  inherited WMSize(Msg);'#10));
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create,
    Haupt('WM_SIZE', '  DefaultHandler(Msg);'#10));
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create,
    Haupt('WM_SIZE', '  Msg.Result := DefWindowProc(Handle, Msg.Msg, 0, 0);'#10));
  // Vorgabe von swallow: WM_ERASEBKGND.
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, Haupt('WM_ERASEBKGND', '  Zeichnen;'#10));
  // Eigene Nachricht der Unit: keine Standardbehandlung.
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, StringReplace(Haupt('WM_EIGEN', '  Zeichnen;'#10),
    'type'#10, 'const'#10'  WM_EIGEN = WM_APP + 7;'#10'type'#10, []));
  // Der Handler beantwortet die Nachricht selbst.
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, Haupt('WM_MOUSEACTIVATE',
    '  Msg.Result := MA_NOACTIVATE;'#10));
  // Ohne Vorfahr behandelt TObject nichts.
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, StringReplace(Haupt('WM_SIZE',
    '  AnordnungAnpassen;'#10), 'TfrmHaupt = class(TForm)', 'TfrmHaupt = class', []));
  // Ohne message keine Meldung.
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, StringReplace(Haupt('WM_SIZE',
    '  AnordnungAnpassen;'#10), ' message WM_SIZE;', ';', []));
end;

procedure TComponentRulesTests.MessageHandlerConsequences;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TMessageHandlerWithoutInheritedRule.Create, Haupt('WM_CLOSE', '  Speichern;'#10));
  Assert.AreEqual('WMSize ruft inherited nicht auf; das Fenster schließt nicht mehr.', mFindings[0].Message);
  mFindings := TRuleAssert.Findings(TMessageHandlerWithoutInheritedRule.Create,
    Haupt('Winapi.Messages.WM_PAINT', '  Zeichnen;'#10));
  Assert.AreEqual('WMSize ruft inherited nicht auf; die VCL zeichnet das Steuerelement nicht mehr.',
    mFindings[0].Message);
  Assert.AreEqual('die Standardbehandlung der VCL entfällt',
    TMessageHandlerWithoutInheritedRule.Consequence('CM_TEXTCHANGED'));
  Assert.AreEqual('die Standardbehandlung von Windows bzw. der VCL entfällt',
    TMessageHandlerWithoutInheritedRule.Consequence('WM_USER_FERTIG'));
  Assert.AreEqual('Mausereignisse wie OnClick und OnMouseDown entfallen',
    TMessageHandlerWithoutInheritedRule.Consequence('WM_LBUTTONDOWN'));
end;

procedure TComponentRulesTests.MessageHandlerSwallowOffAndExclude;
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Haupt('WM_SIZE', '  AnordnungAnpassen;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TMessageHandlerWithoutInheritedRule.Create, mSource,
    '{"rules": {"message-handler-without-inherited": {"swallow": ["WM_SIZE"]}}}'))));
  // Eigene Liste ersetzt die Vorgabe: WM_ERASEBKGND wird dann gemeldet.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TMessageHandlerWithoutInheritedRule.Create,
    Haupt('WM_ERASEBKGND', '  Zeichnen;'#10),
    '{"rules": {"message-handler-without-inherited": {"swallow": ["WM_SIZE"]}}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TMessageHandlerWithoutInheritedRule.Create, mSource,
    '{"rules": {"message-handler-without-inherited": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TMessageHandlerWithoutInheritedRule.Create, mSource,
    '{"rules": {"message-handler-without-inherited": {"exclude": ["Source/*.pas"]}}}', 'Source/Haupt.pas'))));
  TConfigurationParser.Parse('{"rules": {"message-handler-without-inherited": {"swallow": "WM_SIZE"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

{ TInheritedOrderTests }

/// <summary>TExport erbt von TBasisExport (Property Name); ACtor und ADtor sind die Rümpfe.</summary>
function Exporte(const AParent, ACtor, ADtor: string): string;
begin
  Result := 'unit Exporte;'#10'interface'#10'type'#10'  TBasisExport = class'#10'  private'#10 +
    '    FName: string;'#10'  public'#10'    constructor Create(const AName: string);'#10 +
    '    destructor Destroy; override;'#10'    property Name: string read FName write FName;'#10'  end;'#10 +
    '  TExport = class(' + AParent + ')'#10'  private'#10'    FDatei, FPuffer: TObject;'#10'  public'#10 +
    '    constructor Create;'#10'    destructor Destroy; override;'#10'  end;'#10'implementation'#10 +
    'constructor TBasisExport.Create(const AName: string);'#10'begin'#10'end;'#10 +
    'destructor TBasisExport.Destroy;'#10'begin'#10'  inherited;'#10'end;'#10 +
    'constructor TExport.Create;'#10'begin'#10 + ACtor + 'end;'#10 +
    'destructor TExport.Destroy;'#10'begin'#10 + ADtor + 'end;'#10'end.';
end;

{ TInheritedOrderTests }

procedure TInheritedOrderTests.DestructorIssueExampleWithFix;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Exporte('TBasisExport', '  inherited Create(''x'');'#10, '  inherited;'#10'  FDatei.Free;'#10);
  mFindings := TRuleAssert.Findings(TInheritedOrderRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('inherited-order', mFindings[0].RuleId);
  Assert.AreEqual('inherited vor dem Freigeben von FDatei; der Vorfahr ist dann schon abgebaut, FDatei darf ' +
    'beim Freigeben nichts mehr von ihm brauchen.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(32, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('inherited an das Ende des Destruktors verschieben', mFindings[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.AreEqual(Exporte('TBasisExport', '  inherited Create(''x'');'#10, '  FDatei.Free;'#10'  inherited;'#10), mFixed);
  TRuleAssert.Silent(TInheritedOrderRule.Create, mFixed);
  // FreeAndNil, Self. und inherited Destroy ebenso.
  TRuleAssert.Reports(TInheritedOrderRule.Create, Exporte('TBasisExport', '',
    '  inherited Destroy;'#10'  if True then'#10'    FreeAndNil(Self.FPuffer);'#10));
end;

procedure TInheritedOrderTests.DestructorSilentCases;
begin
  // Richtige Reihenfolge, fremde Objekte, inherited in try/finally.
  TRuleAssert.Silent(TInheritedOrderRule.Create, Exporte('TBasisExport', '', '  FDatei.Free;'#10'  inherited;'#10));
  TRuleAssert.Silent(TInheritedOrderRule.Create, Exporte('TBasisExport', '', '  inherited;'#10'  Protokoll.Free;'#10));
  TRuleAssert.Silent(TInheritedOrderRule.Create, Exporte('TBasisExport', '',
    '  try'#10'    FDatei.Free;'#10'  finally'#10'    inherited;'#10'  end;'#10));
  // Threads warten in Destroy auf das Ende von Execute: dort gehört inherited an den Anfang.
  TRuleAssert.Silent(TInheritedOrderRule.Create, Exporte('TThread', '', '  inherited;'#10'  FDatei.Free;'#10));
  // Ohne Destruktor in der Vorfahrenkette baut inherited nichts ab.
  TRuleAssert.Silent(TInheritedOrderRule.Create, Exporte('TObject', '', '  inherited;'#10'  FDatei.Free;'#10));
  TRuleAssert.Silent(TInheritedOrderRule.Create, StringReplace(Exporte('TBasisExport', '',
    '  inherited;'#10'  FDatei.Free;'#10), '    destructor Destroy; override;'#10'    property',
    '    property', []));
end;

procedure TInheritedOrderTests.ConstructorAccessBeforeInherited;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Exporte('TBasisExport', '  Name := ''Export'';'#10'  inherited Create(''x'');'#10, '  inherited;'#10);
  mFindings := TRuleAssert.Findings(TInheritedOrderRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Create greift vor inherited auf Name aus TBasisExport zu; der Vorfahr ist noch nicht angelegt.',
    mFindings[0].Message);
  Assert.AreEqual(28, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('inherited an den Anfang des Konstruktors verschieben', mFindings[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.AreEqual(Exporte('TBasisExport', '  inherited Create(''x'');'#10'  Name := ''Export'';'#10, '  inherited;'#10),
    mFixed);
  TRuleAssert.Silent(TInheritedOrderRule.Create, mFixed);
  // Self.FName ebenso; inherited Create mit vorher gesetzter lokaler Variable: ohne Korrektur.
  mFindings := TRuleAssert.Findings(TInheritedOrderRule.Create, StringReplace(Exporte('TBasisExport',
    '  Text := Self.FName;'#10'  inherited Create(Text);'#10, ''), 'constructor TExport.Create;'#10'begin',
    'constructor TExport.Create;'#10'var'#10'  Text: string;'#10'begin', []));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TInheritedOrderTests.ConstructorSilentCases;
begin
  // Eigene Felder vor inherited setzen ist üblich und erlaubt.
  TRuleAssert.Silent(TInheritedOrderRule.Create, Exporte('TBasisExport',
    '  FDatei := nil;'#10'  inherited Create(''x'');'#10'  Name := ''Export'';'#10, ''));
  // Parameter, lokale Variablen und unbekannte Vorfahren.
  TRuleAssert.Silent(TInheritedOrderRule.Create, Exporte('TUnbekannt',
    '  Name := ''Export'';'#10'  inherited Create(''x'');'#10, ''));
  TRuleAssert.Silent(TInheritedOrderRule.Create, StringReplace(Exporte('TBasisExport',
    '  Name := ''Export'';'#10'  inherited Create(Name);'#10, ''), 'constructor TExport.Create;'#10'begin',
    'constructor TExport.Create;'#10'var'#10'  Name: string;'#10'begin', []));
end;

procedure TInheritedOrderTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Exporte('TBasisExport', '', '  inherited;'#10'  FDatei.Free;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedOrderRule.Create, mSource,
    '{"rules": {"inherited-order": "off"}}', 'Source/Exporte.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedOrderRule.Create, mSource,
    '{"rules": {"inherited-order": {"exclude": ["Source/*.pas"]}}}', 'Source/Exporte.pas'))));
end;

{ TInheritedWrongMethodTests }

/// <summary>TKundenForm überschreibt Speichern und Laden von TBasisForm; ADecl ergänzt die Klasse.</summary>
function Kundenform(const ABody, ADecl, AMore: string): string;
begin
  Result := 'unit Kundenform;'#10'interface'#10'type'#10'  TBasisForm = class'#10'  public'#10 +
    '    procedure Speichern; virtual;'#10'    procedure Laden; virtual;'#10 +
    '    procedure Schreiben(const AName: string); virtual;'#10'  end;'#10 +
    '  TKundenForm = class(TBasisForm)'#10'  public'#10'    procedure Speichern; override;'#10 +
    '    procedure Laden; override;'#10 + ADecl + '  end;'#10'implementation'#10 +
    'procedure TKundenForm.Speichern;'#10'begin'#10 + ABody + 'end;'#10 +
    'procedure TKundenForm.Laden;'#10'begin'#10'  inherited;'#10'end;'#10 + AMore + 'end.';
end;

{ TInheritedWrongMethodTests }

procedure TInheritedWrongMethodTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Kundenform('  inherited Laden;'#10'  Protokollieren;'#10, '', '');
  mFindings := TRuleAssert.Findings(TInheritedWrongMethodRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('inherited-wrong-method', mFindings[0].RuleId);
  Assert.AreEqual('Speichern ruft inherited Laden auf; gemeint ist vermutlich inherited Speichern.',
    mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(17, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('inherited Speichern aufrufen', mFindings[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.AreEqual(Kundenform('  inherited Speichern;'#10'  Protokollieren;'#10, '', ''), mFixed);
  TRuleAssert.Silent(TInheritedWrongMethodRule.Create, mFixed);
end;

procedure TInheritedWrongMethodTests.ArgumentsDecideFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Andere Zahl an Argumenten als Parameter: Meldung ohne Korrektur.
  mFindings := TRuleAssert.Findings(TInheritedWrongMethodRule.Create,
    Kundenform('  inherited Schreiben(''x'');'#10, '', ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Gleiche Zahl: Korrektur behält die Argumente.
  mFindings := TRuleAssert.Findings(TInheritedWrongMethodRule.Create, Kundenform('  inherited;'#10,
    '    procedure Schreiben(const AName: string); override;'#10,
    'procedure TKundenForm.Schreiben(const AName: string);'#10'begin'#10'  inherited Laden;'#10 +
    '  inherited Speichern();'#10'end;'#10));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[1].Fixes)));
end;

procedure TInheritedWrongMethodTests.SilentCases;
begin
  // Ruft auch sich selbst geerbt auf: der zweite Aufruf ist gewollt.
  TRuleAssert.Silent(TInheritedWrongMethodRule.Create, Kundenform('  inherited;'#10'  inherited Laden;'#10, '', ''));
  // Property über inherited ohne Klammern, nicht überschriebene Methode, Konstruktoren.
  TRuleAssert.Silent(TInheritedWrongMethodRule.Create, Kundenform('  inherited;'#10'  X := inherited Caption;'#10,
    '', ''));
  TRuleAssert.Silent(TInheritedWrongMethodRule.Create, Kundenform('  inherited;'#10,
    '    procedure Neu;'#10'    constructor Create;'#10, 'procedure TKundenForm.Neu;'#10'begin'#10 +
    '  inherited Laden;'#10'end;'#10'constructor TKundenForm.Create;'#10'begin'#10'  inherited CreateNew(nil);'#10 +
    'end;'#10));
end;

/// <summary>Sortierte Menge über einer Liste: Add fügt über inherited Insert ein; AInsert ist der Rumpf des eigenen
/// Insert.</summary>
function SortierteMenge(const AInsert: string): string;
begin
  Result := 'unit Mengen;'#10'interface'#10'type'#10'  TListe = class'#10'  public'#10 +
    '    function Add(const AWert: string): Integer; virtual;'#10 +
    '    procedure Insert(AIndex: Integer; const AWert: string); virtual;'#10'  end;'#10 +
    '  TMenge = class(TListe)'#10'  public'#10'    function Add(const AWert: string): Integer; override;'#10 +
    '    procedure Insert(AIndex: Integer; const AWert: string); override;'#10'  end;'#10'implementation'#10 +
    'function TMenge.Add(const AWert: string): Integer;'#10'begin'#10'  Result := Suche(AWert);'#10 +
    '  inherited Insert(Result, AWert);'#10'end;'#10 +
    'procedure TMenge.Insert(AIndex: Integer; const AWert: string);'#10'begin'#10 + AInsert + 'end;'#10'end.';
end;

procedure TInheritedWrongMethodTests.OwnReplacementBypassed;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Das eigene Insert ist gesperrt: Add erreicht das geerbte nur über inherited Insert, also gewollt.
  TRuleAssert.Silent(TInheritedWrongMethodRule.Create, SortierteMenge('  raise ENichtErlaubt.Create;'#10));
  // Das eigene Insert ergänzt das geerbte: inherited Insert überspringt die Ergänzung, weiter gemeldet.
  mFindings := TRuleAssert.Findings(TInheritedWrongMethodRule.Create,
    SortierteMenge('  inherited;'#10'  Protokollieren;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Add ruft inherited Insert auf; gemeint ist vermutlich inherited Add.', mFindings[0].Message);
end;

procedure TInheritedWrongMethodTests.AllowedOption;
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Kundenform('  inherited Laden;'#10, '', '');
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedWrongMethodRule.Create, mSource,
    '{"rules": {"inherited-wrong-method": {"allowed": ["Speichern>Laden"]}}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedWrongMethodRule.Create, mSource,
    '{"rules": {"inherited-wrong-method": {"allowed": ["Speich*>*"]}}}'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TInheritedWrongMethodRule.Create, mSource,
    '{"rules": {"inherited-wrong-method": {"allowed": ["Laden>Speichern"]}}}'))));
  Assert.IsTrue(TInheritedWrongMethodRule.Allowed(['Speichern > Laden'], 'Speichern', 'Laden'));
  Assert.IsFalse(TInheritedWrongMethodRule.Allowed(['Speichern'], 'Speichern', 'Laden'));
  // Der Parser verlangt hier Texte, bei magic-number weiter Zahlen.
  TConfigurationParser.Parse('{"rules": {"inherited-wrong-method": {"allowed": [1]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"allowed" muss eine Liste von Texten sein', mIssues[0].Message);
  TConfigurationParser.Parse('{"rules": {"inherited-wrong-method": {"allowed": ["A>B"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  TConfigurationParser.Parse('{"rules": {"magic-number": {"allowed": ["A>B"]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TInheritedWrongMethodTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Kundenform('  inherited Laden;'#10, '', '');
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedWrongMethodRule.Create, mSource,
    '{"rules": {"inherited-wrong-method": "off"}}', 'Source/Kundenform.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInheritedWrongMethodRule.Create, mSource,
    '{"rules": {"inherited-wrong-method": {"exclude": ["Source/*.pas"]}}}', 'Source/Kundenform.pas'))));
end;

{ TGetterSideEffectTests }

/// <summary>TZaehler mit Getter GetWert (Rumpf ABody, Variablen AVars) und GetListe (Rumpf AListe).</summary>
function Zaehler(const ABody, AVars, AListe: string): string;
begin
  Result := 'unit Zaehler;'#10'interface'#10'type'#10'  TZaehler = class'#10'  private'#10 +
    '    FWert, FAbrufe: Integer;'#10'    FListe: TList;'#10'    function GetWert: Integer;'#10 +
    '    function GetListe: TList;'#10'  public'#10'    property Wert: Integer read GetWert;'#10 +
    '    property Liste: TList read GetListe;'#10'  end;'#10'implementation'#10 +
    'function TZaehler.GetWert: Integer;'#10 + AVars + 'begin'#10 + ABody + 'end;'#10 +
    'function TZaehler.GetListe: TList;'#10'begin'#10 + AListe + 'end;'#10'end.';
end;

function GetterFindings(const ASource: string; const AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TGetterSideEffectRule.Create, ASource, AConfig);
end;

function GetterFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := GetterFindings(ASource, '');
end;

{ TGetterSideEffectTests }

procedure TGetterSideEffectTests.IssueExample;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := GetterFindings(Zaehler('  Inc(FAbrufe);'#10'  Result := FWert;'#10, '', '  Result := FListe;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('getter-side-effect', mFindings[0].RuleId);
  Assert.AreEqual('Der Getter GetWert verändert FAbrufe; schon das Anzeigen im Debugger ändert den Zustand.',
    mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(16, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(6, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Die korrigierte Form ist still.
  TRuleAssert.Silent(TGetterSideEffectRule.Create, Zaehler('  Result := FWert;'#10, '', '  Result := FListe;'#10));
end;

procedure TGetterSideEffectTests.KindsOfChange;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Zuweisung (auch über Self.), Dec, neu angelegtes Objekt an eine Methode eines Felds; je Feld eine Meldung.
  mFindings := GetterFindings(Zaehler('  Self.FWert := FWert + 1;'#10'  Dec(FAbrufe);'#10'  Dec(FAbrufe);'#10 +
    '  Result := FWert;'#10, '', '  FListe.Add(TObject.Create);'#10'  Result := FListe;'#10));
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('Der Getter GetWert verändert FWert; schon das Anzeigen im Debugger ändert den Zustand.',
    mFindings[0].Message);
  Assert.AreEqual(16, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('Der Getter GetWert verändert FAbrufe; schon das Anzeigen im Debugger ändert den Zustand.',
    mFindings[1].Message);
  Assert.AreEqual('Der Getter GetListe verändert FListe; schon das Anzeigen im Debugger ändert den Zustand.',
    mFindings[2].Message);
  // Ein if ohne Prüfung des Zugewiesenen ist keine Lazy-Initialisierung.
  Assert.AreEqual(1, Integer(Length(GetterFindings(Zaehler('  if FWert > 0 then'#10'    Inc(FAbrufe);'#10 +
    '  Result := FWert;'#10, '', '  Result := FListe;'#10)))));
end;

procedure TGetterSideEffectTests.InheritedField;
var
  mSource: string;
begin
  mSource := StringReplace(Zaehler('  Inc(FZugriffe);'#10'  Result := FWert;'#10, '', '  Result := FListe;'#10),
    '  TZaehler = class'#10, '  TBasis = class'#10'  protected'#10'    FZugriffe: Integer;'#10'  end;'#10 +
    '  TZaehler = class(TBasis)'#10, []);
  Assert.AreEqual('Der Getter GetWert verändert FZugriffe; schon das Anzeigen im Debugger ändert den Zustand.',
    GetterFindings(mSource)[0].Message);
end;

procedure TGetterSideEffectTests.LazyInitOption;
var
  mPlain, mAssigned_, mViaResult: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mPlain := Zaehler('  Result := FWert;'#10, '', '  if FListe = nil then'#10'    FListe := TList.Create;'#10 +
    '  Result := FListe;'#10);
  mAssigned_ := Zaehler('  Result := FWert;'#10, '', '  if not Assigned(FListe) then'#10'  begin'#10 +
    '    FListe := TList.Create;'#10'    FListe.Add(TObject.Create);'#10'  end;'#10'  Result := FListe;'#10);
  mViaResult := Zaehler('  Result := FWert;'#10, '', '  Result := FListe;'#10'  if Result = nil then'#10 +
    '  begin'#10'    Result := TList.Create;'#10'    FListe := Result;'#10'  end;'#10);
  TRuleAssert.Silent(TGetterSideEffectRule.Create, mPlain);
  TRuleAssert.Silent(TGetterSideEffectRule.Create, mAssigned_);
  TRuleAssert.Silent(TGetterSideEffectRule.Create, mViaResult);
  // Zwischenspeicher mit Merker: if FAbrufe = 0 then begin FWert := …; FAbrufe := 1; end.
  TRuleAssert.Silent(TGetterSideEffectRule.Create, Zaehler('  if FAbrufe = 0 then'#10'  begin'#10 +
    '    FWert := 42;'#10'    FAbrufe := 1;'#10'  end;'#10'  Result := FWert;'#10, '', '  Result := FListe;'#10));
  // Mit allowLazyInit = false wird auch sie gemeldet.
  Assert.AreEqual(1, Integer(Length(GetterFindings(mPlain,
    '{"rules": {"getter-side-effect": {"allowLazyInit": false}}}'))));
  Assert.AreEqual(1, Integer(Length(GetterFindings(mAssigned_,
    '{"rules": {"getter-side-effect": {"allowLazyInit": false}}}'))));
  Assert.AreEqual(1, Integer(Length(GetterFindings(mViaResult,
    '{"rules": {"getter-side-effect": {"allowLazyInit": false}}}'))));
  TConfigurationParser.Parse('{"rules": {"getter-side-effect": {"allowLazyInit": "ja"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"allowLazyInit" muss true oder false sein', mIssues[0].Message);
  TConfigurationParser.Parse('{"rules": {"getter-side-effect": {"allowLazyInit": false}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;

procedure TGetterSideEffectTests.SilentCases;
begin
  // Lokale Variable mit Feldnamen, Result, Methoden ohne Property, anonyme Methoden.
  TRuleAssert.Silent(TGetterSideEffectRule.Create, Zaehler('  FAbrufe := 1;'#10'  Result := FAbrufe;'#10,
    'var'#10'  FAbrufe: Integer;'#10, '  Result := FListe;'#10));
  TRuleAssert.Silent(TGetterSideEffectRule.Create, StringReplace(Zaehler('  Result := FWert;'#10, '',
    '  Result := FListe;'#10), 'end;'#10'end.', 'end;'#10'procedure TZaehler.Zaehlen;'#10'begin'#10 +
    '  Inc(FAbrufe);'#10'end;'#10'end.', []));
  TRuleAssert.Silent(TGetterSideEffectRule.Create, Zaehler('  Ausfuehren(procedure begin Inc(FAbrufe); end);'#10 +
    '  Result := FWert;'#10, '', '  Result := FListe;'#10));
  // Methode eines Felds mit Argument, das nichts anlegt.
  TRuleAssert.Silent(TGetterSideEffectRule.Create, Zaehler('  Result := FListe.IndexOf(nil);'#10, '',
    '  Result := FListe;'#10));
end;

procedure TGetterSideEffectTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Zaehler('  Inc(FAbrufe);'#10'  Result := FWert;'#10, '', '  Result := FListe;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TGetterSideEffectRule.Create, mSource,
    '{"rules": {"getter-side-effect": "off"}}', 'Source/Zaehler.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TGetterSideEffectRule.Create, mSource,
    '{"rules": {"getter-side-effect": {"exclude": ["Source/*.pas"]}}}', 'Source/Zaehler.pas'))));
end;

{ TEqualsWithoutGetHashCodeTests }

/// <summary>TKundenNr überschreibt Equals über FNummer und FName; AMembers ergänzt die Klasse, AMore die
/// Implementierung, AParent den Vorfahren ('' = keiner).</summary>
function KundenNr(const AMembers, AMore, AParent: string): string;
var
  mParent: string;
begin
  mParent := '';
  if AParent <> '' then
  begin
    mParent := '(' + AParent + ')';
  end;
  Result := 'unit Kunden;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'type'#10 +
    '  TKundenNr = class' + mParent + #10'  private'#10'    FNummer: Integer;'#10'    FName: string;'#10'  public'#10 +
    '    function Equals(Obj: TObject): Boolean; override;'#10 + AMembers + '  end;'#10'implementation'#10 +
    'function TKundenNr.Equals(Obj: TObject): Boolean;'#10'begin'#10 +
    '  Result := (Obj is TKundenNr) and (TKundenNr(Obj).FNummer = FNummer) and SameText(TKundenNr(Obj).FName, FName);'#10 +
    'end;'#10 + AMore + 'end.';
end;

function HashFindings(const ASource: string; const AConfig: string; const APath: string):
  TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TEqualsWithoutGetHashCodeRule.Create, ASource, AConfig, APath);
end;

function HashFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := HashFindings(ASource, '', '');
end;

function HashFindings(const ASource: string; const AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := HashFindings(ASource, AConfig, '');
end;

{ TEqualsWithoutGetHashCodeTests }

procedure TEqualsWithoutGetHashCodeTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := KundenNr('', '', '');
  mFindings := HashFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('equals-without-gethashcode', mFindings[0].RuleId);
  Assert.AreEqual('Equals ist überschrieben, GetHashCode nicht; als Schlüssel in TDictionary finden sich gleiche ' +
    'Objekte nicht.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('GetHashCode mit FNummer, FName überschreiben (THashBobJenkins)', mFindings[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.IsTrue(Pos('    function Equals(Obj: TObject): Boolean; override;'#10 +
    '    function GetHashCode: Integer; override;'#10'  end;', mFixed) > 0, mFixed);
  Assert.IsTrue(Pos('end;'#10#10'function TKundenNr.GetHashCode: Integer;'#10'begin'#10 +
    '  Result := THashBobJenkins.GetHashValue(FNummer, SizeOf(FNummer), 0);'#10 +
    '  Result := THashBobJenkins.GetHashValue(LowerCase(FName), Result);'#10'end;'#10'end.', mFixed) > 0, mFixed);
  Assert.IsTrue(Pos('System.Hash', mFixed) > 0, mFixed);
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, mFixed);
end;

procedure TEqualsWithoutGetHashCodeTests.GetHashCodeWithoutEquals;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := StringReplace(KundenNr('', '', ''), 'function Equals(Obj: TObject): Boolean; override;',
    'function GetHashCode: Integer; override;', []);
  mFindings := HashFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('GetHashCode ist überschrieben, Equals nicht; als Schlüssel in TDictionary gelten gleiche ' +
    'Objekte weiter als verschieden.', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TEqualsWithoutGetHashCodeTests.AncestorsAndSilentCases;
var
  mBasis: string;
begin
  // Beides überschrieben.
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, KundenNr('    function GetHashCode: Integer; override;'#10,
    'function TKundenNr.GetHashCode: Integer;'#10'begin'#10'  Result := FNummer;'#10'end;'#10, ''));
  // Ein Vorfahr der Datei überschreibt beides; ein unbekannter Vorfahr gibt keine Aussage.
  mBasis := StringReplace(KundenNr('', '', 'TBasis'), '  TKundenNr = class(TBasis)',
    '  TBasis = class'#10'  public'#10'    function Equals(Obj: TObject): Boolean; override;'#10 +
    '    function GetHashCode: Integer; override;'#10'  end;'#10 +
    '  TKundenNr = class(TBasis)', []);
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, mBasis);
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, KundenNr('', '', 'TUnbekannt'));
  // Eigenes Equals ohne override ist nicht TObject.Equals.
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, StringReplace(KundenNr('', '', ''),
    'function Equals(Obj: TObject): Boolean; override;', 'function Equals(Obj: TObject): Boolean; reintroduce;', []));
end;

procedure TEqualsWithoutGetHashCodeTests.FixNeedsEqualsBodyWithFields;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Equals vergleicht keine eigenen Felder: Meldung ohne Korrektur.
  mFindings := HashFindings(StringReplace(KundenNr('', '', ''),
    '(Obj is TKundenNr) and (TKundenNr(Obj).FNummer = FNummer) and SameText(TKundenNr(Obj).FName, FName)',
    'Obj = Self', []));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TEqualsWithoutGetHashCodeTests.NoFixForFieldsComparedByContent;

  /// <summary>Zahl der Korrekturen, wenn FNummer den Typ AType hat und Equals ihn mit ACompare vergleicht.</summary>
  function FixCount(const AType, ACompare: string): Integer;
  var
    mFindings: TArray<TRuleFinding>;
  begin
    mFindings := HashFindings(KundenNr('', '', '').Replace('FNummer: Integer', 'FNummer: ' + AType)
      .Replace('(TKundenNr(Obj).FNummer = FNummer)', ACompare));
    Assert.AreEqual(1, Integer(Length(mFindings)), ACompare);
    Result := Length(mFindings[0].Fixes);
  end;

begin
  Assert.AreEqual(0, FixCount('TKunde', 'FNummer.Equals(TKundenNr(Obj).FNummer)'));
  Assert.AreEqual(0, FixCount('TKunde', '(FNummer <> nil) and FNummer.Equals(TKundenNr(Obj).FNummer)'));
  Assert.AreEqual(0, FixCount('TBytes', 'SameBytes(FNummer, TKundenNr(Obj).FNummer)'));
  Assert.AreEqual(0, FixCount('Variant', '(TKundenNr(Obj).FNummer = FNummer)'));
  // Dieselbe Referenz bzw. derselbe Wert: Die Bytes des Felds entscheiden wie in Equals.
  Assert.AreEqual(1, FixCount('TKunde', '(TKundenNr(Obj).FNummer = FNummer)'));
  Assert.AreEqual(1, FixCount('Integer', 'SameNumber(FNummer, TKundenNr(Obj).FNummer)'));
end;

/// <summary>Record TSchluessel mit AFields und class operator Equal (AOperator = False: ohne), Schlüssel in
/// ACode.</summary>
function Schluessel(const AFields, ACode: string; AOperator: Boolean): string;
var
  mOperator_: string;
begin
  mOperator_ := '';
  if AOperator then
  begin
    mOperator_ := '    class operator Equal(const A, B: TSchluessel): Boolean;'#10;
  end;
  Result := 'unit Schluessel;'#10'interface'#10'uses'#10'  System.Generics.Collections;'#10'type'#10 +
    '  TSchluessel = record'#10 + AFields + mOperator_ + '  end;'#10'implementation'#10'procedure Zaehlen;'#10 +
    'var'#10'  D: TDictionary<TSchluessel, Integer>;'#10'begin'#10 + ACode + 'end;'#10'end.';
end;

procedure TEqualsWithoutGetHashCodeTests.RecordKeys;
var
  mFindings: TArray<TRuleFinding>;
const
  cFields = '    Name: string;'#10'    Nr: Integer;'#10;
begin
  mFindings := HashFindings(Schluessel(cFields, '  D := TDictionary<TSchluessel, Integer>.Create;'#10, True));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TSchluessel hat class operator Equal, TDictionary vergleicht Schlüssel ohne Comparer aber Byte ' +
    'für Byte; gleiche Schlüssel finden sich nicht.', mFindings[0].Message);
  Assert.AreEqual(15, mFindings[0].Range.StartPos.Line);
  // Kapazität und Mengen sind kein Comparer.
  Assert.AreEqual(2, Integer(Length(HashFindings(Schluessel(cFields,
    '  THashSet<TSchluessel>.Create(10).Free;'#10'  D := TObjectDictionary<TSchluessel, Integer>.Create([]);'#10,
    True)))));
  // Mit Comparer, ohne Operator, nur Ganzzahlfelder (Byte-Vergleich passt), Schlüssel nicht als erster Typ.
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, Schluessel(cFields,
    '  D := TDictionary<TSchluessel, Integer>.Create(TSchluesselComparer.Create);'#10, True));
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, Schluessel(cFields,
    '  D := TDictionary<TSchluessel, Integer>.Create;'#10, False));
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, Schluessel('    Nr, Teil: Integer;'#10,
    '  D := TDictionary<TSchluessel, Integer>.Create;'#10, True));
  TRuleAssert.Silent(TEqualsWithoutGetHashCodeRule.Create, Schluessel(cFields,
    '  TDictionary<Integer, TSchluessel>.Create.Free;'#10, True));
end;

procedure TEqualsWithoutGetHashCodeTests.HashExpressions;
begin
  Assert.AreEqual('THashBobJenkins.GetHashValue(FNr, SizeOf(FNr), 0)',
    TEqualsWithoutGetHashCodeRule.HashExpression('FNr', 'Integer', '', '0'));
  Assert.AreEqual('THashBobJenkins.GetHashValue(FName, Result)',
    TEqualsWithoutGetHashCodeRule.HashExpression('FName', 'string', 'SameStr', 'Result'));
  Assert.AreEqual('THashBobJenkins.GetHashValue(AnsiLowerCase(FName), 0)',
    TEqualsWithoutGetHashCodeRule.HashExpression('FName', 'UnicodeString', 'AnsiSameText', '0'));
end;

procedure TEqualsWithoutGetHashCodeTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := KundenNr('', '', '');
  Assert.AreEqual(0, Integer(Length(HashFindings(mSource, '{"rules": {"equals-without-gethashcode": "off"}}',
    'Source/Kunden.pas'))));
  Assert.AreEqual(0, Integer(Length(HashFindings(mSource,
    '{"rules": {"equals-without-gethashcode": {"exclude": ["Source/*.pas"]}}}', 'Source/Kunden.pas'))));
end;

procedure TComponentRulesTests.PixelHelperByNameIsSilent;
begin
  TRuleAssert.Silent(TComponentFixedPixelsRule.Create, PaintUnit(
    '  Canvas.FillRect(Rect(UiPx(4), Px(Self, 12), FTheme.UiPx(16), ToDpi(16)));'#10 +
    '  Canvas.FillRect(Rect(0, 0, 1, (Width + 7) div 8));'));
  TRuleAssert.Silent(TControlFixedBoundsRule.Create, BoundsUnit('Vcl.Forms, Vcl.StdCtrls',
    '  mEdit.Width := UiPx(240);'#10'  mEdit.SetBounds(UiPx(4), UiPx(4), Width - UiPx(8), Px(Self, 20));'));
  TRuleAssert.Reports(TComponentFixedPixelsRule.Create, PaintUnit('  Canvas.FillRect(Rect(0, 0, (16 + 5), 1));'));
end;

procedure TComponentRulesTests.SetterRepaintingThroughOwnMethodIsSilent;
const
  cMembers = cColorMembers + #10'  private'#10'    procedure FillChanged;'#10'    procedure Draw;';
  cSetter = 'procedure TFoo.SetFill(const Value: TColor);'#10'begin'#10'  FFill := Value;'#10'  FillChanged;'#10 +
    'end;'#10;
begin
  TRuleAssert.Silent(TComponentSetterWithoutInvalidateRule.Create, ControlUnit(cMembers, cPaintFill + cSetter +
    'procedure TFoo.FillChanged;'#10'begin'#10'  Draw;'#10'end;'#10'procedure TFoo.Draw;'#10'begin'#10 +
    '  Invalidate;'#10 +
    'end;'));
  // Zwei Methoden, die sich gegenseitig aufrufen, ohne neu zu zeichnen.
  TRuleAssert.Reports(TComponentSetterWithoutInvalidateRule.Create, ControlUnit(cMembers, cPaintFill + cSetter +
    'procedure TFoo.FillChanged;'#10'begin'#10'  Draw;'#10'end;'#10'procedure TFoo.Draw;'#10'begin'#10 +
    '  FillChanged;'#10'end;'));
end;

procedure TComponentRulesTests.DefaultFromConstantIsCompared;
  function WithValue(const AValue, AConst: string): string;
  begin
    Result := StringReplace(ControlUnit(cSizeMembers, 'constructor TFoo.Create(AOwner: TComponent);'#10'begin'#10 +
      '  inherited Create(AOwner);'#10'  FSize := ' + AValue + ';'#10'end;'), 'type'#10, AConst + 'type'#10, []);
  end;

begin
  TRuleAssert.Silent(TComponentDefaultMismatchRule.Create, WithValue('cSize', 'const'#10'  cSize = 5;'#10));
  TRuleAssert.Silent(TComponentDefaultMismatchRule.Create, WithValue('cFremd', ''));
  TRuleAssert.Reports(TComponentDefaultMismatchRule.Create, WithValue('cSize', 'const'#10'  cSize = 6;'#10));
end;

procedure TComponentRulesTests.OwnMessageAsExpressionIsSilent;
begin
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, Haupt('WM_APP + 7', '  Zeichnen;'#10));
  TRuleAssert.Silent(TMessageHandlerWithoutInheritedRule.Create, Haupt('Winapi.Messages.WM_USER + 7',
    '  Zeichnen;'#10));
end;

initialization
  TDUnitX.RegisterTestFixture(TComponentRulesTests);
  TDUnitX.RegisterTestFixture(TInheritedOrderTests);
  TDUnitX.RegisterTestFixture(TInheritedWrongMethodTests);
  TDUnitX.RegisterTestFixture(TGetterSideEffectTests);
  TDUnitX.RegisterTestFixture(TEqualsWithoutGetHashCodeTests);

end.

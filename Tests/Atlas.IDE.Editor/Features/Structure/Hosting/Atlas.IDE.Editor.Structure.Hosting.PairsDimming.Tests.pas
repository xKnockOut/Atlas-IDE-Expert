unit Atlas.IDE.Editor.Structure.Hosting.PairsDimming.Tests;

// Abblenden inaktiver Zweige (#615), ungenutzter (#621) und verschiebbarer uses-Einträge (#2465): Spalten, Schalter,
// Meldung der gezeichneten Elemente (#628).

interface

uses
  DUnitX.TestFramework,
  System.Types,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Structure.Hosting.PairsDimming;

type
  /// Problemspeicher mit einem inaktiven Zweig, einem ungenutzten und einem verschiebbaren uses-Eintrag in Zeile 1.
  TFakeStore = class(TInterfacedObject, IAtlasProblemStore)
  public
    IsAvailable: Boolean;
    /// Zuletzt übergebene Tabweite.
    TabWidth: Integer;
    function Available: Boolean;
    function Version: Integer;
    function ForFile(const AFileName: string): TArray<TAtlasProblem>;
    function Stamp(const AFileName: string): Integer;
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    function Inactive(const AFileName: string): TArray<TAtlasProblem>;
    function UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
    function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
  end;

  /// Merkt sich die gemeldeten Elemente; ausgeblendet ist HiddenElement, wenn HasHidden gesetzt ist.
  TFakeElements = class(TInterfacedObject, IAtlasEditorElements)
  public
    HasHidden: Boolean;
    HiddenElement: TAtlasDrawnElement;
    Reported: TArray<TAtlasDrawnElement>;
    TopRow: Integer;
    LineHeight: Integer;
    procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
    function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
    function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
    function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
    function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
    procedure Reset;
    procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasPairsDimmingTests = class
  private
    FStore: TFakeStore;
    FStoreRef: IAtlasProblemStore;
    FElements: TFakeElements;
    FElementsRef: IAtlasEditorElements;
    FDimming: TAtlasPairsDimming;
    FSettings: TAtlasPluginSettings;
    /// Neues Zeichnen mit FSettings und Tabweite 4.
    procedure BeginPaint;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BranchesAndUnusedUsesAreDimmed;
    [Test]
    procedure EachKindHasItsSwitch;
    [Test]
    procedure HiddenElementsStayNormal;
    [Test]
    procedure NothingWithoutProblemStore;
    [Test]
    procedure NothingWhenAtlasIsOff;
    [Test]
    procedure TabWidthIsAskedOncePerPaint;
    [Test]
    procedure DiagnosedLineComparesTheRun;
    [Test]
    procedure ReportNamesWhatWasDimmed;
    [Test]
    procedure ColorsLieBetweenTextAndGround;
  end;

implementation

const
  cFileName = 'A.pas';
  cLine = 1;

{ TFakeStore }

function TFakeStore.Available: Boolean;
begin
  Result := IsAvailable;
end;

function TFakeStore.Version: Integer;
begin
  Result := 1;
end;

function TFakeStore.ForFile(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
end;

function TFakeStore.Stamp(const AFileName: string): Integer;
begin
  Result := 0;
end;

function TFakeStore.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  AText := #9'Foo;';
  Result := (AFileName = cFileName) and (ALine = cLine);
end;

function TFakeStore.Inactive(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  SetLength(Result, 1);
end;

function TFakeStore.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  SetLength(Result, 1);
end;

/// Spalten AFirst bis ALast in der Beispielzeile, sonst keine.
function SpanIn(ALine, AFirst, ALast: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if ALine = cLine then
  begin
    Result := [TAtlasColumnSpan.Create(AFirst, ALast)];
  end;
end;

function TFakeStore.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  TabWidth := ATabWidth;
  Result := SpanIn(ALine, 1, 4);
end;

function TFakeStore.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  TabWidth := ATabWidth;
  Result := SpanIn(ALine, 6, 9);
end;

function TFakeStore.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  TabWidth := ATabWidth;
  Result := SpanIn(ALine, 11, 14);
end;

{ TFakeElements }

procedure TFakeElements.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
begin
  Reported := Reported + [ATarget.Element];
  TopRow := ATopRow;
  LineHeight := ALineHeight;
end;

function TFakeElements.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := FileHidden(AElement, AFileName);
end;

function TFakeElements.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := HasHidden and (AElement = HiddenElement) and (AFileName = cFileName);
end;

function TFakeElements.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
begin
  Result := nil;
end;

function TFakeElements.TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  ATargets := nil;
  Result := False;
end;

procedure TFakeElements.Reset;
begin
  Reported := nil;
end;

procedure TFakeElements.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  // Nicht gebraucht.
end;

{ TAtlasPairsDimmingTests }

procedure TAtlasPairsDimmingTests.Setup;
begin
  FStore := TFakeStore.Create;
  FStoreRef := FStore;
  FStore.IsAvailable := True;
  FElements := TFakeElements.Create;
  FElementsRef := FElements;
  FDimming := TAtlasPairsDimming.Create(FElementsRef, FStoreRef);
  FSettings := Default(TAtlasPluginSettings);
  FSettings.Enabled := True;
  FSettings.InactiveDim := True;
  FSettings.DimUnusedUses := True;
  FSettings.HighlightMovableUses := True;
  BeginPaint;
end;

procedure TAtlasPairsDimmingTests.TearDown;
begin
  FDimming.Free;
  FElementsRef := nil;
  FStoreRef := nil;
  FSettings := Default(TAtlasPluginSettings);
end;

procedure TAtlasPairsDimmingTests.BeginPaint;
begin
  FDimming.BeginPaint(FSettings);
  FDimming.TabWidth := 4;
end;

procedure TAtlasPairsDimmingTests.BranchesAndUnusedUsesAreDimmed;
var
  mSpans: TArray<TAtlasColumnSpan>;
begin
  mSpans := FDimming.Inactive(cFileName, cLine);
  Assert.AreEqual(2, Integer(Length(mSpans)));
  Assert.AreEqual(1, mSpans[0].First);
  Assert.AreEqual(6, mSpans[1].First);
  Assert.AreEqual(4, FStore.TabWidth);
  Assert.AreEqual(0, Integer(Length(FDimming.Inactive(cFileName, 0))));
end;

procedure TAtlasPairsDimmingTests.EachKindHasItsSwitch;
var
  mSpans: TArray<TAtlasColumnSpan>;
begin
  FSettings.InactiveDim := False;
  BeginPaint;
  mSpans := FDimming.Inactive(cFileName, cLine);
  Assert.AreEqual(1, Integer(Length(mSpans)));
  Assert.AreEqual(6, mSpans[0].First, 'nur uses-Einträge');
  FSettings.InactiveDim := True;
  FSettings.DimUnusedUses := False;
  BeginPaint;
  mSpans := FDimming.Inactive(cFileName, cLine);
  Assert.AreEqual(1, Integer(Length(mSpans)));
  Assert.AreEqual(1, mSpans[0].First, 'nur Zweige');
  Assert.AreEqual(1, Integer(Length(FDimming.Movable(cFileName, cLine))));
  FSettings.HighlightMovableUses := False;
  BeginPaint;
  Assert.AreEqual(0, Integer(Length(FDimming.Movable(cFileName, cLine))));
end;

procedure TAtlasPairsDimmingTests.HiddenElementsStayNormal;
begin
  FElements.HasHidden := True;
  FElements.HiddenElement := TAtlasDrawnElement.InactiveDim;
  Assert.AreEqual(1, Integer(Length(FDimming.Inactive(cFileName, cLine))));
  Assert.AreEqual(2, Integer(Length(FDimming.Inactive('B.pas', cLine))), 'nur in dieser Datei');
  FElements.HiddenElement := TAtlasDrawnElement.UnusedUses;
  Assert.AreEqual(1, Integer(Length(FDimming.Inactive(cFileName, cLine))));
  FElements.HiddenElement := TAtlasDrawnElement.MovableUses;
  Assert.AreEqual(0, Integer(Length(FDimming.Movable(cFileName, cLine))));
end;

procedure TAtlasPairsDimmingTests.NothingWithoutProblemStore;
begin
  Assert.AreEqual(2, Integer(Length(FDimming.Inactive(cFileName, cLine))));
  FStore.IsAvailable := False;
  Assert.AreEqual(0, Integer(Length(FDimming.Inactive(cFileName, cLine))));
  Assert.AreEqual(0, Integer(Length(FDimming.Movable(cFileName, cLine))));
end;

procedure TAtlasPairsDimmingTests.NothingWhenAtlasIsOff;
begin
  Assert.AreEqual(1, Integer(Length(FDimming.Movable(cFileName, cLine))));
  FSettings.Enabled := False;
  BeginPaint;
  Assert.AreEqual(0, Integer(Length(FDimming.Inactive(cFileName, cLine))));
  Assert.AreEqual(0, Integer(Length(FDimming.Movable(cFileName, cLine))));
end;

procedure TAtlasPairsDimmingTests.TabWidthIsAskedOncePerPaint;
begin
  Assert.IsFalse(FDimming.NeedsTabWidth, 'gesetzt');
  FDimming.BeginPaint(FSettings);
  Assert.IsTrue(FDimming.NeedsTabWidth, 'neues Zeichnen');
  FStore.IsAvailable := False;
  Assert.IsFalse(FDimming.NeedsTabWidth, 'ohne Befunde unnötig');
end;

procedure TAtlasPairsDimmingTests.DiagnosedLineComparesTheRun;
begin
  // Ein Tab zu 4 Spalten: Foo steht im geprüften Text ab Spalte 5.
  Assert.IsTrue(FDimming.InDiagnosedLine(cFileName, cLine, 'Foo', 5));
  Assert.IsFalse(FDimming.InDiagnosedLine(cFileName, cLine, 'Foo', 4));
  Assert.IsFalse(FDimming.InDiagnosedLine(cFileName, 0, 'Foo', 5), 'Zeile unbekannt');
end;

procedure TAtlasPairsDimmingTests.ReportNamesWhatWasDimmed;
begin
  FDimming.Inactive(cFileName, cLine);
  FDimming.Report(cFileName, cLine, TRect.Create(0, 20, 100, 36), 7);
  Assert.AreEqual(2, Integer(Length(FElements.Reported)));
  Assert.IsTrue(FElements.Reported[0] = TAtlasDrawnElement.InactiveDim);
  Assert.IsTrue(FElements.Reported[1] = TAtlasDrawnElement.UnusedUses);
  Assert.AreEqual(7, FElements.TopRow);
  Assert.AreEqual(16, FElements.LineHeight);
  // Zeile ohne abgeblendete Teile: nichts mehr zu melden.
  FElements.Reported := nil;
  FDimming.Inactive(cFileName, 0);
  FDimming.Report(cFileName, 0, TRect.Create(0, 20, 100, 36), 7);
  Assert.AreEqual(0, Integer(Length(FElements.Reported)));
end;

procedure TAtlasPairsDimmingTests.ColorsLieBetweenTextAndGround;
begin
  // Heller Text auf Schwarz: 45 % von 255 beim Abblenden, 70 % des Akzents bei verschiebbaren Einträgen.
  Assert.AreEqual(115, Integer(TAtlasPairsDimming.DimColor($FFFFFF, 0) and $FF), 'Abblenden');
  Assert.AreEqual(140, Integer(TAtlasPairsDimming.MovableColor($C8C8C8, 0) and $FF), '200 zu 70 %');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPairsDimmingTests);

end.

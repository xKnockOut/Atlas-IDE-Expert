/// <summary>Tests für die gezeichneten Elemente der Änderungsmarken.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Elements.Tests;

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.EditorElements;

type
  /// <summary>Gezeichnete Elemente: merkt sich die letzte Meldung und blendet Hides in jeder Datei aus.</summary>
  TFakeElements = class(TInterfacedObject, IAtlasEditorElements)
  public
    /// <summary>Ausgeblendetes Element.</summary>
    Hides: TAtlasDrawnElement;
    /// <summary>Zuletzt gemeldetes Ziel.</summary>
    Target: TAtlasHideTarget;
    /// <summary>Zuletzt gemeldete Fläche.</summary>
    Rect: TRect;
    /// <summary>Oberste Zeile und Zeilenhöhe der letzten Meldung.</summary>
    TopRow, LineHeight: Integer;
    /// <summary>Hält die Meldung fest.</summary>
    procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
    /// <summary>Hier nie gefragt.</summary>
    function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
    /// <summary>Hides ist ausgeblendet.</summary>
    function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
    /// <summary>Hier nie gefragt.</summary>
    function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
    /// <summary>Hier nie gefragt.</summary>
    function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
    /// <summary>Hier nie gerufen.</summary>
    procedure Reset;
    /// <summary>Hier nie gerufen.</summary>
    procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
  end;

  /// <summary>Tests von TAtlasLineElements mit nachgestelltem Dienst.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineElementsTests = class
  private
    /// <summary>Dienst von Base, der nur die Zeilenhistorie ausblendet.</summary>
    FFake: TFakeElements;
    /// <summary>Hält FFake.</summary>
    FElements: IAtlasEditorElements;
  public
    /// <summary>Dienst, der die Zeilenhistorie ausblendet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Dienst frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Rinne und Historie fragen je nach ihrem Element.</summary>
    [Test]
    procedure AsksForItsOwnElement;
    /// <summary>Painted meldet Element, Datei, Zeile und Fläche.</summary>
    [Test]
    procedure ReportsWhatIsPainted;
    /// <summary>Ohne Dienst ist nichts ausgeblendet, und Melden schadet nicht.</summary>
    [Test]
    procedure WithoutServiceNothingIsHidden;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Hosting.Elements;

{ TFakeElements }

procedure TFakeElements.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
begin
  Target := ATarget;
  Rect := ARect;
  TopRow := ATopRow;
  LineHeight := ALineHeight;
end;

function TFakeElements.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := False;
end;

function TFakeElements.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := AElement = Hides;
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
  // Hier ohne Wirkung.
end;

procedure TFakeElements.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  // Hier ohne Wirkung.
end;

{ TAtlasLineElementsTests }

procedure TAtlasLineElementsTests.Setup;
begin
  FFake := TFakeElements.Create;
  FElements := FFake;
  FFake.Hides := TAtlasDrawnElement.GitBlame;
end;

procedure TAtlasLineElementsTests.TearDown;
begin
  FElements := nil;
  FFake := nil;
end;

procedure TAtlasLineElementsTests.AsksForItsOwnElement;
begin
  Assert.IsTrue(TAtlasLineElements.BlameHidden(FElements, 'A.pas'));
  Assert.IsFalse(TAtlasLineElements.GutterHidden(FElements, 'A.pas'));
  FFake.Hides := TAtlasDrawnElement.GitGutter;
  Assert.IsFalse(TAtlasLineElements.BlameHidden(FElements, 'A.pas'));
  Assert.IsTrue(TAtlasLineElements.GutterHidden(FElements, 'A.pas'));
end;

procedure TAtlasLineElementsTests.ReportsWhatIsPainted;
begin
  TAtlasLineElements.Painted(FElements, TAtlasLineElements.Gutter('A.pas', 7, 'x := 1;'), TRect.Create(1, 2, 3, 4), 5,
    16);
  Assert.IsTrue(FFake.Target.Element = TAtlasDrawnElement.GitGutter);
  Assert.AreEqual('A.pas', FFake.Target.FileName);
  Assert.AreEqual(7, FFake.Target.Line);
  Assert.AreEqual(4, FFake.Rect.Bottom);
  Assert.AreEqual(5, FFake.TopRow);
  Assert.AreEqual(16, FFake.LineHeight);
  TAtlasLineElements.Painted(FElements, TAtlasLineElements.Blame('A.pas', 8, ''), TRect.Create(1, 2, 3, 4), 5, 16);
  Assert.IsTrue(FFake.Target.Element = TAtlasDrawnElement.GitBlame);
  Assert.AreEqual(8, FFake.Target.Line);
end;

procedure TAtlasLineElementsTests.WithoutServiceNothingIsHidden;
begin
  Assert.IsFalse(TAtlasLineElements.GutterHidden(nil, 'A.pas'));
  Assert.IsFalse(TAtlasLineElements.BlameHidden(nil, 'A.pas'));
  TAtlasLineElements.Painted(nil, TAtlasLineElements.Gutter('A.pas', 7, ''), TRect.Create(1, 2, 3, 4), 5, 16);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineElementsTests);

end.

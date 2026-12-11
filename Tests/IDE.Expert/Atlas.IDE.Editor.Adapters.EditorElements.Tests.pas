unit Atlas.IDE.Editor.Adapters.EditorElements.Tests;

// Tests der Verbindung des Editors zu den gezeichneten Elementen von Base (Atlas.IDE.Editor.Adapters.EditorElements,
// #2929): ohne Quelle tun die Aufrufe nichts und Abfragen liefern False bzw. nichts; mit Quelle gehen Aufrufe und
// Antworten unverändert durch, auch über den Stellvertreter.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.Adapters.EditorElements;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorElementsTests = class
  private
    FSource: IAtlasEditorElements;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Quelle: nichts ausgeblendet, keine Treffer, kein Klick.</summary>
    [Test]
    procedure WithoutSourceNothingHappens;
    /// <summary>Target baut das Ziel aus Element, Datei, Zeile und Anker.</summary>
    [Test]
    procedure TargetCarriesItsParts;
    /// <summary>Mit Quelle kommen Zeichnen, Ausblenden, Zeilentreffer und Klick von der Quelle.</summary>
    [Test]
    procedure CallsGoToTheSource;
    /// <summary>Der Stellvertreter folgt der gesetzten Quelle, auch nach dem Zurücknehmen.</summary>
    [Test]
    procedure ProxyFollowsTheCurrentSource;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide;

type
  /// <summary>Quelle, die ihre Aufrufe mitschreibt und feste Antworten gibt: ausgeblendet ist alles in "Hidden.pas" (mit Anker "x").
  /// </summary>
  TElementsFake = class(TInterfacedObject, IAtlasEditorElements)
  private
    FPainted: Integer;
    FLastRow: Integer;
    FResets: Integer;
    FMenuSet: Boolean;
  public
    procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
    function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
    function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
    function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
    function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
    procedure Reset;
    procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
    property Painteds: Integer read FPainted;
    property LastRow: Integer read FLastRow;
    property Resets: Integer read FResets;
    property MenuSet: Boolean read FMenuSet;
  end;

procedure TElementsFake.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
begin
  Inc(FPainted);
  FLastRow := ATopRow;
end;

function TElementsFake.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := (AFileName = 'Hidden.pas') and (AAnchor = 'x');
end;

function TElementsFake.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := AFileName = 'Hidden.pas';
end;

function TElementsFake.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
begin
  Result := nil;
  SetLength(Result, ALine);
end;

function TElementsFake.TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  ATargets := nil;
  SetLength(ATargets, 1);
  Result := True;
end;

procedure TElementsFake.Reset;
begin
  Inc(FResets);
end;

procedure TElementsFake.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  FMenuSet := Assigned(AProc);
end;

function Target: TAtlasHideTarget;
begin
  Result := TAtlasEditorElements.Target(TAtlasDrawnElement.InlayHints, 'A.pas', 3, 'x');
end;

procedure TAtlasEditorElementsTests.Setup;
begin
  TAtlasEditorElements.Use(nil);
end;

procedure TAtlasEditorElementsTests.TearDown;
begin
  TAtlasEditorElements.Use(nil);
  FSource := nil;
end;

procedure TAtlasEditorElementsTests.WithoutSourceNothingHappens;
var
  mTargets: TArray<TAtlasHideTarget>;
begin
  TAtlasEditorElements.Painted(Target, Rect(0, 0, 1, 1), 0, 10);
  Assert.IsFalse(TAtlasEditorElements.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'));
  Assert.IsFalse(TAtlasEditorElements.FileHidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas'));
  Assert.AreEqual(0, Integer(Length(TAtlasEditorElements.OnLine('A.pas', 2))));
  Assert.IsFalse(TAtlasEditorElements.TakeClick('A.pas', mTargets));
  Assert.AreEqual(0, Integer(Length(mTargets)));
  TAtlasEditorElements.Reset;
  TAtlasEditorElements.SetOverlayMenu(nil);
end;

procedure TAtlasEditorElementsTests.TargetCarriesItsParts;
var
  mTarget: TAtlasHideTarget;
begin
  mTarget := Target;
  Assert.AreEqual(Ord(TAtlasDrawnElement.InlayHints), Ord(mTarget.Element));
  Assert.AreEqual('A.pas', mTarget.FileName);
  Assert.AreEqual(3, mTarget.Line);
end;

procedure TAtlasEditorElementsTests.CallsGoToTheSource;
var
  mFake: TElementsFake;
  mTargets: TArray<TAtlasHideTarget>;
begin
  mFake := TElementsFake.Create;
  FSource := mFake;
  TAtlasEditorElements.Use(FSource);
  TAtlasEditorElements.Painted(Target, Rect(0, 0, 1, 1), 7, 10);
  Assert.AreEqual(1, mFake.Painteds);
  Assert.AreEqual(7, mFake.LastRow);
  Assert.IsTrue(TAtlasEditorElements.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'));
  Assert.IsFalse(TAtlasEditorElements.Hidden(TAtlasDrawnElement.InlayHints, 'A.pas', 'x'));
  Assert.IsTrue(TAtlasEditorElements.FileHidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas'));
  Assert.AreEqual(2, Integer(Length(TAtlasEditorElements.OnLine('A.pas', 2))));
  Assert.IsTrue(TAtlasEditorElements.TakeClick('A.pas', mTargets));
  Assert.AreEqual(1, Integer(Length(mTargets)));
  TAtlasEditorElements.Reset;
  Assert.AreEqual(1, mFake.Resets);
  TAtlasEditorElements.SetOverlayMenu(
    procedure(const ATargets: TArray<TAtlasHideTarget>; const AScreen: TPoint)
    begin
    end);
  Assert.IsTrue(mFake.MenuSet);
end;

procedure TAtlasEditorElementsTests.ProxyFollowsTheCurrentSource;
var
  mProxy: IAtlasEditorElements;
  mFake: TElementsFake;
  mTargets: TArray<TAtlasHideTarget>;
begin
  mProxy := TAtlasEditorElements.Proxy;
  Assert.IsFalse(mProxy.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'), 'ohne Quelle');
  mFake := TElementsFake.Create;
  FSource := mFake;
  TAtlasEditorElements.Use(FSource);
  mProxy.Painted(Target, Rect(0, 0, 1, 1), 4, 10);
  Assert.AreEqual(4, mFake.LastRow);
  Assert.IsTrue(mProxy.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'));
  Assert.IsTrue(mProxy.FileHidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas'));
  Assert.AreEqual(3, Integer(Length(mProxy.OnLine('A.pas', 3))));
  Assert.IsTrue(mProxy.TakeClick('A.pas', mTargets));
  mProxy.Reset;
  Assert.AreEqual(1, mFake.Resets);
  mProxy.SetOverlayMenu(nil);
  Assert.IsFalse(mFake.MenuSet);
  TAtlasEditorElements.Use(nil);
  Assert.IsFalse(mProxy.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'), 'nach dem Zurücknehmen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorElementsTests);

end.

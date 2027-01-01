unit Atlas.IDE.Editor.Adapters.EditorElements.Tests;

// Tests der Verbindung des Editors zu den gezeichneten Elementen von Base (Atlas.IDE.Editor.Adapters.EditorElements,
// #2929): ohne Quelle tun die Aufrufe nichts und Abfragen liefern False bzw. nichts; mit Quelle gehen Aufrufe und
// Antworten unverändert durch, nach dem Trennen (Detach) nicht mehr.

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
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Quelle: nichts ausgeblendet, keine Treffer, kein Klick.</summary>
    [Test]
    procedure WithoutSourceNothingHappens;
    /// <summary>Mit Quelle kommen Zeichnen, Ausblenden, Zeilentreffer und Klick von der Quelle.</summary>
    [Test]
    procedure CallsGoToTheSource;
    /// <summary>Nach Detach gilt dasselbe wie ohne Quelle.</summary>
    [Test]
    procedure DetachedLinkReachesNothing;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.IDE.Editor.Adapters.Link;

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
  Result := TAtlasHideTarget.Create(TAtlasDrawnElement.InlayHints, 'A.pas', 3, 'x');
end;

procedure TAtlasEditorElementsTests.TearDown;
begin
  FSource := nil;
end;

procedure TAtlasEditorElementsTests.WithoutSourceNothingHappens;
var
  mEditorElementsLink: IAtlasEditorElements;
  mTargets: TArray<TAtlasHideTarget>;
begin
  mEditorElementsLink := TAtlasEditorElementsLink.Create(nil);
  mEditorElementsLink.Painted(Target, Rect(0, 0, 1, 1), 0, 10);
  Assert.IsFalse(mEditorElementsLink.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'));
  Assert.IsFalse(mEditorElementsLink.FileHidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas'));
  Assert.AreEqual(0, Integer(Length(mEditorElementsLink.OnLine('A.pas', 2))));
  Assert.IsFalse(mEditorElementsLink.TakeClick('A.pas', mTargets));
  Assert.AreEqual(0, Integer(Length(mTargets)));
  mEditorElementsLink.Reset;
  mEditorElementsLink.SetOverlayMenu(nil);
end;

procedure TAtlasEditorElementsTests.CallsGoToTheSource;
var
  mEditorElementsLink: IAtlasEditorElements;
  mFake: TElementsFake;
  mTargets: TArray<TAtlasHideTarget>;
begin
  mFake := TElementsFake.Create;
  FSource := mFake;
  mEditorElementsLink := TAtlasEditorElementsLink.Create(FSource);
  mEditorElementsLink.Painted(Target, Rect(0, 0, 1, 1), 7, 10);
  Assert.AreEqual(1, mFake.Painteds);
  Assert.AreEqual(7, mFake.LastRow);
  Assert.IsTrue(mEditorElementsLink.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'));
  Assert.IsFalse(mEditorElementsLink.Hidden(TAtlasDrawnElement.InlayHints, 'A.pas', 'x'));
  Assert.IsTrue(mEditorElementsLink.FileHidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas'));
  Assert.AreEqual(2, Integer(Length(mEditorElementsLink.OnLine('A.pas', 2))));
  Assert.IsTrue(mEditorElementsLink.TakeClick('A.pas', mTargets));
  Assert.AreEqual(1, Integer(Length(mTargets)));
  mEditorElementsLink.Reset;
  Assert.AreEqual(1, mFake.Resets);
  mEditorElementsLink.SetOverlayMenu(
    procedure(const ATargets: TArray<TAtlasHideTarget>; const AScreen: TPoint)
    begin
    end);
  Assert.IsTrue(mFake.MenuSet);
end;

procedure TAtlasEditorElementsTests.DetachedLinkReachesNothing;
var
  mFake: TElementsFake;
  mLink: IAtlasEditorElements;
begin
  mFake := TElementsFake.Create;
  FSource := mFake;
  mLink := TAtlasEditorElementsLink.Create(FSource);
  (mLink as TAtlasWorkbenchLink).Detach;
  mLink.Painted(Target, Rect(0, 0, 1, 1), 4, 10);
  mLink.Reset;
  Assert.AreEqual(0, mFake.Painteds);
  Assert.AreEqual(0, mFake.Resets);
  Assert.IsFalse(mLink.Hidden(TAtlasDrawnElement.InlayHints, 'Hidden.pas', 'x'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorElementsTests);

end.

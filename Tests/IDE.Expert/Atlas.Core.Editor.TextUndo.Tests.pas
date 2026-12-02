unit Atlas.Core.Editor.TextUndo.Tests;

// Strg+Z nur für Textänderungen (#3412): Cursorschritte im Rückgängig-Puffer werden übersprungen, Grenze je
// Tastendruck, Wiederherstellen entsprechend.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasTextUndoStepsTests = class
  public
    [Test]
    procedure SkipsCaretStepsUntilTextChanges;
    [Test]
    procedure TextStepFirstTakesOneStep;
    [Test]
    procedure NothingToUndo;
    [Test]
    procedure OnlyCaretStepsLeft;
    [Test]
    procedure StopsAtMaxSteps;
    [Test]
    procedure RedoSkipsCaretSteps;
    [Test]
    procedure SurfaceFromCallbacks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Core.Editor.TextUndo;

type
  /// <summary>Puffer mit einem Stapel von Schritten; jeder Schritt ist der Text danach (gleich = nur Cursor).
  /// </summary>
  TFakeSurface = class(TInterfacedObject, IAtlasTextUndoSurface)
  private
    FText: string;
    FUndo: TArray<string>;
    FRedo: TArray<string>;
    FUndoCount: Integer;
    FRedoCount: Integer;
  public
    constructor Create(const AText: string; const AUndo, ARedo: TArray<string>);
    function Text: string;
    function Step(ARedo: Boolean): Boolean;
    property UndoCount: Integer read FUndoCount;
    property RedoCount: Integer read FRedoCount;
  end;

constructor TFakeSurface.Create(const AText: string; const AUndo, ARedo: TArray<string>);
begin
  inherited Create;
  FText := AText;
  FUndo := Copy(AUndo);
  FRedo := Copy(ARedo);
end;

function TFakeSurface.Text: string;
begin
  Result := FText;
end;

function TFakeSurface.Step(ARedo: Boolean): Boolean;
begin
  if ARedo then
  begin
    Result := FRedoCount < Length(FRedo);
    if Result then
    begin
      FText := FRedo[FRedoCount];
      Inc(FRedoCount);
    end;
  end
  else
  begin
    Result := FUndoCount < Length(FUndo);
    if Result then
    begin
      FText := FUndo[FUndoCount];
      Inc(FUndoCount);
    end;
  end;
end;

{ TAtlasTextUndoStepsTests }

procedure TAtlasTextUndoStepsTests.SkipsCaretStepsUntilTextChanges;
var
  mFake: TFakeSurface;
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  // Zwei Cursorsprünge, dann die Textänderung, dann ein weiterer Schritt, der nicht mehr dran ist.
  mFake := TFakeSurface.Create('abc', TArray<string>.Create('abc', 'abc', 'ab', 'a'), nil);
  mSurface := mFake;
  mResult := TAtlasTextUndoSteps.Run(mSurface, False, 200);
  Assert.IsTrue(mResult.Changed);
  Assert.AreEqual(3, mResult.Steps);
  Assert.AreEqual('ab', mSurface.Text);
  Assert.AreEqual(3, mFake.UndoCount);
end;

procedure TAtlasTextUndoStepsTests.TextStepFirstTakesOneStep;
var
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  mSurface := TFakeSurface.Create('abc', TArray<string>.Create('ab', 'a'), nil);
  mResult := TAtlasTextUndoSteps.Run(mSurface, False, 200);
  Assert.IsTrue(mResult.Changed);
  Assert.AreEqual(1, mResult.Steps);
  Assert.AreEqual('ab', mSurface.Text);
end;

procedure TAtlasTextUndoStepsTests.NothingToUndo;
var
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  mSurface := TFakeSurface.Create('abc', nil, nil);
  mResult := TAtlasTextUndoSteps.Run(mSurface, False, 200);
  Assert.IsFalse(mResult.Changed);
  Assert.AreEqual(0, mResult.Steps);
  mResult := TAtlasTextUndoSteps.Run(nil, False, 200);
  Assert.AreEqual(0, mResult.Steps, 'ohne Puffer');
end;

procedure TAtlasTextUndoStepsTests.OnlyCaretStepsLeft;
var
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  mSurface := TFakeSurface.Create('abc', TArray<string>.Create('abc', 'abc'), nil);
  mResult := TAtlasTextUndoSteps.Run(mSurface, False, 200);
  Assert.IsFalse(mResult.Changed);
  Assert.AreEqual(2, mResult.Steps);
end;

procedure TAtlasTextUndoStepsTests.StopsAtMaxSteps;
var
  mFake: TFakeSurface;
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  mFake := TFakeSurface.Create('abc', TArray<string>.Create('abc', 'abc', 'abc', 'ab'), nil);
  mSurface := mFake;
  mResult := TAtlasTextUndoSteps.Run(mSurface, False, 2);
  Assert.IsFalse(mResult.Changed);
  Assert.AreEqual(2, mResult.Steps);
  Assert.AreEqual(2, mFake.UndoCount, 'nicht weiter als die Grenze');
end;

procedure TAtlasTextUndoStepsTests.RedoSkipsCaretSteps;
var
  mFake: TFakeSurface;
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  mFake := TFakeSurface.Create('ab', TArray<string>.Create('a'), TArray<string>.Create('ab', 'abc'));
  mSurface := mFake;
  mResult := TAtlasTextUndoSteps.Run(mSurface, True, 200);
  Assert.IsTrue(mResult.Changed);
  Assert.AreEqual(2, mResult.Steps);
  Assert.AreEqual('abc', mSurface.Text);
  Assert.AreEqual(0, mFake.UndoCount, 'Wiederherstellen nimmt nichts zurück');
end;

procedure TAtlasTextUndoStepsTests.SurfaceFromCallbacks;
var
  mText: string;
  mUndo: Integer;
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  // Zwei Cursorschritte, dann eine Textänderung; Wiederherstellen gibt es nicht.
  mText := 'abc';
  mUndo := 0;
  mSurface := TAtlasTextUndoSteps.Surface(
    function: string
    begin
      Result := mText;
    end,
    function(ARedo: Boolean): Boolean
    begin
      Result := not ARedo;
      if Result then
      begin
        Inc(mUndo);
        if mUndo = 3 then
        begin
          mText := 'ab';
        end;
      end;
    end);
  mResult := TAtlasTextUndoSteps.Run(mSurface, False, 200);
  Assert.IsTrue(mResult.Changed);
  Assert.AreEqual(3, mResult.Steps);
  Assert.AreEqual('ab', mText);
  mResult := TAtlasTextUndoSteps.Run(mSurface, True, 200);
  Assert.AreEqual(0, mResult.Steps, 'kein Wiederherstellen');
  mSurface := nil;
end;

end.

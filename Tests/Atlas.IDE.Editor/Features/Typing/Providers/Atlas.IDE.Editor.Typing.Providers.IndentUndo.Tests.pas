unit Atlas.IDE.Editor.Typing.Providers.IndentUndo.Tests;

// Strg+Z nimmt zuerst nur die Einrückung zurück (#3325): eigener Schritt, Cursorsprung davor, von der IDE
// zusammengelegter Schritt (Atlas trennt), Änderung dazwischen, andere Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIndentUndoTests = class
  public
    [Test]
    procedure OwnStepTakesIndentOnly;
    [Test]
    procedure SkipsCaretStepBeforeIndent;
    [Test]
    procedure MergedStepIsSplit;
    [Test]
    procedure ChangedTextLeavesKeyToIde;
    [Test]
    procedure OtherFileLeavesKeyToIde;
    [Test]
    procedure NothingRememberedWithoutChange;
    [Test]
    procedure NothingToUndoLeavesKeyToIde;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.IndentUndo,
  Atlas.IDE.Editor.Typing.Providers.IndentUndo;

const
  cOrigin = 'begin'#13#10'  x;';
  cBefore = 'begin'#13#10'  x;'#13#10;
  cAfter = 'begin'#13#10'  x;'#13#10'  ';
  cFile = 'C:\Src\Unit1.pas';

type
  /// <summary>Puffer mit einem Stapel von Schritten wie die IDE: Jeder Eintrag ist der Text vor dem Schritt
  /// (gleich = nur Cursor). Replace legt einen neuen Schritt oben auf.</summary>
  TFakeSurface = class(TInterfacedObject, IAtlasIndentUndoSurface)
  private
    FText: string;
    FUndo: TArray<string>;
    FRedo: TArray<string>;
    FReplaced: Integer;
  public
    constructor Create(const AText: string; const AUndo: TArray<string>);
    function Text: string;
    function Step(ARedo: Boolean): Boolean;
    procedure Replace(const AOld, ANew: string);
    property Replaced: Integer read FReplaced;
  end;

constructor TFakeSurface.Create(const AText: string; const AUndo: TArray<string>);
begin
  inherited Create;
  FText := AText;
  FUndo := Copy(AUndo);
end;

function TFakeSurface.Text: string;
begin
  Result := FText;
end;

function TFakeSurface.Step(ARedo: Boolean): Boolean;
var
  mPrevious: string;
begin
  if ARedo then
  begin
    Result := Length(FRedo) > 0;
    if Result then
    begin
      mPrevious := FText;
      FText := FRedo[High(FRedo)];
      SetLength(FRedo, Length(FRedo) - 1);
      FUndo := FUndo + [mPrevious];
    end;
  end
  else
  begin
    Result := Length(FUndo) > 0;
    if Result then
    begin
      mPrevious := FText;
      FText := FUndo[High(FUndo)];
      SetLength(FUndo, Length(FUndo) - 1);
      FRedo := FRedo + [mPrevious];
    end;
  end;
end;

procedure TFakeSurface.Replace(const AOld, ANew: string);
begin
  Assert.AreEqual(AOld, FText, 'Replace auf dem erwarteten Stand');
  FUndo := FUndo + [FText];
  FRedo := nil;
  FText := ANew;
  Inc(FReplaced);
end;

function NewUndo: IAtlasIndentUndo;
begin
  Result := TAtlasIndentUndo.New;
  Result.Remember(cFile, cBefore, cAfter);
end;

{ TAtlasIndentUndoTests }

procedure TAtlasIndentUndoTests.OwnStepTakesIndentOnly;
var
  mUndo: IAtlasIndentUndo;
  mSurface: IAtlasIndentUndoSurface;
begin
  mUndo := NewUndo;
  // Schritte: Enter der IDE (cOrigin -> cBefore), Einrückung von Atlas (cBefore -> cAfter).
  mSurface := TFakeSurface.Create(cAfter, TArray<string>.Create(cOrigin, cBefore));
  Assert.IsTrue(mUndo.Undo(cFile, mSurface));
  Assert.AreEqual(cBefore, mSurface.Text, 'nur die Einrückung zurück');
  Assert.IsFalse(mUndo.Pending(cFile), 'das zweite Strg+Z gehört der IDE');
  Assert.IsFalse(mUndo.Undo(cFile, mSurface));
end;

procedure TAtlasIndentUndoTests.SkipsCaretStepBeforeIndent;
var
  mUndo: IAtlasIndentUndo;
  mSurface: IAtlasIndentUndoSurface;
begin
  mUndo := NewUndo;
  mSurface := TFakeSurface.Create(cAfter, TArray<string>.Create(cOrigin, cBefore, cAfter));
  Assert.IsTrue(mUndo.Undo(cFile, mSurface));
  Assert.AreEqual(cBefore, mSurface.Text, 'Cursorsprung übersprungen');
end;

procedure TAtlasIndentUndoTests.MergedStepIsSplit;
var
  mUndo: IAtlasIndentUndo;
  mFake: TFakeSurface;
  mSurface: IAtlasIndentUndoSurface;
begin
  mUndo := NewUndo;
  // Die IDE hat Enter und Einrückung zu einem Schritt zusammengelegt (cOrigin -> cAfter).
  mFake := TFakeSurface.Create(cAfter, TArray<string>.Create(cOrigin));
  mSurface := mFake;
  Assert.IsTrue(mUndo.Undo(cFile, mSurface));
  Assert.AreEqual(cBefore, mSurface.Text, 'erstes Strg+Z: Zeilenumbruch bleibt');
  Assert.AreEqual(1, mFake.Replaced);
  Assert.IsTrue(mUndo.Pending(cFile));
  Assert.IsTrue(mUndo.Undo(cFile, mSurface));
  Assert.AreEqual(cOrigin, mSurface.Text, 'zweites Strg+Z: Text vor Enter');
  Assert.IsFalse(mUndo.Pending(cFile));
end;

procedure TAtlasIndentUndoTests.ChangedTextLeavesKeyToIde;
var
  mUndo: IAtlasIndentUndo;
  mSurface: IAtlasIndentUndoSurface;
begin
  mUndo := NewUndo;
  mSurface := TFakeSurface.Create(cAfter + 'y', TArray<string>.Create(cOrigin, cBefore, cAfter));
  Assert.IsFalse(mUndo.Undo(cFile, mSurface));
  Assert.AreEqual(cAfter + 'y', mSurface.Text, 'nichts zurückgenommen');
  Assert.IsFalse(mUndo.Pending(cFile), 'vergessen');
end;

procedure TAtlasIndentUndoTests.OtherFileLeavesKeyToIde;
var
  mUndo: IAtlasIndentUndo;
  mSurface: IAtlasIndentUndoSurface;
begin
  mUndo := NewUndo;
  mSurface := TFakeSurface.Create(cAfter, TArray<string>.Create(cOrigin, cBefore));
  Assert.IsFalse(mUndo.Undo('C:\Src\Unit2.pas', mSurface));
  Assert.AreEqual(cAfter, mSurface.Text);
  Assert.IsFalse(mUndo.Undo(cFile, nil), 'ohne Puffer');
end;

procedure TAtlasIndentUndoTests.NothingRememberedWithoutChange;
var
  mUndo: IAtlasIndentUndo;
begin
  mUndo := TAtlasIndentUndo.New;
  mUndo.Remember(cFile, cBefore, cBefore);
  Assert.IsFalse(mUndo.Pending(cFile));
  mUndo.Remember(cFile, cBefore, cAfter);
  mUndo.Forget;
  Assert.IsFalse(mUndo.Pending(cFile));
end;

procedure TAtlasIndentUndoTests.NothingToUndoLeavesKeyToIde;
var
  mUndo: IAtlasIndentUndo;
  mSurface: IAtlasIndentUndoSurface;
begin
  mUndo := NewUndo;
  mSurface := TFakeSurface.Create(cAfter, nil);
  Assert.IsFalse(mUndo.Undo(cFile, mSurface));
  Assert.IsFalse(mUndo.Pending(cFile));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIndentUndoTests);

end.

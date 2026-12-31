unit Atlas.IDE.Editor.ExpressionType.Hosting.Tip.Tests;

// Typ des markierten Ausdrucks (#689), Fensterteil: Texte aus den Strings,
// Zeilen untereinander, anklickbare Typzeile nur mit Fundort und Sprung über
// OnNavigate.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasExpressionTypeTipTests = class
  public
    [Test]
    procedure TextsFromStrings;
    [Test]
    procedure RowsAndLink;
    [Test]
    procedure WithoutLocationNoNavigation;
    /// <summary>#2561: Schreibweisen und Aktionen stehen in einer Zeile, ein Klick meldet die Aktion.</summary>
    [Test]
    procedure JoinedRowsAndActions;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.IDE.Editor.ExpressionType.Internals.Answer,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.ExpressionType.Hosting.Tip;

function NewTip: TAtlasExpressionTypeTip;
begin
  Result := TAtlasExpressionTypeTip.Create(nil);
  Result.Colors := TAtlasColors.Light;
  Result.SetScaling(96, 1, 'Consolas', 10);
end;

function Sample(ALocated: Boolean): TAtlasExpressionTypeInfo;
begin
  Result := Default(TAtlasExpressionTypeInfo);
  Result.Expression := 'Price * Count';
  Result.TypeName := 'Currency';
  if ALocated then
  begin
    Result.FileName := 'C:\P\Preise.pas';
  end;
  SetLength(Result.Conversions, 1);
  Result.Conversions[0].Expression := 'Count';
  Result.Conversions[0].FromType := 'Integer';
  Result.Conversions[0].ToType := 'Currency';
end;

{ TAtlasExpressionTypeTipTests }

procedure TAtlasExpressionTypeTipTests.TextsFromStrings;
var
  mTexts: TAtlasExpressionTypeTexts;
  mRows: TArray<TAtlasExpressionTypeRow>;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mTexts := TAtlasExpressionTypeTip.Texts('Strg+Umschalt+T');
  mRows := TAtlasExpressionType.Rows(Sample(True), mTexts, False);
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.AreEqual('Count: Integer wird zu Currency erweitert', mRows[2].Text);
  Assert.AreEqual('Strg+Umschalt+T erneut: umschließender Ausdruck', mRows[3].Text);
  Assert.AreEqual('', TAtlasExpressionTypeTip.Texts('').Expand, 'ohne Kürzel keine Zeile');
  TAtlasStrings.Language := TAtlasLanguage.English;
  try
    Assert.AreEqual('Count: Integer is widened to Currency',
      TAtlasExpressionType.Rows(Sample(True), TAtlasExpressionTypeTip.Texts(''), False)[2].Text);
  finally
    TAtlasStrings.Language := TAtlasLanguage.German;
  end;
end;

procedure TAtlasExpressionTypeTipTests.RowsAndLink;
var
  mTip: TAtlasExpressionTypeTip;
  mNavigated: Integer;
begin
  mNavigated := 0;
  mTip := NewTip;
  try
    mTip.OnNavigate :=
      procedure
      begin
        Inc(mNavigated);
      end;
    mTip.ShowFor(TAtlasExpressionType.Rows(Sample(True), TAtlasExpressionTypeTip.Texts(''), False), Point(100, 100));
    try
      Assert.IsTrue(mTip.IsShown);
      Assert.AreEqual(3, Integer(Length(mTip.Rows)));
      Assert.IsFalse(mTip.LinkRect.IsEmpty, 'Typ mit Fundort ist anklickbar');
      Assert.IsTrue(mTip.LinkRect.Top > 0);
      Assert.IsTrue(mTip.ClientWidth >= mTip.LinkRect.Right);
      mTip.Navigate;
      Assert.AreEqual(1, mNavigated);
      Assert.IsFalse(mTip.IsShown, 'nach dem Sprung zu');
    finally
      mTip.Dismiss;
    end;
  finally
    mTip.Free;
  end;
end;

procedure TAtlasExpressionTypeTipTests.WithoutLocationNoNavigation;
var
  mTip: TAtlasExpressionTypeTip;
  mNavigated: Integer;
begin
  mNavigated := 0;
  mTip := NewTip;
  try
    mTip.OnNavigate :=
      procedure
      begin
        Inc(mNavigated);
      end;
    mTip.ShowFor(TAtlasExpressionType.Rows(Sample(False), TAtlasExpressionTypeTip.Texts(''), False), Point(100, 100));
    try
      Assert.IsTrue(mTip.LinkRect.IsEmpty);
      mTip.Navigate;
      Assert.AreEqual(0, mNavigated);
      Assert.IsTrue(mTip.IsShown);
    finally
      mTip.Dismiss;
    end;
  finally
    mTip.Free;
  end;
end;

procedure TAtlasExpressionTypeTipTests.JoinedRowsAndActions;
var
  mTip: TAtlasExpressionTypeTip;
  mInfo: TAtlasExpressionTypeInfo;
  mAction: TAtlasExpressionTypeRow;
  mRows: TArray<TAtlasExpressionTypeRow>;
begin
  mInfo := Sample(False);
  mInfo.Conversions := nil;
  mInfo.HasValue := True;
  mInfo.Value := 69;
  mAction := Default(TAtlasExpressionTypeRow);
  mTip := NewTip;
  try
    mTip.OnAction :=
      procedure(ARow: TAtlasExpressionTypeRow)
      begin
        mAction := ARow;
      end;
    mRows := TAtlasExpressionType.Rows(mInfo, TAtlasExpressionTypeTip.Texts(''), True);
    mTip.ShowFor(mRows, Point(100, 100));
    try
      // Ausdruck, Typ, = 69, $45, %0100_0101, Wert einsetzen, Als Kommentar anhängen.
      Assert.AreEqual(7, Integer(Length(mTip.Rows)));
      Assert.AreEqual(mTip.RowRect(2).Top, mTip.RowRect(4).Top, 'Schreibweisen in einer Zeile');
      Assert.IsTrue(mTip.RowRect(3).Left > mTip.RowRect(2).Right);
      Assert.AreEqual(mTip.RowRect(5).Top, mTip.RowRect(6).Top, 'Aktionen in einer Zeile');
      Assert.IsTrue(mTip.RowRect(5).Top > mTip.RowRect(2).Top);
      Assert.AreEqual(-1, mTip.ClickableAt(mTip.RowRect(1).CenterPoint), 'Typ ohne Fundort');
      Assert.AreEqual(3, mTip.ClickableAt(mTip.RowRect(3).CenterPoint));
      Assert.IsTrue(mTip.ClientWidth >= mTip.RowRect(4).Right);
      mTip.ClickRow(6);
      Assert.AreEqual<TAtlasExpressionTypeAction>(TAtlasExpressionTypeAction.Comment, mAction.Action);
      Assert.AreEqual('{ = 69 }', mAction.Payload);
      Assert.IsFalse(mTip.IsShown, 'nach der Aktion zu');
    finally
      mTip.Dismiss;
    end;
  finally
    mTip.Free;
  end;
  mAction := Default(TAtlasExpressionTypeRow);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExpressionTypeTipTests);

end.

/// <summary>Tests zu Atlas.IDE.Designer.Forms.Hosting.SelectionBarValues: gemerkte Knöpfe der Auswahlleiste.</summary>
unit Atlas.IDE.Designer.Forms.Hosting.SelectionBarValues.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasSelectionBarValuesTests = class
  public
    /// <summary>Scheitert das Lesen eines Knopfs, liest der nächste Aufruf alle neu, statt leere zu behalten (#4606).
    /// </summary>
    [Test]
    procedure FailedFillReadsAgain;
    /// <summary>Eine Eigenschaft, deren Lesen scheitert, fehlt; die übrigen sind da (#4606).</summary>
    [Test]
    procedure UnreadablePropertyIsMissing;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.IDE.Designer.Forms.Contract.SelectionBar,
  Atlas.IDE.Designer.Forms.Hosting.SelectionBarView,
  Atlas.IDE.Designer.Forms.Hosting.SelectionBarValues;

type
  /// <summary>Steuerelement mit einer Eigenschaft, die sich nicht lesen lässt.</summary>
  TUnreadableControl = class(TControl)
  private
    /// <summary>Scheitert immer.</summary>
    function GetBroken: Integer;
  published
    property Tag;
    /// <summary>Nicht lesbar.</summary>
    property Broken: Integer read GetBroken;
  end;

{ TUnreadableControl }

function TUnreadableControl.GetBroken: Integer;
begin
  raise EInvalidOpException.Create('Wert nicht lesbar');
end;

{ TAtlasSelectionBarValuesTests }

procedure TAtlasSelectionBarValuesTests.FailedFillReadsAgain;
var
  mValues: TAtlasSelectionBarValues;
  mFail: Boolean;
  mRead: Integer;
  mButtonOf: TFunc<Integer, TAtlasBarButton>;
begin
  mFail := True;
  mRead := 0;
  mButtonOf :=
    function(AIndex: Integer): TAtlasBarButton
    begin
      if mFail and (AIndex = 1) then
      begin
        raise EInvalidOpException.Create('Wert nicht lesbar');
      end;
      Inc(mRead);
      Result := Default(TAtlasBarButton);
    end;
  mValues := TAtlasSelectionBarValues.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        mValues.Fill(2, mButtonOf);
      end, EInvalidOpException);
    Assert.AreEqual(0, Integer(Length(mValues.Buttons)), 'nichts Halbes gemerkt');
    mFail := False;
    mRead := 0;
    mValues.Fill(2, mButtonOf);
    Assert.AreEqual(2, mRead, 'beide Knöpfe neu gelesen');
    Assert.AreEqual(2, Integer(Length(mValues.Buttons)));
    mValues.Fill(2, mButtonOf);
    Assert.AreEqual(2, mRead, 'danach gemerkt');
  finally
    // Die Methodenreferenz hält sonst den gemeinsamen Rahmen und damit sich selbst.
    mButtonOf := nil;
    mValues.Free;
  end;
end;

procedure TAtlasSelectionBarValuesTests.UnreadablePropertyIsMissing;
var
  mValues: TAtlasSelectionBarValues;
  mControl: TUnreadableControl;
  mProps: TArray<TAtlasBarProp>;
begin
  mValues := nil;
  mControl := TUnreadableControl.Create(nil);
  try
    mControl.Tag := 7;
    mValues := TAtlasSelectionBarValues.Create;
    mProps := mValues.Props([mControl], 'Broken', '');
    Assert.AreEqual(1, Integer(Length(mProps)));
    Assert.IsFalse(mProps[0].Present, 'nicht lesbar');
    mProps := mValues.Props([mControl], 'Tag', '');
    Assert.AreEqual('7', mProps[0].Value);
  finally
    mValues.Free;
    mControl.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelectionBarValuesTests);

end.

unit Atlas.Plugin.Lsp.ServerEdits.Tests;

// Tests für den gemeinsamen Teil der Code-Aktionen mit WorkspaceEdit vom Server (#2929): Antwort lesen, Namen an
// dritter Stelle einsetzen, Argument anhängen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasServerEditsTests = class
  public
    /// <summary>Ohne Objekt: leere Änderung, keine Warnungen, ARead wird nicht gerufen.</summary>
    [Test]
    procedure ReadReplyWithoutObject;
    /// <summary>Warnungen in Reihenfolge; ARead sieht die Antwort.</summary>
    [Test]
    procedure ReadReplyReadsWarnings;
    /// <summary>Drittes Element wird zum Namen, die übrigen bleiben; mit zwei Elementen wird der Name angehängt.
    /// </summary>
    [Test]
    procedure WithNameSetsThird;
    /// <summary>Hängt an ein Array an; kein Array: False und leeres Ergebnis.</summary>
    [Test]
    procedure AppendedOnlyToArrays;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Lsp.ServerEdits;

procedure TAtlasServerEditsTests.ReadReplyWithoutObject;
var
  mReply: TAtlasServerEditReply;
  mCalled: Boolean;
  mArray: TJSONArray;
begin
  mCalled := False;
  mArray := TJSONArray.Create;
  try
    mReply := TAtlasServerEdits.ReadReply(mArray,
      procedure(const AReply: TJSONObject)
      begin
        mCalled := True;
      end);
  finally
    mArray.Free;
  end;
  Assert.IsTrue(mReply.Edit.IsEmpty);
  Assert.AreEqual(0, Integer(Length(mReply.Warnings)));
  Assert.IsFalse(mCalled);
  mReply := TAtlasServerEdits.ReadReply(nil, nil);
  Assert.IsTrue(mReply.Edit.IsEmpty);
end;

procedure TAtlasServerEditsTests.ReadReplyReadsWarnings;
var
  mAnswer: TJSONValue;
  mReply: TAtlasServerEditReply;
  mSeen: string;
begin
  mSeen := '';
  mAnswer := TJSONObject.ParseJSONValue('{"warnings":["a","b"],"name":"X"}');
  try
    mReply := TAtlasServerEdits.ReadReply(mAnswer,
      procedure(const AReply: TJSONObject)
      begin
        mSeen := AReply.GetValue('name').Value;
      end);
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mReply.Warnings)));
  Assert.AreEqual('a', mReply.Warnings[0]);
  Assert.AreEqual('b', mReply.Warnings[1]);
  Assert.AreEqual('X', mSeen);
end;

procedure TAtlasServerEditsTests.WithNameSetsThird;
var
  mValues: TJSONValue;
begin
  mValues := TJSONObject.ParseJSONValue('["f",3,"Old",true]');
  try
    Assert.AreEqual('["f",3,"New",true]', TAtlasServerEdits.WithName(TJSONArray(mValues), 'New'));
  finally
    mValues.Free;
  end;
  mValues := TJSONObject.ParseJSONValue('["f",3]');
  try
    Assert.AreEqual('["f",3,"New"]', TAtlasServerEdits.WithName(TJSONArray(mValues), 'New'));
  finally
    mValues.Free;
  end;
end;

procedure TAtlasServerEditsTests.AppendedOnlyToArrays;
var
  mResult: string;
begin
  Assert.IsTrue(TAtlasServerEdits.Appended('["a"]', TJSONNumber.Create(2), mResult));
  Assert.AreEqual('["a",2]', mResult);
  Assert.IsFalse(TAtlasServerEdits.Appended('{"a":1}', TJSONNumber.Create(2), mResult));
  Assert.AreEqual('', mResult);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasServerEditsTests);

end.

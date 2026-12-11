unit Atlas.IDE.Editor.Adapters.Sources.Tests;

// Tests der Anbindungen an den CodeInsight-Manager (Atlas.IDE.Editor.Adapters.Sources): Der Parameter-Hint öffnet
// über die gegebene Funktion und gibt ihr Ergebnis zurück; Ende der Sitzung geht an die beiden Prozeduren, jede
// für ihr Ereignis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorSourcesTests = class
  public
    /// <summary>Open ruft die Funktion und liefert ihr Ergebnis, auch False.</summary>
    [Test]
    procedure SignatureOpensThroughItsFunction;
    /// <summary>SessionClosing und SessionClosed gehen je an die eigene Prozedur.</summary>
    [Test]
    procedure SessionEndsGoToTheirOwnProcedure;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Editor.Adapters.Sources;

procedure TAtlasEditorSourcesTests.SignatureOpensThroughItsFunction;
var
  mAnswer: Boolean;
  mCalls: Integer;
  mSignature: IAtlasEditorSignature;
begin
  mAnswer := True;
  mCalls := 0;
  mSignature := TAtlasSignatureSourceAdapter.Create(
    function: Boolean
    begin
      Inc(mCalls);
      Result := mAnswer;
    end);
  Assert.IsTrue(mSignature.Open);
  mAnswer := False;
  Assert.IsFalse(mSignature.Open);
  Assert.AreEqual(2, mCalls);
end;

procedure TAtlasEditorSourcesTests.SessionEndsGoToTheirOwnProcedure;
var
  mClosing, mClosed: Integer;
  mClient: IAtlasCodeInsightSessionClient;
begin
  mClosing := 0;
  mClosed := 0;
  mClient := TAtlasSessionClientAdapter.Create(procedure begin Inc(mClosing); end, procedure begin Inc(mClosed); end);
  mClient.SessionClosing;
  Assert.AreEqual(1, mClosing);
  Assert.AreEqual(0, mClosed);
  mClient.SessionClosed;
  mClient.SessionClosed;
  Assert.AreEqual(1, mClosing);
  Assert.AreEqual(2, mClosed);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorSourcesTests);

end.

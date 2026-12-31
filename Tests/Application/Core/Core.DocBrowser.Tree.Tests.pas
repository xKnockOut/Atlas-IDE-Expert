unit Core.DocBrowser.Tree.Tests;

// atlas/docTree im Hintergrund: erst "pending", dann der Baum; nach einer Änderung am Index der alte als "stale", bis
// der neue fertig ist; nach einem Projektwechsel (andere Dateien) kein alter Baum, sondern "pending".

interface

uses
  DUnitX.TestFramework,
  Core.DocBrowser.TestSupport;

type
  [TestFixture]
  TCoreDocTreeTests = class
  private
    FBench: TDocBrowserBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Baum im Hintergrund: sofort "pending", danach der Baum; nach einer Änderung "stale", dann neu.
    /// </summary>
    [Test]
    procedure TreeInBackgroundPendingThenStale;
    /// <summary>Andere Dateien (anderes Projekt geöffnet): "pending" statt des alten Baums.</summary>
    [Test]
    procedure OtherProjectGivesPendingNotStale;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Core.DocBrowser.Tree;

/// <summary>Antwort von ATree auf AJson als Text.</summary>
function TreeAnswer(ATree: TCoreDocTree; const AJson: string): string;
var
  mParams, mResult: TJSONValue;
begin
  mParams := TJSONObject.ParseJSONValue(AJson);
  try
    mResult := ATree.Answer(mParams);
    try
      Result := mResult.ToJSON([]);
    finally
      mResult.Free;
    end;
  finally
    mParams.Free;
  end;
end;

{ TCoreDocTreeTests }

procedure TCoreDocTreeTests.Setup;
begin
  FBench := TDocBrowserBench.Create;
end;

procedure TCoreDocTreeTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TCoreDocTreeTests.TreeInBackgroundPendingThenStale;
var
  mTree: TCoreDocTree;
  mText: string;
begin
  mTree := TCoreDocTree.Create(FBench.Source);
  try
    Assert.AreEqual('{"pending":true}', TreeAnswer(mTree, '{}'));
    mTree.WaitIdle;
    mText := TreeAnswer(mTree, '{}');
    Assert.Contains(mText, '"name":"Farben","file":"C:/P/Farben.pas","total":2,"documented":1');
    Assert.IsFalse(Pos('stale', mText) > 0, mText);
    // Neuer Stand des Index: der alte Baum, markiert, bis der neue fertig ist.
    FBench.Reindex;
    mText := TreeAnswer(mTree, '{}');
    Assert.Contains(mText, '"name":"Farben"');
    Assert.Contains(mText, '"stale":true');
    mTree.WaitIdle;
    Assert.IsFalse(Pos('stale', TreeAnswer(mTree, '{}')) > 0);
  finally
    mTree.Free;
  end;
end;

procedure TCoreDocTreeTests.OtherProjectGivesPendingNotStale;
var
  mTree: TCoreDocTree;
begin
  mTree := TCoreDocTree.Create(FBench.Source);
  try
    TreeAnswer(mTree, '{}');
    mTree.WaitIdle;
    Assert.Contains(TreeAnswer(mTree, '{}'), '"name":"Farben"');
    FBench.ProjectFile := 'C:\Q\Andere.pas';
    Assert.AreEqual('{"pending":true}', TreeAnswer(mTree, '{}'));
    mTree.WaitIdle;
    Assert.IsFalse(Pos('Farben', TreeAnswer(mTree, '{}')) > 0);
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreDocTreeTests);

end.

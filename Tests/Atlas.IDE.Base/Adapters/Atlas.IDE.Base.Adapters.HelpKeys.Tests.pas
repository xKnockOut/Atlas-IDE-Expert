unit Atlas.IDE.Base.Adapters.HelpKeys.Tests;

// F1 für andere Features: Fenster und Hilfethema erreichen das Hosting der Hilfe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasHelpKeysTests = class
  public
    /// <summary>Element bzw. Fenstername und Thema kommen unverändert an.</summary>
    [Test]
    procedure PassesOwnerAndWindow;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Base.Foundation.HelpKeys,
  Atlas.IDE.Base.Adapters.HelpKeys;

{ TAtlasHelpKeysTests }

procedure TAtlasHelpKeysTests.PassesOwnerAndWindow;
var
  mHooks: TAtlasHelpKeysHooks;
  mKeys: IAtlasHelpKeys;
  mOwner: TComponent;
  mSeen: TComponent;
  mWindow: string;
  mTopics: Integer;
  mTopic: TAtlasHelpTopic;
begin
  mSeen := nil;
  mTopics := 0;
  mHooks.AddKey :=
    procedure(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc)
    begin
      mSeen := AOwner;
      ATopicOf(mTopic);
    end;
  mHooks.SetWindowTopic :=
    procedure(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc)
    begin
      mWindow := AWindow;
      ATopicOf(mTopic);
    end;
  mKeys := TAtlasHelpKeys.Create(mHooks);
  mOwner := TComponent.Create(nil);
  try
    mKeys.AddKey(mOwner,
      function(out ATopic: TAtlasHelpTopic): Boolean
      begin
        ATopic := Default(TAtlasHelpTopic);
        Inc(mTopics);
        Result := True;
      end);
    Assert.IsTrue(mSeen = mOwner);
  finally
    mOwner.Free;
  end;
  mKeys.SetWindowTopic('AtlasProblems',
    function(out ATopic: TAtlasHelpTopic): Boolean
    begin
      ATopic := Default(TAtlasHelpTopic);
      Inc(mTopics);
      Result := True;
    end);
  Assert.AreEqual('AtlasProblems', mWindow);
  Assert.AreEqual(2, mTopics);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHelpKeysTests);

end.

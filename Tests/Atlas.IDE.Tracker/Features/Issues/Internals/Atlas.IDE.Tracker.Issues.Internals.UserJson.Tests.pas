/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Internals.UserJson (#2455): Person mit Bildadresse schreiben und
/// lesen.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.UserJson.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Prüft TAtlasTrackerUserJson.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerUserJsonTests = class
  public
    /// <summary>Anmeldename, Anzeigename und die Adresse samt Abfrageteil überstehen Schreiben und Lesen.</summary>
    [Test]
    procedure RoundTripKeepsQueryOfAvatar;
    /// <summary>Eine Person ohne Anmeldenamen wird nicht geschrieben, leere Felder fehlen.</summary>
    [Test]
    procedure WritesOnlyKnownValues;
    /// <summary>Bildadressen ohne https und falsche Typen werden verworfen, die Person bleibt.</summary>
    [Test]
    procedure ReadsOnlyHttpsAvatars;
    /// <summary>Ohne Objekt kommt eine leere Person.</summary>
    [Test]
    procedure MissingObjectGivesEmptyUser;
  end;

implementation

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.UserJson,
  Atlas.Text.Json;

/// <summary>AUser als Text des Objekts, das ihn unter "user" trägt.</summary>
function Written(const AUser: TAtlasTrackerUser): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  TAtlasTrackerUserJson.Write(mRoot, 'user', AUser);
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>Person unter "user" im Objekt AJson.</summary>
function ReadBack(const AJson: string): TAtlasTrackerUser;
var
  mRoot: TJSONObject;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TAtlasTrackerUserJson.Read(mRoot, 'user');
  finally
    mRoot.Free;
  end;
end;

{ TAtlasTrackerUserJsonTests }

procedure TAtlasTrackerUserJsonTests.RoundTripKeepsQueryOfAvatar;
var
  mUser: TAtlasTrackerUser;
begin
  mUser := TAtlasTrackerUser.Create('anna', 'Änne Berger');
  mUser.Avatar := 'https://avatars.githubusercontent.com/u/1?v=4&s=48';
  mUser := ReadBack(Written(mUser));
  Assert.AreEqual('anna', mUser.Login);
  Assert.AreEqual('Änne Berger', mUser.Name);
  Assert.AreEqual('https://avatars.githubusercontent.com/u/1?v=4&s=48', mUser.Avatar);
end;

procedure TAtlasTrackerUserJsonTests.WritesOnlyKnownValues;
begin
  Assert.AreEqual('{}', Written(TAtlasTrackerUser.Create('', 'Ohne Anmeldename')));
  Assert.AreEqual('{"user":{"login":"anna"}}', Written(TAtlasTrackerUser.Create('anna', '')));
end;

procedure TAtlasTrackerUserJsonTests.ReadsOnlyHttpsAvatars;
begin
  Assert.AreEqual('', ReadBack('{"user": {"login": "anna", "avatar": "http://beispiel.de/a.png"}}').Avatar);
  Assert.AreEqual('', ReadBack('{"user": {"login": "anna", "avatar": "file:///c:/a.png"}}').Avatar);
  Assert.AreEqual('', ReadBack('{"user": {"login": "anna", "avatar": ["https://beispiel.de"]}}').Avatar);
  Assert.AreEqual('anna', ReadBack('{"user": {"login": "anna", "avatar": "http://beispiel.de/a.png"}}').Login);
  Assert.AreEqual('HTTPS://beispiel.de/a.png',
    ReadBack('{"user": {"login": "anna", "avatar": "HTTPS://beispiel.de/a.png"}}').Avatar);
end;

procedure TAtlasTrackerUserJsonTests.MissingObjectGivesEmptyUser;
begin
  Assert.AreEqual('', ReadBack('{}').Login);
  Assert.AreEqual('', ReadBack('{"user": "anna"}').Login);
  Assert.AreEqual('', ReadBack('{"user": "anna"}').Avatar);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerUserJsonTests);

end.

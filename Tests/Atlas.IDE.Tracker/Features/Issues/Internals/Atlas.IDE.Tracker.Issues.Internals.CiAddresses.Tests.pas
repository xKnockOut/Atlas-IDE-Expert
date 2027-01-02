/// <summary>Tests zu den Weiterleitungen beim Abruf (Atlas.IDE.Tracker.Issues.Internals.CiAddresses).</summary>
/// <remarks>Welche einzelne Adresse erlaubt ist, steht bei den Tests zu Jenkins; hier geht es um den ganzen Abruf
/// (#4310).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CiAddresses.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasCiRedirects.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiRedirectsTests = class
  public
    /// <summary>Ein gewöhnlicher Abruf folgt nie auf einen fremden Rechner, auch nicht über https.</summary>
    [Test]
    procedure OrdinaryRequestStaysOnTheServer;
    /// <summary>Ein Artefakt darf auf einen fremden Rechner, aber nur über https.</summary>
    [Test]
    procedure ArtifactLeavesTheServerOnlyByHttps;
    /// <summary>Nach cMaxRedirects Weiterleitungen ist Schluss.</summary>
    [Test]
    procedure StopsAfterTheLimit;
    /// <summary>Ein Schreiben folgt keiner Weiterleitung, auch nicht auf denselben Rechner.</summary>
    [Test]
    procedure WritingFollowsNothing;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.CiAddresses;

const
  cApi = 'https://api.github.com/repos/beispiel/atlas/actions/artifacts/55/zip';
  cStorage = 'https://ergebnisse.blob.example/1.zip?sig=a';

{ TAtlasCiRedirectsTests }

procedure TAtlasCiRedirectsTests.OrdinaryRequestStaysOnTheServer;
var
  mRedirects: TAtlasCiRedirects;
  mError: TAtlasCiFetchError;
begin
  mRedirects := TAtlasCiRedirects.Create('GET', cApi, False);
  Assert.IsFalse(mRedirects.Follow(cStorage, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  Assert.AreEqual(cApi, mRedirects.Url, 'die Adresse bleibt');
  mRedirects := TAtlasCiRedirects.Create('GET', cApi, False);
  Assert.IsTrue(mRedirects.Follow('/neu', mError), 'derselbe Rechner');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual('https://api.github.com/neu', mRedirects.Url);
  Assert.IsFalse(mRedirects.Follow(cStorage, mError), 'auch nicht beim zweiten Mal');
end;

procedure TAtlasCiRedirectsTests.ArtifactLeavesTheServerOnlyByHttps;
var
  mRedirects: TAtlasCiRedirects;
  mError: TAtlasCiFetchError;
begin
  mRedirects := TAtlasCiRedirects.Create('GET', cApi, True);
  Assert.IsFalse(mRedirects.Follow('http://ergebnisse.blob.example/1.zip', mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  mRedirects := TAtlasCiRedirects.Create('GET', cApi, True);
  Assert.IsTrue(mRedirects.Follow(cStorage, mError));
  Assert.AreEqual(cStorage, mRedirects.Url);
  Assert.IsFalse(mRedirects.Follow('http://ergebnisse.blob.example/2.zip', mError), 'nicht zurück auf http');
end;

procedure TAtlasCiRedirectsTests.StopsAfterTheLimit;
var
  mRedirects: TAtlasCiRedirects;
  mError: TAtlasCiFetchError;
  mIndex: Integer;
begin
  mRedirects := TAtlasCiRedirects.Create('GET', cApi, True);
  for mIndex := 1 to TAtlasCiRedirects.cMaxRedirects do
  begin
    Assert.IsTrue(mRedirects.Follow(cStorage, mError));
  end;
  Assert.IsFalse(mRedirects.Follow(cStorage, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
end;

procedure TAtlasCiRedirectsTests.WritingFollowsNothing;
var
  mRedirects: TAtlasCiRedirects;
  mError: TAtlasCiFetchError;
begin
  mRedirects := TAtlasCiRedirects.Create('PATCH', cApi, False);
  Assert.IsFalse(mRedirects.Follow('/neu', mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, mError);
  Assert.AreEqual(cApi, mRedirects.Url);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiRedirectsTests);

end.

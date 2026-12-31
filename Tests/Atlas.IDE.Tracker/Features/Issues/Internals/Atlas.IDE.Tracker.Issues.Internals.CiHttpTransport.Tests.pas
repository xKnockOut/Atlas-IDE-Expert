/// <summary>Tests der Methoden, mit denen der HTTP-Transport schreibt, ohne Netz.</summary>
/// <remarks>
/// Ein abgebrochener Transport meldet Cancelled, sobald er eine Anfrage beginnen würde, und eine abgelehnte Methode
/// vorher Unauthorized: So zeigt sich ohne Netz, welche Methoden er annimmt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CiHttpTransport.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Angenommene und abgelehnte Methoden von IAtlasCiSend.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiHttpTransportTests = class
  public
    /// <summary>POST, PATCH und DELETE gehen hinaus, andere Methoden nicht.</summary>
    [TestCase('Post', 'POST,Cancelled')]
    [TestCase('Patch', 'PATCH,Cancelled')]
    [TestCase('Delete', 'DELETE,Cancelled')]
    [TestCase('DeleteLower', 'delete,Cancelled')]
    [TestCase('Put', 'PUT,Unauthorized')]
    [TestCase('Get', 'GET,Unauthorized')]
    procedure SendAcceptsMethod(const AMethod, AError: string);
    /// <summary>Auch DELETE nur mit Token und nur beim eingetragenen Server.</summary>
    [Test]
    procedure DeleteNeedsTokenAndServer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.CiAuthorization,
  Atlas.IDE.Tracker.Issues.Internals.CiHttpTransport;

const
  /// <summary>Eingetragener Server.</summary>
  cServer = 'https://tracker.example';

/// <summary>Fehler von AMethod auf AUrl über einen abgebrochenen Transport mit dem Token AToken.</summary>
function ErrorOf(const AMethod, AUrl, AToken: string): TAtlasCiFetchError;
var
  mTransport: IAtlasCiTransport;
  mSend: IAtlasCiSend;
  mCancel: IAtlasCiCancel;
  mResponse: TAtlasCiResponse;
begin
  mTransport := TAtlasCiHttpTransport.Create(TAtlasCiAuthScheme.Bearer, cServer, '', AToken);
  Assert.IsTrue(Supports(mTransport, IAtlasCiCancel, mCancel));
  Assert.IsTrue(Supports(mTransport, IAtlasCiSend, mSend));
  mCancel.Cancel;
  Assert.IsFalse(mSend.Send(AMethod, AUrl, '', 1000, mResponse));
  Assert.AreEqual(0, mResponse.Status);
  Result := mResponse.Error;
end;

{ TAtlasCiHttpTransportTests }

procedure TAtlasCiHttpTransportTests.SendAcceptsMethod(const AMethod, AError: string);
var
  mExpected: TAtlasCiFetchError;
begin
  mExpected := TAtlasCiFetchError.Unauthorized;
  if AError = 'Cancelled' then
  begin
    mExpected := TAtlasCiFetchError.Cancelled;
  end;
  Assert.AreEqual<TAtlasCiFetchError>(mExpected, ErrorOf(AMethod, cServer + '/api/x', 'token'));
end;

procedure TAtlasCiHttpTransportTests.DeleteNeedsTokenAndServer;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, ErrorOf('DELETE', cServer + '/api/x', ''));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized,
    ErrorOf('DELETE', 'https://fremd.example/api/x', 'token'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiHttpTransportTests);

end.

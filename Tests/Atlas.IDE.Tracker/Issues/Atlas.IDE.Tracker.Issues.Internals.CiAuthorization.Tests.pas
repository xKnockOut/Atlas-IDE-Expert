/// <summary>Tests des Anmeldekopfs (#1435).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.CiAuthorization.Tests;

// Anmeldekopf je Art (#1435): Basic, Bearer, PRIVATE-TOKEN und nichts ohne Token.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasCiAuthorization.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiAuthorizationTests = class
  public
    /// <summary>Basic kodiert Benutzer und Token.</summary>
    [Test]
    procedure BasicEncodesUserAndToken;
    /// <summary>Bearer und PRIVATE-TOKEN tragen nur das Token.</summary>
    [Test]
    procedure TokenSchemesIgnoreUser;
    /// <summary>Ohne Token entsteht kein Kopf.</summary>
    [Test]
    procedure NothingWithoutToken;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.CiAuthorization;

/// <summary>Kopf als "Name: Wert"; '' ohne Anmeldung.</summary>
function HeaderOf(AScheme: TAtlasCiAuthScheme; const AUser, AToken: string): string;
var
  mName, mValue: string;
begin
  Result := '';
  if TAtlasCiAuthorization.Header(AScheme, AUser, AToken, mName, mValue) then
  begin
    Result := mName + ': ' + mValue;
  end;
end;

{ TAtlasCiAuthorizationTests }

procedure TAtlasCiAuthorizationTests.BasicEncodesUserAndToken;
var
  mLong: string;
begin
  Assert.AreEqual('Authorization: Basic w7xzZXI6dG9rZW4=', HeaderOf(TAtlasCiAuthScheme.Basic, #$00FC'ser', 'token'),
    'UTF-8');
  mLong := HeaderOf(TAtlasCiAuthScheme.Basic, 'benutzer', StringOfChar(Char('x'), 200));
  Assert.IsFalse(mLong.Contains(#13) or mLong.Contains(#10), 'kein Umbruch in langen Token');
end;

procedure TAtlasCiAuthorizationTests.TokenSchemesIgnoreUser;
begin
  Assert.AreEqual('Authorization: Bearer abc', HeaderOf(TAtlasCiAuthScheme.Bearer, '', 'abc'));
  Assert.AreEqual('PRIVATE-TOKEN: abc', HeaderOf(TAtlasCiAuthScheme.PrivateToken, 'GitLab CI', 'abc'));
end;

procedure TAtlasCiAuthorizationTests.NothingWithoutToken;
var
  mScheme: TAtlasCiAuthScheme;
begin
  for mScheme := Low(TAtlasCiAuthScheme) to High(TAtlasCiAuthScheme) do
  begin
    Assert.AreEqual('', HeaderOf(mScheme, 'benutzer', ''));
  end;
  Assert.AreEqual('', HeaderOf(TAtlasCiAuthScheme.Basic, '', 'abc'), 'Basic braucht den Benutzer');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiAuthorizationTests);

end.

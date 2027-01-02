unit Atlas.Text.Checkin.Tests;

// Tests der Sperre für eingecheckte Einstellungsdateien (#486): Zugangsdaten
// in Schlüsseln, Namen und Adressen, absolute Pfade und Pfade aus dem Projekt
// heraus.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextCheckinTests = class
  public
    [Test]
    procedure CredentialKeysAreWholeNames;
    [Test]
    procedure CredentialNamesByEnding;
    [Test]
    procedure UrlWithUserOrTokenHasCredentials;
    /// <summary>In Fließtext und JSON zählt jede Adresse für sich.</summary>
    [Test]
    procedure TextIsCheckedWordByWord;
    /// <summary>#4347: Ein Kennwort mit Leerzeichen zerfällt nicht in unverdächtige Wörter; Port, Doppelpunkt am
    /// Satzende und eine E-Mail-Adresse dahinter sind keins.</summary>
    [Test]
    procedure PasswordWithSpacesIsFound;
    [Test]
    procedure MachinePathsAreDrivesAndUnc;
    [Test]
    procedure AbsolutePathsIncludeRootAndHome;
    [Test]
    procedure FindsMachinePathInParameters;
    [Test]
    procedure RelativePathStaysInsideRoot;
    [Test]
    procedure RelativePathLeavingRootIsOutside;
  end;

implementation

uses
  Atlas.Text.Checkin;

{ TTextCheckinTests }

procedure TTextCheckinTests.CredentialKeysAreWholeNames;
begin
  Assert.IsTrue(TTextCheckin.IsCredentialKey('token'));
  Assert.IsTrue(TTextCheckin.IsCredentialKey('Password'));
  Assert.IsTrue(TTextCheckin.IsCredentialKey('api_key'));
  Assert.IsTrue(TTextCheckin.IsCredentialKey('apiKey'));
  Assert.IsTrue(TTextCheckin.IsCredentialKey('API-Token'));
  Assert.IsTrue(TTextCheckin.IsCredentialKey('user'));
  Assert.IsTrue(TTextCheckin.IsCredentialKey('client_secret'));
  Assert.IsFalse(TTextCheckin.IsCredentialKey('tokenCount'), 'nur der ganze Name');
  Assert.IsFalse(TTextCheckin.IsCredentialKey('hardcoded-password'), 'Regel-ID');
  Assert.IsFalse(TTextCheckin.IsCredentialKey('url'));
  Assert.IsFalse(TTextCheckin.IsCredentialKey('job'));
  Assert.IsFalse(TTextCheckin.IsCredentialKey(''));
end;

procedure TTextCheckinTests.CredentialNamesByEnding;
begin
  Assert.IsTrue(TTextCheckin.IsCredentialName('DB_PASSWORD'));
  Assert.IsTrue(TTextCheckin.IsCredentialName('GITHUB_TOKEN'));
  Assert.IsTrue(TTextCheckin.IsCredentialName('MyApiKey'));
  Assert.IsTrue(TTextCheckin.IsCredentialName('user'), 'ganzer Name wie IsCredentialKey');
  Assert.IsFalse(TTextCheckin.IsCredentialName('ATLAS_MODE'));
  Assert.IsFalse(TTextCheckin.IsCredentialName('TOKEN_COUNT'), 'Endung zählt, nicht der Anfang');
  Assert.IsFalse(TTextCheckin.IsCredentialName('DB_USER_NAME_FIELD'));
end;

procedure TTextCheckinTests.UrlWithUserOrTokenHasCredentials;
begin
  Assert.IsTrue(TTextCheckin.HasUrlCredentials('https://marco:geheim@ci.example.com/job/kasse'));
  Assert.IsTrue(TTextCheckin.HasUrlCredentials('https://marco@ci.example.com'));
  Assert.IsTrue(TTextCheckin.HasUrlCredentials('https://ci.example.com/api?token=abc'));
  Assert.IsTrue(TTextCheckin.HasUrlCredentials('https://ci.example.com/api?a=1&api_key=abc#x'));
  Assert.IsFalse(TTextCheckin.HasUrlCredentials('https://ci.example.com/job/kasse@main'), '@ im Pfad');
  Assert.IsFalse(TTextCheckin.HasUrlCredentials('https://firma.youtrack.cloud/issues?q=for:me'));
  Assert.IsFalse(TTextCheckin.HasUrlCredentials('git@github.com:xKnockOut/Atlas.git'), 'SSH-Benutzer ohne Schema');
  Assert.IsFalse(TTextCheckin.HasUrlCredentials(''));
end;

procedure TTextCheckinTests.TextIsCheckedWordByWord;
begin
  Assert.IsTrue(TTextCheckin.HasCredentialsInText('Wiki: https://wiki.example.com und https://a:b@ci.example.com/x'));
  Assert.IsTrue(TTextCheckin.HasCredentialsInText('[{"url":"https://a.example.com"},' +
    '{"url":"https://a:b@example.com"}]'));
  Assert.IsFalse(TTextCheckin.HasCredentialsInText('Wiki: https://wiki.example.com'#10'Fragen an max@example.com'));
  Assert.IsFalse(TTextCheckin.HasCredentialsInText('Passwort vergessen? Login'));
  Assert.IsFalse(TTextCheckin.HasCredentialsInText('[{"url":"https://a.example.com"},{"text":"max@example.com"}]'));
  // Eine Adresse bleibt ganz: Domänenbenutzer mit „\“, Leerzeichen im Abfrageteil.
  Assert.IsTrue(TTextCheckin.HasCredentialsInText('Proxy http://FIRMA\max:geheim@proxy:8080'));
  Assert.IsTrue(TTextCheckin.HasCredentialsInText('https://ci.example.com/api?q=Offene Fehler&token=abc'));
  Assert.IsTrue(TTextCheckin.HasCredentialsInText('https://ci.example.com/api?q=Offene Fehler;api_key=abc'));
  Assert.IsFalse(TTextCheckin.HasCredentialsInText('Login & Token stehen im Tresor; Benutzer nicht'));
  Assert.IsFalse(TTextCheckin.HasCredentialsInText(''));
end;

procedure TTextCheckinTests.PasswordWithSpacesIsFound;
const
  cFound: array[0..3] of string = ('Bau: https://name:mein kennwort@server/job',
    'https://wiki.example.com'#10'https://name:mein geheimes kennwort@server',
    'https://wiki.example.com:8080 und https://name:mein kennwort@server', 'https://name:mein kennwort@server');
  cClean: array[0..7] of string = ('http://ci:8080 Fragen an max@example.com',
    'https://wiki.example.com: Fragen an max@example.com', 'https://wiki.example.com/a:b Fragen an max@example.com',
    'https://wiki.example.com Mail:max@example.com', 'https://ci:abc def'#13#10'max@example.com',
    'https://wiki.example.com?a:b c max@example.com', '"https://ci:a b", "max@example.com"', 'https://');
var
  mText: string;
begin
  for mText in cFound do
  begin
    Assert.IsTrue(TTextCheckin.HasCredentialsInText(mText), mText);
  end;
  for mText in cClean do
  begin
    Assert.IsFalse(TTextCheckin.HasCredentialsInText(mText), mText);
  end;
end;

procedure TTextCheckinTests.MachinePathsAreDrivesAndUnc;
begin
  Assert.IsTrue(TTextCheckin.IsMachinePath('C:\Projekte\Kasse'));
  Assert.IsTrue(TTextCheckin.IsMachinePath('d:/daten'));
  Assert.IsTrue(TTextCheckin.IsMachinePath('C:'));
  Assert.IsTrue(TTextCheckin.IsMachinePath('\\server\freigabe'));
  Assert.IsTrue(TTextCheckin.IsMachinePath('//server/freigabe'));
  Assert.IsFalse(TTextCheckin.IsMachinePath('/Generated/**'), 'Glob ab dem Projektordner');
  Assert.IsFalse(TTextCheckin.IsMachinePath('**/Tests/*.pas'));
  Assert.IsFalse(TTextCheckin.IsMachinePath('Vorlagen\Snippets'));
  Assert.IsFalse(TTextCheckin.IsMachinePath('https://ci.example.com'));
  Assert.IsFalse(TTextCheckin.IsMachinePath(''));
end;

procedure TTextCheckinTests.AbsolutePathsIncludeRootAndHome;
begin
  Assert.IsTrue(TTextCheckin.IsAbsolutePath('C:\Daten'));
  Assert.IsTrue(TTextCheckin.IsAbsolutePath('\Daten'));
  Assert.IsTrue(TTextCheckin.IsAbsolutePath('/Daten'));
  Assert.IsTrue(TTextCheckin.IsAbsolutePath('~\Vorlagen'));
  Assert.IsFalse(TTextCheckin.IsAbsolutePath('Vorlagen'));
  Assert.IsFalse(TTextCheckin.IsAbsolutePath('..\Gemeinsam'));
  Assert.IsFalse(TTextCheckin.IsAbsolutePath('$(BDS)\bin\bds.exe'), 'Makro der IDE');
end;

procedure TTextCheckinTests.FindsMachinePathInParameters;
begin
  Assert.IsTrue(TTextCheckin.ContainsMachinePath('-db C:\Daten\test.fdb -v'));
  Assert.IsTrue(TTextCheckin.ContainsMachinePath('--config="D:\Konfig\app.ini"'));
  Assert.IsTrue(TTextCheckin.ContainsMachinePath('Pfad=\\server\daten'));
  Assert.IsFalse(TTextCheckin.ContainsMachinePath('-db test -mode=demo /silent'));
  Assert.IsFalse(TTextCheckin.ContainsMachinePath('--url=https://localhost:8080'));
  Assert.IsFalse(TTextCheckin.ContainsMachinePath(''));
end;

procedure TTextCheckinTests.RelativePathStaysInsideRoot;
begin
  Assert.IsTrue(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo', 'Vorlagen'));
  Assert.IsTrue(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo\App', '..\Vorlagen'), 'bis zur Wurzel hinauf');
  Assert.IsTrue(TTextCheckin.StaysInside('C:\Repo\', 'c:\repo\app\', 'a/../b/./c'));
  Assert.IsTrue(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo', ''), 'leer = der Ordner selbst');
  Assert.IsTrue(TTextCheckin.StaysInside('\\srv\share\Repo', '\\srv\share\Repo\App', '..\bin'));
end;

procedure TTextCheckinTests.RelativePathLeavingRootIsOutside;
begin
  Assert.IsFalse(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo', '..\Anderes'));
  Assert.IsFalse(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo\App', '..\..\Anderes'));
  Assert.IsFalse(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo', 'a\..\..\b'), 'zwischendurch draußen');
  Assert.IsFalse(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo', 'C:\Repo\Vorlagen'), 'absolut');
  Assert.IsFalse(TTextCheckin.StaysInside('C:\Repo', 'C:\Repo', '\Vorlagen'));
  Assert.IsFalse(TTextCheckin.StaysInside('C:\Repo', 'C:\Anderes', 'x'), 'Basis außerhalb der Wurzel');
end;

initialization
  TDUnitX.RegisterTestFixture(TTextCheckinTests);

end.

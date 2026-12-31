/// <summary>Tests der Prüfregeln für Bilder von Personen (#2455): nur der eingetragene Server bzw. der Bildserver von
/// GitHub, Größe in der Adresse, Token nur beim eigenen Server; Maße einer Bilddatei aus ihrem Kopf.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.Avatars.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasAvatars.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAvatarsTests = class
  public
    /// <summary>Relative Adresse gilt beim Server, auch wenn YouTrack unter einem Pfad liegt.</summary>
    [Test]
    procedure RelativeAddressBelongsToServer;
    /// <summary>Eigener Server über https bleibt unverändert, auch mit Port und Großbuchstaben.</summary>
    [Test]
    procedure OwnServerIsAccepted;
    /// <summary>Bildserver von GitHub gilt nur bei github.com.</summary>
    [Test]
    procedure GitHubImagesOnlyForGitHub;
    /// <summary>Fremder Rechner, anderes Schema und getarnte Adressen fallen weg.</summary>
    [Test]
    [TestCase('Fremd', 'https://boese.example/a.png')]
    [TestCase('Ohne Schema', '//boese.example/a.png')]
    [TestCase('http', 'http://firma.youtrack.cloud/a.png')]
    [TestCase('Benutzer davor', 'https://firma.youtrack.cloud@boese.example/a.png')]
    [TestCase('Gegenstrich', 'https://firma.youtrack.cloud\.boese.example/a.png')]
    [TestCase('Endung', 'https://firma.youtrack.cloud.boese.example/a.png')]
    [TestCase('Anderer Port', 'https://firma.youtrack.cloud:8443/a.png')]
    [TestCase('Daten', 'data:image/png;base64')]
    [TestCase('Datei', 'file:///C:/a.png')]
    [TestCase('Leerraum', 'https://firma.youtrack.cloud/a b.png')]
    procedure OtherAddressIsRejected(const AUrl: string);
    /// <summary>Leere Adresse, Zeilenumbruch darin und Server ohne https: keine Adresse.</summary>
    [Test]
    procedure BrokenAddressOrServerIsRejected;
    /// <summary>GitHub: s= ergänzen bzw. ersetzen, der Rest bleibt; andere Server unverändert.</summary>
    [Test]
    procedure SizeOnlyForGitHubImages;
    /// <summary>Das Token geht nur an den eigenen Server.</summary>
    [Test]
    procedure TokenOnlyForOwnServer;
    /// <summary>Breite und Höhe aus dem Kopf, auch hinter anderen Blöcken; ohne vollständigen Kopf 0 mal 0.</summary>
    [Test]
    [TestCase('PNG', '89504E470D0A1A0A0000000D494844520000006000000040,96,64')]
    [TestCase('PNG über 65535', '89504E470D0A1A0A0000000D494844520001000100000040,2147483647,64')]
    [TestCase('PNG ohne Kopfblock', '89504E470D0A1A0A0000000174455874,0,0')]
    [TestCase('JPEG hinter APP0 und Tabelle', 'FFD8FFE000040000FFDB000500FFC0FFC2001108004000600300,96,64')]
    [TestCase('JPEG mit Füllbytes', 'FFD8FFFFFFC0001108004000600300,96,64')]
    [TestCase('JPEG ohne Rahmen', 'FFD8FFE000040000FFD9,0,0')]
    [TestCase('GIF mit Tabelle', '47494638396108000800800000AABBCC00112221F90401000000002C00000000600040000002,96,64')]
    [TestCase('GIF mit großer Fläche', '474946383761600040000000002C000000000800080000,96,64')]
    [TestCase('GIF ohne Bild', '474946383761600040000000003B,0,0')]
    [TestCase('Text', '3C68746D6C3E,0,0')]
    [TestCase('Leer', ',0,0')]
    procedure EdgesComeFromHeader(const AHex: string; AWidth, AHeight: Integer);
    /// <summary>Als Bild gilt höchstens 1024 Bildpunkte Kantenlänge.</summary>
    [Test]
    [TestCase('Klein', '00000001,00000001,True')]
    [TestCase('Grenze', '00000400,00000400,True')]
    [TestCase('Zu breit', '00000401,00000001,False')]
    [TestCase('Zu hoch', '00000001,00000401,False')]
    [TestCase('Riesig', '80000000,80000000,False')]
    [TestCase('Leer', '00000000,00000060,False')]
    procedure LongEdgeIsNoImage(const AWidth, AHeight: string; AExpected: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tracker.Issues.Internals.Avatars,
  Atlas.Tests.Files;

const
  cYouTrack = 'https://firma.youtrack.cloud';
  cGitHub = 'https://github.com';
  cImage = 'https://avatars.githubusercontent.com/u/583231';

{ TAtlasAvatarsTests }

procedure TAtlasAvatarsTests.RelativeAddressBelongsToServer;
begin
  Assert.AreEqual(cYouTrack + '/hub/api/rest/avatar/7a?s=48', TAtlasAvatars.Checked('/hub/api/rest/avatar/7a?s=48',
    cYouTrack));
  Assert.AreEqual('https://tracker.firma.example/hub/a.png', TAtlasAvatars.Checked('/hub/a.png',
    'https://tracker.firma.example/youtrack/'));
  Assert.AreEqual('', TAtlasAvatars.Checked('/hub/a.png', ''));
end;

procedure TAtlasAvatarsTests.OwnServerIsAccepted;
begin
  Assert.AreEqual(cYouTrack + '/hub/a.png', TAtlasAvatars.Checked(' ' + cYouTrack + '/hub/a.png ', cYouTrack));
  Assert.AreEqual('https://Firma.YouTrack.cloud/A.png', TAtlasAvatars.Checked('https://Firma.YouTrack.cloud/A.png',
    cYouTrack));
  Assert.AreEqual('https://ghe.firma.example:8443/avatars/u/3', TAtlasAvatars.Checked(
    'https://ghe.firma.example:8443/avatars/u/3', 'https://ghe.firma.example:8443'));
end;

procedure TAtlasAvatarsTests.GitHubImagesOnlyForGitHub;
begin
  Assert.AreEqual(cImage + '?v=4', TAtlasAvatars.Checked(cImage + '?v=4', cGitHub));
  Assert.AreEqual(cImage, TAtlasAvatars.Checked(cImage, 'https://api.github.com'));
  Assert.AreEqual(cImage, TAtlasAvatars.Checked(cImage, 'https://www.github.com'), 'www');
  Assert.AreEqual('', TAtlasAvatars.Checked(cImage, cYouTrack), 'YouTrack');
  Assert.AreEqual('', TAtlasAvatars.Checked(cImage, ''), 'ohne Server');
  Assert.AreEqual('', TAtlasAvatars.Checked('http://avatars.githubusercontent.com/u/1', cGitHub), 'http');
end;

procedure TAtlasAvatarsTests.OtherAddressIsRejected(const AUrl: string);
begin
  Assert.AreEqual('', TAtlasAvatars.Checked(AUrl, cYouTrack));
end;

procedure TAtlasAvatarsTests.BrokenAddressOrServerIsRejected;
begin
  Assert.AreEqual('', TAtlasAvatars.Checked(cYouTrack + '/a.png'#13#10'Host: x', cYouTrack), 'Zeilenumbruch');
  Assert.AreEqual('', TAtlasAvatars.Checked('', cYouTrack), 'leer');
  Assert.AreEqual('', TAtlasAvatars.Checked('/hub/a.png', 'http://firma.example'), 'Server ohne https');
  Assert.AreEqual('', TAtlasAvatars.Checked('http://firma.example/a.png', 'http://firma.example'), 'beides http');
end;

procedure TAtlasAvatarsTests.SizeOnlyForGitHubImages;
begin
  Assert.AreEqual(cImage + '?s=96', TAtlasAvatars.Sized(cImage, 96));
  Assert.AreEqual(cImage + '?v=4&s=96', TAtlasAvatars.Sized(cImage + '?v=4', 96));
  Assert.AreEqual(cImage + '?v=4&s=96', TAtlasAvatars.Sized(cImage + '?s=40&v=4', 96));
  Assert.AreEqual(cImage + '?v=4&s=96', TAtlasAvatars.Sized(cImage + '?v=4&s=460', 96));
  Assert.AreEqual(cImage + '?v=4', TAtlasAvatars.Sized(cImage + '?v=4', 0), 'ohne Größe');
  Assert.AreEqual(cYouTrack + '/hub/a.png?s=48', TAtlasAvatars.Sized(cYouTrack + '/hub/a.png?s=48', 96));
  Assert.AreEqual('', TAtlasAvatars.Sized('', 96));
end;

procedure TAtlasAvatarsTests.TokenOnlyForOwnServer;
begin
  Assert.IsTrue(TAtlasAvatars.NeedsToken(cYouTrack + '/hub/a.png', cYouTrack));
  Assert.IsTrue(TAtlasAvatars.NeedsToken('https://firma.example/hub/a.png', 'https://firma.example/youtrack'));
  Assert.IsFalse(TAtlasAvatars.NeedsToken(cImage, cGitHub), 'Bildserver');
  Assert.IsFalse(TAtlasAvatars.NeedsToken('http://firma.example/a.png', 'http://firma.example'), 'http');
  Assert.IsFalse(TAtlasAvatars.NeedsToken('', cYouTrack), 'leer');
  Assert.IsFalse(TAtlasAvatars.NeedsToken('', ''), 'beides leer');
end;

procedure TAtlasAvatarsTests.EdgesComeFromHeader(const AHex: string; AWidth, AHeight: Integer);
var
  mSize: TSize;
begin
  mSize := TAtlasAvatarData.EdgesOf(TTestData.FromHex(AHex));
  Assert.AreEqual(AWidth, Integer(mSize.cx), 'Breite');
  Assert.AreEqual(AHeight, Integer(mSize.cy), 'Höhe');
end;

procedure TAtlasAvatarsTests.LongEdgeIsNoImage(const AWidth, AHeight: string; AExpected: Boolean);
const
  cHead = '89504E470D0A1A0A0000000D49484452';
begin
  Assert.AreEqual(AExpected, TAtlasAvatarData.IsImage(TTestData.FromHex(cHead + AWidth + AHeight)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAvatarsTests);

end.

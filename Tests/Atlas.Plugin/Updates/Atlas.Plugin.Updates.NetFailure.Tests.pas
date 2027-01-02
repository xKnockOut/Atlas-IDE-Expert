/// <summary>Tests zu den Netzwerkfehlern der Update-Prüfung: Code aus der Meldung der RTL und verständlicher
/// Text.</summary>
unit Atlas.Plugin.Updates.NetFailure.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasNetFailureTests = class
  public
    /// <summary>Nur der Code bleibt übrig, nie die Adresse.</summary>
    [Test]
    procedure KeepsCodeWithoutAddress;
    /// <summary>Ohne WinHTTP-Code vor der Adresse bleibt die Klasse der Ausnahme.</summary>
    [Test]
    procedure WithoutCodeKeepsClassName;
    /// <summary>Nur Angaben aus Describe enthalten einen Code.</summary>
    [Test]
    procedure ReadsCodeOnlyFromOwnForm;
    /// <summary>Jeder bekannte Code hat einen eigenen Text mit dem Code in Klammern.</summary>
    [Test]
    procedure KnownCodesHaveOwnTexts;
    /// <summary>Andere Gründe und Codes außerhalb der bekannten bleiben lesbar.</summary>
    [Test]
    procedure OtherReasonsStayReadable;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Updates.NetFailure,
  Atlas.Plugin.Updates.Strings,
  Atlas.Plugin.Updates.Texts;

const
  cClassName = 'ENetHTTPClientException';

{ TAtlasNetFailureTests }

procedure TAtlasNetFailureTests.KeepsCodeWithoutAddress;
begin
  Assert.AreEqual('WinHTTP 12030', TAtlasNetFailure.Describe(
    'Error 12030 accessing to https://example.org/v.json?atlas=2.6.0: The connection was terminated', cClassName));
  Assert.AreEqual('WinHTTP 12002', TAtlasNetFailure.Describe('Error receiving data: (12002) timed out', cClassName));
end;

procedure TAtlasNetFailureTests.WithoutCodeKeepsClassName;
begin
  Assert.AreEqual(cClassName, TAtlasNetFailure.Describe('', cClassName));
  Assert.AreEqual(cClassName, TAtlasNetFailure.Describe('Error 5: access denied', cClassName));
  Assert.AreEqual(cClassName, TAtlasNetFailure.Describe('Error 120301 or 412030', cClassName), 'längere Zahl');
  Assert.AreEqual(cClassName, TAtlasNetFailure.Describe('No answer from https://example.org/12030', cClassName),
    'Zahl in der Adresse');
end;

procedure TAtlasNetFailureTests.ReadsCodeOnlyFromOwnForm;
begin
  Assert.AreEqual(12030, TAtlasNetFailure.CodeOf('WinHTTP 12030'));
  Assert.AreEqual(0, TAtlasNetFailure.CodeOf('HTTP 404'));
  Assert.AreEqual(0, TAtlasNetFailure.CodeOf('WinHTTP x'));
  Assert.AreEqual(0, TAtlasNetFailure.CodeOf(''));
end;

procedure TAtlasNetFailureTests.KnownCodesHaveOwnTexts;
begin
  Assert.AreEqual(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesNetAborted, [12030]),
    TAtlasUpdateTexts.CheckFailureText('WinHTTP 12030'));
  Assert.IsTrue(TAtlasUpdateTexts.CheckFailureText('WinHTTP 12030').EndsWith(' (12030)'));
  Assert.AreEqual(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesNetTimeout, [12002]),
    TAtlasUpdateTexts.CheckFailureText('WinHTTP 12002'));
  Assert.AreEqual(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesNetNoHost, [12007]),
    TAtlasUpdateTexts.CheckFailureText('WinHTTP 12007'));
  Assert.AreEqual(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesNetNoConnection, [12029]),
    TAtlasUpdateTexts.CheckFailureText('WinHTTP 12029'));
  Assert.AreEqual(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesNetSecure, [12175]),
    TAtlasUpdateTexts.CheckFailureText('WinHTTP 12175'));
end;

procedure TAtlasNetFailureTests.OtherReasonsStayReadable;
begin
  Assert.AreEqual(TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesNetOther, [12152]),
    TAtlasUpdateTexts.CheckFailureText('WinHTTP 12152'));
  Assert.AreEqual('HTTP 504', TAtlasUpdateTexts.CheckFailureText('HTTP 504'));
  Assert.AreEqual('', TAtlasUpdateTexts.CheckFailureText(''), 'kein Fehler');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNetFailureTests);

end.

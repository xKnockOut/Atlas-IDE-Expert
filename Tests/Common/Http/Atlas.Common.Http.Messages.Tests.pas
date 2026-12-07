unit Atlas.Common.Http.Messages.Tests;

// Tests von THttpWire (#2429): Anfragekopf lesen (Pfad mit %-Kodierung in UTF-8, Abfrage, Host), Ende des Kopfes finden,
// Antwort mit Länge und Typ schreiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  THttpMessagesTests = class
  public
    /// <summary>GET mit kodiertem Pfad und Abfrage: Pfad dekodiert (UTF-8), Werte der Abfrage dekodiert.</summary>
    [Test]
    procedure ParsesPathAndQuery;
    /// <summary>Kopfzeile Host ohne Rücksicht auf Groß- und Kleinschreibung des Namens, Wert ohne Leerraum; ohne
    /// Kopfzeile leer.</summary>
    [Test]
    procedure ParsesHost;
    /// <summary>Kaputte erste Zeile oder fehlende Version: nicht lesbar.</summary>
    [Test]
    procedure RejectsBrokenRequestLine;
    /// <summary>Kopfende hinter der Leerzeile; ohne Leerzeile -1.</summary>
    [Test]
    procedure FindsHeadEnd;
    /// <summary>Antwort: Statuszeile, Content-Type, Content-Length in Byte (UTF-8), Connection: close, Rumpf.</summary>
    [Test]
    procedure EncodesResponse;
    /// <summary>HEAD: Kopf mit Länge, aber ohne Rumpf.</summary>
    [Test]
    procedure EncodesHeadWithoutBody;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Http.Messages;

procedure THttpMessagesTests.ParsesPathAndQuery;
var
  mRequest: THttpRequest;
begin
  Assert.IsTrue(THttpWire.TryParse('GET /doc/%C3%84nderung/T%20a?q=Parse+Datei&limit=5 HTTP/1.1'#13#10 +
    'Host: 127.0.0.1'#13#10#13#10, mRequest));
  Assert.AreEqual('GET', mRequest.Method);
  Assert.AreEqual('/doc/Änderung/T a', mRequest.Path);
  Assert.AreEqual('Parse Datei', mRequest.QueryValue('q'));
  Assert.AreEqual('5', mRequest.QueryValue('limit'));
  Assert.AreEqual('', mRequest.QueryValue('fehlt'));
end;

procedure THttpMessagesTests.ParsesHost;
var
  mRequest: THttpRequest;
begin
  Assert.IsTrue(THttpWire.TryParse('GET / HTTP/1.1'#13#10'Accept: */*'#13#10'HOST:  127.0.0.1:8080 '#13#10#13#10,
    mRequest));
  Assert.AreEqual('127.0.0.1:8080', mRequest.Host);
  Assert.IsTrue(THttpWire.TryParse('GET / HTTP/1.0'#13#10#13#10, mRequest));
  Assert.AreEqual('', mRequest.Host);
end;

procedure THttpMessagesTests.RejectsBrokenRequestLine;
var
  mRequest: THttpRequest;
begin
  Assert.IsFalse(THttpWire.TryParse('GET /'#13#10#13#10, mRequest));
  Assert.IsFalse(THttpWire.TryParse('Unsinn'#13#10#13#10, mRequest));
  Assert.IsFalse(THttpWire.TryParse('GET doc HTTP/1.1'#13#10#13#10, mRequest));
end;

procedure THttpMessagesTests.FindsHeadEnd;
begin
  Assert.AreEqual(18, THttpWire.HeadEnd(TEncoding.ASCII.GetBytes('GET / HTTP/1.1'#13#10#13#10'x')));
  Assert.AreEqual(-1, THttpWire.HeadEnd(TEncoding.ASCII.GetBytes('GET / HTTP/1.1'#13#10)));
end;

procedure THttpMessagesTests.EncodesResponse;
var
  mText: string;
begin
  mText := TEncoding.UTF8.GetString(THttpWire.Encode(THttpResponse.Text(200, 'text/html', 'Ä'), False));
  Assert.AreEqual('HTTP/1.1 200 OK'#13#10'Content-Type: text/html; charset=utf-8'#13#10 +
    'Content-Length: 2'#13#10'Connection: close'#13#10'Cache-Control: no-store'#13#10#13#10'Ä', mText);
end;

procedure THttpMessagesTests.EncodesHeadWithoutBody;
var
  mText: string;
begin
  mText := TEncoding.UTF8.GetString(THttpWire.Encode(THttpResponse.Text(404, 'text/plain', 'weg'), True));
  Assert.IsTrue(mText.StartsWith('HTTP/1.1 404 Not Found'#13#10), mText);
  Assert.IsTrue(mText.EndsWith('Content-Length: 3'#13#10'Connection: close'#13#10'Cache-Control: no-store'#13#10#13#10),
    mText);
end;

initialization
  TDUnitX.RegisterTestFixture(THttpMessagesTests);

end.

unit Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryServer.Tests;

// Tests der Abfrage von Bibliotheken und Pflichtdateien beim Server (#2659): Argumente und Antwort des Befehls, ohne
// laufenden Server.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryServerTests = class
  public
    /// <summary>Argumente: Plattform, Projekt, Quelltexte und Defines in einem Objekt.</summary>
    [Test]
    procedure ArgumentsCarryProjectSourcesAndDefines;
    /// <summary>Antwort: Bibliotheken mit Art und Fundstelle, danach die Pflichtdateien.</summary>
    [Test]
    procedure AnswerListsLibrariesThenRequiredFiles;
    /// <summary>Unbekannte Art gilt als Aufruf zur Laufzeit; Groß-/Kleinschreibung egal.</summary>
    [Test]
    procedure UnknownKindCountsAsLoad;
    /// <summary>Fehler des Servers, unlesbare oder fehlende Antwort: keine Prüfung.</summary>
    [Test]
    procedure ErrorOrJunkMeansNoCheck;
    /// <summary>Ohne Sitzung wird nichts gefragt.</summary>
    [Test]
    procedure NoSessionNoQuery;
    /// <summary>Mit Sitzung: der Befehl bekommt die Argumente, die Antwort liefert die Dateien; eine Fehlerantwort
    /// des Servers ist keine Prüfung.</summary>
    [Test]
    procedure QueryAsksTheServer;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Tests.LspSessionFake,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryServer;

function Server(ASession: TLspSession): IAtlasDeliveryServer;
begin
  Result := TAtlasDeliveryServer.Create(TAtlasLspSessionFake.Running(ASession));
end;

/// <summary>Liest AAnswer als JSON und wertet es wie die Antwort des Servers aus.</summary>
function Answer(const AAnswer: string; out AFiles: TAtlasDeliveryFiles): Boolean;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue(AAnswer);
  try
    Result := TAtlasDeliveryServer.FilesOfAnswer(mJson, AFiles);
  finally
    mJson.Free;
  end;
end;

procedure TAtlasDeliveryServerTests.ArgumentsCarryProjectSourcesAndDefines;
var
  mArguments: TJSONArray;
  mObject: TJSONObject;
begin
  mArguments := TAtlasDeliveryServer.Arguments('C:\p\Kasse.dproj', 'Win64',
    TArray<string>.Create('C:\p\Kasse.dpr', 'C:\p\Main.pas'), TArray<string>.Create('DEBUG', 'MSWINDOWS'));
  try
    Assert.AreEqual(1, Integer(mArguments.Count));
    mObject := mArguments.Items[0] as TJSONObject;
    Assert.AreEqual('Win64', mObject.GetValue<string>('platform'));
    Assert.AreEqual('C:\p\Kasse.dproj', mObject.GetValue<string>('project'));
    Assert.AreEqual(2, Integer((mObject.GetValue('files') as TJSONArray).Count));
    Assert.AreEqual('C:\p\Main.pas', (mObject.GetValue('files') as TJSONArray).Items[1].Value);
    Assert.AreEqual('MSWINDOWS', (mObject.GetValue('defines') as TJSONArray).Items[1].Value);
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasDeliveryServerTests.AnswerListsLibrariesThenRequiredFiles;
var
  mFiles: TAtlasDeliveryFiles;
begin
  Assert.IsTrue(Answer('{"platform":"Win64","libraries":[' +
    '{"name":"sqlite3.dll","file":"C:\\p\\Db.pas","line":12,"kind":"external"},' +
    '{"name":"msvcrt.dll","file":"C:\\p\\Main.pas","line":40,"kind":"load"},' +
    '{"name":"FireDAC.Phys.SQLite","file":"C:\\p\\Kasse.dpr","line":7,"kind":"driver"}],' +
    '"required":["config.ini","lang\\de.txt"]}', mFiles));
  Assert.AreEqual(5, Integer(Length(mFiles)));
  Assert.AreEqual('sqlite3.dll', mFiles[0].Name);
  Assert.AreEqual(Ord(TAtlasDeliveryOrigin.External), Ord(mFiles[0].Origin));
  Assert.AreEqual('C:\p\Db.pas', mFiles[0].FileName);
  Assert.AreEqual(12, mFiles[0].Line);
  Assert.AreEqual(Ord(TAtlasDeliveryOrigin.Load), Ord(mFiles[1].Origin));
  Assert.AreEqual(Ord(TAtlasDeliveryOrigin.Driver), Ord(mFiles[2].Origin));
  Assert.AreEqual('config.ini', mFiles[3].Name);
  Assert.AreEqual(Ord(TAtlasDeliveryOrigin.Required), Ord(mFiles[3].Origin));
  Assert.AreEqual('', mFiles[3].FileName, 'Pflichtdateien haben keine Fundstelle');
  Assert.AreEqual(0, mFiles[3].Line);
  Assert.AreEqual('lang\de.txt', mFiles[4].Name);
end;

procedure TAtlasDeliveryServerTests.UnknownKindCountsAsLoad;
var
  mFiles: TAtlasDeliveryFiles;
begin
  Assert.IsTrue(Answer('{"libraries":[{"name":"a.dll","kind":"EXTERNAL"},{"name":"b.dll","kind":"neu"}]}', mFiles));
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual(Ord(TAtlasDeliveryOrigin.External), Ord(mFiles[0].Origin));
  Assert.AreEqual(Ord(TAtlasDeliveryOrigin.Load), Ord(mFiles[1].Origin));
  Assert.IsTrue(Answer('{}', mFiles), 'leere Antwort: nichts zu prüfen');
  Assert.AreEqual(0, Integer(Length(mFiles)));
end;

procedure TAtlasDeliveryServerTests.ErrorOrJunkMeansNoCheck;
var
  mFiles: TAtlasDeliveryFiles;
begin
  Assert.IsFalse(Answer('{"error":"Projekt unbekannt","libraries":[{"name":"a.dll"}]}', mFiles));
  Assert.AreEqual(0, Integer(Length(mFiles)));
  Assert.IsFalse(Answer('kein json', mFiles));
  Assert.IsFalse(Answer('[1,2]', mFiles));
  Assert.IsFalse(TAtlasDeliveryServer.FilesOfAnswer(nil, mFiles));
end;

procedure TAtlasDeliveryServerTests.NoSessionNoQuery;
var
  mFiles: TAtlasDeliveryFiles;
begin
  Assert.IsFalse(Server(nil).Query('K.dproj', 'Win64', nil, nil, mFiles));
  Assert.AreEqual(0, Integer(Length(mFiles)));
end;

procedure TAtlasDeliveryServerTests.QueryAsksTheServer;
var
  mFake: TAtlasLspSessionFake;
  mFiles: TAtlasDeliveryFiles;
begin
  mFake := TAtlasLspSessionFake.Create('"result":{"libraries":[{"name":"a.dll","kind":"load"}],"required":["b.ini"]}');
  try
    Assert.IsTrue(Server(mFake.Session).Query('K.dproj', 'Win64', nil, nil, mFiles));
    Assert.AreEqual(2, Integer(Length(mFiles)));
    Assert.IsTrue(mFake.Sent.Contains(TAtlasDeliveryServer.cCommand), 'Befehl');
    Assert.IsTrue(mFake.Sent.Contains('K.dproj'), 'Projekt als Argument');
  finally
    mFake.Free;
  end;
  mFake := TAtlasLspSessionFake.Create('"error":{"code":-32603,"message":"kaputt"}');
  try
    Assert.IsFalse(Server(mFake.Session).Query('K.dproj', 'Win64', nil, nil, mFiles));
    Assert.AreEqual(0, Integer(Length(mFiles)));
  finally
    mFake.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryServerTests);

end.

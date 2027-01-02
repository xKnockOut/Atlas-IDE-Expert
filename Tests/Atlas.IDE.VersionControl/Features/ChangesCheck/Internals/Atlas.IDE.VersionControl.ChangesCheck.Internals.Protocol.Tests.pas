/// <summary>JSON von atlas.server.checkChanges (#2585): Argumente der ersten und der folgenden Scheiben, Antworten und
/// Fehler.</summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Internals.Protocol.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasChangesCheckProtocol.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckProtocolTests = class
  public
    /// <summary>Die erste Scheibe nennt Ordner, Umfang, Zeitgrenze und die ungespeicherten Texte.</summary>
    [Test]
    procedure FirstRequestCarriesTexts;
    /// <summary>Eine folgende Scheibe nennt Anfang und Lauf, aber keine Texte.</summary>
    [Test]
    procedure FollowingRequestCarriesRun;
    /// <summary>Nur das Freigeben eines Laufs trägt „release“ (#4346).</summary>
    [Test]
    procedure ReleaseNamesRun;
    /// <summary>Dateien, Arten und Befunde einer Scheibe.</summary>
    [Test]
    procedure ReadsFilesAndFindings;
    /// <summary>Lauf, Wurzel, Anzahl, nächste Datei und die Dateien, wegen derer die Kommandozeile mehr prüft.
    /// </summary>
    [Test]
    procedure ReadsProgress;
    /// <summary>Jeder Fehlername des Servers mit seinem Grund; ein unbekannter ist Failed.</summary>
    [Test]
    procedure ReadsErrors;
    /// <summary>Leere und unlesbare Antworten sind Failed.</summary>
    [Test]
    procedure UnreadableAnswerFailed;
    /// <summary>Unbekannte Schwere und Art gelten als Warnung und geändert, damit kein Befund verloren geht.</summary>
    [Test]
    procedure UnknownNamesHaveDefaults;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Internals.Protocol;

const
  /// <summary>Scheibe eines Laufs mit drei Dateien, wie sie der Server schreibt.</summary>
  cSlice =
    '{"run":"r1","vcs":"git","root":"C:\\Kasse","total":4,"from":0,"next":3,"done":false,' +
    '"widened":["Kasse.dproj"],"files":[' +
    '{"file":"C:\\Kasse\\Buchung.pas","kind":"modified","checked":true,"findings":[' +
    '{"rule":"unconditional-recursion","severity":"error","line":8,"character":10,"endLine":8,"endCharacter":22,' +
    '"message":"Lauf ruft sich auf jedem Weg selbst auf"},' +
    '{"rule":"unused-unit","severity":"hint","line":0,"character":5,"endLine":0,"endCharacter":9,' +
    '"message":"Unit wird nicht verwendet"}]},' +
    '{"file":"C:\\Kasse\\Neu.pas","kind":"added","checked":true,"findings":[]},' +
    '{"file":"C:\\Kasse\\Alt.pas","kind":"deleted","checked":false,"findings":[]}]}';

/// <summary>Das eine Objekt der Argumente AArguments; gehört dem Aufrufer.</summary>
function ArgumentOf(const AArguments: string): TJSONObject;
begin
  Assert.IsTrue(AArguments.StartsWith('[{') and AArguments.EndsWith('}]'), AArguments);
  Result := TJsonRead.ParseObject(AArguments.Substring(1, AArguments.Length - 2));
  Assert.IsNotNull(Result, AArguments);
end;

{ TAtlasChangesCheckProtocolTests }

procedure TAtlasChangesCheckProtocolTests.FirstRequestCarriesTexts;
var
  mRequest: TAtlasChangesCheckRequest;
  mArgument: TJSONObject;
  mTexts: TArray<TJSONObject>;
begin
  mRequest := Default(TAtlasChangesCheckRequest);
  mRequest.Folder := 'C:\Kasse\Kasse.dproj';
  mRequest.ChangedLines := True;
  mRequest.Run := 'alt';
  SetLength(mRequest.Texts, 1);
  mRequest.Texts[0].FileName := 'C:\Kasse\Beleg.pas';
  mRequest.Texts[0].Text := 'unit Beleg; // „Ä“'#13#10;
  mArgument := ArgumentOf(TAtlasChangesCheckProtocol.Arguments(mRequest));
  try
    Assert.AreEqual('C:\Kasse\Kasse.dproj', TJsonRead.Text(mArgument, 'folder'));
    Assert.IsTrue(TJsonRead.Flag(mArgument, 'changedLines'), 'nur geänderte Zeilen');
    Assert.AreEqual(0, TJsonRead.IntOr(mArgument, 'from', -1), 'from');
    Assert.AreEqual(TAtlasChangesCheckProtocol.cBudgetMs, TJsonRead.IntOr(mArgument, 'budgetMs', -1), 'budgetMs');
    Assert.AreEqual('alt', TJsonRead.Text(mArgument, 'run'), 'ersetzter Lauf');
    mTexts := TJsonRead.Objects(mArgument, 'texts');
    Assert.AreEqual(1, Integer(Length(mTexts)), 'Texte');
    Assert.AreEqual('C:\Kasse\Beleg.pas', TJsonRead.Text(mTexts[0], 'file'));
    Assert.AreEqual('unit Beleg; // „Ä“'#13#10, TJsonRead.Text(mTexts[0], 'text'));
  finally
    mArgument.Free;
  end;
end;

procedure TAtlasChangesCheckProtocolTests.FollowingRequestCarriesRun;
var
  mRequest: TAtlasChangesCheckRequest;
  mArgument: TJSONObject;
begin
  mRequest := Default(TAtlasChangesCheckRequest);
  mRequest.Folder := 'C:\Kasse';
  mRequest.From := 3;
  mRequest.Run := 'r1';
  SetLength(mRequest.Texts, 1);
  mRequest.Texts[0].FileName := 'C:\Kasse\Beleg.pas';
  mArgument := ArgumentOf(TAtlasChangesCheckProtocol.Arguments(mRequest));
  try
    Assert.AreEqual(3, TJsonRead.IntOr(mArgument, 'from', -1), 'from');
    Assert.AreEqual('r1', TJsonRead.Text(mArgument, 'run'), 'run');
    Assert.IsFalse(TJsonRead.Flag(mArgument, 'changedLines'), 'ganze Dateien');
    Assert.IsNull(TJsonRead.Items(mArgument, 'texts'), 'Texte nur am Anfang');
  finally
    mArgument.Free;
  end;
end;

procedure TAtlasChangesCheckProtocolTests.ReleaseNamesRun;
var
  mRequest: TAtlasChangesCheckRequest;
  mArguments: string;
begin
  mRequest := Default(TAtlasChangesCheckRequest);
  mRequest.Folder := 'C:\Kasse';
  mRequest.Run := 'r1';
  Assert.DoesNotContain(TAtlasChangesCheckProtocol.Arguments(mRequest), 'release');
  mRequest.Release := True;
  mArguments := TAtlasChangesCheckProtocol.Arguments(mRequest);
  Assert.Contains(mArguments, '"release":true');
  Assert.Contains(mArguments, '"run":"r1"');
end;

procedure TAtlasChangesCheckProtocolTests.ReadsFilesAndFindings;
var
  mAnswer: TAtlasChangesCheckAnswer;
begin
  mAnswer := TAtlasChangesCheckProtocol.Read(cSlice);
  Assert.AreEqual(3, Integer(Length(mAnswer.Files)), 'Dateien');
  Assert.AreEqual('C:\Kasse\Buchung.pas', mAnswer.Files[0].FileName);
  Assert.IsTrue(mAnswer.Files[0].Checked, 'Buchung geprüft');
  Assert.IsTrue(mAnswer.Files[0].Kind = TAtlasChangesCheckKind.Modified, 'geändert');
  Assert.AreEqual(2, Integer(Length(mAnswer.Files[0].Findings)), 'Befunde');
  Assert.AreEqual('unconditional-recursion', mAnswer.Files[0].Findings[0].Rule);
  Assert.IsTrue(mAnswer.Files[0].Findings[0].Severity = TAtlasChangesCheckSeverity.Error, 'Fehler');
  Assert.AreEqual(8, mAnswer.Files[0].Findings[0].Line, 'Zeile ab 0');
  Assert.AreEqual('Lauf ruft sich auf jedem Weg selbst auf', mAnswer.Files[0].Findings[0].Message);
  Assert.IsTrue(mAnswer.Files[0].Findings[1].Severity = TAtlasChangesCheckSeverity.Hint, 'Hinweis');
  Assert.IsTrue(mAnswer.Files[1].Kind = TAtlasChangesCheckKind.Added, 'neu');
  Assert.IsTrue(mAnswer.Files[2].Kind = TAtlasChangesCheckKind.Deleted, 'gelöscht');
  Assert.IsFalse(mAnswer.Files[2].Checked, 'Gelöschtes ist nicht geprüft');
end;

procedure TAtlasChangesCheckProtocolTests.ReadsProgress;
var
  mAnswer: TAtlasChangesCheckAnswer;
begin
  mAnswer := TAtlasChangesCheckProtocol.Read(cSlice);
  Assert.IsTrue(mAnswer.Error = TAtlasChangesCheckError.None, 'kein Fehler');
  Assert.AreEqual('r1', mAnswer.Run);
  Assert.AreEqual('C:\Kasse', mAnswer.Root);
  Assert.AreEqual(4, mAnswer.Total, 'total');
  Assert.AreEqual(3, mAnswer.Next, 'next');
  Assert.IsFalse(mAnswer.Done, 'noch eine Datei');
  Assert.AreEqual('Kasse.dproj', string.Join('|', mAnswer.Widened));
  mAnswer := TAtlasChangesCheckProtocol.Read('{"run":"r2","root":"C:\\Kasse","total":0,"next":0,"done":true}');
  Assert.IsTrue(mAnswer.Done, 'keine Änderungen');
end;

procedure TAtlasChangesCheckProtocolTests.ReadsErrors;
const
  cNames: array[TAtlasChangesCheckError] of string = ('none', 'noWorkingCopy', 'toolMissing', 'indexLoading',
    'failed', 'expired');
var
  mError: TAtlasChangesCheckError;
  mAnswer: TAtlasChangesCheckAnswer;
begin
  for mError := Succ(TAtlasChangesCheckError.None) to High(TAtlasChangesCheckError) do
  begin
    mAnswer := TAtlasChangesCheckProtocol.Read('{"error":"' + cNames[mError] + '","message":"Grund"}');
    Assert.IsTrue(mAnswer.Error = mError, cNames[mError]);
    Assert.AreEqual('Grund', mAnswer.Reason, cNames[mError]);
  end;
  Assert.IsTrue(TAtlasChangesCheckProtocol.Read('{"error":"neuerFehler"}').Error = TAtlasChangesCheckError.Failed,
    'unbekannter Fehler');
end;

procedure TAtlasChangesCheckProtocolTests.UnreadableAnswerFailed;
begin
  Assert.IsTrue(TAtlasChangesCheckProtocol.Read('').Error = TAtlasChangesCheckError.Failed, 'leer');
  Assert.IsTrue(TAtlasChangesCheckProtocol.Read('null').Error = TAtlasChangesCheckError.Failed, 'null');
  Assert.IsTrue(TAtlasChangesCheckProtocol.Read('{"run"').Error = TAtlasChangesCheckError.Failed, 'abgeschnitten');
end;

procedure TAtlasChangesCheckProtocolTests.UnknownNamesHaveDefaults;
var
  mAnswer: TAtlasChangesCheckAnswer;
begin
  mAnswer := TAtlasChangesCheckProtocol.Read('{"run":"r1","total":1,"next":1,"done":true,"files":[' +
    '{"file":"C:\\Kasse\\A.pas","kind":"copied","checked":true,"findings":[{"severity":"fatal","message":"M"}]}]}');
  Assert.IsTrue(mAnswer.Files[0].Kind = TAtlasChangesCheckKind.Modified, 'Art');
  Assert.IsTrue(mAnswer.Files[0].Findings[0].Severity = TAtlasChangesCheckSeverity.Warning, 'Schwere');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckProtocolTests);

end.

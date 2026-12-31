unit Lsp.Adapters.RuleGaps.Tests;

// Befehl atlas.server.ruleGaps (#3933): nach einem Bau vergleichen und speichern, in Abschnitten fortsetzen, die
// gespeicherten Lücken je Code nennen, einzelne oder alle löschen, von Hand festhalten; unbrauchbarer Speicher und
// falsche Argumente.

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Compiler.RuleGapScan,
  Lsp.Adapters.RuleGaps;

type
  [TestFixture]
  TLspRuleGapsTests = class
  private
    FFiles: TDictionary<string, string>;
    FRulesOn: Boolean;
    FNow: TDateTime;
    FMaxMilliseconds: Integer;
    /// <summary>Der Speicher lässt sich nicht schreiben.</summary>
    FReadOnly: Boolean;
    /// <summary>Ein anderer Prozess hält den Speicher: Er lässt sich nicht lesen.</summary>
    FLocked: Boolean;
    /// <summary>Quelltexte unter C:\Src; andere Ordner liegen außerhalb des Arbeitsordners.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Befund type-mismatch in Zeile 2 jeder Datei; False ohne Regeln.</summary>
    function Findings(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean;
    function StoreExists(const AFileName: string): Boolean;
    function ReadStore(const AFileName: string; out AText: string): Boolean;
    procedure WriteStore(const AFileName, AText: string);
    function SetAside(const AFileName: string; out ATarget: string): Boolean;
    function Services: TLspRuleGapServices;
    function Run(const AArguments: string): TJSONObject;
    /// <summary>Führt AArguments aus und verwirft die Antwort.</summary>
    procedure Perform(const AArguments: string);
    /// <summary>Codes der Gruppen mit Anzahl, z. B. "E9999:2 H2077:1".</summary>
    function Codes(const AArguments: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>collect vergleicht und speichert; die Antwort nennt neue Lücken, übersprungene Meldungen und den
    /// Zeitpunkt des Baus.</summary>
    [Test]
    procedure CollectStoresGapsOfBuild;
    /// <summary>Ein zweiter Bau kommt dazu; list zählt die Baue nach ihrem Zeitpunkt.</summary>
    [Test]
    procedure ListCountsBuilds;
    /// <summary>list: je Gruppe Code, Anzahl, Zuletzt, Delphi als Produktnummer, Beispiel, Entwurf und Stellen.
    /// </summary>
    [Test]
    procedure ListDescribesGroups;
    /// <summary>caseDraft ist der Entwurf für einen neutralisierten Fall: ohne Meldung, Datei und Quellzeile.</summary>
    [Test]
    procedure ListOffersDraftForCase;
    /// <summary>Läuft keine Prüfung, sagt collect das und speichert nichts von diesen Meldungen.</summary>
    [Test]
    procedure CollectWithoutRulesReportsUnchecked;
    /// <summary>compared zählt nur, was einen Befund haben kann: F2063 zählt nie, ungeprüfte Meldungen auch nicht.
    /// </summary>
    [Test]
    procedure CollectCountsComparedMessages;
    /// <summary>Große Bauten: from und date setzen den Lauf fort, der Bau zählt einmal.</summary>
    [Test]
    procedure CollectContinuesInParts;
    /// <summary>Deckt inzwischen eine Regel die Meldung, verschwindet ihre alte Lücke mit dem nächsten Bau; was der
    /// Lauf nicht vergleicht, bleibt.</summary>
    [Test]
    procedure CollectDropsGapCoveredNow;
    /// <summary>remove löscht eine Stelle bzw. alle eines Codes.</summary>
    [Test]
    procedure RemoveDropsSiteOrCode;
    /// <summary>clear leert den Speicher.</summary>
    [Test]
    procedure ClearEmptiesStore;
    /// <summary>add hält Meldungen ohne Vergleich fest: mit Befund an der Stelle und außerhalb des Arbeitsordners;
    /// andere Lücken der Datei bleiben, dieselbe Stelle zählt einmal.</summary>
    [Test]
    procedure AddKeepsEveryMessage;
    /// <summary>Ein unlesbarer Speicher wird beiseitegelegt, nicht überschrieben.</summary>
    [Test]
    procedure BrokenStoreIsSetAside;
    /// <summary>Lässt sich der Speicher nicht schreiben, nennt die Antwort auf remove und clear den Grund: Den Fehler
    /// eines Befehls sieht der Dialog der IDE nicht.</summary>
    [Test]
    [TestCase('remove', '[{"action": "remove"@ "code": "E9999"}]')]
    [TestCase('clear', '[{"action": "clear"}]')]
    procedure WriteFailureIsNamed(const AArguments: string);
    /// <summary>Hält ein anderer Prozess den Speicher, nennt die Antwort Datei und Grund.</summary>
    [Test]
    procedure ReadFailureIsNamed;
    /// <summary>Der Abgleich nach einem Bau scheitert dann als Befehl: Sonst hält ihn die IDE für fertig.</summary>
    [Test]
    procedure CollectFailsWithoutStore;
    /// <summary>Ohne Aktion, mit unbekannter Aktion und collect ohne Meldungen: InvalidParams.</summary>
    [Test]
    procedure WrongArgumentsAreInvalidParams;
    /// <summary>20000 gespeicherte Lücken eines Codes: list, remove und add enden vor der Zeitgrenze einer Anfrage
    /// (10 s).</summary>
    [Test]
    [Category('Benchmark')]
    procedure TwentyThousandGapsStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Tests.RuleGapSample;

const
  cStore = 'C:\Atlas\rule-gaps.json';
  cSource = 'unit U;'#13#10'  X := Y;'#13#10'  Z := 1;'#13#10'end.';
  cCollect = '[{"action": "collect", "delphiVersion": "37.0", "messages": [' +
    '{"code": "E2010", "message": "gedeckt", "file": "C:\\Src\\Main.pas", "line": 2},' +
    '{"code": "E9999", "message": "neu", "file": "C:\\Src\\Main.pas", "line": 3},' +
    '{"code": "H2443", "message": "RTL", "file": "C:\\Delphi\\System.Classes.pas", "line": 9}]}]';
  cList = '[{"action": "list"}]';

{ TLspRuleGapsTests }

procedure TLspRuleGapsTests.Setup;
begin
  FFiles := TDictionary<string, string>.Create;
  FRulesOn := True;
  FNow := 46000.5;
  FMaxMilliseconds := 0;
  FReadOnly := False;
  FLocked := False;
end;

procedure TLspRuleGapsTests.TearDown;
begin
  FreeAndNil(FFiles);
end;

function TLspRuleGapsTests.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cSource;
  Result := AFileName.StartsWith('C:\Src\', True);
end;

function TLspRuleGapsTests.Findings(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean;
begin
  if FMaxMilliseconds > 0 then
  begin
    Sleep(4 * FMaxMilliseconds);
  end;
  ACheck := TRuleGapSample.Mismatch(AFileName);
  Result := FRulesOn;
end;

function TLspRuleGapsTests.StoreExists(const AFileName: string): Boolean;
begin
  Result := FFiles.ContainsKey(AFileName);
end;

function TLspRuleGapsTests.ReadStore(const AFileName: string; out AText: string): Boolean;
begin
  if FLocked then
  begin
    raise EFOpenError.CreateFmt('gesperrt', []);
  end;
  Result := FFiles.TryGetValue(AFileName, AText);
end;

procedure TLspRuleGapsTests.WriteStore(const AFileName, AText: string);
begin
  if FReadOnly then
  begin
    raise EInOutError.Create('schreibgeschützt');
  end;
  FFiles.AddOrSetValue(AFileName, AText);
end;

function TLspRuleGapsTests.SetAside(const AFileName: string; out ATarget: string): Boolean;
begin
  ATarget := AFileName + '.defekt';
  FFiles.AddOrSetValue(ATarget, FFiles[AFileName]);
  FFiles.Remove(AFileName);
  Result := True;
end;

function TLspRuleGapsTests.Services: TLspRuleGapServices;
begin
  Result := Default(TLspRuleGapServices);
  Result.ReadText := ReadText;
  Result.Findings := Findings;
  Result.Rules := TRuleGapSample.Rules();
  Result.Files.Exists := StoreExists;
  Result.Files.Read := ReadStore;
  Result.Files.Write := WriteStore;
  Result.Files.SetAside := SetAside;
  Result.StoreFile := cStore;
  Result.MaxMilliseconds := FMaxMilliseconds;
  Result.Now :=
    function: TDateTime
    begin
      Result := FNow;
    end;
end;

function TLspRuleGapsTests.Run(const AArguments: string): TJSONObject;
var
  mCommand: TLspRuleGaps;
  mArguments: TJSONArray;
begin
  mCommand := TLspRuleGaps.Create(Services);
  mArguments := TJsonRead.ParseArray(AArguments);
  try
    Result := mCommand.Execute(mArguments) as TJSONObject;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

procedure TLspRuleGapsTests.Perform(const AArguments: string);
begin
  Run(AArguments).Free;
end;

function TLspRuleGapsTests.Codes(const AArguments: string): string;
var
  mAnswer: TJSONObject;
  mGroup: TJSONObject;
begin
  Result := '';
  mAnswer := Run(AArguments);
  try
    for mGroup in TJsonRead.Objects(mAnswer, 'groups') do
    begin
      Result := Result + Format(' %s:%d', [TJsonRead.Text(mGroup, 'code'), TJsonRead.Int(mGroup, 'count')]);
    end;
  finally
    mAnswer.Free;
  end;
  Result := Trim(Result);
end;

procedure TLspRuleGapsTests.CollectStoresGapsOfBuild;
var
  mAnswer: TJSONObject;
  mStored: string;
begin
  mAnswer := Run(cCollect);
  try
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'new'), 'neu');
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'count'), 'gespeichert');
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'skipped'), 'RTL');
    Assert.AreEqual(0, TJsonRead.Int(mAnswer, 'unchecked'), 'ungeprüft');
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'next'));
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'files'));
    Assert.AreEqual(Double(FNow), Double(TJsonRead.IsoTime(mAnswer, 'date', True)), 0.0001);
  finally
    mAnswer.Free;
  end;
  mStored := FFiles[cStore];
  Assert.Contains(mStored, 'E9999');
  Assert.DoesNotContain(mStored, 'E2010');
  Assert.DoesNotContain(mStored, 'H2443');
end;

procedure TLspRuleGapsTests.ListCountsBuilds;
var
  mAnswer: TJSONObject;
begin
  Perform(cCollect);
  FNow := FNow + 1;
  Perform('[{"action": "collect", "messages": [' +
    '{"code": "W9998", "message": "a", "file": "C:\\Src\\Main.pas", "line": 3},' +
    '{"code": "W9998", "message": "b", "file": "C:\\Src\\Other.pas", "line": 3}]}]');
  mAnswer := Run(cList);
  try
    Assert.AreEqual(3, TJsonRead.Int(mAnswer, 'count'));
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'builds'));
    Assert.AreEqual(2, Integer(TJsonRead.Items(mAnswer, 'groups').Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspRuleGapsTests.ListDescribesGroups;
var
  mAnswer, mGroup, mSite: TJSONObject;
begin
  Perform(cCollect);
  mAnswer := Run(cList);
  try
    mGroup := TJsonRead.Objects(mAnswer, 'groups')[0];
    Assert.AreEqual('E9999', TJsonRead.Text(mGroup, 'code'));
    Assert.AreEqual('neu', TJsonRead.Text(mGroup, 'example'));
    Assert.AreEqual('13', TJsonRead.Text(mGroup, 'delphi'));
    Assert.AreEqual(Double(FNow), Double(TJsonRead.IsoTime(mGroup, 'last', True)), 0.0001);
    Assert.Contains(TJsonRead.Text(mGroup, 'draft'), '## E9999: `neu`');
    mSite := TJsonRead.Objects(mGroup, 'sites')[0];
    Assert.AreEqual('C:\Src\Main.pas', TJsonRead.Text(mSite, 'file'));
    Assert.AreEqual(3, TJsonRead.Int(mSite, 'line'));
    Assert.AreEqual('neu', TJsonRead.Text(mSite, 'message'));
    Assert.AreEqual('Z := 1;', TJsonRead.Text(mSite, 'snippet'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspRuleGapsTests.ListOffersDraftForCase;
var
  mAnswer: TJSONObject;
  mDraft: string;
begin
  Perform(cCollect);
  mAnswer := Run(cList);
  try
    mDraft := TJsonRead.Text(TJsonRead.Objects(mAnswer, 'groups')[0], 'caseDraft');
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(mDraft.StartsWith('## E9999'), mDraft);
  Assert.IsFalse(mDraft.Contains('neu'), 'Meldung: ' + mDraft);
  Assert.IsFalse(mDraft.Contains('Main.pas'), 'Datei: ' + mDraft);
  Assert.IsFalse(mDraft.Contains('Z := 1;'), 'Quellzeile: ' + mDraft);
end;

procedure TLspRuleGapsTests.CollectCountsComparedMessages;
const
  cMessages = '[{"action": "collect", "messages": [' +
    '{"code": "E2010", "message": "a", "file": "C:\\Src\\Main.pas", "line": 3},' +
    '{"code": "F2063", "message": "b", "file": "C:\\Src\\Main.pas", "line": 3}]}]';
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cMessages);
  try
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'compared'), 'Regeln laufen');
  finally
    mAnswer.Free;
  end;
  FRulesOn := False;
  mAnswer := Run(cMessages);
  try
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'unchecked'));
    Assert.AreEqual(0, TJsonRead.Int(mAnswer, 'compared'), 'ohne Regeln nichts verglichen');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspRuleGapsTests.CollectWithoutRulesReportsUnchecked;
var
  mAnswer: TJSONObject;
begin
  FRulesOn := False;
  mAnswer := Run('[{"action": "collect", "messages": [' +
    '{"code": "E2010", "message": "a", "file": "C:\\Src\\Main.pas", "line": 3}]}]');
  try
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'unchecked'));
    Assert.AreEqual(0, TJsonRead.Int(mAnswer, 'new'));
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('', Codes(cList));
end;

procedure TLspRuleGapsTests.CollectContinuesInParts;
const
  cMessages = '"messages": [{"code": "E2010", "message": "a", "file": "C:\\Src\\Main.pas", "line": 9},' +
    '{"code": "E2010", "message": "b", "file": "C:\\Src\\Other.pas", "line": 9}]';
var
  mAnswer: TJSONObject;
  mDate: string;
begin
  FMaxMilliseconds := 5;
  mAnswer := Run('[{"action": "collect", ' + cMessages + '}]');
  try
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'next'));
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'files'));
    mDate := TJsonRead.Text(mAnswer, 'date');
  finally
    mAnswer.Free;
  end;
  FNow := FNow + 1;
  Perform(Format('[{"action": "collect", "from": 1, "date": "%s", %s}]', [mDate, cMessages]));
  mAnswer := Run(cList);
  try
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'count'));
    Assert.AreEqual(1, TJsonRead.Int(mAnswer, 'builds'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspRuleGapsTests.CollectDropsGapCoveredNow;
const
  cMismatch = '[{"action": "%s", "messages": [' +
    '{"code": "E2010", "message": "a", "file": "C:\\Src\\Main.pas", "line": %d}]}]';
begin
  Perform(Format(cMismatch, ['collect', 9]));
  Assert.AreEqual('E2010:1', Codes(cList), 'ohne Befund');
  FRulesOn := False;
  Perform(Format(cMismatch, ['collect', 2]));
  Assert.AreEqual('E2010:1', Codes(cList), 'ungeprüft');
  FRulesOn := True;
  Perform(Format(cMismatch, ['collect', 2]));
  Assert.AreEqual('', Codes(cList), 'gedeckt');
end;

procedure TLspRuleGapsTests.RemoveDropsSiteOrCode;
begin
  Perform('[{"action": "collect", "messages": [' +
    '{"code": "W9998", "message": "a", "file": "C:\\Src\\Main.pas", "line": 3},' +
    '{"code": "W9998", "message": "a", "file": "C:\\Src\\Main.pas", "line": 7},' +
    '{"code": "H9997", "message": "c", "file": "C:\\Src\\Main.pas", "line": 3}]}]');
  Assert.AreEqual('H9997:1 W9998:1', Codes('[{"action": "remove", "code": "w9998", "file": "C:\\Src\\Main.pas", ' +
    '"line": 7, "message": "a"}]'));
  Assert.AreEqual('H9997:1', Codes('[{"action": "remove", "code": "W9998"}]'));
  Assert.AreEqual('H9997:1', Codes(cList), 'gespeichert');
end;

procedure TLspRuleGapsTests.ClearEmptiesStore;
begin
  Perform(cCollect);
  Assert.AreEqual('', Codes('[{"action": "clear"}]'));
  Assert.AreEqual('', Codes(cList));
end;

procedure TLspRuleGapsTests.AddKeepsEveryMessage;
const
  cAdd = '[{"action": "add", "messages": [' +
    '{"code": "E2010", "message": "gedeckt", "file": "C:\\Src\\Main.pas", "line": 2}, ' +
    '{"code": "H2443", "message": "RTL", "file": "C:\\Delphi\\System.Classes.pas", "line": 9}]}]';
begin
  Perform('[{"action": "collect", "messages": [' +
    '{"code": "E2010", "message": "a", "file": "C:\\Src\\Main.pas", "line": 9}]}]');
  Perform(cAdd);
  Assert.AreEqual('E2010:2 H2443:1', Codes(cAdd));
  Assert.AreEqual('E2010:2 H2443:1', Codes(cList), 'gespeichert');
  Assert.Contains(FFiles[cStore], 'X := Y;', 'Ausschnitt');
end;

procedure TLspRuleGapsTests.BrokenStoreIsSetAside;
begin
  FFiles.Add(cStore, '{"format": 1, "gaps": [');
  Perform(cCollect);
  Assert.AreEqual('{"format": 1, "gaps": [', FFiles[cStore + '.defekt']);
  Assert.AreEqual('E9999:1', Codes(cList));
end;

procedure TLspRuleGapsTests.WriteFailureIsNamed(const AArguments: string);
var
  mAnswer: TJSONObject;
begin
  Perform(cCollect);
  FReadOnly := True;
  mAnswer := Run(AArguments.Replace('@', ','));
  try
    Assert.AreEqual('schreibgeschützt', TJsonRead.Text(mAnswer, 'error'));
    Assert.IsNull(TJsonRead.Value(mAnswer, 'groups'), 'keine Liste');
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('E9999:1', Codes(cList), 'der Speicher bleibt, wie er war');
end;

procedure TLspRuleGapsTests.ReadFailureIsNamed;
var
  mAnswer: TJSONObject;
  mError: string;
begin
  Perform(cCollect);
  FLocked := True;
  mAnswer := Run(cList);
  try
    mError := TJsonRead.Text(mAnswer, 'error');
  finally
    mAnswer.Free;
  end;
  Assert.Contains(mError, cStore);
  Assert.Contains(mError, 'gesperrt');
end;

procedure TLspRuleGapsTests.CollectFailsWithoutStore;
var
  mMessage: string;
begin
  FReadOnly := True;
  mMessage := '';
  try
    Perform(cCollect);
  except
    on E: EInOutError do
    begin
      mMessage := E.Message;
    end;
  end;
  Assert.AreEqual('schreibgeschützt', mMessage);
end;

procedure TLspRuleGapsTests.WrongArgumentsAreInvalidParams;
var
  mArguments: string;
begin
  for mArguments in TArray<string>.Create('[]', '[{}]', '[{"action": "senden"}]', '[{"action": "collect"}]',
    '[{"action": "remove"}]') do
  begin
    try
      Perform(mArguments);
      Assert.Fail('Fehler erwartet: ' + mArguments);
    except
      on E: EJsonRpcError do
      begin
        Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams), E.Code, mArguments);
      end;
    end;
  end;
end;

/// <summary>Speicher mit ACount Lücken zu W1036 in 100 Dateien.</summary>
function LargeStore(ACount: Integer): string;
var
  mGaps: TArray<TRuleGap>;
  mIndex: Integer;
begin
  SetLength(mGaps, ACount);
  for mIndex := 0 to High(mGaps) do
  begin
    mGaps[mIndex].Code := 'W1036';
    mGaps[mIndex].Text := Format('Variable ''mValue%d'' might not have been initialized', [mIndex]);
    mGaps[mIndex].FileName := Format('C:\Src\Unit%d.pas', [mIndex mod 100]);
    mGaps[mIndex].Line := mIndex div 100 + 1;
    mGaps[mIndex].Snippet := 'Inc(mValue);';
    mGaps[mIndex].DelphiVersion := '13';
    mGaps[mIndex].Date := 46000.25;
  end;
  Result := TRuleGapReport.Json(mGaps);
end;

procedure TLspRuleGapsTests.TwentyThousandGapsStayFast;
const
  cGaps = 20000;
  cMessages = 200;
  // Großzügig für langsame Rechner; mit quadratischem Aufbau dauerten die drei Anfragen über 100 s.
  cLimitMs = 15000;
var
  mAdd: TStringBuilder;
  mWatch: TStopwatch;
  mIndex: Integer;
begin
  FFiles.Add(cStore, LargeStore(cGaps));
  mAdd := TStringBuilder.Create('[{"action": "add", "messages": [');
  try
    for mIndex := 1 to cMessages do
    begin
      mAdd.AppendFormat('{"code": "W1036", "message": "a", "file": "C:\\Src\\Main.pas", "line": %d},', [mIndex]);
    end;
    mAdd.Length := mAdd.Length - 1;
    mAdd.Append(']}]');
    mWatch := TStopwatch.StartNew;
    Assert.AreEqual(Format('W1036:%d', [cGaps]), Codes(cList));
    Assert.AreEqual(Format('W1036:%d', [cGaps - 1]), Codes('[{"action": "remove", "code": "W1036", ' +
      '"file": "C:\\Src\\Unit0.pas", "line": 1, "message": "Variable ''mValue0'' might not have been initialized"}]'));
    Assert.AreEqual(Format('W1036:%d', [cGaps + cMessages - 1]), Codes(mAdd.ToString));
    Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mAdd.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspRuleGapsTests);

end.

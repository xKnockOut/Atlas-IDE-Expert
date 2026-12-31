unit Mcp.Internals.LastSelfTest.Tests;

// Tests für get_last_selftest (#3638): Argumente und Vorgaben, Auswahl des Berichts (neuester, eines Satzes), Text mit
// Schritt, Prüfpunkt, erwartet/erhalten und Protokollauszug, Filter und Grenze max, JSON, kein Bericht, Texte in beiden
// Sprachen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpLastSelfTestTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Vorgaben und gültige Werte; „only“ ohne Rücksicht auf Groß- und Kleinschreibung.</summary>
    [Test]
    procedure ArgumentsAndDefaults;
    /// <summary>Ungültiges nennt die Möglichkeiten statt still etwas anderes zu tun.</summary>
    [Test]
    procedure ArgumentsRejectBadValues;
    /// <summary>Ohne Satz der neueste Bericht, mit Satz der neueste dieses Satzes; ein unbekannter Satz nennt die
    /// vorhandenen.</summary>
    [Test]
    procedure PicksNewestOrSet;
    /// <summary>Standardansicht: nur die fehlgeschlagenen und ungültigen Szenarien, je mit Stelle, Schritt,
    /// Prüfpunkt, erwartetem und erhaltenem Wert und Auszug aus dem Protokoll.</summary>
    [Test]
    procedure TextNamesFailures;
    /// <summary>only und max: Auswahl, Reihenfolge der Datei, Rest als Zahl; ohne Treffer ein Satz dazu.</summary>
    [Test]
    procedure FiltersAndLimit;
    [Test]
    procedure JsonReport;
    [Test]
    procedure NoReportsNamesTheFolder;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  System.DateUtils,
  Atlas.Common.Localization.Texts,
  Mcp.Contract.Errors,
  Atlas.Text.SelfTest.ResultFile,
  Mcp.Internals.LastSelfTest;

function NewCase(const AId, AOutcome: string; ADurationMs: Int64): TSelfTestCase;
begin
  Result := Default(TSelfTestCase);
  Result.Id := AId;
  Result.Title := AId;
  Result.Area := 'Hover';
  Result.Outcome := AOutcome;
  Result.DurationMs := ADurationMs;
end;

function NewReport(const ASetId: string; AHour: Word): TSelfTestFile;
begin
  Result := Default(TSelfTestFile);
  Result.SetId := ASetId;
  Result.SetTitle := 'Rauchtests';
  Result.AtlasVersion := '2.5.0';
  Result.StartedAtUtc := EncodeDateTime(2026, 12, 9, AHour, 0, 0, 0);
  Result.FinishedAtUtc := IncMilliSecond(Result.StartedAtUtc, 4200);
  Result.FinishedAtLocal := Result.FinishedAtUtc;
  Result.DurationMs := 4200;
end;

function Sample: TSelfTestFile;
begin
  Result := NewReport('smoke', 9);
  Result.Cases := [NewCase('hover.type', TSelfTestFiles.cOutcomePassed, 40),
    NewCase('completion.create', TSelfTestFiles.cOutcomeFailed, 1520),
    NewCase('problems.unused', TSelfTestFiles.cOutcomeFailed, 300),
    NewCase('broken.file', TSelfTestFiles.cOutcomeInvalid, 0),
    NewCase('manual.look', TSelfTestFiles.cOutcomeManual, 0), NewCase('later', TSelfTestFiles.cOutcomeNotRun, 0)];
  Result.Cases[1].FileName := 'C:\P\Tests\Ide\Scenarios\smoke.json';
  Result.Cases[1].Line := 14;
  Result.Cases[1].StepNumber := 2;
  Result.Cases[1].StepCount := 2;
  Result.Cases[1].StepText := 'waitFor completion.items';
  Result.Cases[1].Failure.Kind := 'mismatch';
  Result.Cases[1].Failure.Probe := 'completion.items';
  Result.Cases[1].Failure.Compare := 'hasItem';
  Result.Cases[1].Failure.Expected := 'Create';
  Result.Cases[1].Failure.Actual := 'Free, Destroy';
  Result.Cases[1].Failure.MaxMs := 1500;
  Result.Cases[1].Failure.ElapsedMs := 1520;
  Result.Cases[2].Failure.Kind := 'logException';
  Result.Cases[2].Failure.Message := 'Im atlas.log steht eine Ausnahme.';
  Result.Cases[2].Log := ['EAccessViolation in Atlas.Foo'];
  Result.Cases[3].Failure.Kind := 'invalid';
  Result.Cases[3].Failure.Message := 'Unbekannter Schlüssel "contain"';
end;

function Arguments(const AJson: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
end;

function RequestOf(const AJson: string): TMcpLastSelfTestRequest;
var
  mArguments: TJSONObject;
begin
  mArguments := Arguments(AJson);
  try
    Result := TMcpLastSelfTestRequest.FromArguments(mArguments);
  finally
    mArguments.Free;
  end;
end;

{ TMcpLastSelfTestTests }

procedure TMcpLastSelfTestTests.Setup;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMcpLastSelfTestTests.TearDown;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMcpLastSelfTestTests.ArgumentsAndDefaults;
var
  mRequest: TMcpLastSelfTestRequest;
begin
  mRequest := TMcpLastSelfTestRequest.FromArguments(nil);
  Assert.AreEqual(Ord(TMcpLastSelfTestFilter.Failed), Ord(mRequest.Only));
  Assert.AreEqual(TMcpLastSelfTestRequest.cDefaultMax, mRequest.Max);
  Assert.IsFalse(mRequest.AsJson);
  Assert.AreEqual('', mRequest.SetId);
  mRequest := RequestOf('{"set":" smoke ","only":"NOTRUN","max":3,"format":"json"}');
  Assert.AreEqual('smoke', mRequest.SetId);
  Assert.AreEqual(Ord(TMcpLastSelfTestFilter.NotRun), Ord(mRequest.Only));
  Assert.AreEqual(3, mRequest.Max);
  Assert.IsTrue(mRequest.AsJson);
end;

procedure TMcpLastSelfTestTests.ArgumentsRejectBadValues;
begin
  Assert.WillRaise(
    procedure
    begin
      RequestOf('{"only":"red"}');
    end, EMcpToolError);
  Assert.WillRaise(
    procedure
    begin
      RequestOf('{"max":0}');
    end, EMcpToolError);
  Assert.WillRaise(
    procedure
    begin
      RequestOf('{"max":501}');
    end, EMcpToolError);
  Assert.WillRaise(
    procedure
    begin
      RequestOf('{"format":"xml"}');
    end, EMcpToolError);
end;

procedure TMcpLastSelfTestTests.PicksNewestOrSet;
var
  mFiles: TArray<TSelfTestFile>;
  mReason: string;
begin
  mFiles := [NewReport('smoke', 8), NewReport('editor', 10), NewReport('smoke', 9)];
  Assert.AreEqual(1, TMcpLastSelfTest.Pick(mFiles, '', mReason), 'neuester überhaupt');
  Assert.AreEqual(2, TMcpLastSelfTest.Pick(mFiles, 'SMOKE', mReason), 'neuester des Satzes');
  Assert.AreEqual(-1, TMcpLastSelfTest.Pick(mFiles, 'nope', mReason));
  Assert.IsTrue(Pos('„nope“', mReason) > 0, mReason);
  Assert.IsTrue(Pos('smoke, editor', mReason) > 0, 'vorhandene Sätze einmal: ' + mReason);
  Assert.AreEqual(-1, TMcpLastSelfTest.Pick(nil, '', mReason));
end;

procedure TMcpLastSelfTestTests.TextNamesFailures;
var
  mText: string;
begin
  mText := TMcpLastSelfTest.Report(Sample, TMcpLastSelfTestRequest.FromArguments(nil));
  Assert.IsTrue(Pos('Rauchtests · Atlas 2.5.0 · 09.12.2026', mText) > 0, mText);
  Assert.IsTrue(Pos('6 Szenarien: 1 bestanden, 2 fehlgeschlagen, 1 ungültig, 1 von Hand, 1 nicht gelaufen', mText) > 0,
    mText);
  Assert.IsTrue(Pos('✖ completion.create (Hover)', mText) > 0, mText);
  Assert.IsTrue(Pos('Datei smoke.json:14', mText) > 0, mText);
  Assert.IsTrue(Pos('Schritt 2 von 2: waitFor completion.items', mText) > 0, mText);
  Assert.IsTrue(Pos('Prüfpunkt completion.items (hasItem)', mText) > 0, mText);
  Assert.IsTrue(Pos('Erwartet Create, erhalten Free, Destroy', mText) > 0, mText);
  Assert.IsTrue(Pos('zu langsam: 1520 ms, erlaubt 1500 ms', mText) > 0, mText);
  Assert.IsTrue(Pos('Protokoll: EAccessViolation in Atlas.Foo', mText) > 0, mText);
  Assert.IsTrue(Pos('✖ broken.file', mText) > 0, 'ungültig zählt zu den Fehlern');
  Assert.IsTrue(Pos('Unbekannter Schlüssel "contain"', mText) > 0, mText);
  Assert.IsFalse(Pos('hover.type', mText) > 0, 'bestandene fehlen in der Vorgabe');
end;

procedure TMcpLastSelfTestTests.FiltersAndLimit;
var
  mText: string;
begin
  mText := TMcpLastSelfTest.Report(Sample, RequestOf('{"only":"all","max":2}'));
  Assert.IsTrue(Pos('✔ hover.type', mText) > 0, mText);
  Assert.IsTrue(Pos('✖ completion.create', mText) > 0, mText);
  Assert.IsFalse(Pos('problems.unused', mText) > 0, 'nach max abgeschnitten');
  Assert.IsTrue(Pos('… 4 weitere (max)', mText) > 0, mText);
  mText := TMcpLastSelfTest.Report(Sample, RequestOf('{"only":"manual"}'));
  Assert.IsTrue(Pos('manual.look', mText) > 0, mText);
  Assert.IsFalse(Pos('completion.create', mText) > 0, mText);
  mText := TMcpLastSelfTest.Report(NewReport('smoke', 9), TMcpLastSelfTestRequest.FromArguments(nil));
  Assert.IsTrue(Pos('Keine Szenarien für only=failed.', mText) > 0, mText);
end;

procedure TMcpLastSelfTestTests.JsonReport;
var
  mValue: TJSONValue;
  mRoot, mFirst: TJSONObject;
  mScenarios: TJSONArray;
begin
  mValue := TJSONObject.ParseJSONValue(TMcpLastSelfTest.Report(Sample, RequestOf('{"format":"json","max":1}')));
  try
    Assert.IsTrue(mValue is TJSONObject);
    mRoot := TJSONObject(mValue);
    Assert.AreEqual('smoke', mRoot.GetValue<string>('set'));
    Assert.AreEqual(6, mRoot.GetValue<Integer>('total'));
    Assert.AreEqual(2, mRoot.GetValue<Integer>('failed'));
    Assert.AreEqual(1, mRoot.GetValue<Integer>('invalid'));
    Assert.AreEqual('failed', mRoot.GetValue<string>('only'));
    Assert.AreEqual(2, mRoot.GetValue<Integer>('omitted'), 'drei Fehler, einer gezeigt');
    mScenarios := mRoot.GetValue<TJSONArray>('scenarios');
    Assert.AreEqual(1, Integer(mScenarios.Count));
    mFirst := mScenarios.Items[0] as TJSONObject;
    Assert.AreEqual('completion.create', mFirst.GetValue<string>('id'));
    Assert.AreEqual(14, mFirst.GetValue<Integer>('line'));
    Assert.AreEqual('hasItem', mFirst.GetValue<TJSONObject>('failure').GetValue<string>('compare'));
    Assert.AreEqual('Create', mFirst.GetValue<TJSONObject>('failure').GetValue<string>('expected'));
  finally
    mValue.Free;
  end;
end;

procedure TMcpLastSelfTestTests.NoReportsNamesTheFolder;
begin
  Assert.IsTrue(Pos('C:\Daten\selftest', TMcpLastSelfTest.NoReports('C:\Daten\selftest')) > 0);
  Assert.IsTrue(Pos('Invoke-IdeSelfTest', TMcpLastSelfTest.NoReports('x')) > 0);
end;

procedure TMcpLastSelfTestTests.EnglishTexts;
var
  mText: string;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  mText := TMcpLastSelfTest.Report(Sample, TMcpLastSelfTestRequest.FromArguments(nil));
  Assert.IsTrue(Pos('6 scenarios: 1 passed, 2 failed, 1 invalid, 1 manual, 1 not run', mText) > 0, mText);
  Assert.IsTrue(Pos('Step 2 of 2: waitFor completion.items', mText) > 0, mText);
  Assert.IsTrue(Pos('Expected Create, actual Free, Destroy', mText) > 0, mText);
  Assert.IsTrue(Pos('too slow: 1520 ms, allowed 1500 ms', mText) > 0, mText);
  Assert.AreEqual(0, Pos('No stored self-test', TMcpLastSelfTest.NoReports('x')));
  Assert.IsTrue(Pos('No self-test of the IDE stored yet', TMcpLastSelfTest.NoReports('x')) > 0);
end;

end.

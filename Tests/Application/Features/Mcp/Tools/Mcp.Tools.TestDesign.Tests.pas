unit Mcp.Tools.TestDesign.Tests;

// get_mutants und suggest_test_cases über den eingerichteten MCP-Server (ConfigureServer) an einem kleinen Projekt
// (Atlas.Tests.McpProject): Mutanten je Routine, Zeilenbereich und Operator in allen Formaten, Grenzfälle einer
// Routine nach Name und Zeile sowie die Fehler der Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpProject;

type
  [TestFixture]
  TMcpTestDesignToolTests = class
  private
    FProject: TTestMcpProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>get_mutants: Mutanten in Lager als Markdown, JSON und Diff, eingeschränkt auf Routine,
    /// Zeilen und Operatoren (Liste oder Text).</summary>
    [Test]
    procedure MutantsInAllFormats;
    /// <summary>get_mutants mit firstLine und lastLine nennt die Mutanten dieser Zeilen, alle und keine anderen.
    /// </summary>
    [Test]
    procedure MutantsOfGivenLinesOnly;
    /// <summary>Leerer Text in operators heißt wie ohne Angabe: alle Operatoren.</summary>
    [Test]
    procedure EmptyOperatorTextMeansAll;
    /// <summary>get_mutants: falsches Format, unbekannter Operator und fehlende Datei sind Fehler.</summary>
    [Test]
    procedure MutantsRejectBadArguments;
    /// <summary>suggest_test_cases nach Routine und nach Zeile, als JSON mit Grenze.</summary>
    [Test]
    procedure TestCasesByRoutineAndLine;
    /// <summary>suggest_test_cases: falsches Format, fehlende Datei und Datei ohne Routine sind Fehler.</summary>
    [Test]
    procedure TestCasesRejectBadArguments;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Aufzähler von TJSONArray (H2443)
  System.JSON;

{ TMcpTestDesignToolTests }

procedure TMcpTestDesignToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.WriteFile('Leer.pas', 'unit Leer;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  FProject.Start;
end;

procedure TMcpTestDesignToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpTestDesignToolTests.MutantsInAllFormats;
var
  mText: string;
begin
  mText := FProject.Text('get_mutants', '{"file":"Lager.pas"}');
  Assert.Contains(mText, 'Lager.pas');
  Assert.Contains(mText, 'TKiste.Fuellen');
  mText := FProject.Text('get_mutants', '{"file":"Lager.pas","routine":"TKiste.Fuellen","format":"json"}');
  Assert.Contains(mText, 'TKiste.Fuellen');
  Assert.DoesNotContain(mText, 'TRegal.Erweitern', 'nur die Routine');
  mText := FProject.Text('get_mutants', '{"file":"Lager.pas","format":"diff","firstLine":22,"lastLine":22}');
  Assert.Contains(mText, '-  FInhalt := FInhalt + AMenge;');
  Assert.Contains(mText, '+  FInhalt := FInhalt - AMenge;');
  mText := FProject.Text('get_mutants', '{"file":"Lager.pas","operators":["arithmetic"]}');
  Assert.Contains(mText, 'arithmetic');
  Assert.DoesNotContain(mText, 'statement');
  mText := FProject.Text('get_mutants', '{"file":"Lager.pas","operators":"statement"}');
  Assert.Contains(mText, 'statement');
  Assert.DoesNotContain(mText, 'arithmetic');
  mText := FProject.Text('get_mutants', '{"file":"Lager.pas","operators":"arithmetic,statement"}');
  Assert.Contains(mText, 'arithmetic');
  Assert.Contains(mText, 'statement');
end;

procedure TMcpTestDesignToolTests.MutantsOfGivenLinesOnly;
var
  mAnswer: TJSONObject;
  mMutant: TJSONValue;
  mLines: string;
begin
  // Zeile 22 ist FInhalt := FInhalt + AMenge (Anweisung entfernt, + durch - ersetzt), Zeile 23 ein Inc.
  mLines := '';
  mAnswer := TJSONObject.ParseJSONValue(FProject.Text('get_mutants',
    '{"file":"Lager.pas","format":"json","firstLine":22,"lastLine":23}')) as TJSONObject;
  try
    for mMutant in mAnswer.GetValue<TJSONArray>('mutants') do
    begin
      mLines := mLines + mMutant.GetValue<string>('line') + ' ';
    end;
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('22 22 23 ', mLines);
end;

procedure TMcpTestDesignToolTests.EmptyOperatorTextMeansAll;
begin
  // Unter Free Pascal teilte '' in einen leeren Eintrag, und get_mutants fand ohne operators nichts.
  Assert.Contains(FProject.Text('get_mutants', '{"file":"Lager.pas","operators":""}'), 'arithmetic');
  Assert.Contains(FProject.Text('get_mutants', '{"file":"Lager.pas","operators":" , "}'), 'arithmetic');
end;

procedure TMcpTestDesignToolTests.MutantsRejectBadArguments;
begin
  Assert.Contains(FProject.Error('get_mutants', '{"file":"Lager.pas","format":"xml"}'), 'diff');
  Assert.Contains(FProject.Error('get_mutants', '{"file":"Lager.pas","operators":["zauber"]}'), 'zauber');
  Assert.Contains(FProject.Error('get_mutants', '{"file":"Fehlt.pas"}'), 'Fehlt.pas');
end;

procedure TMcpTestDesignToolTests.TestCasesByRoutineAndLine;
begin
  Assert.Contains(FProject.Text('suggest_test_cases', '{"file":"Lager.pas","routine":"TKiste.Fuellen"}'), 'AMenge');
  Assert.Contains(FProject.Text('suggest_test_cases', '{"file":"Lager.pas","line":22,"format":"json",' +
    '"maxCases":3}'), 'Fuellen');
end;

procedure TMcpTestDesignToolTests.TestCasesRejectBadArguments;
begin
  Assert.Contains(FProject.Error('suggest_test_cases', '{"file":"Lager.pas","format":"xml"}'), 'json');
  Assert.Contains(FProject.Error('suggest_test_cases', '{"file":"Fehlt.pas"}'), 'Fehlt.pas');
  Assert.Contains(FProject.Error('suggest_test_cases', '{"file":"Leer.pas"}'), 'Leer.pas');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTestDesignToolTests);

end.

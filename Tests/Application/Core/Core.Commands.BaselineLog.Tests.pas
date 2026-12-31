unit Core.Commands.BaselineLog.Tests;

// Protokollzeilen der Befehle zu Baseline und Regeln: Zahlen aus der Antwort, fehlende als -1, keine Pfade.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreBaselineLogTests = class
  public
    [Test]
    procedure BaselineCounts;
    /// <summary>Von der Zusammenfassung nur die erste Zeile.</summary>
    [Test]
    procedure BulkFixFirstLine;
    [Test]
    procedure DeprecatedUsagesCountGroups;
    [Test]
    procedure RuleLines;
    [Test]
    procedure MissingNumbers;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Core.Commands.BaselineLog;

type
  TLineFunc = reference to function(AAnswer: TJSONObject; AElapsedMs: Int64): string;

/// <summary>Zeile von ALine zur Antwort AJson nach 7 ms.</summary>
function LineOf(const ALine: TLineFunc; const AJson: string): string;
var
  mAnswer: TJSONObject;
begin
  mAnswer := TJSONObject.ParseJSONValue(AJson) as TJSONObject;
  try
    Result := ALine(mAnswer, 7);
  finally
    mAnswer.Free;
  end;
end;

{ TCoreBaselineLogTests }

procedure TCoreBaselineLogTests.BaselineCounts;
begin
  Assert.AreEqual('Baseline aktualisiert: 5 Treffer, 4 Dateien geprüft (3 neu, 2 entfernt, 1 ohne Datei), 7 ms',
    LineOf(BaselineLine, '{"total": 5, "files": 4, "added": 3, "removed": 2, "orphaned": {"count": 1}}'));
end;

procedure TCoreBaselineLogTests.BulkFixFirstLine;
var
  mAnswer: TJSONObject;
begin
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('summary', '3 Dateien' + sLineBreak + 'C:\Geheim\A.pas');
    Assert.AreEqual('Sammelkorrektur berechnet (3 Dateien), 7 ms', BulkFixLine(mAnswer, 7));
  finally
    mAnswer.Free;
  end;
end;

procedure TCoreBaselineLogTests.DeprecatedUsagesCountGroups;
begin
  Assert.AreEqual('Veraltete Aufrufe berechnet: 4 Dateien, 2 Gruppen, 7 ms',
    LineOf(DeprecatedUsagesLine, '{"files": 4, "groups": [{}, {}]}'));
end;

procedure TCoreBaselineLogTests.RuleLines;
begin
  Assert.AreEqual('Probelauf einer Regel: 2 von 9 Dateien, 3 Treffer, 7 ms',
    LineOf(RulePreviewLine, '{"next": 2, "total": 9, "after": {"findings": 3}}'));
  Assert.AreEqual('Baseline für eine Regel: 9 Einträge (2 neu, 1 entfernt), 7 ms',
    LineOf(RuleBaselineLine, '{"total": 9, "added": 2, "removed": 1}'));
  Assert.AreEqual('Compilermeldungen in die Baseline: 9 Einträge (2 neu, 1 entfernt), 7 ms',
    LineOf(CompilerBaselineLine, '{"total": 9, "added": 2, "removed": 1}'));
  Assert.AreEqual('Auftrag aus 6 Befunden erzeugt, 7 ms', LineOf(FindingsPromptLine, '{"count": 6}'));
end;

procedure TCoreBaselineLogTests.MissingNumbers;
begin
  Assert.AreEqual('Auftrag aus -1 Befunden erzeugt, 7 ms', LineOf(FindingsPromptLine, '{}'));
  Assert.IsTrue(Pos('-1', LineOf(MinimalCaseLine, '{}')) > 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreBaselineLogTests);

end.

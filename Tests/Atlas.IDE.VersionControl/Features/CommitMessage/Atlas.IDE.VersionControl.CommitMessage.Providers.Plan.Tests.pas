/// <summary>Entscheidungen zum Vorschlag der Commit-Nachricht (#2587): erste Zeile, Serverantwort, Füllen des
/// Commit-Dialogs und Antwort des KI-Anbieters.</summary>
unit Atlas.IDE.VersionControl.CommitMessage.Providers.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.CommitMessage.Contract;

type
  /// <summary>TAtlasCommitMessagePlan über IAtlasCommitMessagePlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitMessagePlanTests = class
  private
    FPlan: IAtlasCommitMessagePlan;
  public
    /// <summary>Neue Rechnung je Test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Rechnung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Mit Präfix steht der Titel dahinter, ohne die Kennung noch einmal.</summary>
    [Test]
    procedure FirstLineStartsWithPrefix;
    /// <summary>Ohne Präfix (issues.commitPattern leer) steht die Kennung hinter dem Titel.</summary>
    [Test]
    procedure FirstLineNamesKeyWithoutPrefix;
    /// <summary>Ohne Titel bleiben Präfix bzw. Kennung, ohne Issue nichts.</summary>
    [Test]
    procedure FirstLineWithoutTitleOrIssue;
    /// <summary>Ein Zeilenumbruch im Titel macht keine zweite Zeile.</summary>
    [Test]
    procedure FirstLineStaysOneLine;
    /// <summary>Die Argumente sind ein Array mit einem Objekt; Sonderzeichen überstehen den Weg.</summary>
    [Test]
    procedure ArgumentsAreOneObject;
    /// <summary>Vorschlag mit Änderungen, Zeilentrenner CRLF.</summary>
    [Test]
    procedure ReadsSuggestion;
    /// <summary>Nur die erste Zeile: Empty mit Text.</summary>
    [Test]
    procedure ReadsSuggestionWithoutSymbols;
    /// <summary>Ohne Arbeitskopie NoVcs mit dem Grund, unlesbare Antwort Failed.</summary>
    [Test]
    procedure ReadsFailures;
    /// <summary>Gefüllt wird nur ein leeres Feld oder eines, das nur das Präfix enthält.</summary>
    [Test]
    procedure FillsOnlyEmptyFieldOrPrefix;
    /// <summary>Die Anfrage enthält die Nachricht und die Datei, die Anweisung nennt die erste Zeile.</summary>
    [Test]
    procedure RefineRequestCarriesMessage;
    /// <summary>Codezaun und Leerzeilen am Rand fallen weg, Listen bleiben.</summary>
    [Test]
    procedure RefinedDropsFence;
    /// <summary>Eine leere Antwort bleibt leer.</summary>
    [Test]
    procedure RefinedKeepsEmptyAnswerEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.VersionControl.CommitMessage.Providers.Plan;

/// <summary>Issue mit AKey, ATitle und APrefix.</summary>
function Issue(const AKey, ATitle, APrefix: string): TAtlasCommitIssue;
begin
  Result.Key := AKey;
  Result.Title := ATitle;
  Result.Prefix := APrefix;
end;

{ TAtlasCommitMessagePlanTests }

procedure TAtlasCommitMessagePlanTests.Setup;
begin
  FPlan := TAtlasCommitMessagePlan.Create;
end;

procedure TAtlasCommitMessagePlanTests.TearDown;
begin
  FPlan := nil;
end;

procedure TAtlasCommitMessagePlanTests.FirstLineStartsWithPrefix;
begin
  Assert.AreEqual('#412: Belege erneut drucken', FPlan.FirstLine(Issue('#412', 'Belege erneut drucken', '#412: ')));
end;

procedure TAtlasCommitMessagePlanTests.FirstLineNamesKeyWithoutPrefix;
begin
  Assert.AreEqual('Belege erneut drucken (ATL-7)', FPlan.FirstLine(Issue('ATL-7', ' Belege erneut drucken ', '')));
end;

procedure TAtlasCommitMessagePlanTests.FirstLineWithoutTitleOrIssue;
begin
  Assert.AreEqual('#412: ', FPlan.FirstLine(Issue('#412', '', '#412: ')), 'nur Präfix');
  Assert.AreEqual('ATL-7', FPlan.FirstLine(Issue('ATL-7', '', '')), 'nur Kennung');
  Assert.AreEqual('', FPlan.FirstLine(Issue('', '', '')), 'ohne Issue');
end;

procedure TAtlasCommitMessagePlanTests.FirstLineStaysOneLine;
begin
  Assert.AreEqual('Belege drucken (#4)', FPlan.FirstLine(Issue('#4', 'Belege'#13#10'drucken', '')));
end;

procedure TAtlasCommitMessagePlanTests.ArgumentsAreOneObject;
var
  mArguments: TJSONArray;
  mObject: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue(FPlan.Arguments('file:///C%3A/Kasse/', '„Beleg“ "neu"')) as TJSONArray;
  try
    Assert.AreEqual(1, Integer(mArguments.Count));
    mObject := TJsonRead.AsObject(mArguments.Items[0]);
    Assert.AreEqual('file:///C%3A/Kasse/', TJsonRead.Text(mObject, 'uri'));
    Assert.AreEqual('„Beleg“ "neu"', TJsonRead.Text(mObject, 'title'));
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasCommitMessagePlanTests.ReadsSuggestion;
var
  mSuggestion: TAtlasCommitSuggestion;
begin
  mSuggestion := FPlan.Read('{"vcs": true, "text": "Titel\n\n- Kasse: neu TBeleg", "files": ["C:/Kasse/Kasse.pas"]}');
  Assert.IsTrue(mSuggestion.Status = TAtlasCommitSuggestionStatus.Ready, 'Ready');
  Assert.AreEqual('Titel'#13#10#13#10'- Kasse: neu TBeleg', mSuggestion.Text);
  Assert.AreEqual('C:/Kasse/Kasse.pas', string.Join('|', mSuggestion.Files), 'Dateien');
end;

procedure TAtlasCommitMessagePlanTests.ReadsSuggestionWithoutSymbols;
var
  mSuggestion: TAtlasCommitSuggestion;
begin
  mSuggestion := FPlan.Read('{"vcs": true, "text": "Titel", "empty": true}');
  Assert.IsTrue(mSuggestion.Status = TAtlasCommitSuggestionStatus.Empty, 'Empty');
  Assert.AreEqual('Titel', mSuggestion.Text);
end;

procedure TAtlasCommitMessagePlanTests.ReadsFailures;
var
  mSuggestion: TAtlasCommitSuggestion;
begin
  mSuggestion := FPlan.Read('{"vcs": false, "message": "keine Arbeitskopie"}');
  Assert.IsTrue(mSuggestion.Status = TAtlasCommitSuggestionStatus.NoVcs, 'NoVcs');
  Assert.AreEqual('keine Arbeitskopie', mSuggestion.Reason);
  Assert.IsTrue(FPlan.Read('').Status = TAtlasCommitSuggestionStatus.Failed, 'leer');
  Assert.IsTrue(FPlan.Read('null').Status = TAtlasCommitSuggestionStatus.Failed, 'null');
end;

procedure TAtlasCommitMessagePlanTests.FillsOnlyEmptyFieldOrPrefix;
var
  mIssue: TAtlasCommitIssue;
begin
  mIssue := Issue('#412', 'Belege', '#412: ');
  Assert.IsTrue(FPlan.MayFill('', mIssue), 'leer');
  Assert.IsTrue(FPlan.MayFill(' '#13#10, mIssue), 'nur Leerraum');
  Assert.IsTrue(FPlan.MayFill('#412:', mIssue), 'nur Präfix');
  Assert.IsFalse(FPlan.MayFill('#412: Belege', mIssue), 'eigener Text');
  Assert.IsFalse(FPlan.MayFill('#41', mIssue), 'halber Präfix');
  Assert.IsFalse(FPlan.MayFill('#412', Issue('#412', 'Belege', '')), 'Kennung ohne Präfix');
end;

procedure TAtlasCommitMessagePlanTests.RefineRequestCarriesMessage;
var
  mRequest: TAtlasAiTextRequest;
begin
  mRequest := FPlan.RefineRequest('Titel'#13#10#13#10'- Kasse: neu TBeleg', 'C:\Kasse\Kasse.dproj',
    TArray<string>.Create('C:\Kasse\Kasse.pas'));
  Assert.IsTrue(mRequest.Task.Contains('- Kasse: neu TBeleg'), 'Nachricht');
  Assert.IsTrue(mRequest.Instructions.Contains('first line'), 'erste Zeile');
  Assert.IsTrue(mRequest.MaxTokens > 0, 'Grenze');
  Assert.AreEqual('C:\Kasse\Kasse.dproj', mRequest.FileName);
  Assert.AreEqual('C:\Kasse\Kasse.pas', string.Join('|', mRequest.Files), 'geänderte Dateien');
end;

procedure TAtlasCommitMessagePlanTests.RefinedDropsFence;
begin
  Assert.AreEqual('Titel'#13#10#13#10'- Kasse: `TBeleg`',
    FPlan.Refined(#10'```text'#10'Titel'#10#10'- Kasse: `TBeleg`'#10'```'#10), 'Codezaun');
  Assert.AreEqual('Titel'#13#10'- eins', FPlan.Refined('Titel'#13#10'- eins'#13#10#13#10), 'ohne Codezaun');
end;

procedure TAtlasCommitMessagePlanTests.RefinedKeepsEmptyAnswerEmpty;
begin
  Assert.AreEqual('', FPlan.Refined(' '#10' '), 'nur Leerraum');
  Assert.AreEqual('', FPlan.Refined('```'#10'```'), 'leerer Codezaun');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommitMessagePlanTests);

end.

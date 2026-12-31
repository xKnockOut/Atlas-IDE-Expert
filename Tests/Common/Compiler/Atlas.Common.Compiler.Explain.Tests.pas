unit Atlas.Common.Compiler.Explain.Tests;

// Tests für die gemeinsame Funktion hinter explain_compiler_message und dem Dialog „Erklären“ (#2621, #2618):
// Rangfolge der Fallen (Projekt vor eingebaut, mit Merkmal vor ohne), Texte je Sprache, Regeln, Folgefehler,
// verschobene Zeile, sichere Korrektur und die gemeinsame JSON-Form.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCompilerExplainTests = class
  public
    [Test]
    procedure ProjectTrapWithMarkComesFirst;
    [Test]
    procedure ProjectTrapWithoutMarkIsAnOtherCause;
    [Test]
    procedure TextsFollowTheLanguageOfTheRequest;
    [Test]
    procedure RulesOfMarkedTrapsComeBeforeCatalogRules;
    [Test]
    procedure PortsAreOptional;
    [Test]
    procedure SourceLineIsReportedAndShiftedLinesAreFound;
    /// <summary>W1035 steht am Ende der Funktion: RoutineLine nennt ihren Kopf, auch mit Klassennamen in der Meldung;
    /// andere Nummern haben keine.</summary>
    [Test]
    procedure MissingResultNamesLineOfRoutine;
    /// <summary>Eine Datei mit mehreren Meldungen wird je Aufruf einmal gelesen.</summary>
    [Test]
    procedure FileIsReadOncePerCall;
    [Test]
    procedure BuiltinTrapGivesASafeFix;
    /// <summary>WithoutFixes: keine Korrektur, alles andere wie sonst.</summary>
    [Test]
    procedure WithoutFixesLeavesTheRest;
    [Test]
    procedure FixesPortWinsOverTheTrapFix;
    [Test]
    procedure FollowUpErrorIsMarked;
    [Test]
    procedure JsonCarriesTheSameFieldsWithAndWithoutEdit;
    [Test]
    procedure JsonNamesProjectTrapsAndNotes;
    [Test]
    procedure ExplainsKnowsCatalogAndTraps;
    [Test]
    procedure SeveralFixesAreNotSafe;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.TrapCatalog,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.ExplainJson;

const
  cFile = 'Source/Ref.Daten.pas';
  // Getrennt geschrieben, weil der Linux-Bau System.TMonitor im Quelltext zu TMonitor macht (Convert-ForFpc.py).
  cQualified = 'System' + '.TMonitor.';
  cUnit = 'unit Ref.Daten;'#10#10'implementation'#10#10'procedure Warte;'#10'begin'#10'  TMonitor.Enter(FLock);'#10 +
    '  Legacy.Load(A);'#10'end;'#10#10'end.'#10;
  cTrapJson =
    '{"traps": [{"id": "legacy-load", "codes": ["E2003"], "names": ["Enter"], "line": ["TMonitor."],' +
    ' "rule": "uses-order-hides-type", "title": {"de": "Altlast", "en": "Legacy"},' +
    ' "reason": {"de": "Grund de", "en": "Reason en"}, "fix": {"de": "Korrektur de", "en": "Fix en"}},' +
    ' {"id": "other-cause", "codes": ["E2003"], "title": "Andere", "reason": "Nur eine Ursache"}]}';

function Reader: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AFileName = cFile;
      AText := '';
      if Result then
      begin
        AText := cUnit;
      end;
    end;
end;

function Request(const ACode, AText: string; ALine: Integer; ALanguage: TTextLanguage): TCompilerExplainRequest;
var
  mMessage: TCompilerExplainMessage;
begin
  mMessage := Default(TCompilerExplainMessage);
  mMessage.Code := ACode;
  mMessage.Text := AText;
  mMessage.FileName := cFile;
  mMessage.Line := ALine;
  Result := TCompilerExplainRequest.Create([mMessage], ALanguage);
  Result.ReadText := Reader();
end;

function ProjectTraps: TProjectTrapCatalog;
begin
  Result := TProjectTrapCatalogs.Parse(cTrapJson, 'traps.json');
end;

procedure TCompilerExplainTests.ProjectTrapWithMarkComesFirst;
var
  mRequest: TCompilerExplainRequest;
  mExplanation: TCompilerExplanation;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.ProjectTraps := ProjectTraps.Traps;
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  Assert.AreEqual('legacy-load', mExplanation.Traps[0].Id);
  Assert.IsTrue(mExplanation.Traps[0].Marked);
  Assert.IsTrue(mExplanation.Traps[0].FromProject);
  Assert.AreEqual('hidden-monitor', mExplanation.Traps[1].Id);
  Assert.IsTrue(mExplanation.Traps[1].Marked);
  Assert.IsFalse(mExplanation.Traps[1].FromProject);
  Assert.IsTrue(mExplanation.HasMarked);
end;

procedure TCompilerExplainTests.ProjectTrapWithoutMarkIsAnOtherCause;
var
  mRequest: TCompilerExplainRequest;
  mExplanation: TCompilerExplanation;
  mTrap: TCompilerExplainedTrap;
  mIds: string;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.ProjectTraps := ProjectTraps.Traps;
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  mIds := '';
  for mTrap in mExplanation.Traps do
  begin
    if not mTrap.Marked then
    begin
      mIds := mIds + mTrap.Id + ';';
    end;
  end;
  // Nach den Fallen mit Merkmal zuerst die weiteren Ursachen des Projekts, dann die eingebauten.
  Assert.IsTrue(mIds.StartsWith('other-cause;'), mIds);
  Assert.AreNotEqual('other-cause', mExplanation.Traps[0].Id);
end;

procedure TCompilerExplainTests.TextsFollowTheLanguageOfTheRequest;
var
  mRequest: TCompilerExplainRequest;
  mExplanation: TCompilerExplanation;
begin
  mRequest := Request('E2003', 'Undeklarierter Bezeichner: ''Enter''', 7, TTextLanguage.German);
  mRequest.ProjectTraps := ProjectTraps.Traps;
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  Assert.AreEqual('Altlast', mExplanation.Traps[0].Title);
  Assert.AreEqual('Grund de', mExplanation.Traps[0].Reason);
  Assert.AreEqual('Korrektur de', mExplanation.Traps[0].Fix);
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.ProjectTraps := ProjectTraps.Traps;
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  Assert.AreEqual('Legacy', mExplanation.Traps[0].Title);
  Assert.AreEqual('Reason en', mExplanation.Traps[0].Reason);
end;

procedure TCompilerExplainTests.RulesOfMarkedTrapsComeBeforeCatalogRules;
var
  mRequest: TCompilerExplainRequest;
  mExplanation: TCompilerExplanation;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.ProjectTraps := ProjectTraps.Traps;
  mRequest.Rules :=
    function(const ACode: string): TArray<string>
    begin
      Result := TArray<string>.Create('unresolved-identifier', 'uses-order-hides-type');
    end;
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  Assert.AreEqual(2, Integer(Length(mExplanation.Rules)));
  Assert.AreEqual('uses-order-hides-type', mExplanation.Rules[0]);
  Assert.AreEqual('unresolved-identifier', mExplanation.Rules[1]);
end;

procedure TCompilerExplainTests.PortsAreOptional;
var
  mRequest: TCompilerExplainRequest;
  mExplanation: TCompilerExplanation;
begin
  mRequest := TCompilerExplainRequest.Create([Default(TCompilerExplainMessage)], TTextLanguage.English);
  mRequest.Messages[0].Code := 'E2003';
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  Assert.IsTrue(mExplanation.Known);
  Assert.AreEqual('', mExplanation.SourceLine);
  Assert.AreEqual('', mExplanation.FixDiff);
  Assert.AreEqual(0, Integer(Length(mExplanation.Rules)));
  Assert.IsFalse(mExplanation.HasMarked);
end;

procedure TCompilerExplainTests.SourceLineIsReportedAndShiftedLinesAreFound;
var
  mExplanation: TCompilerExplanation;
begin
  mExplanation := TCompilerExplainer.Explain(
    Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English))[0];
  Assert.AreEqual('TMonitor.Enter(FLock);', mExplanation.SourceLine);
  Assert.AreEqual(0, mExplanation.LineNow);
  // Die Datei hat sich geändert: Der Name steht zwei Zeilen weiter oben (Zeile 7 statt 9).
  mExplanation := TCompilerExplainer.Explain(
    Request('E2003', 'Undeclared identifier: ''Enter''', 9, TTextLanguage.English))[0];
  Assert.AreEqual(7, mExplanation.LineNow);
  Assert.AreEqual('TMonitor.Enter(FLock);', mExplanation.SourceLine);
end;

procedure TCompilerExplainTests.MissingResultNamesLineOfRoutine;
const
  cFunctions = 'unit U;'#10#10'implementation'#10#10'function TFoo.Liefere(A: Integer): Integer;'#10 +
    '  function Teil: Integer;'#10'  begin'#10'    Result := 1;'#10'  end;'#10'begin'#10'  if A > 0 then'#10 +
    '    Result := Teil;'#10'end;'#10#10'procedure Liefere2;'#10'begin'#10'end;'#10#10'end.'#10;
var
  mRequest: TCompilerExplainRequest;
begin
  mRequest := Request('W1035', 'Rückgabewert der Funktion ''TFoo.Liefere'' könnte undefiniert sein', 13,
    TTextLanguage.German);
  mRequest.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cFunctions;
      Result := True;
    end;
  Assert.AreEqual(5, TCompilerExplainer.Explain(mRequest)[0].RoutineLine);
  mRequest.Messages[0].Text := 'Return value of function ''Liefere'' might be undefined';
  Assert.AreEqual(5, TCompilerExplainer.Explain(mRequest)[0].RoutineLine, 'ohne Klasse');
  mRequest.Messages[0].Text := 'Return value of function ''Andere'' might be undefined';
  Assert.AreEqual(0, TCompilerExplainer.Explain(mRequest)[0].RoutineLine, 'nicht gefunden');
  mRequest.Messages[0].Code := 'W1036';
  mRequest.Messages[0].Text := 'Variable ''Liefere'' might not have been initialized';
  Assert.AreEqual(0, TCompilerExplainer.Explain(mRequest)[0].RoutineLine, 'andere Nummer');
end;

procedure TCompilerExplainTests.FileIsReadOncePerCall;
var
  mRequest: TCompilerExplainRequest;
  mReads: Integer;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.Messages := mRequest.Messages + mRequest.Messages + mRequest.Messages;
  mReads := 0;
  mRequest.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mReads);
      AText := cUnit;
      Result := True;
    end;
  Assert.AreEqual('TMonitor.Enter(FLock);', TCompilerExplainer.Explain(mRequest)[2].SourceLine);
  Assert.AreEqual(1, mReads);
end;

procedure TCompilerExplainTests.BuiltinTrapGivesASafeFix;
var
  mExplanation: TCompilerExplanation;
begin
  mExplanation := TCompilerExplainer.Explain(
    Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English))[0];
  Assert.AreEqual('hidden-monitor', mExplanation.Traps[0].Id);
  Assert.AreEqual(1, Integer(Length(mExplanation.FixEdits)));
  Assert.IsTrue(mExplanation.FixDiff.Contains('+  ' + cQualified), mExplanation.FixDiff);
  Assert.IsTrue(mExplanation.FixDiff.Contains('a/Source/Ref.Daten.pas'), mExplanation.FixDiff);
end;

procedure TCompilerExplainTests.WithoutFixesLeavesTheRest;
var
  mRequest: TCompilerExplainRequest;
  mExplanation: TCompilerExplanation;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.WithoutFixes := True;
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  Assert.AreEqual(0, Integer(Length(mExplanation.FixEdits)));
  Assert.AreEqual('', mExplanation.FixDiff);
  Assert.AreEqual('hidden-monitor', mExplanation.Traps[0].Id);
  Assert.AreEqual('TMonitor.Enter(FLock);', mExplanation.SourceLine);
end;

procedure TCompilerExplainTests.FixesPortWinsOverTheTrapFix;
var
  mRequest: TCompilerExplainRequest;
  mExplanation: TCompilerExplanation;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.Fixes :=
    function(const AText: string; const AQuery: TCompilerFixQuery): TArray<TCompilerSafeFix>
    begin
      Result := nil;
      SetLength(Result, 1);
      Result[0].Title := 'Eigene Korrektur';
      Result[0].Preferred := True;
      Result[0].Edits := [TTextEdit.Create(TTextRange.Create(AQuery.Line, 2, AQuery.Line, 2), '// ')];
    end;
  mExplanation := TCompilerExplainer.Explain(mRequest)[0];
  Assert.AreEqual('Eigene Korrektur', mExplanation.FixTitle);
  Assert.IsTrue(mExplanation.FixDiff.Contains('+  // TMonitor.Enter'), mExplanation.FixDiff);
end;

procedure TCompilerExplainTests.FollowUpErrorIsMarked;
var
  mRequest: TCompilerExplainRequest;
  mFirst, mSecond: TCompilerExplainMessage;
  mExplanations: TArray<TCompilerExplanation>;
begin
  mFirst := Default(TCompilerExplainMessage);
  mFirst.Code := 'E2003';
  mFirst.FileName := cFile;
  mSecond := mFirst;
  mSecond.Code := 'E2250';
  mRequest := TCompilerExplainRequest.Create([mFirst, mSecond], TTextLanguage.English);
  mExplanations := TCompilerExplainer.Explain(mRequest);
  Assert.AreEqual('', mExplanations[0].FollowUpOf);
  Assert.AreEqual('E2003', mExplanations[1].FollowUpOf);
end;

procedure TCompilerExplainTests.JsonCarriesTheSameFieldsWithAndWithoutEdit;
var
  mRequest: TCompilerExplainRequest;
  mExplanations: TArray<TCompilerExplanation>;
  mPlain, mWithEdit: TJSONObject;
  mItem: TJSONObject;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mExplanations := TCompilerExplainer.Explain(mRequest);
  mPlain := TCompilerExplainJson.Answer(mExplanations, nil, False);
  mWithEdit := TCompilerExplainJson.Answer(mExplanations, nil, True);
  try
    mItem := mPlain.GetValue<TJSONArray>('messages').Items[0] as TJSONObject;
    Assert.AreEqual('E2003', mItem.GetValue<string>('code'));
    Assert.AreEqual('TMonitor.Enter(FLock);', mItem.GetValue<string>('sourceLine'));
    Assert.IsNull(mItem.GetValue<TJSONObject>('fix').GetValue('edit'));
    Assert.IsNull(mPlain.GetValue('notes'));
    mItem := mWithEdit.GetValue<TJSONArray>('messages').Items[0] as TJSONObject;
    Assert.IsNotNull(mItem.GetValue<TJSONObject>('fix').GetValue('edit'));
    Assert.IsTrue(mItem.GetValue<TJSONObject>('fix').GetValue<string>('diff').Contains('+  ' + cQualified));
    Assert.AreEqual('hidden-monitor',
      (mItem.GetValue<TJSONArray>('pitfalls').Items[0] as TJSONObject).GetValue<string>('id'));
  finally
    mPlain.Free;
    mWithEdit.Free;
  end;
end;

procedure TCompilerExplainTests.JsonNamesProjectTrapsAndNotes;
var
  mRequest: TCompilerExplainRequest;
  mAnswer: TJSONObject;
  mTrap: TJSONObject;
begin
  mRequest := Request('E2003', 'Undeclared identifier: ''Enter''', 7, TTextLanguage.English);
  mRequest.ProjectTraps := ProjectTraps.Traps;
  mAnswer := TCompilerExplainJson.Answer(TCompilerExplainer.Explain(mRequest), TArray<string>.Create('Hinweis 1'),
    False);
  try
    mTrap := (mAnswer.GetValue<TJSONArray>('messages').Items[0] as TJSONObject).GetValue<TJSONArray>('pitfalls')
      .Items[0] as TJSONObject;
    Assert.AreEqual('legacy-load', mTrap.GetValue<string>('id'));
    Assert.IsTrue(mTrap.GetValue<Boolean>('project'));
    Assert.AreEqual('uses-order-hides-type', mTrap.GetValue<string>('rule'));
    Assert.AreEqual('Hinweis 1', mAnswer.GetValue<TJSONArray>('notes').Items[0].Value);
  finally
    mAnswer.Free;
  end;
end;

procedure TCompilerExplainTests.ExplainsKnowsCatalogAndTraps;
begin
  Assert.IsTrue(TCompilerExplainer.Explains('E2003'));
  Assert.IsTrue(TCompilerExplainer.Explains('E2362'));
  Assert.IsFalse(TCompilerExplainer.Explains('E9999'));
  Assert.IsFalse(TCompilerExplainer.Explains(''));
end;

procedure TCompilerExplainTests.SeveralFixesAreNotSafe;
var
  mExplanation: TCompilerExplanation;
  mAnswer: TJSONObject;
begin
  mExplanation := Default(TCompilerExplanation);
  mExplanation.FixTitle := 'Titel';
  mExplanation.FixEdits := [TTextEdit.Create(TTextRange.Create(0, 0, 0, 0), 'x')];
  mExplanation.FixDiff := 'Diff';
  mExplanation.FixAlternatives := 2;
  mAnswer := TCompilerExplainJson.Answer([mExplanation], nil, False);
  try
    Assert.IsFalse(mAnswer.FindValue('messages[0].fix.safe').AsType<Boolean>, 'zwei Korrekturen: Wahl nötig');
  finally
    mAnswer.Free;
  end;
  mExplanation.FixAlternatives := 1;
  mAnswer := TCompilerExplainJson.Answer([mExplanation], nil, False);
  try
    Assert.IsTrue(mAnswer.FindValue('messages[0].fix.safe').AsType<Boolean>, 'genau eine Korrektur');
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCompilerExplainTests);

end.

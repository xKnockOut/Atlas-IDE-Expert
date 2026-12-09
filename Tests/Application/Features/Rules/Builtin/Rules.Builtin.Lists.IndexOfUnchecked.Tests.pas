unit Rules.Builtin.Lists.IndexOfUnchecked.Tests;

// Tests der Regel indexof-result-unchecked (#3388): die Beispiele aus dem Issue (Variable und direkter Aufruf), alle
// Quellen (IndexOf, IndexOfName, IndexOfObject, IndexOfItem), alle Zugriffe ([], Items, Objects, Strings, Delete,
// Exchange, Move), die Gegenbeispiele (Assert, Vergleich, Add davor, Bedingung um den Zugriff, and-Operand, Wert aus der
// Liste selbst, eigene Klasse, Feld), die Korrektur und die Option sources.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIndexOfUncheckedTests = class
  public
    [Test]
    procedure IssueExamples;
    [Test]
    procedure EverySource;
    [Test]
    procedure EveryAccess;
    [Test]
    procedure VariableFollowsTheFirstUse;
    [Test]
    procedure AnyOtherUseCountsAsACheck;
    [Test]
    procedure ChecksAroundTheAccessAreSilent;
    [Test]
    procedure UnknownReceiversAndFieldsAreSilent;
    [Test]
    procedure WrapsTheStatementInAnIf;
    [Test]
    procedure NoFixWhereItChangesTheMeaning;
    [Test]
    procedure OptionSourcesReplacesTheNames;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Configuration.Contract,
  Rules.Builtin,
  Rules.Builtin.Lists.IndexOfUnchecked,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cHeader = 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Classes, System.Generics.Collections, ' +
    'System.SysUtils;'#10'type'#10'  TEigen = class'#10'    function IndexOf(const AName: string): Integer;'#10 +
    '    function Eintrag(AIndex: Integer): string;'#10'    property Eintraege[AIndex: Integer]: string read ' +
    'Eintrag; default;'#10'  end;'#10'  TFall = class'#10'    FListe: TStringList;'#10'    FPos: Integer;'#10 +
    '    procedure Pruefe(AName: string);'#10'  end;'#10;

/// <summary>Unit mit der Routine Pruefe (Liste, generische Liste, eigene Klasse) und den Anweisungen AStatements.
/// </summary>
function ListUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure Pruefe(AList: TStringList; AGen: TList<string>; AEigen: TEigen; AName: string; ' +
    'AObj: TObject);'#10'var'#10'  mIndex: Integer;'#10'  mWert: string;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

/// <summary>Unit mit der Methode TFall.Pruefe (Feld FListe, Feld FPos) und den Anweisungen AStatements.</summary>
function FieldUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure TFall.Pruefe(AName: string);'#10'var'#10'  mIndex: Integer;'#10'begin'#10 +
    AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string; const AConfig: string = ''): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TIndexOfUncheckedRule.Create, ASource, AConfig, 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Anzahl der Treffer in ASource (mit den Einstellungen AConfig).</summary>
function Count(const ASource: string; const AConfig: string = ''): Integer;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ASource, AConfig);
  Result := Length(mFound);
  mFound := nil;
end;

{ TIndexOfUncheckedTests }

procedure TIndexOfUncheckedTests.IssueExamples;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  AList.Delete(mIndex);'#10 +
    '  AList.Objects[AList.IndexOf(''Kopf'')] := nil;'#10));
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('mIndex stammt aus IndexOf und kann -1 sein (nicht gefunden). Prüfen Sie mIndex >= 0, bevor ' +
    'AList.Delete darauf zugreift. Löst EListError aus.', Messages(mFound)) > 0, Messages(mFound));
  Assert.IsTrue(Pos('AList.IndexOf(''Kopf'') kann -1 sein (nicht gefunden) und dient direkt als Index von ' +
    'AList.Objects[]. Prüfen Sie das Ergebnis zuerst.', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
  mFound := nil;
end;

procedure TIndexOfUncheckedTests.EverySource;
begin
  Assert.AreEqual(1, Count(ListUnit('  AList.Delete(AList.IndexOf(AName));'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Delete(AList.IndexOfName(AName));'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Delete(AList.IndexOfObject(AObj));'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AGen.Delete(AGen.IndexOf(AName));'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AGen.Delete(AGen.IndexOfItem(AName, TDirection.FromBeginning));'#10)));
  // Auch ein Zugriff auf eine andere Liste mit dem Ergebnis.
  Assert.AreEqual(1, Count(ListUnit('  mWert := AGen[AList.IndexOf(AName)];'#10)));
end;

procedure TIndexOfUncheckedTests.EveryAccess;
begin
  Assert.AreEqual(1, Count(ListUnit('  mWert := AList[AList.IndexOf(AName)];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mWert := AList.Strings[AList.IndexOf(AName)];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Strings[AList.IndexOf(AName)] := '''';'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Objects[AList.IndexOf(AName)] := AObj;'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mWert := AGen.Items[AGen.IndexOf(AName)];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Exchange(AList.IndexOf(AName), 0);'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Exchange(0, AList.IndexOf(AName));'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Move(AList.IndexOf(AName), 0);'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Move(0, AList.IndexOf(AName));'#10)));
end;

procedure TIndexOfUncheckedTests.VariableFollowsTheFirstUse;
begin
  Assert.AreEqual(1, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  AList.Objects[mIndex] := AObj;'#10)));
  // Inline-Variable, andere Anweisungen dazwischen, Zugriff in einer Verzweigung ohne Prüfung der Variablen.
  Assert.AreEqual(1, Count(ListUnit('  var mPos := AList.IndexOf(AName);'#10'  mWert := '''';'#10 +
    '  if AName <> '''' then'#10'    AList.Delete(mPos);'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mIndex := AGen.IndexOf(AName);'#10'  AName := ''x'';'#10 +
    '  mWert := AGen[mIndex];'#10)));
  // Nur das erste Vorkommen zählt: ein Befund je Suche.
  Assert.AreEqual(1, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  AList.Delete(mIndex);'#10 +
    '  AList.Delete(mIndex);'#10)));
end;

procedure TIndexOfUncheckedTests.AnyOtherUseCountsAsACheck;
begin
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  Assert(mIndex >= 0);'#10 +
    '  AList.Delete(mIndex);'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  if mIndex < 0 then'#10 +
    '    mIndex := AList.Add(AName);'#10'  AList.Objects[mIndex] := AObj;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  if mIndex >= 0 then'#10 +
    '    AList.Delete(mIndex);'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  if mIndex < 0 then'#10'    Exit;'#10 +
    '  AList.Delete(mIndex);'#10)));
  // Übergabe, Rechnung und neue Zuweisung beenden die Verfolgung.
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  mWert := IntToStr(mIndex);'#10 +
    '  AList.Delete(mIndex);'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  Inc(mIndex);'#10 +
    '  AList.Delete(mIndex);'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  mIndex := 0;'#10 +
    '  AList.Delete(mIndex);'#10)));
  // Ergebnis nicht als Index.
  Assert.AreEqual(0, Count(ListUnit('  mWert := IntToStr(AList.IndexOf(AName));'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AList.IndexOf(AName);'#10'  mWert := IntToStr(mIndex);'#10)));
end;

procedure TIndexOfUncheckedTests.ChecksAroundTheAccessAreSilent;
begin
  // Bedingung um den Zugriff, die Liste und Wert nennt (auch Contains), linker Operand von and und or.
  Assert.AreEqual(0, Count(ListUnit('  if AList.IndexOf(AName) >= 0 then'#10 +
    '    AList.Delete(AList.IndexOf(AName));'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AGen.Contains(AName) then'#10'    AGen.Delete(AGen.IndexOf(AName));'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if (AList.IndexOf(AName) >= 0) and (AList[AList.IndexOf(AName)] = ''x'') then'#10 +
    '    mWert := '''';'#10)));
  // Eine frühere Anweisung nennt beides: Add desselben Werts, Prüfung mit Exit.
  Assert.AreEqual(0, Count(ListUnit('  AList.Add(AName);'#10'  AList.Delete(AList.IndexOf(AName));'#10)));
  Assert.AreEqual(0, Count(ListUnit('  AList.Add(AName);'#10'  mIndex := AList.IndexOf(AName);'#10 +
    '  AList.Delete(mIndex);'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AList.IndexOf(AName) < 0 then'#10'    Exit;'#10 +
    '  AList.Delete(AList.IndexOf(AName));'#10)));
  // Der Wert stammt aus der Liste selbst.
  Assert.AreEqual(0, Count(ListUnit('  AList.Delete(AList.IndexOf(AList[0]));'#10)));
  Assert.AreEqual(0, Count(ListUnit('  AList.Delete(AList.IndexOf(AList.Strings[mIndex]));'#10)));
  // Eine Bedingung, die den Wert nicht nennt, prüft nichts.
  Assert.AreEqual(1, Count(ListUnit('  if AList.Count > 0 then'#10'    AList.Delete(AList.IndexOf(AName));'#10)));
end;

procedure TIndexOfUncheckedTests.UnknownReceiversAndFieldsAreSilent;
begin
  // Eigene Klasse mit IndexOf, String, Wörterbuch: keine Liste.
  Assert.AreEqual(0, Count(ListUnit('  mWert := AEigen.Eintraege[AEigen.IndexOf(AName)];'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mIndex := AEigen.IndexOf(AName);'#10'  mWert := AEigen.Eintraege[mIndex];'#10)));
  // Ein Feld kann ein Aufruf ändern: nur lokale Variablen werden verfolgt.
  Assert.AreEqual(0, Count(FieldUnit('  FPos := FListe.IndexOf(AName);'#10'  FListe.Delete(FPos);'#10)));
  Assert.AreEqual(1, Count(FieldUnit('  mIndex := FListe.IndexOf(AName);'#10'  FListe.Delete(mIndex);'#10)));
  Assert.AreEqual(1, Count(FieldUnit('  FListe.Delete(FListe.IndexOf(AName));'#10)));
end;

procedure TIndexOfUncheckedTests.WrapsTheStatementInAnIf;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := ListUnit('  mIndex := AList.IndexOf(AName);'#10'  AList.Delete(mIndex);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsFalse(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, '  AList.Delete(mIndex);', '  if mIndex >= 0 then'#10'    AList.Delete(mIndex);',
    []), mFixed);
  Assert.AreEqual(0, Count(mFixed));
  // Direkter Aufruf: die Bedingung wiederholt die Suche.
  mSource := ListUnit('  AList.Objects[AList.IndexOf(AName)] := AObj;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, '  AList.Objects[', '  if AList.IndexOf(AName) >= 0 then'#10 +
    '    AList.Objects[', []), mFixed);
  Assert.AreEqual(0, Count(mFixed));
  mFound := nil;
end;

procedure TIndexOfUncheckedTests.NoFixWhereItChangesTheMeaning;
var
  mFound: TArray<TRuleFinding>;
begin
  // Der Zugriff ist der Zweig eines if: Einschließen änderte, was sonst geschieht.
  mFound := Findings(ListUnit('  if AName <> '''' then'#10'    AList.Delete(AList.IndexOf(AName))'#10 +
    '  else'#10'    mWert := '''';'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  // Anweisung über mehrere Zeilen oder hinter einer anderen Anweisung in derselben Zeile.
  mFound := Findings(ListUnit('  AList.Delete('#10'    AList.IndexOf(AName));'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := Findings(ListUnit('  mWert := ''x''; AList.Delete(AList.IndexOf(AName));'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TIndexOfUncheckedTests.OptionSourcesReplacesTheNames;
const
  cFindIndex = '{"rules": {"indexof-result-unchecked": {"sources": ["FindIndex"]}}}';
begin
  // Eigene Quelle: gilt für jedes Objekt; die Vorgabenamen sind dann aus.
  Assert.AreEqual(0, Count(ListUnit('  AList.Delete(AEigen.FindIndex(AName));'#10)));
  Assert.AreEqual(1, Count(ListUnit('  AList.Delete(AEigen.FindIndex(AName));'#10), cFindIndex));
  Assert.AreEqual(1, Count(ListUnit('  mIndex := AEigen.FindIndex(AName);'#10'  AList.Delete(mIndex);'#10), cFindIndex));
  Assert.AreEqual(0, Count(ListUnit('  AList.Delete(AList.IndexOf(AName));'#10), cFindIndex));
end;

procedure TIndexOfUncheckedTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cIndexOfUncheckedRuleId);
  end;
  Assert.IsTrue(mFound);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cIndexOfUncheckedRuleId));
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexOfUncheckedTests);

end.

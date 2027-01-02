unit Lsp.Internals.ProjectOptions.Search.Tests;

// Tests der Suche über alle Projektoptionen (#792): Anzeigename in beiden Sprachen, Compilerschalter, Wert,
// mehrere Wörter, Rangfolge, Optionen ohne Wert im Projekt und Zeilen, die der Katalog nicht kennt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectOptionSearchTests = class
  public
    /// <summary>„range“ findet die Bereichsprüfung mit den Werten für Debug und Release.</summary>
    [Test]
    procedure RangeFindsRangeCheckingWithBothValues;
    [Test]
    procedure FindsByGermanDisplayName;
    [Test]
    procedure FindsByPropertyName;
    /// <summary>„$Q“ und „-$Q“ finden die Überlaufprüfung.</summary>
    [Test]
    procedure SwitchQueryFindsOverflowChecking;
    [Test]
    procedure SwitchQueryAcceptsBraceAndLongName;
    [Test]
    procedure SwitchOfRejectsPlainText;
    [Test]
    procedure FindsByValue;
    [Test]
    procedure EveryWordHasToMatch;
    [Test]
    procedure PrefixOfDisplayNameRanksFirst;
    /// <summary>Eine Option des Katalogs, die das Projekt nicht setzt, erscheint ohne Werte.</summary>
    [Test]
    procedure UnsetOptionAppearsWithoutValues;
    [Test]
    procedure UnknownRowIsFoundByNameAndValue;
    [Test]
    procedure EmptyQueryListsOptionsTheProjectSets;
    [Test]
    procedure DifferingRowIsMarked;
    [Test]
    procedure VersionLimitHidesOptionsTheProjectDoesNotSet;
    [Test]
    procedure PageNameFindsItsOptions;
    [Test]
    procedure NoHitForNonsense;
    /// <summary>„{$WARN SYMBOL_DEPRECATED OFF}“ findet die Warnung; ohne Kennung bleibt es beim Wort WARN.</summary>
    [Test]
    procedure SwitchQueryFindsWarning;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.Options,
  Lsp.Internals.ProjectOptions.Catalog,
  Lsp.Internals.ProjectOptions.Search;

function Cell(const AValue: string; APresent: Boolean): TProjectOptionCell;
begin
  Result := Default(TProjectOptionCell);
  Result.Present := APresent;
  Result.Value := AValue;
  if APresent then
  begin
    Result.Origin := 'Projekt';
  end;
end;

function Row(const AName: string; const AValues: array of string): TProjectOptionRow;
var
  mIndex: Integer;
begin
  Result := Default(TProjectOptionRow);
  Result.Name := AName;
  SetLength(Result.Cells, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result.Cells[mIndex] := Cell(AValues[mIndex], AValues[mIndex] <> '');
    if AValues[mIndex] <> AValues[0] then
    begin
      Result.Differs := True;
    end;
  end;
end;

/// <summary>Zwei Spalten, Debug und Release (Win32), mit einigen Optionen.</summary>
function SampleTable: TProjectOptionsTable;
begin
  Result := Default(TProjectOptionsTable);
  SetLength(Result.Columns, 2);
  Result.Columns[0].Config := 'Debug';
  Result.Columns[0].Platform := 'Win32';
  Result.Columns[1].Config := 'Release';
  Result.Columns[1].Platform := 'Win32';
  Result.Rows := [Row('DCC_RangeChecking', ['true', 'false']), Row('DCC_IntegerOverflowCheck', ['true', 'true']),
    Row('DCC_Define', ['DEBUG;APP', 'RELEASE;APP']), Row('DCC_Optimize', ['false', 'true']),
    Row('MeineEigeneOption', ['Wunderbar', 'Wunderbar'])];
end;

function Names(const AHits: TProjectOptionHits): string;
var
  mHit: TProjectOptionHit;
begin
  Result := '';
  for mHit in AHits do
  begin
    Result := Result + mHit.Name + ' ';
  end;
  Result := Trim(Result);
end;

{ TProjectOptionSearchTests }

procedure TProjectOptionSearchTests.RangeFindsRangeCheckingWithBothValues;
var
  mHits: TProjectOptionHits;
begin
  mHits := TProjectOptionSearch.Find(SampleTable, 'range', 23);
  Assert.IsTrue(Length(mHits) >= 1);
  Assert.AreEqual('DCC_RangeChecking', mHits[0].Name);
  Assert.IsTrue(mHits[0].Known);
  Assert.AreEqual(2, Integer(Length(mHits[0].Cells)));
  Assert.AreEqual('true', mHits[0].Cells[0].Value);
  Assert.AreEqual('false', mHits[0].Cells[1].Value);
  Assert.IsTrue(mHits[0].Differs);
  Assert.IsTrue(mHits[0].Match = TProjectOptionMatch.Name);
end;

procedure TProjectOptionSearchTests.FindsByGermanDisplayName;
begin
  Assert.AreEqual('DCC_RangeChecking', TProjectOptionSearch.Find(SampleTable, 'bereichsprüfung', 23)[0].Name);
  Assert.AreEqual('DCC_IntegerOverflowCheck', TProjectOptionSearch.Find(SampleTable, 'überlauf', 23)[0].Name);
end;

procedure TProjectOptionSearchTests.FindsByPropertyName;
begin
  Assert.AreEqual('DCC_Optimize', TProjectOptionSearch.Find(SampleTable, 'dcc_optimize', 23)[0].Name);
end;

procedure TProjectOptionSearchTests.SwitchQueryFindsOverflowChecking;
var
  mHits: TProjectOptionHits;
begin
  mHits := TProjectOptionSearch.Find(SampleTable, '$Q', 23);
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('DCC_IntegerOverflowCheck', mHits[0].Name);
  Assert.IsTrue(mHits[0].Match = TProjectOptionMatch.Switch);
  Assert.AreEqual('DCC_IntegerOverflowCheck', TProjectOptionSearch.Find(SampleTable, '-$Q', 23)[0].Name);
end;

procedure TProjectOptionSearchTests.SwitchQueryAcceptsBraceAndLongName;
begin
  Assert.AreEqual('DCC_RangeChecking', TProjectOptionSearch.Find(SampleTable, '{$R+}', 23)[0].Name);
  Assert.AreEqual('DCC_RangeChecking', TProjectOptionSearch.Find(SampleTable, '$rangechecks', 23)[0].Name);
end;

procedure TProjectOptionSearchTests.SwitchOfRejectsPlainText;
var
  mSwitch: string;
begin
  Assert.IsFalse(TProjectOptionSearch.SwitchOf('range', mSwitch));
  Assert.IsFalse(TProjectOptionSearch.SwitchOf('$', mSwitch));
  Assert.IsFalse(TProjectOptionSearch.SwitchOf('$1', mSwitch));
  Assert.IsTrue(TProjectOptionSearch.SwitchOf(' -$q- ', mSwitch));
  Assert.AreEqual('Q', mSwitch);
end;

procedure TProjectOptionSearchTests.FindsByValue;
var
  mHits: TProjectOptionHits;
begin
  mHits := TProjectOptionSearch.Find(SampleTable, 'wunderbar', 23);
  Assert.AreEqual('MeineEigeneOption', Names(mHits));
  Assert.IsTrue(mHits[0].Match = TProjectOptionMatch.Value);
  Assert.IsFalse(mHits[0].Known);
end;

procedure TProjectOptionSearchTests.EveryWordHasToMatch;
begin
  Assert.AreEqual('DCC_Define', Names(TProjectOptionSearch.Find(SampleTable, 'define release', 23)));
  Assert.AreEqual('', Names(TProjectOptionSearch.Find(SampleTable, 'define wunderbar', 23)));
end;

procedure TProjectOptionSearchTests.PrefixOfDisplayNameRanksFirst;
var
  mHits: TProjectOptionHits;
begin
  // „check“ steht in „Overflow checking“ und „Range checking“ mittendrin im Satz, in „DCC_IntegerOverflowCheck“ am
  // Wortanfang; die Reihenfolge ergibt sich aus den Punkten, nicht aus der Tabelle.
  mHits := TProjectOptionSearch.Find(SampleTable, 'range checking', 23);
  Assert.AreEqual('DCC_RangeChecking', mHits[0].Name);
  Assert.IsTrue(mHits[0].Score >= TProjectOptionSearch.cPrefix);
end;

procedure TProjectOptionSearchTests.UnsetOptionAppearsWithoutValues;
var
  mHits: TProjectOptionHits;
begin
  mHits := TProjectOptionSearch.Find(SampleTable, 'stack frames', 23);
  Assert.AreEqual('DCC_GenerateStackFrames', mHits[0].Name);
  Assert.IsFalse(mHits[0].IsSet);
  Assert.AreEqual(2, Integer(Length(mHits[0].Cells)));
  Assert.IsFalse(mHits[0].Cells[0].Present);
end;

procedure TProjectOptionSearchTests.UnknownRowIsFoundByNameAndValue;
var
  mHits: TProjectOptionHits;
begin
  mHits := TProjectOptionSearch.Find(SampleTable, 'eigene', 23);
  Assert.AreEqual('MeineEigeneOption', Names(mHits));
  Assert.IsFalse(mHits[0].Known);
  Assert.IsTrue(mHits[0].IsSet);
end;

procedure TProjectOptionSearchTests.EmptyQueryListsOptionsTheProjectSets;
var
  mHits: TProjectOptionHits;
begin
  mHits := TProjectOptionSearch.Find(SampleTable, '', 23);
  Assert.AreEqual('DCC_Optimize DCC_IntegerOverflowCheck DCC_RangeChecking DCC_Define', Names(mHits));
  Assert.IsTrue(mHits[0].Match = TProjectOptionMatch.Listed);
end;

procedure TProjectOptionSearchTests.DifferingRowIsMarked;
begin
  Assert.IsTrue(TProjectOptionSearch.Find(SampleTable, '$R', 23)[0].Differs);
  Assert.IsFalse(TProjectOptionSearch.Find(SampleTable, '$Q', 23)[0].Differs);
end;

procedure TProjectOptionSearchTests.VersionLimitHidesOptionsTheProjectDoesNotSet;
var
  mTable: TProjectOptionsTable;
begin
  mTable := SampleTable;
  Assert.AreEqual('AppDPIAwarenessMode', Names(TProjectOptionSearch.Find(mTable, 'dpi awareness', 23)));
  Assert.AreEqual('', Names(TProjectOptionSearch.Find(mTable, 'dpi awareness', 19)));
  // Setzt das Projekt die Option, erscheint sie in jeder Version.
  mTable.Rows := mTable.Rows + [Row('AppDPIAwarenessMode', ['PerMonitorV2', 'PerMonitorV2'])];
  Assert.AreEqual('AppDPIAwarenessMode', Names(TProjectOptionSearch.Find(mTable, 'dpi awareness', 19)));
end;

procedure TProjectOptionSearchTests.PageNameFindsItsOptions;
var
  mHits: TProjectOptionHits;
begin
  mHits := TProjectOptionSearch.Find(SampleTable, 'kompilieren', 23);
  Assert.IsTrue(Length(mHits) > 5);
  Assert.AreEqual('DCC_Optimize', mHits[0].Name);
end;

procedure TProjectOptionSearchTests.NoHitForNonsense;
begin
  Assert.AreEqual(0, Integer(Length(TProjectOptionSearch.Find(SampleTable, 'xyzzyplugh', 23))));
end;

procedure TProjectOptionSearchTests.SwitchQueryFindsWarning;
var
  mSwitch: string;
  mHits: TProjectOptionHits;
begin
  Assert.IsTrue(TProjectOptionSearch.SwitchOf('{$warn  symbol_deprecated off}', mSwitch));
  Assert.AreEqual('WARN SYMBOL_DEPRECATED', mSwitch);
  Assert.IsTrue(TProjectOptionSearch.SwitchOf('$WARN', mSwitch));
  Assert.AreEqual('WARN', mSwitch);
  mHits := TProjectOptionSearch.Find(SampleTable, '{$WARN SYMBOL_DEPRECATED OFF}', 23);
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.IsTrue(mHits[0].Match = TProjectOptionMatch.Switch);
  Assert.Contains(mHits[0].Name, 'SYMBOL_DEPRECATED');
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectOptionSearchTests);

end.

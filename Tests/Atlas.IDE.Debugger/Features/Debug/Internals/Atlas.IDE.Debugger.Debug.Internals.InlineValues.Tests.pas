unit Atlas.IDE.Debugger.Debug.Internals.InlineValues.Tests;

// Werte im Editor beim Debuggen (#508): je Zeile jeder Name einmal und höchstens
// n Werte, nur schlichte Bezeichner, Auswertung ab der Zeile des Halts,
// lesbare Datumswerte, Kürzen, Hervorheben geänderter Werte nur in derselben
// Routine, Fortsetzen leert die Anzeige, „kein Zugriff“ erkannt und angezeigt
// (#840).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Internals.InlineValues,
  Atlas.IDE.Debugger.Debug.Contract.InlineValues;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasInlineValuesTests = class
  private
    FValues: IAtlasInlineValues;
    /// <summary>Alle offenen Namen in Auswertungsreihenfolge, mit Leerzeichen getrennt; setzt jeden auf
    /// AValue (Name + AValue).</summary>
    function EvaluateAll(const ASuffix: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GroupsPerLineWithLimit;
    [Test]
    procedure OnlyPlainIdentifiers;
    [Test]
    procedure EvaluatesStoppedLineFirst;
    [Test]
    procedure FailedValuesAreHidden;
    [Test]
    procedure UnavailableValuesShowCaption;
    [Test]
    procedure ShowsDatesAndShortensLongValues;
    [Test]
    procedure HighlightsChangedValuesInSameRoutine;
    [Test]
    procedure ClearHidesValues;
    [Test]
    procedure TypeNamesFromServer;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  System.SysUtils;

function Refs: TAtlasInlineValueRefs;
begin
  Result := TAtlasInlineValueRefs.Create(
    TAtlasInlineValueRef.Create(10, 2, 'Count', 'Integer'),
    TAtlasInlineValueRef.Create(12, 2, 'Name', 'string'),
    TAtlasInlineValueRef.Create(12, 10, 'count', 'Integer'),
    TAtlasInlineValueRef.Create(12, 20, 'Name', 'string'),
    TAtlasInlineValueRef.Create(14, 2, 'I', 'Integer'),
    TAtlasInlineValueRef.Create(14, 8, 'Count', 'Integer'));
end;

{ TAtlasInlineValuesTests }

function TAtlasInlineValuesTests.EvaluateAll(const ASuffix: string): string;
var
  mName: string;
begin
  Result := '';
  while FValues.NextPending(mName) do
  begin
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + mName;
    FValues.Put(mName, mName + ASuffix, True);
  end;
end;

procedure TAtlasInlineValuesTests.Setup;
begin
  FValues := TAtlasInlineValues.Create;
end;

procedure TAtlasInlineValuesTests.TearDown;
begin
  FValues := nil;
end;

procedure TAtlasInlineValuesTests.GroupsPerLineWithLimit;
begin
  FValues.Start('C:\P\A.pas', 'C:\P\A.pas|TA.Lauf', 14, Refs, 5);
  EvaluateAll('1');
  Assert.AreEqual('Count = Count1', TAtlasInlineValues.LineText(FValues.Line('C:\P\A.pas', 10)));
  Assert.AreEqual('Name = Name1, Count = Count1', TAtlasInlineValues.LineText(FValues.Line('c:\p\a.pas', 12)),
    'jeder Name einmal je Zeile, Groß-/Kleinschreibung egal');
  Assert.AreEqual(0, Integer(Length(FValues.Line('C:\P\B.pas', 12))), 'andere Datei');
  Assert.AreEqual(0, Integer(Length(FValues.Line('C:\P\A.pas', 11))), 'Zeile ohne Bezeichner');
  FValues.Start('C:\P\A.pas', 'C:\P\A.pas|TA.Lauf', 14, Refs, 1);
  EvaluateAll('1');
  Assert.AreEqual('Name = Name1', TAtlasInlineValues.LineText(FValues.Line('C:\P\A.pas', 12)), 'höchstens 1 je Zeile');
end;

procedure TAtlasInlineValuesTests.OnlyPlainIdentifiers;
begin
  Assert.IsTrue(TAtlasInlineValues.IsPlainIdentifier('FCount'));
  Assert.IsTrue(TAtlasInlineValues.IsPlainIdentifier('_Größe'));
  Assert.IsFalse(TAtlasInlineValues.IsPlainIdentifier('GetSize()'), 'Aufruf');
  Assert.IsFalse(TAtlasInlineValues.IsPlainIdentifier('Liste.Count'), 'Mitglied');
  Assert.IsFalse(TAtlasInlineValues.IsPlainIdentifier('P^'), 'Dereferenzierung');
  Assert.IsFalse(TAtlasInlineValues.IsPlainIdentifier('1X'));
  Assert.IsFalse(TAtlasInlineValues.IsPlainIdentifier('begin'), 'reserviertes Wort');
  Assert.IsFalse(TAtlasInlineValues.IsPlainIdentifier(''));
  FValues.Start('C:\P\A.pas', 'x', 3, TAtlasInlineValueRefs.Create(TAtlasInlineValueRef.Create(3, 0, 'Lade()', ''),
    TAtlasInlineValueRef.Create(3, 9, 'Wert', '')), 5);
  Assert.AreEqual('Wert', EvaluateAll(''), 'Aufruf nie ausgewertet');
end;

procedure TAtlasInlineValuesTests.EvaluatesStoppedLineFirst;
begin
  FValues.Start('C:\P\A.pas', 'x', 14, Refs, 5);
  Assert.AreEqual('I Count Name', EvaluateAll('1'), 'Zeile des Halts, dann die nächste darüber');
  Assert.IsTrue(FValues.Active);
  Assert.AreEqual(14, FValues.StoppedLine);
end;

procedure TAtlasInlineValuesTests.FailedValuesAreHidden;
var
  mName: string;
begin
  FValues.Start('C:\P\A.pas', 'x', 12, Refs, 5);
  Assert.IsTrue(FValues.NextPending(mName));
  Assert.AreEqual('Name', mName);
  FValues.Put('Name', 'Symbol wurde wegoptimiert', False);
  Assert.IsTrue(FValues.NextPending(mName));
  Assert.AreEqual('Count', mName, 'Schreibweise der ersten Stelle im Text (Zeile 10)');
  Assert.AreEqual(0, Integer(Length(FValues.Line('C:\P\A.pas', 12))), 'Count steht noch aus, Name fehlt');
  FValues.Put('COUNT', '3', True);
  Assert.AreEqual('Count = 3', TAtlasInlineValues.LineText(FValues.Line('C:\P\A.pas', 12)));
end;

procedure TAtlasInlineValuesTests.UnavailableValuesShowCaption;
var
  mItems: TAtlasInlineValueItems;
begin
  FValues.SetUnavailable('<kein Zugriff>', TArray<string>.Create('nicht lesbar'));
  FValues.Start('C:\P\A.pas', 'x', 12, Refs, 5);
  FValues.Put('Name', 'Inaccessible value', False);
  FValues.Put('Count', 'Wert nicht lesbar', False);
  mItems := FValues.Line('C:\P\A.pas', 12);
  Assert.AreEqual('Name = <kein Zugriff>, Count = <kein Zugriff>', TAtlasInlineValues.LineText(mItems),
    'bekannter Text und Ergänzung');
  Assert.AreEqual(Ord(TAtlasInlineValueState.Unavailable), Ord(mItems[0].State));
  Assert.IsFalse(mItems[0].Changed);
  // Andere Fehler und ohne Beschriftung bleibt der Name weg.
  FValues.Put('Name', 'Zugriffsverletzung', False);
  Assert.AreEqual('Count = <kein Zugriff>', TAtlasInlineValues.LineText(FValues.Line('C:\P\A.pas', 12)));
  FValues.SetUnavailable('', nil);
  FValues.Put('Count', 'Inaccessible value', False);
  Assert.AreEqual(0, Integer(Length(FValues.Line('C:\P\A.pas', 12))));
end;

procedure TAtlasInlineValuesTests.TypeNamesFromServer;
begin
  FValues.Start('C:\P\A.pas', 'x', 12, Refs, 5);
  // Typ für die Zusammenfassung von Objekten (#3110), unabhängig von der Schreibweise.
  Assert.AreEqual('Integer', FValues.TypeNameOf('COUNT'));
  Assert.AreEqual('string', FValues.TypeNameOf('Name'));
  Assert.AreEqual('', FValues.TypeNameOf('Unbekannt'));
end;

procedure TAtlasInlineValuesTests.ShowsDatesAndShortensLongValues;
var
  mLong: string;
begin
  Assert.AreEqual('2026-10-23', TAtlasInlineValues.Display('TDateTime', '46318'));
  Assert.AreEqual('2026-10-23 12:00:00', TAtlasInlineValues.Display('TDateTime', '46318.5'));
  Assert.AreEqual('2026-10-23 12:00:00', TAtlasInlineValues.Display('System.TDateTime', '46318,5'), 'Komma');
  Assert.AreEqual('2026-10-23', TAtlasInlineValues.Display('TDate', '46318.75'));
  Assert.AreEqual('18:00:00', TAtlasInlineValues.Display('TTime', '0.75'));
  Assert.AreEqual('kein Wert', TAtlasInlineValues.Display('TDateTime', 'kein Wert'), 'keine Zahl: unverändert');
  Assert.AreEqual('1E300', TAtlasInlineValues.Display('TDateTime', '1E300'), 'außerhalb der Datumsgrenzen');
  Assert.AreEqual('[fsBold, fsItalic]', TAtlasInlineValues.Display('TFontStyles', '[fsBold, fsItalic]'));
  Assert.AreEqual('nil', TAtlasInlineValues.Display('TObject', ' nil '));
  Assert.AreEqual('''a b''', TAtlasInlineValues.Display('string', '''a'#13#10'b'''), 'eine Zeile');
  mLong := StringOfChar('x', 100);
  Assert.AreEqual(StringOfChar('x', TAtlasInlineValues.cMaxValueLength) + ' …',
    TAtlasInlineValues.Display('string', mLong));
end;

procedure TAtlasInlineValuesTests.HighlightsChangedValuesInSameRoutine;
var
  mItems: TAtlasInlineValueItems;
begin
  FValues.Start('C:\P\A.pas', 'C:\P\A.pas|TA.Lauf', 14, Refs, 5);
  EvaluateAll('1');
  mItems := FValues.Line('C:\P\A.pas', 14);
  Assert.IsFalse(mItems[0].Changed, 'erster Halt: nichts hervorgehoben');
  FValues.Clear;
  FValues.Start('C:\P\A.pas', 'C:\P\A.pas|TA.Lauf', 14, Refs, 5);
  FValues.Put('I', 'I2', True);
  FValues.Put('Count', 'Count1', True);
  mItems := FValues.Line('C:\P\A.pas', 14);
  Assert.AreEqual('I = I2, Count = Count1', TAtlasInlineValues.LineText(mItems));
  Assert.IsTrue(mItems[0].Changed, 'nach F8 geändert');
  Assert.IsFalse(mItems[1].Changed, 'gleich geblieben');
  // Ohne Clear (Halt ohne Fortsetzen dazwischen) zählt der letzte Stand ebenso.
  FValues.Start('C:\P\A.pas', 'C:\P\A.pas|TA.Lauf', 14, Refs, 5);
  FValues.Put('I', 'I2', True);
  Assert.IsFalse(FValues.Line('C:\P\A.pas', 14)[0].Changed);
  // Andere Routine: gleiche Namen, aber nichts hervorgehoben.
  FValues.Start('C:\P\A.pas', 'C:\P\A.pas|TA.Andere', 14, Refs, 5);
  FValues.Put('I', 'I3', True);
  Assert.IsFalse(FValues.Line('C:\P\A.pas', 14)[0].Changed, 'andere Routine');
  FValues.Reset;
  FValues.Start('C:\P\A.pas', 'C:\P\A.pas|TA.Andere', 14, Refs, 5);
  FValues.Put('I', 'I4', True);
  Assert.IsFalse(FValues.Line('C:\P\A.pas', 14)[0].Changed, 'nach Reset nichts gemerkt');
end;

procedure TAtlasInlineValuesTests.ClearHidesValues;
var
  mName: string;
begin
  FValues.Start('C:\P\A.pas', 'x', 14, Refs, 5);
  EvaluateAll('1');
  FValues.Clear;
  Assert.IsFalse(FValues.Active);
  Assert.IsFalse(FValues.NextPending(mName));
  Assert.AreEqual(0, Integer(Length(FValues.Line('C:\P\A.pas', 14))));
  Assert.AreEqual('', FValues.FileName);
end;

end.

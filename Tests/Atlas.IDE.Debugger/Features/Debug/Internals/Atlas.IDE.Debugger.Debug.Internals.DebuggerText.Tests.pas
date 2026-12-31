unit Atlas.IDE.Debugger.Debug.Internals.DebuggerText.Tests;

// Tests für das Lesen von Zeichenketten aus Werten des Debuggers: Hochkommas, Zeichen als Zahl, Rest hinter der
// Zeichenkette und unbrauchbare Werte.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Internals.DebuggerText;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebuggerTextTests = class
  private
    /// <summary>Prüft Inhalt und Rest zu AValue.</summary>
    procedure Reads(const AValue, AText, ARest: string);
    /// <summary>AValue ist keine lesbare Zeichenkette; beide Texte bleiben leer.</summary>
    procedure Rejects(const AValue: string);
  public
    [Test]
    procedure QuotedParts;
    [Test]
    procedure CharCodes;
    [Test]
    procedure RestBehindTheText;
    [Test]
    procedure Unreadable;
  end;

implementation

{ TAtlasDebuggerTextTests }

procedure TAtlasDebuggerTextTests.Reads(const AValue, AText, ARest: string);
var
  mText, mRest: string;
begin
  Assert.IsTrue(TAtlasDebuggerText.Read(AValue, mText, mRest), AValue);
  Assert.AreEqual(AText, mText, False, AValue);
  Assert.AreEqual(ARest, mRest, False, AValue);
end;

procedure TAtlasDebuggerTextTests.Rejects(const AValue: string);
var
  mText, mRest: string;
begin
  mText := 'alt';
  mRest := 'alt';
  Assert.IsFalse(TAtlasDebuggerText.Read(AValue, mText, mRest), AValue);
  Assert.AreEqual('', mText, AValue);
  Assert.AreEqual('', mRest, AValue);
end;

procedure TAtlasDebuggerTextTests.QuotedParts;
begin
  Reads('''Kunde''', 'Kunde', '');
  Reads('  ''It''''s''  ', 'It''s', '');
  Reads('''''', '', '');
  Reads('''''''''', '''', '');
end;

procedure TAtlasDebuggerTextTests.CharCodes;
begin
  Reads('''Zeile 1''#13#10''Zeile 2''', 'Zeile 1'#13#10'Zeile 2', '');
  Reads('#$d#$A''A''', #13#10'A', '');
  Reads('#65535', Char($FFFF), '');
end;

procedure TAtlasDebuggerTextTests.RestBehindTheText;
begin
  Reads('''abc''...', 'abc', '...');
  Reads('''abc'' (gekürzt ''x)', 'abc', ' (gekürzt ''x)');
  Reads('#65 x', 'A', ' x');
end;

procedure TAtlasDebuggerTextTests.Unreadable;
begin
  Rejects('');
  Rejects('  ');
  Rejects('42');
  Rejects('nil');
  Rejects('''offen');
  Rejects('''offen''''');
  Rejects('#x');
  Rejects('#65536');
  Rejects('''a''#$');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebuggerTextTests);

end.

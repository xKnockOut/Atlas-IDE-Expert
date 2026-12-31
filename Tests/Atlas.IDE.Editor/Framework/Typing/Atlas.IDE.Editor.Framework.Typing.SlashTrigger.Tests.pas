unit Atlas.IDE.Editor.Framework.Typing.SlashTrigger.Tests;

// Tests für die Auslöser der Schnellbefehle und der ///-Gerüste (#399, #88).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSlashTriggerTests = class
  public
    [Test]
    procedure DetectsSlashCommandAfterEnter;
    [Test]
    procedure DetectsDocCommentScaffold;
    /// <summary>#88: je Beschreibung ein leerer Platzhalter, Endposition hinter dem letzten Tag.</summary>
    [Test]
    procedure DocCommentPlaceholdersInDescriptions;
    /// <summary>Antwort im Hintergrund: gilt nur für dieselbe Datei mit unverändertem Text.</summary>
    [Test]
    procedure SlashAnswerOnlyForUnchangedText;
    [Test]
    procedure SlashAsksAgainAfterStaleAnswer;
    /// <summary>Protokollzeile eines Schnellbefehls mit Gesamtzeit, Serverzeit, Versuch und Ausgang.</summary>
    [Test]
    procedure SlashTimingLine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Editor.Framework.Typing.SlashTrigger;

{ TAtlasSlashTriggerTests }

procedure TAtlasSlashTriggerTests.DetectsSlashCommandAfterEnter;
begin
  Assert.AreEqual(Ord(TAtlasSlashKind.Command), Ord(TAtlasSlashTrigger.Detect('  /uses Unit2', '  ')));
  Assert.AreEqual(Ord(TAtlasSlashKind.Command), Ord(TAtlasSlashTrigger.Detect('/try', '')));
  Assert.AreEqual(Ord(TAtlasSlashKind.None), Ord(TAtlasSlashTrigger.Detect('  // Kommentar', '  ')), 'Kommentar');
  Assert.AreEqual(Ord(TAtlasSlashKind.None), Ord(TAtlasSlashTrigger.Detect('  /uses Unit2', '  x')),
    'schon weitergetippt');
  Assert.AreEqual(Ord(TAtlasSlashKind.None), Ord(TAtlasSlashTrigger.Detect('  A := B / C;', '')), 'Division');
  Assert.AreEqual(Ord(TAtlasSlashKind.None), Ord(TAtlasSlashTrigger.Detect('/', '')));
  Assert.AreEqual(#10, TAtlasSlashTrigger.TriggerChar(TAtlasSlashKind.Command));
end;

procedure TAtlasSlashTriggerTests.DetectsDocCommentScaffold;
begin
  Assert.AreEqual(Ord(TAtlasSlashKind.DocComment), Ord(TAtlasSlashTrigger.Detect('', '    ///')));
  Assert.AreEqual(Ord(TAtlasSlashKind.None), Ord(TAtlasSlashTrigger.Detect('', '    ////')));
  Assert.AreEqual(Ord(TAtlasSlashKind.None), Ord(TAtlasSlashTrigger.Detect('', '  x := 1; ///')), 'hinter Code');
  Assert.AreEqual('/', TAtlasSlashTrigger.TriggerChar(TAtlasSlashKind.DocComment));
  Assert.AreEqual(TAtlasSlashTrigger.Key('c:\p\a.pas', 3, TAtlasSlashKind.Command, ' /try'),
    TAtlasSlashTrigger.Key('C:\P\A.pas', 3, TAtlasSlashKind.Command, '/try '));
  Assert.AreNotEqual(TAtlasSlashTrigger.Key('a.pas', 3, TAtlasSlashKind.Command, '/try'),
    TAtlasSlashTrigger.Key('a.pas', 4, TAtlasSlashKind.Command, '/try'));
end;

procedure TAtlasSlashTriggerTests.DocCommentPlaceholdersInDescriptions;
const
  cText = '  /// <summary></summary>'#13#10'  /// <param name="A"></param>'#13#10'  /// <returns></returns>'#13#10;
var
  mExpansion: TAtlasSnippetExpansion;
begin
  mExpansion := TAtlasSlashTrigger.DocCommentExpansion(cText);
  Assert.AreEqual(cText, mExpansion.Text);
  Assert.IsTrue(mExpansion.HasPlaceholders);
  Assert.AreEqual(4, Integer(Length(mExpansion.Stops)));
  Assert.AreEqual(1, mExpansion.Stops[0].Number);
  Assert.AreEqual(Integer(Length('  /// <summary>')), mExpansion.Stops[0].Start);
  Assert.AreEqual(0, mExpansion.Stops[0].Length);
  Assert.AreEqual(2, mExpansion.Stops[1].Number);
  Assert.AreEqual(Pos('"></param>', cText) + 1, mExpansion.Stops[1].Start);
  Assert.AreEqual(3, mExpansion.Stops[2].Number);
  // Ende ohne den abschließenden Zeilenumbruch.
  Assert.AreEqual(0, mExpansion.Stops[3].Number);
  Assert.AreEqual(Integer(Length(cText)) - 2, mExpansion.Stops[3].Start);
  // Ohne leere Beschreibung keine Platzhalter.
  Assert.IsFalse(TAtlasSlashTrigger.DocCommentExpansion('/// <summary>X</summary>').HasPlaceholders);
end;

procedure TAtlasSlashTriggerTests.SlashAnswerOnlyForUnchangedText;
begin
  Assert.IsTrue(TAtlasSlashTrigger.StillValid('C:\P\A.pas', '/try'#13#10, 'c:\p\a.pas', '/try'#13#10));
  Assert.IsFalse(TAtlasSlashTrigger.StillValid('A.pas', '/try'#13#10, 'A.pas', '/try'#13#10'x'), 'weitergetippt');
  Assert.IsFalse(TAtlasSlashTrigger.StillValid('A.pas', '/try'#13#10, 'B.pas', '/try'#13#10), 'andere Datei');
end;

procedure TAtlasSlashTriggerTests.SlashAsksAgainAfterStaleAnswer;
begin
  // Text nach dem Enter geändert (Einrückung): mit dem neuen Stand erneut fragen statt still verwerfen.
  Assert.IsTrue(TAtlasSlashTrigger.RetryAfterStale('C:\P\A.pas', 'c:\p\a.pas', 0));
  Assert.IsTrue(TAtlasSlashTrigger.RetryAfterStale('A.pas', 'A.pas', TAtlasSlashTrigger.cMaxRetries - 1));
  Assert.IsFalse(TAtlasSlashTrigger.RetryAfterStale('A.pas', 'A.pas', TAtlasSlashTrigger.cMaxRetries),
    'nicht endlos');
  Assert.IsFalse(TAtlasSlashTrigger.RetryAfterStale('A.pas', 'B.pas', 0), 'andere Datei');
end;

procedure TAtlasSlashTriggerTests.SlashTimingLine;
begin
  Assert.AreEqual('Schnellbefehl: 4200 ms bis zur Antwort, davon Server 3900 ms, Versuch 2: eingesetzt',
    TAtlasSlashTrigger.TimingText(4200, 3900, 1, 'eingesetzt'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSlashTriggerTests);

end.

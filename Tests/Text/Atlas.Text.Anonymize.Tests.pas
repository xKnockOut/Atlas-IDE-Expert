unit Atlas.Text.Anonymize.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Regeln der Fehlerbericht-Anonymisierung, gemeinsam für Server und Plugin.</summary>
  [TestFixture]
  TTextAnonymizerTests = class
  public
    [Test]
    procedure ReplacesWorkspaceAndOtherPaths;
    [Test]
    procedure ReplacesFileUrisAndJsonEscapes;
    /// <summary>Ein Pfad in Anführungszeichen reicht bis vor das schließende, auch mit Leerzeichen.</summary>
    [Test]
    procedure QuotedPathEndsAtQuote;
    /// <summary>Im Fließtext gehört hinter einem Leerzeichen oder einer Klammer zum Pfad, was bis zum nächsten
    /// Trenner ein Ordnername sein kann.</summary>
    [Test]
    procedure PathWithSpacesInText;
    /// <summary>Ein Dateiname mit Leerzeichen am Ende eines Pfads reicht bis zu seiner Endung.</summary>
    [Test]
    procedure FileNameWithSpacesInText;
    /// <summary>Was sicher nicht zum Pfad gehört, bleibt: Zeilennummer, Meldung, nächste Zeile.</summary>
    [Test]
    procedure TextBehindPathStays;
    /// <summary>Ein Schrägstrich im Satz hinter einem Pfad mit Backslash („und/oder“) ist nicht Teil davon.</summary>
    [Test]
    procedure SlashInTheSentenceIsNoPath;
    /// <summary>Ein Pfad mit Schrägstrichen geht auch hinter einem Leerzeichen mit einem weiter.</summary>
    [Test]
    procedure SlashPathWithSpaces;
    /// <summary>Ordner direkt unter Users ohne weiteren Trenner: Nachname und Name aus der Identität.</summary>
    [Test]
    procedure UserFolderWithSpaceAtTheEnd;
    /// <summary>Unter einem Arbeitsbereich und in einem Nachbarordner mit gleichem Anfang.</summary>
    [Test]
    procedure WorkspacePathWithSpaces;
    /// <summary>Ein gekennzeichneter Pfad wird ganz ersetzt.</summary>
    [Test]
    procedure MarkedPathWithSpaces;
    [Test]
    procedure LongestRootFirst;
    [Test]
    procedure KeepsTimesAndWebUrls;
    [Test]
    procedure ReplacesIdentity;
    [Test]
    procedure ReplacesQuotedValues;
    /// <summary>„Dr.“ im Dateinamen ist kein Satzende (#4348).</summary>
    [Test]
    procedure AbbreviationInFileNameIsNoSentenceEnd;
    /// <summary>„van“, „von“ und „de“ gehören unter \Users\ zum Nachnamen (#4348).</summary>
    [Test]
    procedure NameParticlesBelongToTheSurname;
    /// <summary>Der Benutzername zählt nur als ganzes Wort (#4348).</summary>
    [Test]
    procedure IdentityInsideAWordStays;
    [Test]
    procedure UserNameBeforeUmlaut;
    [Test]
    procedure FenceSafe;
    [Test]
    procedure WorkspaceRootAloneStays;
    [Test]
    procedure RedactsMarkedValues;
    [Test]
    procedure MarkedPathUnderRootAndBareName;
    [Test]
    procedure JsonValuesKeepKeywordsOnly;
    [Test]
    procedure KeywordsAreLowerWordsAndPlatforms;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Anonymize,
  Atlas.Text.LogMarks;

const
  cRoot = 'C:\Projekte\Geheim';

{ TTextAnonymizerTests }

procedure TTextAnonymizerTests.ReplacesWorkspaceAndOtherPaths;
begin
  Assert.AreEqual('Datei <pfad> und <pfad> fehlt',
    TTextAnonymizer.AnonymizePaths('Datei E:\Andere\a.pas und \\server\share\b.inc fehlt', [cRoot], []));
  Assert.AreEqual('<ws>/<datei>.pas', TTextAnonymizer.AnonymizePaths(cRoot + '\src\a.pas', [cRoot + '\'], []));
  Assert.AreEqual('<pfad> und <ws>/<datei>.pas',
    TTextAnonymizer.AnonymizePaths('D:\x\y.dpr und C:/Projekte/Geheim/a.pas', [cRoot], []));
end;

procedure TTextAnonymizerTests.ReplacesFileUrisAndJsonEscapes;
begin
  Assert.AreEqual('<ws>/<datei>.pas', TTextAnonymizer.AnonymizePaths('file:///C%3A/Projekte/Geheim/Main.pas', [cRoot],
    []));
  Assert.AreEqual('"<ws>/<datei>"', TTextAnonymizer.AnonymizePaths('"C:\\Projekte\\Geheim\\src"', [cRoot], []));
  Assert.AreEqual('<pfad>', TTextAnonymizer.AnonymizePaths('file:///d%3A/x/y.pas', [cRoot], []));
end;

procedure TTextAnonymizerTests.QuotedPathEndsAtQuote;
begin
  Assert.AreEqual('Cannot open file "<pfad>".', TTextAnonymizer.AnonymizePaths(
    'Cannot open file "C:\Users\Vorname Nachname\Documents\Kunden.xlsx".', [cRoot], ['Vorname Nachname']));
  Assert.AreEqual('''<pfad>'' fehlt', TTextAnonymizer.AnonymizePaths(
    '''C:\Users\Pat O''Brien\Offene Posten 2024'' fehlt', [], []));
  Assert.AreEqual('„<pfad>“ und `<pfad>`', TTextAnonymizer.AnonymizePaths(
    '„D:\Kunden Nord\Offene Posten“ und `\\server\Ablage Nord\Meine Liste`', [], []));
  Assert.AreEqual('»<pfad>«', TTextAnonymizer.AnonymizePaths('»D:\Kunden«', [], []));
  Assert.AreEqual('"<pfad>', TTextAnonymizer.AnonymizePaths('"D:\Kunden Nord\a.txt'#10, [], []).Trim, 'ohne Ende');
end;

procedure TTextAnonymizerTests.PathWithSpacesInText;
begin
  Assert.AreEqual('Datei <pfad> fehlt', TTextAnonymizer.AnonymizePaths(
    'Datei C:\Program Files\Kunde\x.db fehlt', [], []));
  Assert.AreEqual('(<pfad>)', TTextAnonymizer.AnonymizePaths('(C:\Program Files (x86)\Kunde\x.db)', [], []));
  Assert.AreEqual('<pfad> Zugriff verweigert', TTextAnonymizer.AnonymizePaths(
    'C:\Kunden\Meier, Schulz & Co\Daten [alt]\x.db Zugriff verweigert', [], []));
  Assert.AreEqual('<pfad>', TTextAnonymizer.AnonymizePaths('C:/Users/Vorname Nachname/.gitconfig', [], []));
  Assert.AreEqual('<pfad>', TTextAnonymizer.AnonymizePaths('file:///C:/Users/Vorname Nachname/a.pas', [], []));
  Assert.AreEqual('{"x": "Datei <pfad> fehlt"}', TTextAnonymizer.AnonymizePaths(
    '{"x": "Datei C:\\Users\\Vorname Nachname\\a.db fehlt"}', [], []));
end;

procedure TTextAnonymizerTests.FileNameWithSpacesInText;
begin
  Assert.AreEqual('<pfad> fehlt', TTextAnonymizer.AnonymizePaths('C:\Kunden\Rechnung Meier 2024.xlsx fehlt', [], []));
  Assert.AreEqual('<pfad> fehlt', TTextAnonymizer.AnonymizePaths('C:\Kunden\Rechnung Meier (2).xlsx fehlt', [], []));
  Assert.AreEqual('<pfad> und Main.pas', TTextAnonymizer.AnonymizePaths('C:\Kunden\a.txt und Main.pas', [], []));
  Assert.AreEqual('<pfad> nicht gefunden. Main.pas auch', TTextAnonymizer.AnonymizePaths(
    'C:\Kunden nicht gefunden. Main.pas auch', [], []));
end;

procedure TTextAnonymizerTests.TextBehindPathStays;
begin
  Assert.AreEqual('<pfad>(12) Fehler', TTextAnonymizer.AnonymizePaths('D:\x\Main.pas(12) Fehler', [], []));
  Assert.AreEqual('<pfad>, Zeile 3, 4/5 fertig', TTextAnonymizer.AnonymizePaths('D:\x\a.pas, Zeile 3, 4/5 fertig',
    [], []));
  Assert.AreEqual('<pfad> geladen'#13#10'src\b.pas', TTextAnonymizer.AnonymizePaths(
    'D:\x\y geladen'#13#10'src\b.pas', [], []), 'nächste Zeile');
  Assert.AreEqual('<pfad> 12 Units in 2.5 s', TTextAnonymizer.AnonymizePaths('D:\x\y 12 Units in 2.5 s', [], []));
  Assert.AreEqual('<pfad>;<pfad>;<pfad>', TTextAnonymizer.AnonymizePaths('D:\x;\\server\a;E:\b', [], []));
  Assert.AreEqual('<pfad> (<pfad>) und <pfad>', TTextAnonymizer.AnonymizePaths('D:\x (\\server\a) und E:\b', [], []));
  Assert.AreEqual('<ws>: 3/4 Units', TTextAnonymizer.AnonymizePaths(cRoot + ': 3/4 Units', [cRoot], []));
  Assert.AreEqual('<pfad> dauer=3 art=a/b', TTextAnonymizer.AnonymizePaths('D:\x\y dauer=3 art=a/b', [], []));
  Assert.AreEqual('<pfad> in 12.5ms', TTextAnonymizer.AnonymizePaths('D:\x\y in 12.5ms', [], []));
end;

procedure TTextAnonymizerTests.SlashInTheSentenceIsNoPath;
begin
  Assert.AreEqual('<pfad> lässt sich nicht öffnen und/oder speichern', TTextAnonymizer.AnonymizePaths(
    'C:\Kunden\A.pas lässt sich nicht öffnen und/oder speichern', [], []));
  Assert.AreEqual('<pfad> öffnen und im Menü Datei/Speichern wählen', TTextAnonymizer.AnonymizePaths(
    'D:\x\Main.pas öffnen und im Menü Datei/Speichern wählen', [], []));
  Assert.AreEqual('<pfad> enthält Client/Server Teile', TTextAnonymizer.AnonymizePaths(
    'C:\Proj enthält Client/Server Teile', [], []), 'ohne Endung');
  Assert.AreEqual('Compile <pfad> (Win32/Debug) ok', TTextAnonymizer.AnonymizePaths(
    'Compile C:\Proj\X.dproj (Win32/Debug) ok', [], []), 'Klammer');
end;

procedure TTextAnonymizerTests.SlashPathWithSpaces;
begin
  Assert.AreEqual('<pfad> fehlt', TTextAnonymizer.AnonymizePaths('C:/Kunde Nord/Main.pas fehlt', [], []));
  Assert.AreEqual('<pfad> fehlt', TTextAnonymizer.AnonymizePaths('C:\Kunden/Kunde Nord/Main.pas fehlt', [], []),
    'gemischt');
end;

procedure TTextAnonymizerTests.UserFolderWithSpaceAtTheEnd;
begin
  Assert.AreEqual('<pfad> verweigert', TTextAnonymizer.AnonymizePaths('C:\Users\Vorname Nachname verweigert', [], []));
  Assert.AreEqual('<pfad> verweigert', TTextAnonymizer.AnonymizePaths('C:\Users\vorname nachname verweigert', [],
    ['Vorname Nachname']));
  Assert.AreEqual('<pfad> von <benutzer> und <benutzer>', TTextAnonymizer.AnonymizePaths(
    'D:\Ablage von vorname nachname und Vorname', [], ['Vorname', 'Vorname Nachname']));
end;

procedure TTextAnonymizerTests.WorkspacePathWithSpaces;
begin
  Assert.AreEqual('<ws>/<datei>.pas fehlt', TTextAnonymizer.AnonymizePaths(cRoot + '\Kunde Nord\a.pas fehlt', [cRoot],
    []));
  Assert.AreEqual('"<ws>/<datei>.pas"', TTextAnonymizer.AnonymizePaths('"' + cRoot + '\Kunde Nord\Liste neu.pas"',
    [cRoot], []));
  Assert.AreEqual('<pfad>, <pfad> geladen', TTextAnonymizer.AnonymizePaths(cRoot + ' Nord\a.pas, ' + cRoot +
    '2\Kunde.pas geladen', [cRoot], []));
end;

procedure TTextAnonymizerTests.MarkedPathWithSpaces;
begin
  Assert.AreEqual('<pfad> fehlt', TTextAnonymizer.RedactMarks(TLogMarks.Path('D:\Kunden Nord\Offene Posten') +
    ' fehlt', []));
  Assert.AreEqual('<ws>/<datei>.pas', TTextAnonymizer.RedactMarks(TLogMarks.Path(cRoot + '\Kunde Nord\a b.pas'),
    [cRoot]));
  Assert.AreEqual('<ws>/<datei>.pas fehlt', TTextAnonymizer.AnonymizePaths(TLogMarks.Path(cRoot + '\Kunde.pas') +
    ' fehlt', [cRoot], []));
end;

procedure TTextAnonymizerTests.LongestRootFirst;
begin
  Assert.AreEqual('<ws>/<datei>.pas',
    TTextAnonymizer.AnonymizePaths(cRoot + '\Sub\a.pas', [cRoot, cRoot + '\Sub'], []));
end;

procedure TTextAnonymizerTests.KeepsTimesAndWebUrls;
begin
  Assert.AreEqual('Zeit 10:00:01, http://x.de', // lsp-ignore: security-insecure-http
    TTextAnonymizer.AnonymizePaths('Zeit 10:00:01, http://x.de', [cRoot], [])); // lsp-ignore: security-insecure-http
end;

procedure TTextAnonymizerTests.ReplacesIdentity;
begin
  Assert.AreEqual('Hallo <benutzer>', TTextAnonymizer.AnonymizePaths('Hallo Marco', [], ['marco', 'ab']));
  Assert.AreEqual('ab', TTextAnonymizer.AnonymizePaths('ab', [], ['ab']));
end;

procedure TTextAnonymizerTests.AbbreviationInFileNameIsNoSentenceEnd;
begin
  Assert.AreEqual('<pfad> fehlt', TTextAnonymizer.AnonymizePaths('C:\Daten\Rechnung Dr. Muster.docx fehlt', [], []));
  Assert.AreEqual('<pfad> fehlt', TTextAnonymizer.AnonymizePaths('C:\Daten\Rechnung Prof. Dr. Max Muster.docx fehlt',
    [], []));
  Assert.AreEqual('<pfad> 1. Mahnung an Dr. Muster', TTextAnonymizer.AnonymizePaths(
    'C:\Daten 1. Mahnung an Dr. Muster', [], []), 'ohne Dateiendung dahinter');
  Assert.AreEqual('<pfad> fehlt. Siehe a.pas', TTextAnonymizer.AnonymizePaths('C:\Daten fehlt. Siehe a.pas', [], []),
    'Satzende');
end;

procedure TTextAnonymizerTests.NameParticlesBelongToTheSurname;
begin
  Assert.AreEqual('<pfad> gesperrt', TTextAnonymizer.AnonymizePaths('C:\Users\Jan van Muster gesperrt', [], []));
  Assert.AreEqual('<pfad> gesperrt', TTextAnonymizer.AnonymizePaths('C:\Users\Jan van der Muster gesperrt', [], []));
  Assert.AreEqual('<pfad> gesperrt', TTextAnonymizer.AnonymizePaths('C:\Users\Ana de Muster gesperrt', [], []));
  Assert.AreEqual('<pfad> von hier', TTextAnonymizer.AnonymizePaths('C:\Users\Jan von hier', [], []),
    'kein Name dahinter');
end;

procedure TTextAnonymizerTests.IdentityInsideAWordStays;
begin
  Assert.AreEqual('Maximale Zeit, climax3, <benutzer>: <benutzer>_alt',
    TTextAnonymizer.AnonymizePaths('Maximale Zeit, climax3, Max: max_alt', [], ['max']));
  Assert.AreEqual('<benutzer>, Max Musterhaus', TTextAnonymizer.AnonymizePaths('Max Muster, Max Musterhaus', [],
    ['Max Muster']));
end;

procedure TTextAnonymizerTests.ReplacesQuotedValues;
begin
  Assert.AreEqual('Unit "<wert>" und „<wert>“, don''t',
    TTextAnonymizer.AnonymizeLogLine('Unit "Foo" und „Bar“, don''t', [], []));
  Assert.AreEqual('«<wert>» und ''<wert>''', TTextAnonymizer.ReplaceQuoted('«x» und ''y'''));
  Assert.AreEqual('"<ws>"', TTextAnonymizer.ReplaceQuoted('"<ws>"'));
end;

procedure TTextAnonymizerTests.UserNameBeforeUmlaut;
begin
  // Ein Umlaut gehört zum Wort: Kein Pfad beginnt mitten in "Ärger:\x".
  Assert.AreEqual(#$00C4'C:\x', TTextAnonymizer.AnonymizePaths(#$00C4'C:\x', [], []));
  // Apostroph nach Umlaut ist ein Apostroph im Wort, kein Anführungszeichen.
  Assert.AreEqual('Gr'#$00FC#$00DF'''e ''<wert>''', TTextAnonymizer.ReplaceQuoted('Gr'#$00FC#$00DF'''e ''x'''));
end;

procedure TTextAnonymizerTests.FenceSafe;
begin
  Assert.AreEqual('a ` ` ` b', TTextAnonymizer.FenceSafe('a ``` b'));
end;

procedure TTextAnonymizerTests.WorkspaceRootAloneStays;
begin
  Assert.AreEqual('Ordner <ws> geladen', TTextAnonymizer.AnonymizePaths('Ordner ' + cRoot + ' geladen', [cRoot], []));
  // Unterordner und Dateiname verraten das Projekt (#1478): nur die Endung bleibt.
  Assert.AreEqual('<ws>/<datei>.dproj, <ws>/<datei>', TTextAnonymizer.AnonymizePaths(cRoot +
    '\Kunden\Kunden.dproj, ' + cRoot + '\Kunden\Daten', [cRoot], []));
end;

procedure TTextAnonymizerTests.RedactsMarkedValues;
begin
  Assert.AreEqual('Typ <name> fehlt: <text>', TTextAnonymizer.AnonymizeLogLine('Typ ' + TLogMarks.Name('TKunde') +
    ' fehlt: ' + TLogMarks.Text('Kunde.Speichern ist nil'), [cRoot], []));
  Assert.AreEqual('Typ <name>', TTextAnonymizer.RedactMarks('Typ ' + TLogMarks.Name('TKunde'), []));
end;

procedure TTextAnonymizerTests.MarkedPathUnderRootAndBareName;
begin
  Assert.AreEqual('<ws>/<datei>.pas', TTextAnonymizer.RedactMarks(TLogMarks.Path(cRoot + '\Kunde.pas'), [cRoot]));
  Assert.AreEqual('<pfad>', TTextAnonymizer.RedactMarks(TLogMarks.Path('D:\Andere\Kunde.pas'), [cRoot]));
  Assert.AreEqual('<datei>.pas', TTextAnonymizer.RedactMarks(TLogMarks.Path('Kunde.pas'), [cRoot]));
  Assert.AreEqual('<datei>', TTextAnonymizer.RedactMarks(TLogMarks.Path('Kunden'), [cRoot]));
end;

procedure TTextAnonymizerTests.JsonValuesKeepKeywordsOnly;
var
  mText: string;
begin
  mText := TTextAnonymizer.AnonymizeJsonValues('{"logLevel": "warning", "rules": {"unused-unit": "off"}, ' +
    '"exclude": ["Kunden.Daten", "**/Generiert/*.pas"], "project": "Kunden.dproj", "count": 3, "on": true, ' +
    '"config": "Release"}');
  Assert.Contains(mText, '"warning"');
  Assert.Contains(mText, '"unused-unit"');
  Assert.Contains(mText, '"off"');
  Assert.Contains(mText, '"Release"');
  Assert.Contains(mText, '3');
  Assert.Contains(mText, 'true');
  Assert.IsFalse(mText.Contains('Kunden'), 'Unit- und Projektnamen');
  Assert.IsFalse(mText.Contains('Generiert'), 'Muster mit Ordnernamen');
  Assert.AreEqual('{}', TTextAnonymizer.AnonymizeJsonValues('kein JSON'));
end;

procedure TTextAnonymizerTests.KeywordsAreLowerWordsAndPlatforms;
begin
  Assert.IsTrue(TTextAnonymizer.IsKeyword('unused-unit'));
  Assert.IsTrue(TTextAnonymizer.IsKeyword('editor.font_size'));
  Assert.IsTrue(TTextAnonymizer.IsKeyword('1.2.0'));
  Assert.IsTrue(TTextAnonymizer.IsKeyword('Win64'));
  Assert.IsTrue(TTextAnonymizer.IsKeyword(''));
  // Schon ersetzt (SettingsWithoutPaths des Plugins) bleibt ersetzt.
  Assert.IsTrue(TTextAnonymizer.IsKeyword('<pfad>'));
  Assert.IsFalse(TTextAnonymizer.IsKeyword('<Kunden>'));
  Assert.IsFalse(TTextAnonymizer.IsKeyword('Kunden'));
  Assert.IsFalse(TTextAnonymizer.IsKeyword('kunden--daten'));
  Assert.IsFalse(TTextAnonymizer.IsKeyword('kunden-'));
  Assert.IsFalse(TTextAnonymizer.IsKeyword('src/kunden'));
  Assert.IsFalse(TTextAnonymizer.IsKeyword('https://firma.example'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextAnonymizerTests);

end.

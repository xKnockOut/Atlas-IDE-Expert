/// <summary>Tests für Erwähnungen mit „@anmeldename“ (#2461).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.UserMentions.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Wer in einem Text gemeint ist.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasUserMentionsTests = class
  public
    /// <summary>Anmeldename am Anfang, mitten im Satz und am Satzende, ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure FindsLogin;
    /// <summary>Längere Namen, E-Mail-Adressen und Namen ohne „@“ sind keine Erwähnung.</summary>
    [Test]
    procedure IgnoresOtherNames;
    /// <summary>In Codeblöcken, Backticks und Adressen zählt der Name nicht, im Text davor und danach schon.
    /// </summary>
    [Test]
    procedure IgnoresCode;
    /// <summary>Eine Adresse, die für sich steht oder ihr eigener Linktext ist, erwähnt niemanden; Text daneben schon.
    /// </summary>
    [Test]
    procedure IgnoresPlainAddresses;
    /// <summary>In Listen, Zitaten, Überschriften, Tabellen und Linktexten zählt der Name.</summary>
    [Test]
    procedure FindsLoginInEveryTextBlock;
    /// <summary>Anmeldenamen mit Punkt, Unterstrich, Bindestrich oder als E-Mail-Adresse.</summary>
    [Test]
    procedure FindsLoginWithSigns;
    /// <summary>Ohne Anmeldename oder Text nie.</summary>
    [Test]
    procedure EmptyLoginNever;
    /// <summary>Ein bearbeiteter Text zählt nur, wenn die Erwähnung neu ist.</summary>
    [Test]
    procedure AddedOnlyWhenNew;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.UserMentions;

{ TAtlasUserMentionsTests }

procedure TAtlasUserMentionsTests.FindsLogin;
begin
  Assert.IsTrue(TAtlasUserMentions.Has('@anna kannst du schauen?', 'anna'));
  Assert.IsTrue(TAtlasUserMentions.Has('Hallo @Anna, bitte.', 'anna'));
  Assert.IsTrue(TAtlasUserMentions.Has('Das weiß (@anna).', ' ANNA '));
  Assert.IsTrue(TAtlasUserMentions.Has('Frag bitte @anna.', 'anna'), 'Satzende');
  Assert.IsTrue(TAtlasUserMentions.Has('Frag @annabell oder @anna', 'anna'), 'erst der zweite Treffer');
end;

procedure TAtlasUserMentionsTests.IgnoresOtherNames;
begin
  Assert.IsFalse(TAtlasUserMentions.Has('Frag @annabell.', 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Has('Frag @anna.b und @anna-lena, @anna_b', 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Has('Mail an info@anna oder x@anna.example', 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Has('Frag @anna@example.org', 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Has('anna weiß das, @ anna auch', 'anna'));
end;

procedure TAtlasUserMentionsTests.IgnoresCode;
begin
  Assert.IsFalse(TAtlasUserMentions.Has('Siehe `@anna` im Quelltext', 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Has('Siehe'#10#10'```'#10'@anna'#10'```'#10, 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Has('Siehe'#13#10#13#10'```pascal'#13#10'X := @anna;'#13#10'```', 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Has('Siehe [Seite](https://beispiel.de/@anna)', 'anna'));
  Assert.IsTrue(TAtlasUserMentions.Has('`@anna` meint @anna', 'anna'));
  Assert.IsTrue(TAtlasUserMentions.Has('```'#10'@anna'#10'```'#10#10'@anna: siehe oben', 'anna'));
end;

procedure TAtlasUserMentionsTests.IgnoresPlainAddresses;
begin
  Assert.IsFalse(TAtlasUserMentions.Has('Siehe https://medium.com/@anna/artikel', 'anna'), 'nackt');
  Assert.IsFalse(TAtlasUserMentions.Has('Siehe HTTPS://medium.com/@anna.', 'anna'), 'nackt am Satzende');
  Assert.IsFalse(TAtlasUserMentions.Has('Siehe <https://medium.com/@anna>', 'anna'), 'in spitzen Klammern');
  Assert.IsFalse(TAtlasUserMentions.Has('[https://medium.com/@anna](https://medium.com/@anna)', 'anna'), 'Linktext');
  Assert.IsFalse(TAtlasUserMentions.Has('[](https://medium.com/@anna)', 'anna'), 'ohne Linktext');
  Assert.IsTrue(TAtlasUserMentions.Has('@anna: https://medium.com/@anna/artikel', 'anna'), 'Text davor');
  Assert.IsTrue(TAtlasUserMentions.Has('https://medium.com/@ben gefällt @anna', 'anna'), 'Text danach');
end;

procedure TAtlasUserMentionsTests.FindsLoginInEveryTextBlock;
begin
  Assert.IsTrue(TAtlasUserMentions.Has('- eins'#10'- zwei, @anna', 'anna'), 'Liste');
  Assert.IsTrue(TAtlasUserMentions.Has('> @anna schrieb', 'anna'), 'Zitat');
  Assert.IsTrue(TAtlasUserMentions.Has('# Für @anna', 'anna'), 'Überschrift');
  Assert.IsTrue(TAtlasUserMentions.Has('| Wer | Was |'#10'|---|---|'#10'| @anna | Test |', 'anna'), 'Tabelle');
  Assert.IsTrue(TAtlasUserMentions.Has('[@anna](https://beispiel.de/users/anna) bitte', 'anna'), 'Link');
  Assert.IsTrue(TAtlasUserMentions.Has('**@anna** bitte', 'anna'), 'fett');
end;

procedure TAtlasUserMentionsTests.FindsLoginWithSigns;
begin
  Assert.IsTrue(TAtlasUserMentions.Has('Frag @anna_b_c.', 'anna_b_c'));
  Assert.IsTrue(TAtlasUserMentions.Has('Frag @anna.muster.', 'anna.muster'));
  Assert.IsTrue(TAtlasUserMentions.Has('Frag @anna-lena!', 'anna-lena'));
  Assert.IsTrue(TAtlasUserMentions.Has('Frag @anna@example.org bitte', 'anna@example.org'));
end;

procedure TAtlasUserMentionsTests.EmptyLoginNever;
begin
  Assert.IsFalse(TAtlasUserMentions.Has('@ und @anna', ''));
  Assert.IsFalse(TAtlasUserMentions.Has('@ und @anna', '  '));
  Assert.IsFalse(TAtlasUserMentions.Has('', 'anna'));
end;

procedure TAtlasUserMentionsTests.AddedOnlyWhenNew;
begin
  Assert.IsTrue(TAtlasUserMentions.Added('Text', 'Text für @anna', 'anna'));
  Assert.IsTrue(TAtlasUserMentions.Added('', '@anna', 'anna'));
  Assert.IsFalse(TAtlasUserMentions.Added('@anna: alt', '@anna: neu', 'anna'), 'schon erwähnt');
  Assert.IsFalse(TAtlasUserMentions.Added('@anna', 'Text', 'anna'), 'entfernt');
end;

end.

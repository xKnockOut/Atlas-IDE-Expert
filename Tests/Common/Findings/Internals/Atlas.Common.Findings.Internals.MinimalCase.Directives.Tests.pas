unit Atlas.Common.Findings.Internals.MinimalCase.Directives.Tests;

// Namen und Dateien in den Direktiven des Minimalfalls (#2604): was ein Name ist, neutrale Symbole und Dateinamen,
// freier Text hinter {$ENDIF}, Vergleich ohne Namen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMinimalCaseDirectivesTests = class
  public
    /// <summary>Alle Direktiven mit Symbol, in beiden Schreibweisen und ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure RenamesOwnSymbolsEverywhereAlike;
    /// <summary>Defined(…) in {$IF} und {$ELSEIF}; Funktionen, Konstanten und Zahlen des Compilers bleiben.</summary>
    [Test]
    procedure RenamesSymbolsInExpressions;
    /// <summary>Symbole von Compiler, Build-Konfiguration und RTL bleiben.</summary>
    [Test]
    [TestCase('Plattform', '{$IFDEF MSWINDOWS}{$ELSEIF Defined(Win64) and not Defined(CPUX64)}')]
    [TestCase('Version', '{$IFDEF VER360}{$IF CompilerVersion >= 36.0}{$IF RTLVersion111}')]
    [TestCase('Konfiguration', '{$ifdef debug}{$IFNDEF RELEASE}{$IFDEF FRAMEWORK_VCL}')]
    [TestCase('Schalter', '{$IFOPT R+}{$I+}{$I-}{$R-}{$L+}{$RANGECHECKS ON}{$WARN SYMBOL_PLATFORM OFF}')]
    [TestCase('Platzhalter', '{$R *.dfm}(*$R *.res*)')]
    [TestCase('Code', 'if A then B {$ELSE} C {$ENDIF}')]
    [TestCase('Leer', '{$IFDEF}{$I}{$}')]
    procedure KeepsKnownNames(const AText: string);
    /// <summary>Dateinamen ohne Ordner, mit Endung; gleiche Dateien gleich, mit und ohne Hochkommas.</summary>
    [Test]
    procedure RenamesFiles;
    /// <summary>Kommentar und Zeichenkette mit dem Aussehen einer Direktive bleiben, der Text dazwischen auch.
    /// </summary>
    [Test]
    procedure ChangesOnlyDirectives;
    /// <summary>Ein zweiter Lauf ändert nichts mehr.</summary>
    [Test]
    procedure RenamingAgainChangesNothing;
    /// <summary>Hinter {$ELSE}, {$ENDIF}, {$IFEND} und hinter dem Symbol steht freier Text.</summary>
    [Test]
    procedure DropsRemarks;
    /// <summary>Bezeichner aus dem Code nennt Parts, ersetzt sie aber nicht.</summary>
    [Test]
    procedure FindsIdentifiersOfTheCode;
    /// <summary>Masked ist gleich bei anderen Namen und verschieden bei anderer Direktive.</summary>
    [Test]
    procedure MaskedComparesWithoutNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Internals.MinimalCase.Directives;

{ TMinimalCaseDirectivesTests }

procedure TMinimalCaseDirectivesTests.RenamesOwnSymbolsEverywhereAlike;
begin
  Assert.AreEqual('{$DEFINE SYMBOL1}{$IFDEF SYMBOL1}(*$ifndef  SYMBOL2 *){$UNDEF SYMBOL1}{$IFDEF SYMBOL2}',
    TMinimalCaseDirectives.Rename('{$DEFINE KUNDE_MEIER}{$IFDEF Kunde_Meier}(*$ifndef  Lohn *)' +
    '{$UNDEF kunde_meier}{$IFDEF LOHN}'));
end;

procedure TMinimalCaseDirectivesTests.RenamesSymbolsInExpressions;
begin
  Assert.AreEqual('{$IF Defined(SYMBOL1) and not defined( SYMBOL2 ) or Defined(WIN32)}' +
    '{$ELSEIF (CompilerVersion >= 36.0) and Defined(SYMBOL1)}{$IFDEF SYMBOL2}',
    TMinimalCaseDirectives.Rename('{$IF Defined(KUNDE) and not defined( Lohn ) or Defined(WIN32)}' +
    '{$ELSEIF (CompilerVersion >= 36.0) and Defined(Kunde)}{$IFDEF LOHN}'));
end;

procedure TMinimalCaseDirectivesTests.KeepsKnownNames(const AText: string);
begin
  Assert.AreEqual(AText, TMinimalCaseDirectives.Rename(AText));
end;

procedure TMinimalCaseDirectivesTests.RenamesFiles;
begin
  Assert.AreEqual('{$I File1.inc}{$INCLUDE ''File1.inc''}(*$i File2*){$R ''File3.res'' ''File3.rc''}' +
    '{$RESOURCE File4.res}{$L File5.obj}{$LINK File5.obj}',
    TMinimalCaseDirectives.Rename('{$I ..\Meier\Kunde.inc}{$INCLUDE ''../meier/KUNDE.inc''}(*$i Lohn*)' +
    '{$R ''Bild Meier.res'' ''Bild Meier.rc''}{$RESOURCE Meier\*.res}{$L Alt.obj}{$LINK alt.obj}'));
end;

procedure TMinimalCaseDirectivesTests.ChangesOnlyDirectives;
begin
  Assert.AreEqual('KUNDE := ''{$IFDEF KUNDE}''; // {$IFDEF KUNDE}'#13#10'{$IFDEF SYMBOL1}'#13#10'Kunde;',
    TMinimalCaseDirectives.Rename('KUNDE := ''{$IFDEF KUNDE}''; // {$IFDEF KUNDE}'#13#10'{$IFDEF KUNDE}'#13#10 +
    'Kunde;'));
end;

procedure TMinimalCaseDirectivesTests.RenamingAgainChangesNothing;
var
  mText: string;
begin
  mText := TMinimalCaseDirectives.Rename('{$IFDEF KUNDE}{$I Kunde.inc}{$ENDIF}{$IF Defined(LOHN)}{$R Lohn.res}');
  Assert.AreEqual(mText, TMinimalCaseDirectives.Rename(mText));
end;

procedure TMinimalCaseDirectivesTests.DropsRemarks;

  procedure Check(const AExpected, ADirective: string);
  begin
    Assert.AreEqual(AExpected, TMinimalCaseDirectives.WithoutRemark(ADirective));
  end;

begin
  Check('{$ENDIF}', '{$ENDIF KUNDE}');
  Check('{$ELSE}', '{$ELSE nicht KUNDE}');
  Check('(*$IFEND*)', '(*$IFEND Kunde Meier*)');
  Check('{$IFDEF KUNDE}', '{$IFDEF KUNDE nur Meier}');
  Check('{$IFOPT R+}', '{$IFOPT R+ Meier}');
  Check('{$IFDEF  KUNDE }', '{$IFDEF  KUNDE }');
  Check('{$ENDIF }', '{$ENDIF }');
  Check('{$ELSEIF Defined(KUNDE)}', '{$ELSEIF Defined(KUNDE)}');
end;

procedure TMinimalCaseDirectivesTests.FindsIdentifiersOfTheCode;

  procedure Check(const ANames, ADirective: string);
  var
    mPart: TMinimalCaseDirectivePart;
    mNames: string;
  begin
    mNames := '';
    for mPart in TMinimalCaseDirectives.Parts(ADirective) do
    begin
      Assert.IsTrue(mPart.Kind = TMinimalCaseDirectivePartKind.Identifier, ADirective);
      Assert.AreEqual(mPart.Text, Copy(ADirective, mPart.Offset + 1, Length(mPart.Text)));
      mNames := mNames + mPart.Text + ' ';
    end;
    Assert.AreEqual(ANames, Trim(mNames));
    Assert.AreEqual(ADirective, TMinimalCaseDirectives.Rename(ADirective));
  end;

begin
  Check('TKunde cMeier', '{$IF Declared(TKunde) and (cMeier > 4)}');
  Check('TKunde', '{$NODEFINE TKunde}');
  Check('TKunde', '(*$OBJTYPENAME TKunde ''BKunde''*)');
  Check('Kunde Lohn', '{$NOINCLUDE Kunde.Lohn}');
end;

procedure TMinimalCaseDirectivesTests.MaskedComparesWithoutNames;
begin
  Assert.AreEqual(TMinimalCaseDirectives.Masked('{$IF Defined(KUNDE) and Declared(TKunde)}'),
    TMinimalCaseDirectives.Masked('{$IF Defined(SYMBOL1) and Declared(TA)}'));
  Assert.AreEqual(TMinimalCaseDirectives.Masked('{$I ''Kunde.inc''}'),
    TMinimalCaseDirectives.Masked('{$I ''File1.inc''}'));
  Assert.AreNotEqual(TMinimalCaseDirectives.Masked('{$IFDEF KUNDE}'),
    TMinimalCaseDirectives.Masked('{$IFNDEF KUNDE}'));
  Assert.AreNotEqual(TMinimalCaseDirectives.Masked('{$IFDEF WIN32}'),
    TMinimalCaseDirectives.Masked('{$IFDEF WIN64}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMinimalCaseDirectivesTests);

end.

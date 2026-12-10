unit Atlas.Common.Pascal.VersionBranches.Tests;

// Veraltete Versionszweige (#574): Auswertung je Compilerversion, Auflösen mit Golden-Texten, ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TVersionBranchesTests = class
  public
    [Test]
    procedure CompilerVersionBelowTwentyKeepsTheElsePart;
    [Test]
    procedure UnicodeKeepsTheFirstPart;
    [Test]
    procedure OrWithUnknownSymbolStays;
    [Test]
    procedure AndWithUnknownSymbolIsAlwaysFalse;
    [Test]
    procedure MinimumDecidesWhichComparisonIsObsolete;
    [Test]
    procedure OldVersionSymbolBlockFallsAway;
    [Test]
    procedure IfdefNotUnicodeKeepsTheElsePart;
    [Test]
    procedure ElseIfChainPicksTheOnlyPossiblePart;
    [Test]
    procedure NestedInnerBranchIsResolvedInsideAnUnknownOuterOne;
    [Test]
    procedure NestedObsoleteBranchesResolveTogether;
    [Test]
    procedure InlineBranchesAreResolvedInPlace;
    [Test]
    procedure FutureVersionsKeepOpenEndedComparisons;
    [Test]
    procedure ExactVersionSymbolStaysWhenSeveralVersionsAreSupported;
    [Test]
    procedure UnknownPartsLeaveTheBranchAlone;
    [Test]
    procedure UpdateConstantOfTheMinimumStaysOpen;
    [Test]
    procedure UnbalancedDirectivesAreIgnored;
    [Test]
    procedure DirectiveTextInStringsAndCommentsIsNotABranch;
    [Test]
    procedure PositionsOfOpeningAndBlock;
    [Test]
    procedure LineBreaksOfTheTextStay;
    [Test]
    procedure TooManyUnknownSymbolsStayUnresolved;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.DelphiVersions.Supported,
  Atlas.Common.Pascal.VersionBranches;

const
  cLf = #10;
  cCrLf = #13#10;

function Delphi12: TArray<Double>;
begin
  Result := TSupportedVersions.Samples(TSupportedVersions.CompilerVersionOf('12'));
end;

function Delphi104: TArray<Double>;
begin
  Result := TSupportedVersions.Samples(TSupportedVersions.CompilerVersionOf('10.4'));
end;

function Lines(const ALines: array of string): string;
var
  mLine: string;
begin
  Result := '';
  for mLine in ALines do
  begin
    Result := Result + mLine + cLf;
  end;
end;

procedure TVersionBranchesTests.CompilerVersionBelowTwentyKeepsTheElsePart;
begin
  Assert.AreEqual(Lines(['procedure A;', '  B;', 'end;']),
    TVersionBranches.Resolve(Lines(['procedure A;', '{$IF CompilerVersion < 20}', '  A;', '{$ELSE}', '  B;', '{$IFEND}',
      'end;']), Delphi12));
end;

procedure TVersionBranchesTests.UnicodeKeepsTheFirstPart;
begin
  Assert.AreEqual(Lines(['  A;']),
    TVersionBranches.Resolve(Lines(['{$IFDEF UNICODE}', '  A;', '{$ELSE}', '  B;', '{$ENDIF}']), Delphi12));
end;

procedure TVersionBranchesTests.OrWithUnknownSymbolStays;
var
  mText: string;
begin
  mText := Lines(['{$IF (CompilerVersion < 20) or Defined(MYLIB)}', '  A;', '{$IFEND}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12));
  Assert.AreEqual(0, Integer(Length(TVersionBranches.Find(mText, Delphi12))));
end;

procedure TVersionBranchesTests.AndWithUnknownSymbolIsAlwaysFalse;
begin
  Assert.AreEqual('', TVersionBranches.Resolve(Lines(['{$IF (CompilerVersion < 20) and Defined(MYLIB)}', '  A;',
    '{$IFEND}']), Delphi12));
end;

procedure TVersionBranchesTests.MinimumDecidesWhichComparisonIsObsolete;
var
  mText: string;
begin
  mText := Lines(['{$IF CompilerVersion >= 35}', '  A;', '{$IFEND}']);
  // Ab Delphi 10.4 gilt Version 34 noch: die Bedingung ist nicht immer wahr.
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi104));
  // Ab Delphi 12 ist sie es.
  Assert.AreEqual(Lines(['  A;']), TVersionBranches.Resolve(mText, Delphi12));
  Assert.AreEqual('', TVersionBranches.Resolve(Lines(['{$IF CompilerVersion < 34}', '  A;', '{$IFEND}']), Delphi104));
end;

procedure TVersionBranchesTests.OldVersionSymbolBlockFallsAway;
begin
  Assert.AreEqual(Lines(['A;', 'C;']),
    TVersionBranches.Resolve(Lines(['A;', '{$IFDEF VER150}', 'B;', '{$ENDIF}', 'C;']), Delphi12));
end;

procedure TVersionBranchesTests.IfdefNotUnicodeKeepsTheElsePart;
begin
  Assert.AreEqual(Lines(['  B;']),
    TVersionBranches.Resolve(Lines(['{$IFNDEF UNICODE}', '  A;', '{$ELSE}', '  B;', '{$ENDIF}']), Delphi12));
end;

procedure TVersionBranchesTests.ElseIfChainPicksTheOnlyPossiblePart;
begin
  Assert.AreEqual(Lines(['  Y;']),
    TVersionBranches.Resolve(Lines(['{$IF CompilerVersion < 20}', '  X;', '{$ELSEIF CompilerVersion < 30}', '  W;',
      '{$ELSE}', '  Y;', '{$IFEND}']), Delphi12));
  // Auch ab Delphi 10.4 gewinnt der {$ELSE}-Teil für jede unterstützte Version.
  Assert.AreEqual(Lines(['  Y;']),
    TVersionBranches.Resolve(Lines(['{$IF CompilerVersion < 20}', '  X;', '{$ELSEIF CompilerVersion < 30}', '  W;',
      '{$ELSE}', '  Y;', '{$IFEND}']), Delphi104));
  // Eine Bedingung, die in den unterstützten Versionen wechselt, bleibt.
  Assert.AreEqual(0, Integer(Length(TVersionBranches.Find(Lines(['{$IF CompilerVersion < 36}', '  X;', '{$ELSE}',
    '  Y;', '{$IFEND}']), Delphi104))));
end;

procedure TVersionBranchesTests.NestedInnerBranchIsResolvedInsideAnUnknownOuterOne;
var
  mBranches: TArray<TObsoleteBranch>;
  mText: string;
begin
  mText := Lines(['{$IFDEF MSWINDOWS}', '{$IFDEF UNICODE}', '  U;', '{$ELSE}', '  A;', '{$ENDIF}', '{$ENDIF}']);
  Assert.AreEqual(Lines(['{$IFDEF MSWINDOWS}', '  U;', '{$ENDIF}']), TVersionBranches.Resolve(mText, Delphi12));
  mBranches := TVersionBranches.Find(mText, Delphi12);
  Assert.AreEqual(1, Integer(Length(mBranches)), 'nur der innere');
  Assert.AreEqual('UNICODE', mBranches[0].Condition);
  Assert.IsFalse(mBranches[0].Nested);
  Assert.AreEqual(Lines(['  U;']), mBranches[0].Replacement);
end;

procedure TVersionBranchesTests.NestedObsoleteBranchesResolveTogether;
var
  mBranches: TArray<TObsoleteBranch>;
  mText: string;
begin
  mText := Lines(['{$IFDEF UNICODE}', '{$IF CompilerVersion < 20}', '  X;', '{$ELSE}', '  Y;', '{$IFEND}', '  Z;',
    '{$ELSE}', '  OLD;', '{$ENDIF}']);
  Assert.AreEqual(Lines(['  Y;', '  Z;']), TVersionBranches.Resolve(mText, Delphi12));
  mBranches := TVersionBranches.Find(mText, Delphi12);
  Assert.AreEqual(2, Integer(Length(mBranches)));
  Assert.AreEqual('UNICODE', mBranches[0].Condition);
  Assert.IsFalse(mBranches[0].Nested);
  Assert.AreEqual(Lines(['  Y;', '  Z;']), mBranches[0].Replacement, 'der äußere löst den inneren mit auf');
  Assert.AreEqual('CompilerVersion < 20', mBranches[1].Condition);
  Assert.IsTrue(mBranches[1].Nested);
  Assert.AreEqual(Lines(['  Y;']), mBranches[1].Replacement);
end;

procedure TVersionBranchesTests.InlineBranchesAreResolvedInPlace;
begin
  Assert.AreEqual('var S: string;',
    TVersionBranches.Resolve('var S: {$IFDEF UNICODE}string{$ELSE}AnsiString{$ENDIF};', Delphi12));
  Assert.AreEqual('A; B;', TVersionBranches.Resolve('A; {$IFDEF VER150}X;{$ENDIF}B;', Delphi12));
end;

procedure TVersionBranchesTests.FutureVersionsKeepOpenEndedComparisons;
var
  mText: string;
begin
  // Atlas kennt keine Version über 37; trotzdem ist "kleiner 40" nicht für alle Versionen wahr.
  mText := Lines(['{$IF CompilerVersion < 40}', '  A;', '{$IFEND}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12));
  Assert.AreEqual(Lines(['  A;']), TVersionBranches.Resolve(Lines(['{$IF CompilerVersion >= 20}', '  A;',
    '{$IFEND}']), Delphi12), 'nach oben offen und immer wahr');
end;

procedure TVersionBranchesTests.ExactVersionSymbolStaysWhenSeveralVersionsAreSupported;
var
  mText: string;
begin
  mText := Lines(['{$IFDEF VER360}', '  A;', '{$ENDIF}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12));
end;

procedure TVersionBranchesTests.UnknownPartsLeaveTheBranchAlone;
var
  mText: string;
begin
  mText := Lines(['{$IF Declared(TFoo)}', '  A;', '{$IFEND}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'Declared');
  mText := Lines(['{$IFOPT R+}', '  A;', '{$ENDIF}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'IFOPT');
  mText := Lines(['{$IF SizeOf(Pointer) = 8}', '  A;', '{$IFEND}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'Plattform');
  mText := Lines(['{$IFDEF DEBUG}', '  A;', '{$ELSE}', '  B;', '{$ENDIF}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'eigenes Symbol');
  mText := Lines(['{$IF CompilerVersion <}', '  A;', '{$IFEND}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'Syntaxfehler');
end;

procedure TVersionBranchesTests.UpdateConstantOfTheMinimumStaysOpen;
var
  mText: string;
begin
  // Delphi 12.0 kennt RTLVersion122 nicht: Ab Delphi 12 als Minimum bleibt der Zweig stehen, ab 13 ist er immer wahr.
  mText := Lines(['{$IF Declared(RTLVersion122) or (CompilerVersion >= 37.0)}', '  A;', '{$IFEND}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'Delphi 12');
  Assert.AreEqual(Lines(['  A;']),
    TVersionBranches.Resolve(mText, TSupportedVersions.Samples(TSupportedVersions.CompilerVersionOf('13'))),
    'Delphi 13');
end;

procedure TVersionBranchesTests.UnbalancedDirectivesAreIgnored;
var
  mText: string;
begin
  mText := Lines(['A;', '{$ENDIF}', '{$ELSE}', 'B;']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'schließende ohne öffnende');
  mText := Lines(['{$IFDEF UNICODE}', 'A;']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'nie geschlossen');
  mText := Lines(['{$IFDEF UNICODE}', '{$IFDEF VER150}', 'X;', '{$ENDIF}', 'A;']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12), 'äußerer nie geschlossen');
end;

procedure TVersionBranchesTests.DirectiveTextInStringsAndCommentsIsNotABranch;
var
  mText: string;
begin
  mText := Lines(['S := ''{$IFDEF VER150}'';', '// {$IFDEF VER150}', '{ {$IFDEF VER150} }', 'X;']);
  Assert.AreEqual(0, Integer(Length(TVersionBranches.Find(mText, Delphi12))));
end;

procedure TVersionBranchesTests.PositionsOfOpeningAndBlock;
var
  mBranches: TArray<TObsoleteBranch>;
begin
  mBranches := TVersionBranches.Find(Lines(['A;', '  {$IFDEF UNICODE}', 'B;', '  {$ELSE}', 'C;', '  {$ENDIF}', 'D;']),
    Delphi12);
  Assert.AreEqual(1, Integer(Length(mBranches)));
  // Die Befundstelle ist die Direktive selbst.
  Assert.AreEqual(1, mBranches[0].Opening.StartPos.Line);
  Assert.AreEqual(2, mBranches[0].Opening.StartPos.Character);
  Assert.AreEqual(18, mBranches[0].Opening.EndPos.Character);
  // Der Block geht über die ganzen Zeilen der Direktiven.
  Assert.AreEqual(1, mBranches[0].Block.StartPos.Line);
  Assert.AreEqual(0, mBranches[0].Block.StartPos.Character);
  Assert.AreEqual(6, mBranches[0].Block.EndPos.Line);
  Assert.AreEqual(0, mBranches[0].Block.EndPos.Character);
  Assert.AreEqual(0, mBranches[0].Kept);
  Assert.AreEqual(Lines(['B;']), mBranches[0].Replacement);
end;

procedure TVersionBranchesTests.LineBreaksOfTheTextStay;
begin
  Assert.AreEqual('A;' + cCrLf + 'C;' + cCrLf,
    TVersionBranches.Resolve('A;' + cCrLf + '{$IFDEF VER150}' + cCrLf + 'B;' + cCrLf + '{$ENDIF}' + cCrLf + 'C;' + cCrLf,
      Delphi12));
  Assert.AreEqual('  B;' + cCrLf,
    TVersionBranches.Resolve('{$IF CompilerVersion < 20}' + cCrLf + '  A;' + cCrLf + '{$ELSE}' + cCrLf + '  B;' + cCrLf +
      '{$IFEND}' + cCrLf, Delphi12));
end;

procedure TVersionBranchesTests.TooManyUnknownSymbolsStayUnresolved;
var
  mText: string;
begin
  // Fünf unbekannte Symbole: 32 Belegungen je Version werden nicht durchgespielt.
  mText := Lines(['{$IF (CompilerVersion < 20) and (Defined(A) or Defined(B) or Defined(C) or Defined(D) or ' +
    'Defined(E))}', '  X;', '{$IFEND}']);
  Assert.AreEqual(mText, TVersionBranches.Resolve(mText, Delphi12));
end;

end.

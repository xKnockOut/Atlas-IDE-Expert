unit Atlas.Common.Pascal.SystemIntrinsics.Tests;

// #880: Liste der Bezeichner der Unit System ohne Quelltext (Assigned, SetLength, Integer ...).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSystemIntrinsicsTests = class
  public
    [Test]
    procedure ListKnowsRoutinesTypesAndOverloads;
    [Test]
    procedure EnglishTextsFollowLanguage;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SystemIntrinsics;

{ TSystemIntrinsicsTests }

procedure TSystemIntrinsicsTests.ListKnowsRoutinesTypesAndOverloads;
var
  mFound: TArray<TSystemIntrinsic>;
begin
  mFound := TSystemIntrinsics.Find('inc');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual(1, mFound[0].MinArgs);
  Assert.AreEqual(1, mFound[0].MaxArgs);
  Assert.AreEqual(2, mFound[1].MaxArgs);
  mFound := TSystemIntrinsics.Find('SetLength');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(2, mFound[0].MinArgs);
  mFound := TSystemIntrinsics.Find('AtomicIncrement');
  // Standardwert zählt nicht zur Mindestzahl.
  Assert.AreEqual(1, mFound[0].MinArgs);
  Assert.AreEqual(2, mFound[0].MaxArgs);
  Assert.AreEqual<TSystemIntrinsicKind>(TSystemIntrinsicKind.BuiltinType, TSystemIntrinsics.Find('Integer')[0].Kind);
  Assert.AreEqual<TSystemIntrinsicKind>(TSystemIntrinsicKind.Routine, TSystemIntrinsics.Find('Assigned')[0].Kind);
  Assert.IsTrue(TSystemIntrinsics.IsKnown('NativeInt'));
  Assert.IsTrue(TSystemIntrinsics.IsKnown('Cardinal'));
  Assert.IsFalse(TSystemIntrinsics.IsKnown('Unbekannt'));
  // CompilerVersion steht in System.pas nur im Kommentar; der Compiler setzt sie.
  Assert.AreEqual<TSystemIntrinsicKind>(TSystemIntrinsicKind.Constant, TSystemIntrinsics.Find('CompilerVersion')[0].Kind);
  // Typen des Compilers ohne Deklaration in System.pas und Fail der alten object-Syntax (#1382).
  Assert.IsTrue(TSystemIntrinsics.IsType('TextFile'));
  Assert.IsTrue(TSystemIntrinsics.IsType('Text'));
  Assert.IsTrue(TSystemIntrinsics.IsType('Real48'));
  Assert.IsFalse(TSystemIntrinsics.IsType('Fail'));
  Assert.IsTrue(TSystemIntrinsics.IsKnown('Fail'));
  // Datei-Routinen ohne Deklaration in System.pas (#1382); Eof gibt es mit und ohne Datei.
  Assert.IsTrue(TSystemIntrinsics.IsKnown('AssignFile'));
  Assert.IsTrue(TSystemIntrinsics.IsKnown('Append'));
  Assert.IsTrue(TSystemIntrinsics.IsKnown('CloseFile'));
  Assert.IsFalse(TSystemIntrinsics.IsType('CloseFile'));
  Assert.AreEqual(2, Integer(Length(TSystemIntrinsics.Find('Eof'))));
  Assert.AreEqual(2, TSystemIntrinsics.Find('AssignFile')[0].MinArgs);
  Assert.AreEqual(3, TSystemIntrinsics.Find('AssignFile')[0].MaxArgs);
  // Speicher-Routinen: FreeMem mit und ohne Größe (GetMem/FreeMem gemeldet).
  Assert.IsTrue(TSystemIntrinsics.IsKnown('GetMem'));
  Assert.IsTrue(TSystemIntrinsics.IsKnown('ReallocMem'));
  Assert.AreEqual(1, TSystemIntrinsics.Find('FreeMem')[0].MinArgs);
  Assert.AreEqual(2, TSystemIntrinsics.Find('FreeMem')[0].MaxArgs);
  Assert.IsTrue(TSystemIntrinsics.IsType('OleVariant'));
end;

procedure TSystemIntrinsicsTests.EnglishTextsFollowLanguage;
var
  mFound: TArray<TSystemIntrinsic>;
begin
  // #1458: Beschreibung und Platzhalter im Kopf folgen der Sprache, die Köpfe sonst nicht.
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mFound := TSystemIntrinsics.Find('Abs');
    Assert.AreEqual('Absolute value of a number.', mFound[0].Documentation);
    Assert.AreEqual('function Abs(X): <type of X>;', mFound[0].Declaration);
    Assert.AreEqual('Integer, 32 bits signed.', TSystemIntrinsics.Find('Integer')[0].Documentation);
  finally
    TAtlasLocale.Use(TTextLanguage.German);
  end;
  mFound := TSystemIntrinsics.Find('Abs');
  Assert.AreEqual('Betrag einer Zahl.', mFound[0].Documentation);
  Assert.AreEqual('function Abs(X): <Typ von X>;', mFound[0].Declaration);
end;

initialization
  TDUnitX.RegisterTestFixture(TSystemIntrinsicsTests);

end.

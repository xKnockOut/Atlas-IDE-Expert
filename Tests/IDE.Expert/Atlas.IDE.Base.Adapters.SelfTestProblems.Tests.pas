unit Atlas.IDE.Base.Adapters.SelfTestProblems.Tests;

// Prüfpunkt problems.forFile (Atlas.IDE.Base.Adapters.SelfTestProblems, #3638): Befunde als Zeilen, die Datei des
// oberen Editors bei leerem Argument, „nicht bereit“ ohne Controller, ohne Datei und vor dem ersten Stand der Datei.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.Plugin.Problems.Contract;

type
  [TestFixture]
  TAtlasSelfTestProblemsTests = class
  private
    FStore: IAtlasProblemStore;
    FActiveFile: string;
    FSource: IAtlasSelfTestSource;
    function ReadProbe(const AArgument: string): TAtlasSelfTestValue;
    function NewSource: IAtlasSelfTestSource;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Die Quelle nennt genau einen Prüfpunkt mit Lesefunktion.</summary>
    [Test]
    procedure OffersProblemsForFile;
    /// <summary>Befunde stehen als „Zeile:Spalte Schweregrad Regel: Meldung“, Zeile und Spalte ab 1.</summary>
    [Test]
    procedure ListsFindingsOfTheNamedFile;
    /// <summary>Ohne Argument gilt die Datei des oberen Editors.</summary>
    [Test]
    procedure EmptyArgumentMeansTopEditorFile;
    /// <summary>Eine Datei ohne Befunde, die der Speicher kennt, ist bereit und leer.</summary>
    [Test]
    procedure KnownFileWithoutFindingsIsReadyAndEmpty;
    /// <summary>Kennt der Speicher die Datei noch nicht, ist der Wert nicht bereit.</summary>
    [Test]
    procedure UnknownFileIsNotReady;
    /// <summary>Ohne Controller (Server aus) ist der Wert nicht bereit.</summary>
    [Test]
    procedure UnavailableStoreIsNotReady;
    /// <summary>Ohne Argument und ohne Editor ist der Wert nicht bereit.</summary>
    [Test]
    procedure NoFileIsNotReady;
    /// <summary>Alle vier Schweregrade haben einen Namen.</summary>
    [Test]
    procedure DescribesAllSeverities;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Adapters.SelfTestProblems;

type
  TFakeStore = class(TInterfacedObject, IAtlasProblemStore)
  public
    IsAvailable: Boolean;
    KnownFile: string;
    Problems: TArray<TAtlasProblem>;
    function Available: Boolean;
    function Version: Integer;
    function ForFile(const AFileName: string): TArray<TAtlasProblem>;
    function Stamp(const AFileName: string): Integer;
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    function Inactive(const AFileName: string): TArray<TAtlasProblem>;
    function UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
    function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
  end;

function TFakeStore.Available: Boolean;
begin
  Result := IsAvailable;
end;

function TFakeStore.Version: Integer;
begin
  Result := 1;
end;

function TFakeStore.ForFile(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if SameText(AFileName, KnownFile) then
  begin
    Result := Problems;
  end;
end;

function TFakeStore.Stamp(const AFileName: string): Integer;
begin
  Result := 0;
  if SameText(AFileName, KnownFile) then
  begin
    Result := 7;
  end;
end;

function TFakeStore.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function TFakeStore.Inactive(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
end;

function TFakeStore.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
end;

function TFakeStore.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := nil;
end;

function TFakeStore.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := nil;
end;

function TFakeStore.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := nil;
end;

function Problem(ASeverity: TAtlasProblemSeverity; ALine, ACharacter: Integer; const ACode, AMessage: string):
  TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Severity := ASeverity;
  Result.StartLine := ALine;
  Result.StartCharacter := ACharacter;
  Result.Code := ACode;
  Result.Message := AMessage;
end;

{ TAtlasSelfTestProblemsTests }

function TAtlasSelfTestProblemsTests.NewSource: IAtlasSelfTestSource;
begin
  Result := TAtlasSelfTestProblems.Create(FStore,
    function: string
    begin
      Result := FActiveFile;
    end);
end;

function TAtlasSelfTestProblemsTests.ReadProbe(const AArgument: string): TAtlasSelfTestValue;
begin
  if FSource = nil then
  begin
    FSource := NewSource;
  end;
  Result := FSource.Probes[0].Read(AArgument);
end;

procedure TAtlasSelfTestProblemsTests.TearDown;
begin
  FSource := nil;
  FStore := nil;
  FActiveFile := '';
end;

procedure TAtlasSelfTestProblemsTests.OffersProblemsForFile;
var
  mProbes: TArray<TAtlasSelfTestProbe>;
begin
  FStore := TFakeStore.Create;
  mProbes := NewSource.Probes;
  Assert.AreEqual(1, Integer(Length(mProbes)));
  Assert.AreEqual(cProbeProblemsForFile, mProbes[0].Id);
  Assert.IsTrue(Assigned(mProbes[0].Read));
  Assert.AreNotEqual('', mProbes[0].Caption);
end;

procedure TAtlasSelfTestProblemsTests.ListsFindingsOfTheNamedFile;
var
  mFake: TFakeStore;
  mValue: TAtlasSelfTestValue;
begin
  mFake := TFakeStore.Create;
  mFake.IsAvailable := True;
  mFake.KnownFile := 'C:\Demo\Main.pas';
  mFake.Problems := TArray<TAtlasProblem>.Create(
    Problem(TAtlasProblemSeverity.Warning, 11, 4, 'unused-variable', 'Variable mCount is never used'),
    Problem(TAtlasProblemSeverity.Error, 0, 0, 'E2003', 'Undeclared identifier'));
  FStore := mFake;
  mValue := ReadProbe('C:\Demo\Main.pas');
  Assert.IsTrue(mValue.Ready);
  Assert.IsTrue(mValue.IsList);
  Assert.AreEqual(2, Integer(Length(mValue.Items)));
  Assert.AreEqual('12:5 warning unused-variable: Variable mCount is never used', mValue.Items[0]);
  Assert.AreEqual('1:1 error E2003: Undeclared identifier', mValue.Items[1]);
end;

procedure TAtlasSelfTestProblemsTests.EmptyArgumentMeansTopEditorFile;
var
  mFake: TFakeStore;
begin
  mFake := TFakeStore.Create;
  mFake.IsAvailable := True;
  mFake.KnownFile := 'C:\Demo\Main.pas';
  mFake.Problems := TArray<TAtlasProblem>.Create(Problem(TAtlasProblemSeverity.Hint, 2, 1, 'magic-number', 'x'));
  FStore := mFake;
  FActiveFile := 'C:\Demo\Main.pas';
  Assert.AreEqual(1, Integer(Length(ReadProbe('').Items)));
end;

procedure TAtlasSelfTestProblemsTests.KnownFileWithoutFindingsIsReadyAndEmpty;
var
  mFake: TFakeStore;
  mValue: TAtlasSelfTestValue;
begin
  mFake := TFakeStore.Create;
  mFake.IsAvailable := True;
  mFake.KnownFile := 'C:\Demo\Clean.pas';
  FStore := mFake;
  mValue := ReadProbe('C:\Demo\Clean.pas');
  Assert.IsTrue(mValue.Ready);
  Assert.IsTrue(mValue.IsList);
  Assert.AreEqual(0, Integer(Length(mValue.Items)));
end;

procedure TAtlasSelfTestProblemsTests.UnknownFileIsNotReady;
var
  mFake: TFakeStore;
begin
  mFake := TFakeStore.Create;
  mFake.IsAvailable := True;
  mFake.KnownFile := 'C:\Demo\Main.pas';
  FStore := mFake;
  Assert.IsFalse(ReadProbe('C:\Demo\Other.pas').Ready);
end;

procedure TAtlasSelfTestProblemsTests.UnavailableStoreIsNotReady;
var
  mFake: TFakeStore;
begin
  mFake := TFakeStore.Create;
  mFake.KnownFile := 'C:\Demo\Main.pas';
  FStore := mFake;
  Assert.IsFalse(ReadProbe('C:\Demo\Main.pas').Ready);
end;

procedure TAtlasSelfTestProblemsTests.NoFileIsNotReady;
var
  mFake: TFakeStore;
begin
  mFake := TFakeStore.Create;
  mFake.IsAvailable := True;
  FStore := mFake;
  Assert.IsFalse(ReadProbe('').Ready);
end;

procedure TAtlasSelfTestProblemsTests.DescribesAllSeverities;
begin
  Assert.AreEqual('1:1 error a: m',
    TAtlasSelfTestProblems.Describe(Problem(TAtlasProblemSeverity.Error, 0, 0, 'a', 'm')));
  Assert.AreEqual('1:1 warning a: m',
    TAtlasSelfTestProblems.Describe(Problem(TAtlasProblemSeverity.Warning, 0, 0, 'a', 'm')));
  Assert.AreEqual('1:1 information a: m',
    TAtlasSelfTestProblems.Describe(Problem(TAtlasProblemSeverity.Information, 0, 0, 'a', 'm')));
  Assert.AreEqual('1:1 hint a: m',
    TAtlasSelfTestProblems.Describe(Problem(TAtlasProblemSeverity.Hint, 0, 0, 'a', 'm')));
end;

end.

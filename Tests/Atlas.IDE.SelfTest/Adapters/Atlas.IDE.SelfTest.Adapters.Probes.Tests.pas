unit Atlas.IDE.SelfTest.Adapters.Probes.Tests;

// Tests für die Suche nach Prüfpunkten im Selbsttest (#3638): finden ohne Groß- und Kleinschreibung, Argument
// durchreichen, unbekannte Kennung als „nicht bereit“, erste Kennung gewinnt, Quellen werden bei jedem Zugriff neu
// gefragt (ein entladenes Modul liefert nichts mehr).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SelfTest;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestProbeLookupTests = class
  private
    FSources: TArray<IAtlasSelfTestSource>;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Die Kennung wird ohne Groß- und Kleinschreibung gefunden.</summary>
    [Test]
    procedure FindsProbeIgnoringCase;
    /// <summary>Unbekannte Kennungen gibt es nicht und lesen sich als „nicht bereit“.</summary>
    [Test]
    procedure UnknownProbeIsNotReady;
    /// <summary>Das Argument kommt bei der Lesefunktion an, der Wert wie geliefert zurück.</summary>
    [Test]
    procedure PassesArgumentAndReturnsValue;
    /// <summary>Gibt es eine Kennung bei mehreren Modulen, zählt das erste.</summary>
    [Test]
    procedure FirstSourceWins;
    /// <summary>Die Quellen werden bei jedem Zugriff neu gefragt: Fällt ein Modul weg, ist seine Kennung fort.
    /// </summary>
    [Test]
    procedure AsksSourcesAgainOnEveryCall;
    /// <summary>Ein Prüfpunkt ohne Lesefunktion zählt nicht.</summary>
    [Test]
    procedure ProbeWithoutReaderIsIgnored;
    /// <summary>Ohne Quellenfunktion findet die Suche nichts und stürzt nicht ab.</summary>
    [Test]
    procedure WithoutSourcesNothingIsFound;
    /// <summary>Eine Ausnahme der Lesefunktion geht an den Aufrufer.</summary>
    [Test]
    procedure ReaderExceptionReachesCaller;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Adapters.Probes;

type
  /// <summary>Quelle mit fest vorgegebenen Prüfpunkten.</summary>
  TFakeSource = class(TInterfacedObject, IAtlasSelfTestSource)
  private
    FProbes: TArray<TAtlasSelfTestProbe>;
  public
    constructor Create(const AProbes: TArray<TAtlasSelfTestProbe>);
    function Probes: TArray<TAtlasSelfTestProbe>;
  end;

constructor TFakeSource.Create(const AProbes: TArray<TAtlasSelfTestProbe>);
begin
  inherited Create;
  FProbes := AProbes;
end;

function TFakeSource.Probes: TArray<TAtlasSelfTestProbe>;
begin
  Result := FProbes;
end;

/// <summary>Prüfpunkt AId, der den Text AText meldet, ergänzt um das Argument.</summary>
function TextProbe(const AId, AText: string): TAtlasSelfTestProbe;
var
  mText: string;
begin
  mText := AText;
  Result := Default(TAtlasSelfTestProbe);
  Result.Id := AId;
  Result.Read :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := Default(TAtlasSelfTestValue);
      Result.Ready := True;
      Result.Text := mText + AArgument;
    end;
end;

procedure TAtlasSelfTestProbeLookupTests.TearDown;
begin
  FSources := nil;
end;

procedure TAtlasSelfTestProbeLookupTests.FindsProbeIgnoringCase;
var
  mLookup: TAtlasSelfTestProbeLookup;
  mSources: TArray<IAtlasSelfTestSource>;
begin
  mSources := [TFakeSource.Create([TextProbe('hover.text', 'x')])];
  FSources := mSources;
  mLookup := TAtlasSelfTestProbeLookup.Create(
    function: TArray<IAtlasSelfTestSource>
    begin
      Result := FSources;
    end);
  try
    Assert.IsTrue(mLookup.Has('hover.text'));
    Assert.IsTrue(mLookup.Has('Hover.Text'));
    Assert.IsFalse(mLookup.Has('hover'));
  finally
    mLookup.Free;
  end;
end;

procedure TAtlasSelfTestProbeLookupTests.UnknownProbeIsNotReady;
var
  mLookup: TAtlasSelfTestProbeLookup;
  mValue: TAtlasSelfTestValue;
begin
  FSources := [TFakeSource.Create([TextProbe('hover.text', 'x')])];
  mLookup := TAtlasSelfTestProbeLookup.Create(
    function: TArray<IAtlasSelfTestSource>
    begin
      Result := FSources;
    end);
  try
    mValue := mLookup.Read('nope.nothing', '');
    Assert.IsFalse(mValue.Ready);
    Assert.AreEqual('', mValue.Text);
  finally
    mLookup.Free;
  end;
end;

procedure TAtlasSelfTestProbeLookupTests.PassesArgumentAndReturnsValue;
var
  mLookup: TAtlasSelfTestProbeLookup;
  mValue: TAtlasSelfTestValue;
begin
  FSources := [TFakeSource.Create([TextProbe('problems.forFile', 'Datei: ')])];
  mLookup := TAtlasSelfTestProbeLookup.Create(
    function: TArray<IAtlasSelfTestSource>
    begin
      Result := FSources;
    end);
  try
    mValue := mLookup.Read('problems.forFile', 'A.pas');
    Assert.IsTrue(mValue.Ready);
    Assert.AreEqual('Datei: A.pas', mValue.Text);
  finally
    mLookup.Free;
  end;
end;

procedure TAtlasSelfTestProbeLookupTests.FirstSourceWins;
var
  mLookup: TAtlasSelfTestProbeLookup;
begin
  FSources := [TFakeSource.Create([TextProbe('a.b', 'erste')]), TFakeSource.Create([TextProbe('a.b', 'zweite')])];
  mLookup := TAtlasSelfTestProbeLookup.Create(
    function: TArray<IAtlasSelfTestSource>
    begin
      Result := FSources;
    end);
  try
    Assert.AreEqual('erste', mLookup.Read('a.b', '').Text);
  finally
    mLookup.Free;
  end;
end;

procedure TAtlasSelfTestProbeLookupTests.AsksSourcesAgainOnEveryCall;
var
  mLookup: TAtlasSelfTestProbeLookup;
begin
  FSources := [TFakeSource.Create([TextProbe('a.b', 'x')])];
  mLookup := TAtlasSelfTestProbeLookup.Create(
    function: TArray<IAtlasSelfTestSource>
    begin
      Result := FSources;
    end);
  try
    Assert.IsTrue(mLookup.Has('a.b'));
    FSources := nil;
    Assert.IsFalse(mLookup.Has('a.b'));
    Assert.IsFalse(mLookup.Read('a.b', '').Ready);
  finally
    mLookup.Free;
  end;
end;

procedure TAtlasSelfTestProbeLookupTests.ProbeWithoutReaderIsIgnored;
var
  mLookup: TAtlasSelfTestProbeLookup;
  mProbe: TAtlasSelfTestProbe;
begin
  mProbe := Default(TAtlasSelfTestProbe);
  mProbe.Id := 'a.b';
  FSources := [TFakeSource.Create([mProbe])];
  mLookup := TAtlasSelfTestProbeLookup.Create(
    function: TArray<IAtlasSelfTestSource>
    begin
      Result := FSources;
    end);
  try
    Assert.IsFalse(mLookup.Has('a.b'));
  finally
    mLookup.Free;
  end;
end;

procedure TAtlasSelfTestProbeLookupTests.WithoutSourcesNothingIsFound;
var
  mLookup: TAtlasSelfTestProbeLookup;
begin
  mLookup := TAtlasSelfTestProbeLookup.Create(nil);
  try
    Assert.IsFalse(mLookup.Has('a.b'));
    Assert.IsFalse(mLookup.Read('a.b', '').Ready);
  finally
    mLookup.Free;
  end;
end;

procedure TAtlasSelfTestProbeLookupTests.ReaderExceptionReachesCaller;
var
  mLookup: TAtlasSelfTestProbeLookup;
  mProbe: TAtlasSelfTestProbe;
begin
  mProbe := Default(TAtlasSelfTestProbe);
  mProbe.Id := 'a.b';
  mProbe.Read :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := Default(TAtlasSelfTestValue);
      raise EArgumentException.Create('kaputt');
    end;
  FSources := [TFakeSource.Create([mProbe])];
  mLookup := TAtlasSelfTestProbeLookup.Create(
    function: TArray<IAtlasSelfTestSource>
    begin
      Result := FSources;
    end);
  try
    Assert.WillRaise(
      procedure
      begin
        mLookup.Read('a.b', '');
      end, EArgumentException);
  finally
    mLookup.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestProbeLookupTests);

end.

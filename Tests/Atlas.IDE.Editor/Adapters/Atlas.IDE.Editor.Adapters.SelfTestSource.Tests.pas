unit Atlas.IDE.Editor.Adapters.SelfTestSource.Tests;

// Prüfpunkte des Moduls Editor für den Selbsttest (Atlas.IDE.Editor.Adapters.SelfTestSource, #3638): alle vier
// Kennungen sind da, ohne Meldung „nicht bereit“, gemeldete Werte kommen unverändert zurück, nach Detach ist alles
// weg, und der Meldeweg hält die Quelle am Leben.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Adapters.SelfTestSource;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorSelfTestSourceTests = class
  private
    FSource: IAtlasEditorSelfTestSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Quelle nennt alle vier Prüfpunkte mit Lesefunktion und Beschreibung.</summary>
    [Test]
    procedure ListsAllProbes;
    /// <summary>Vor der ersten Meldung ist jeder Prüfpunkt „nicht bereit“.</summary>
    [Test]
    procedure ProbesStartNotReady;
    /// <summary>Ein gemeldeter Text kommt über die Lesefunktion zurück.</summary>
    [Test]
    procedure PublishedTextIsRead;
    /// <summary>Eine gemeldete Liste behält Reihenfolge und Einträge.</summary>
    [Test]
    procedure PublishedListIsRead;
    /// <summary>Ein Wert mit Ready = False nimmt die Anzeige zurück.</summary>
    [Test]
    procedure NotReadyValueWithdrawsProbe;
    /// <summary>Die Prüfpunkte sind voneinander getrennt.</summary>
    [Test]
    procedure ProbesDoNotShareValues;
    /// <summary>Unbekannte Kennungen lassen sich nicht melden und lesen sich als „nicht bereit“.</summary>
    [Test]
    procedure UnknownIdIsRejected;
    /// <summary>Die Kennung gilt ohne Groß- und Kleinschreibung.</summary>
    [Test]
    procedure IdsIgnoreCase;
    /// <summary>Nach Detach sind alle Werte weg und neue Meldungen ohne Wirkung (Modulregel 3).</summary>
    [Test]
    procedure DetachDropsValuesAndIgnoresPublishing;
    /// <summary>Der Meldeweg hält die Quelle am Leben, auch wenn der Aufrufer sie loslässt.</summary>
    [Test]
    procedure PublisherKeepsSourceAlive;
  end;

implementation

uses
  System.SysUtils;

function Text(const AText: string): TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.Text := AText;
end;

function ReadProbe(const ASource: IAtlasSelfTestSource; const AId: string): TAtlasSelfTestValue;
var
  mProbe: TAtlasSelfTestProbe;
begin
  Result := Default(TAtlasSelfTestValue);
  for mProbe in ASource.Probes do
  begin
    if mProbe.Id = AId then
    begin
      Result := mProbe.Read('');
    end;
  end;
end;

{ TAtlasEditorSelfTestSourceTests }

procedure TAtlasEditorSelfTestSourceTests.Setup;
begin
  FSource := TAtlasEditorSelfTestSource.Create;
end;

procedure TAtlasEditorSelfTestSourceTests.TearDown;
begin
  FSource := nil;
end;

procedure TAtlasEditorSelfTestSourceTests.ListsAllProbes;
var
  mProbes: TArray<TAtlasSelfTestProbe>;
  mProbe: TAtlasSelfTestProbe;
begin
  mProbes := FSource.Probes;
  Assert.AreEqual(4, Integer(Length(mProbes)));
  Assert.AreEqual(cProbeCompletionItems, mProbes[0].Id);
  Assert.AreEqual(cProbeHoverText, mProbes[1].Id);
  Assert.AreEqual(cProbeSignatureText, mProbes[2].Id);
  Assert.AreEqual(cProbeSignatureParameter, mProbes[3].Id);
  for mProbe in mProbes do
  begin
    Assert.IsTrue(Assigned(mProbe.Read), mProbe.Id);
    Assert.AreNotEqual('', mProbe.Caption, mProbe.Id);
  end;
end;

procedure TAtlasEditorSelfTestSourceTests.ProbesStartNotReady;
var
  mProbe: TAtlasSelfTestProbe;
begin
  for mProbe in FSource.Probes do
  begin
    Assert.IsFalse(mProbe.Read('').Ready, mProbe.Id);
  end;
end;

procedure TAtlasEditorSelfTestSourceTests.PublishedTextIsRead;
var
  mValue: TAtlasSelfTestValue;
begin
  FSource.Publisher(cProbeHoverText)(Text('TStringList'));
  mValue := ReadProbe(FSource, cProbeHoverText);
  Assert.IsTrue(mValue.Ready);
  Assert.IsFalse(mValue.IsList);
  Assert.AreEqual('TStringList', mValue.Text);
end;

procedure TAtlasEditorSelfTestSourceTests.PublishedListIsRead;
var
  mValue: TAtlasSelfTestValue;
begin
  mValue := Default(TAtlasSelfTestValue);
  mValue.Ready := True;
  mValue.IsList := True;
  mValue.Items := TArray<string>.Create('Create', 'Clear');
  FSource.Publisher(cProbeCompletionItems)(mValue);
  mValue := ReadProbe(FSource, cProbeCompletionItems);
  Assert.IsTrue(mValue.IsList);
  Assert.AreEqual(2, Integer(Length(mValue.Items)));
  Assert.AreEqual('Create', mValue.Items[0]);
  Assert.AreEqual('Clear', mValue.Items[1]);
end;

procedure TAtlasEditorSelfTestSourceTests.NotReadyValueWithdrawsProbe;
begin
  FSource.Publisher(cProbeSignatureText)(Text('procedure Foo'));
  FSource.Publisher(cProbeSignatureText)(Default(TAtlasSelfTestValue));
  Assert.IsFalse(ReadProbe(FSource, cProbeSignatureText).Ready);
end;

procedure TAtlasEditorSelfTestSourceTests.ProbesDoNotShareValues;
begin
  FSource.Publisher(cProbeSignatureText)(Text('procedure Foo(A: Integer)'));
  Assert.IsTrue(ReadProbe(FSource, cProbeSignatureText).Ready);
  Assert.IsFalse(ReadProbe(FSource, cProbeSignatureParameter).Ready);
  Assert.IsFalse(ReadProbe(FSource, cProbeHoverText).Ready);
end;

procedure TAtlasEditorSelfTestSourceTests.UnknownIdIsRejected;
var
  mRaised: Boolean;
begin
  mRaised := False;
  try
    FSource.Publisher('bookmarks.count');
  except
    on EArgumentException do
    begin
      mRaised := True;
    end;
  end;
  Assert.IsTrue(mRaised);
  FSource.Publish('bookmarks.count', Text('3'));
  Assert.IsFalse(FSource.ValueOf('bookmarks.count').Ready);
end;

procedure TAtlasEditorSelfTestSourceTests.IdsIgnoreCase;
begin
  FSource.Publish('Hover.Text', Text('x'));
  Assert.AreEqual('x', FSource.ValueOf('HOVER.TEXT').Text);
end;

procedure TAtlasEditorSelfTestSourceTests.DetachDropsValuesAndIgnoresPublishing;
var
  mPublish: TAtlasSelfTestPublish;
begin
  mPublish := FSource.Publisher(cProbeHoverText);
  mPublish(Text('before'));
  FSource.Detach;
  Assert.IsFalse(ReadProbe(FSource, cProbeHoverText).Ready);
  mPublish(Text('after'));
  Assert.IsFalse(ReadProbe(FSource, cProbeHoverText).Ready);
end;

procedure TAtlasEditorSelfTestSourceTests.PublisherKeepsSourceAlive;
var
  mPublish: TAtlasSelfTestPublish;
  mProbes: TArray<TAtlasSelfTestProbe>;
begin
  mPublish := FSource.Publisher(cProbeHoverText);
  mProbes := FSource.Probes;
  FSource := nil;
  mPublish(Text('still here'));
  Assert.AreEqual('still here', mProbes[1].Read('').Text);
end;

end.

unit Atlas.IDE.Analysis.MetricsLens.Providers.Captions.Tests;

// Beschriftung der Code Lens mit Code-Metriken (#66) hinter IAtlasMetricsLensCaptions.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasMetricsLensCaptionsTests = class
  public
    [Test]
    procedure FindsLensOfMethodAndMatchesItsLine;
    [Test]
    procedure NothingAvailableWithoutValues;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Analysis.MetricsLens.Contract,
  Atlas.IDE.Analysis.MetricsLens.Providers.Captions;

/// <summary>Abruf, der die Antwort AJson für die Unit Foo.pas liefert; ohne AJson keine Werte.</summary>
function FetchOf(const AJson: string): TAtlasMetricsLensFetch;
begin
  Result :=
    function(out AFileName: string; out AMetrics: TAtlasFileMetrics): Boolean
    var
      mValue: TJSONValue;
    begin
      AFileName := '';
      AMetrics := Default(TAtlasFileMetrics);
      Result := AJson <> '';
      if not Result then
      begin
        Exit;
      end;
      AFileName := 'Foo.pas';
      mValue := TJSONObject.ParseJSONValue(AJson);
      try
        AMetrics := TAtlasFileMetrics.FromJson(mValue);
      finally
        mValue.Free;
      end;
    end;
end;

{ TAtlasMetricsLensCaptionsTests }

procedure TAtlasMetricsLensCaptionsTests.FindsLensOfMethodAndMatchesItsLine;
var
  mCaptions: IAtlasMetricsLensCaptions;
  mFileName, mName, mText: string;
  mOver: Boolean;
begin
  mCaptions := TAtlasMetricsLensCaptions.Create(FetchOf('{"limits": {"nesting": 1}, "methods": [{"name": "TFoo.Run", ' +
    '"line": 5, "values": {"length": 9, "nesting": 2}}]}'));
  Assert.IsFalse(mCaptions.Available, 'vor dem ersten Lesen');
  Assert.IsTrue(mCaptions.Read(mFileName));
  Assert.AreEqual('Foo.pas', mFileName);
  Assert.IsTrue(mCaptions.Available);
  Assert.IsTrue(mCaptions.LensAt(4, mName, mText, mOver));
  Assert.AreEqual('TFoo.Run', mName);
  Assert.IsTrue(mOver, 'Verschachtelung über dem Grenzwert');
  Assert.IsFalse(mCaptions.LensAt(7, mName, mText, mOver), 'Zeile ohne Lens');
  Assert.IsTrue(mCaptions.LineMatches('procedure TFoo.Run;', 'TFoo.Run'));
  Assert.IsFalse(mCaptions.LineMatches('begin', 'TFoo.Run'));
end;

procedure TAtlasMetricsLensCaptionsTests.NothingAvailableWithoutValues;
var
  mCaptions: IAtlasMetricsLensCaptions;
  mFileName: string;
begin
  mCaptions := TAtlasMetricsLensCaptions.Create(FetchOf(''));
  Assert.IsFalse(mCaptions.Read(mFileName), 'kein Abruf');
  Assert.IsFalse(mCaptions.Available);
  mCaptions := TAtlasMetricsLensCaptions.Create(FetchOf('{"methods": []}'));
  Assert.IsTrue(mCaptions.Read(mFileName));
  Assert.IsFalse(mCaptions.Available, 'keine Methode und kein Aufbau');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMetricsLensCaptionsTests);

end.

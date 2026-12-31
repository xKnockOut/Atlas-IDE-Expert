unit Atlas.IDE.Analysis.MetricsLens.Internals.Profile.Tests;

// Abschnitte „Kopf“ und „Metriken“ des Reiters „Atlas“ (#2654): Kopf aus den Metriken, die längsten und
// komplexesten Methoden ohne Doppelte, Warnzeichen über dem Grenzwert; ohne Antwort ein Hinweis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasMetricsProfileTests = class
  public
    [Test]
    procedure HeadSummarizesMetrics;
    [Test]
    procedure HeadWithoutAnswerKeepsFileName;
    [Test]
    procedure TopMethodsWithoutDuplicates;
    [Test]
    procedure MetricsMarkMethodsOverLimit;
    [Test]
    procedure MetricsWithoutMethodsANote;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Analysis.MetricsLens.Internals.Profile;

function Method(const AName: string; ALine, ALength, ACyclomatic: Integer): TAtlasMethodMetrics;
begin
  Result := Default(TAtlasMethodMetrics);
  Result.Name := AName;
  Result.Line := ALine;
  Result.Values[TAtlasMetric.MethodLength] := ALength;
  Result.Values[TAtlasMetric.Cyclomatic] := ACyclomatic;
end;

function Structure(AKind: TAtlasStructureMetric; const AName: string; AValue: Integer): TAtlasStructureItem;
begin
  Result := Default(TAtlasStructureItem);
  Result.Kind := AKind;
  Result.Name := AName;
  Result.Value := AValue;
end;

{ TAtlasMetricsProfileTests }

procedure TAtlasMetricsProfileTests.HeadSummarizesMetrics;
var
  mSaved: TAtlasLanguage;
  mMetrics: TAtlasFileMetrics;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.English;
    mMetrics := Default(TAtlasFileMetrics);
    mMetrics.Structures := TArray<TAtlasStructureItem>.Create(
      Structure(TAtlasStructureMetric.UnitLength, 'Demo.Main', 412),
      Structure(TAtlasStructureMetric.ClassSize, 'TFoo', 12),
      Structure(TAtlasStructureMetric.ClassSize, 'TBar', 7));
    mMetrics.Methods := TArray<TAtlasMethodMetrics>.Create(Method('A', 10, 20, 3), Method('B', 40, 8, 9));
    mBlock := TAtlasMetricsProfile.Head(mMetrics, True, 'C:\Src\demo.main.pas');
    Assert.AreEqual('Demo.Main', mBlock.Title);
    Assert.AreEqual('412 lines · 2 classes · 2 methods · max. CC 9', mBlock.Summary);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasMetricsProfileTests.HeadWithoutAnswerKeepsFileName;
var
  mBlock: TAtlasUnitProfileBlock;
begin
  mBlock := TAtlasMetricsProfile.Head(Default(TAtlasFileMetrics), False,
    'C:\Src\Demo.Main.pas'.Replace('\', PathDelim));
  Assert.AreEqual('Demo.Main', mBlock.Title);
  Assert.AreNotEqual('', mBlock.Summary);
  Assert.AreEqual(0, Integer(Length(mBlock.Items)));
end;

procedure TAtlasMetricsProfileTests.TopMethodsWithoutDuplicates;
var
  mMetrics: TAtlasFileMetrics;
  mTop: TArray<Integer>;
begin
  mMetrics := Default(TAtlasFileMetrics);
  // 0 ist am längsten und am komplexesten und steht nur einmal in der Liste; die komplexesten ergänzen 6 und 1.
  mMetrics.Methods := TArray<TAtlasMethodMetrics>.Create(Method('A', 1, 90, 20), Method('B', 2, 5, 1),
    Method('C', 3, 70, 2), Method('D', 4, 60, 3), Method('E', 5, 50, 1), Method('F', 6, 40, 1),
    Method('G', 7, 4, 15));
  mTop := TAtlasMetricsProfile.TopMethods(mMetrics);
  Assert.AreEqual(7, Integer(Length(mTop)));
  Assert.AreEqual(0, mTop[0]);
  Assert.AreEqual(2, mTop[1]);
  Assert.AreEqual(3, mTop[2]);
  Assert.AreEqual(4, mTop[3]);
  Assert.AreEqual(5, mTop[4]);
  Assert.AreEqual(6, mTop[5]);
  Assert.AreEqual(1, mTop[6]);
end;

procedure TAtlasMetricsProfileTests.MetricsMarkMethodsOverLimit;
var
  mSaved: TAtlasLanguage;
  mMetrics: TAtlasFileMetrics;
  mBlock: TAtlasUnitProfileBlock;
begin
  mSaved := TAtlasTextLanguage.Current;
  try
    TAtlasTextLanguage.Current := TAtlasLanguage.German;
    mMetrics := Default(TAtlasFileMetrics);
    mMetrics.Limits[TAtlasMetric.MethodLength] := 60;
    mMetrics.Limits[TAtlasMetric.Cyclomatic] := 10;
    mMetrics.Methods := TArray<TAtlasMethodMetrics>.Create(Method('TFoo.Lang', 118, 75, 4),
      Method('TFoo.Kurz', 30, 12, 2));
    mBlock := TAtlasMetricsProfile.Metrics(mMetrics, True);
    Assert.AreEqual('Metriken', mBlock.Title);
    Assert.AreEqual(2, Integer(Length(mBlock.Items)));
    Assert.AreEqual('TFoo.Lang', mBlock.Items[0].Text);
    Assert.AreEqual('75 Z. · CC 4', mBlock.Items[0].Detail);
    Assert.AreEqual(118, mBlock.Items[0].Line);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.Warning, mBlock.Items[0].Mark);
    Assert.AreEqual<TAtlasUnitProfileMark>(TAtlasUnitProfileMark.None, mBlock.Items[1].Mark);
  finally
    TAtlasTextLanguage.Current := mSaved;
  end;
end;

procedure TAtlasMetricsProfileTests.MetricsWithoutMethodsANote;
var
  mBlock: TAtlasUnitProfileBlock;
begin
  mBlock := TAtlasMetricsProfile.Metrics(Default(TAtlasFileMetrics), True);
  Assert.AreEqual(0, Integer(Length(mBlock.Items)));
  Assert.AreNotEqual('', mBlock.Summary);
  mBlock := TAtlasMetricsProfile.Metrics(Default(TAtlasFileMetrics), False);
  Assert.AreEqual(0, Integer(Length(mBlock.Items)));
  Assert.AreNotEqual('', mBlock.Summary);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMetricsProfileTests);

end.

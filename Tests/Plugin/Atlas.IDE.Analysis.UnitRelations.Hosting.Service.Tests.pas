/// <summary>Tests des Dienstes „Unit-Beziehungen“ (TAtlasIdeUnitRelations) ohne IDE und Server.</summary>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.Service.Tests;

interface

uses
  System.SysUtils,
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Service;

type
  /// <summary>Takt ohne Bremse.</summary>
  TFixedThrottle = class(TInterfacedObject, IAtlasThrottle)
  public
    /// <inheritdoc/>
    function Feature: TAtlasFeature;
    /// <inheritdoc/>
    function NormalMs: Integer;
    /// <inheritdoc/>
    function TickMs: Integer;
    /// <inheritdoc/>
    function Stretched(AMs: Integer): Integer;
    /// <inheritdoc/>
    procedure Slow(ALevel: Integer);
    /// <inheritdoc/>
    procedure Normal;
  end;

  /// <summary>Der Dienst gehört seinem Besitzer: Antworten nach dem Freigeben erreichen ihn nicht mehr.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasIdeUnitRelationsTests = class
  private const
    /// <summary>Unit der Anfragen.</summary>
    cUnit = 'C:\Projekt\Kern.pas';
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Gesendete Befehle.</summary>
    FSent: Integer;
    /// <summary>Ob der Server Befehle annimmt.</summary>
    FServer: Boolean;
    /// <summary>So oft kam das Ergebnisfenster.</summary>
    FShown: Integer;
    /// <summary>Einträge im Ergebnisfenster.</summary>
    FEntries: Integer;
    /// <summary>Empfänger der letzten Antwort.</summary>
    FDone: TProc<TJSONValue>;
    /// <summary>Prüfling.</summary>
    FService: TAtlasIdeUnitRelations;
    /// <summary>Nimmt Befehle an und merkt sich den Empfänger der Antwort.</summary>
    function Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
      const ADone: TProc<TJSONValue>): Boolean;
    /// <summary>Zählt die Einträge im Ergebnisfenster.</summary>
    procedure ShowEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
    /// <summary>Antwort mit zwei Verwendern liefern.</summary>
    procedure Answer;
  public
    /// <summary>Vorgaben der Einstellungen, Dienste und Prüfling anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Freigeben, leeren und die Einstellungen zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Verwender kommen ins Ergebnisfenster, ihre Zahl bleibt für das Menü gemerkt.</summary>
    [Test]
    procedure DependentsAreShownAndRemembered;
    /// <summary>Ohne Server kommt die Meldung ohne Einträge.</summary>
    [Test]
    procedure WithoutServerTheListIsEmpty;
    /// <summary>Eine Antwort nach dem Freigeben tut nichts.</summary>
    [Test]
    procedure AnswerAfterFreeDoesNothing;
    /// <summary>Zwei Dienste merken sich ihre Antworten getrennt.</summary>
    [Test]
    procedure ServicesAreIndependent;
    /// <summary>Ohne Fenster bleiben Einstellungen und Thema ohne Wirkung.</summary>
    [Test]
    procedure SettingsAndThemeWithoutWindow;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Analysis.UnitRelations.Providers.Rules;

{ TFixedThrottle }

function TFixedThrottle.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.UnitRelations;
end;

function TFixedThrottle.NormalMs: Integer;
begin
  Result := 250;
end;

function TFixedThrottle.TickMs: Integer;
begin
  Result := 250;
end;

function TFixedThrottle.Stretched(AMs: Integer): Integer;
begin
  Result := AMs;
end;

procedure TFixedThrottle.Slow(ALevel: Integer);
begin
end;

procedure TFixedThrottle.Normal;
begin
end;

{ TAtlasIdeUnitRelationsTests }

procedure TAtlasIdeUnitRelationsTests.Setup;
var
  mServices: TAtlasUnitRelationsServices;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FSent := 0;
  FShown := 0;
  FEntries := 0;
  FServer := True;
  mServices := Default(TAtlasUnitRelationsServices);
  mServices.Run := Run;
  mServices.Rules := TAtlasUnitRelationsRules.Create;
  mServices.ShowEntries := ShowEntries;
  mServices.Throttle := TFixedThrottle.Create;
  FService := TAtlasIdeUnitRelations.Create(mServices);
end;

procedure TAtlasIdeUnitRelationsTests.TearDown;
begin
  FreeAndNil(FService);
  FDone := nil;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

function TAtlasIdeUnitRelationsTests.Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<TJSONValue>): Boolean;
begin
  Inc(FSent);
  FDone := ADone;
  Result := FServer;
end;

procedure TAtlasIdeUnitRelationsTests.ShowEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
begin
  Inc(FShown);
  FEntries := Length(AEntries);
end;

procedure TAtlasIdeUnitRelationsTests.Answer;
var
  mValue: TJSONValue;
begin
  mValue := TJSONValue.ParseJSONValue('{"found":true,"unit":"Kern","uses":[],' +
    '"usedBy":[{"name":"D","file":"C:\\P\\D.pas","section":"implementation"},' +
    '{"name":"E","file":"C:\\P\\E.pas","section":"interface"}],"depth":1}');
  try
    FDone(mValue);
  finally
    mValue.Free;
  end;
end;

procedure TAtlasIdeUnitRelationsTests.DependentsAreShownAndRemembered;
var
  mCount: Integer;
begin
  Assert.IsFalse(FService.CachedDependents(cUnit, mCount), 'vorher');
  FService.ShowDependents(cUnit);
  Answer;
  Assert.AreEqual(1, FShown, 'gezeigt');
  Assert.AreEqual(2, FEntries, 'Einträge');
  Assert.IsTrue(FService.CachedDependents(cUnit, mCount), 'gemerkt');
  Assert.AreEqual(2, mCount, 'Zahl');
end;

procedure TAtlasIdeUnitRelationsTests.WithoutServerTheListIsEmpty;
begin
  FServer := False;
  FService.ShowDependents(cUnit);
  Assert.AreEqual(1, FShown, 'gezeigt');
  Assert.AreEqual(0, FEntries, 'Einträge');
end;

procedure TAtlasIdeUnitRelationsTests.AnswerAfterFreeDoesNothing;
begin
  FService.ShowDependents(cUnit);
  FreeAndNil(FService);
  Answer;
  Assert.AreEqual(0, FShown, 'gezeigt');
end;

procedure TAtlasIdeUnitRelationsTests.ServicesAreIndependent;
var
  mServices: TAtlasUnitRelationsServices;
  mOther: TAtlasIdeUnitRelations;
  mCount: Integer;
begin
  mServices := Default(TAtlasUnitRelationsServices);
  mServices.Run := Run;
  mServices.Rules := TAtlasUnitRelationsRules.Create;
  mServices.Throttle := TFixedThrottle.Create;
  mOther := TAtlasIdeUnitRelations.Create(mServices);
  try
    FService.ShowDependents(cUnit);
    Answer;
    Assert.IsFalse(mOther.CachedDependents(cUnit, mCount), 'fremde Antwort');
  finally
    mOther.Free;
  end;
  Assert.IsTrue(FService.CachedDependents(cUnit, mCount), 'eigene Antwort');
end;

procedure TAtlasIdeUnitRelationsTests.SettingsAndThemeWithoutWindow;
begin
  FService.ApplySettings;
  FService.ThemeChanged;
  Assert.AreEqual(0, FSent, 'gesendet');
end;

end.

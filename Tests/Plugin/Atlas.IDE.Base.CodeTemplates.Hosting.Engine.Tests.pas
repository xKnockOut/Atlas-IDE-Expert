unit Atlas.IDE.Base.CodeTemplates.Hosting.Engine.Tests;

// Skript-Engine der Code-Vorlagen (#2656) ohne IDE: fragt den Anbieter nur zwischen Start und Stop und nur mit
// editor.templateScripts; nach Stop ist der Anbieter vergessen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Base.CodeTemplates.Hosting.Engine,
  Atlas.Plugin.Settings.Access;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TCodeTemplateEngineTests = class
  private
    FBefore: TAtlasSettingsSource;
    FEngine: TAtlasIdeCodeTemplateEngine;
    FAsked: Integer;
    /// <summary>Schaltet editor.templateScripts für den Test.</summary>
    procedure UseScripts(AEnabled: Boolean);
    /// <summary>Anbieter, der jedes Skript mit einem Wert beantwortet; zählt die Fragen.</summary>
    function Scripts: IAtlasCodeTemplateScripts;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StartedEngineAsksTheProvider;
    [Test]
    procedure StoppedEngineForgetsTheProvider;
    [Test]
    procedure RestartUsesTheNewProvider;
    [Test]
    procedure SwitchedOffAsksNobody;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings;

type
  /// <summary>Antwortet mit dem Skript als Wert von "issue".</summary>
  TFakeScripts = class(TInterfacedObject, IAtlasCodeTemplateScripts)
  public
    function Run(const AScript: string; const ACurrent: TArray<TAtlasCodeTemplatePoint>):
      TArray<TAtlasCodeTemplatePoint>;
  end;

{ TFakeScripts }

function TFakeScripts.Run(const AScript: string; const ACurrent: TArray<TAtlasCodeTemplatePoint>):
  TArray<TAtlasCodeTemplatePoint>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Name := 'issue';
  Result[0].Value := AScript;
end;

{ TCodeTemplateEngineTests }

procedure TCodeTemplateEngineTests.UseScripts(AEnabled: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.TemplateScripts := AEnabled;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TCodeTemplateEngineTests.Scripts: IAtlasCodeTemplateScripts;
begin
  Inc(FAsked);
  Result := TFakeScripts.Create;
end;

procedure TCodeTemplateEngineTests.Setup;
begin
  FBefore := TAtlasSettings.Source;
  FAsked := 0;
  UseScripts(True);
  FEngine := TAtlasIdeCodeTemplateEngine.Create;
end;

procedure TCodeTemplateEngineTests.TearDown;
begin
  FreeAndNil(FEngine);
  TAtlasSettings.Use(FBefore);
  FBefore := Default(TAtlasSettingsSource);
end;

procedure TCodeTemplateEngineTests.StartedEngineAsksTheProvider;
var
  mPoints: TArray<TAtlasCodeTemplatePoint>;
begin
  Assert.IsFalse(FEngine.Started);
  FEngine.Start(Scripts);
  Assert.IsTrue(FEngine.Started);
  mPoints := FEngine.PointsFor('atlas.issue', nil);
  Assert.AreEqual(1, Integer(Length(mPoints)));
  Assert.AreEqual('atlas.issue', mPoints[0].Value);
end;

procedure TCodeTemplateEngineTests.StoppedEngineForgetsTheProvider;
begin
  FEngine.Start(Scripts);
  FEngine.Stop;
  Assert.IsFalse(FEngine.Started);
  Assert.AreEqual(0, Integer(Length(FEngine.PointsFor('atlas.issue', nil))));
  Assert.AreEqual(0, FAsked);
end;

procedure TCodeTemplateEngineTests.RestartUsesTheNewProvider;
begin
  FEngine.Start(Scripts);
  FEngine.Stop;
  FEngine.Start(Scripts);
  Assert.AreEqual(1, Integer(Length(FEngine.PointsFor('atlas.issue', nil))));
  Assert.AreEqual(1, FAsked);
end;

procedure TCodeTemplateEngineTests.SwitchedOffAsksNobody;
begin
  FEngine.Start(Scripts);
  UseScripts(False);
  Assert.AreEqual(0, Integer(Length(FEngine.PointsFor('atlas.issue', nil))));
  Assert.AreEqual(0, FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TCodeTemplateEngineTests);

end.

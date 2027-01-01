/// <summary>Tests des Felds „interface-Änderung“ (TAtlasInterfaceCostField) ohne Editor.</summary>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.InterfaceCost.Tests;

interface

uses
  System.SysUtils,
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Analysis.UnitRelations.Hosting.InterfaceCost;

type
  /// <summary>Ohne Editor fragt das Feld nicht und meldet nichts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasInterfaceCostFieldTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Gesendete Befehle.</summary>
    FSent: Integer;
    /// <summary>So oft wurde das Feld gesetzt.</summary>
    FShown: Integer;
    /// <summary>Prüfling.</summary>
    FField: TAtlasInterfaceCostField;
    /// <summary>Zählt die Befehle.</summary>
    function Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
      const ADone: TProc<TJSONValue>): Boolean;
    /// <summary>Zählt das Setzen des Felds.</summary>
    procedure Show(const AText, AHint: string);
  public
    /// <summary>Vorgaben der Einstellungen und Prüfling.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Freigeben und Einstellungen zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Takt ohne Editor fragt den Server nicht und lässt das leere Feld in Ruhe.</summary>
    [Test]
    procedure WithoutEditorNothingHappens;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Analysis.UnitRelations.Contract,
  Atlas.IDE.Analysis.UnitRelations.Providers.Rules;

procedure TAtlasInterfaceCostFieldTests.Setup;
var
  mRules: IAtlasUnitRelationsRules;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FSent := 0;
  FShown := 0;
  mRules := TAtlasUnitRelationsRules.Create;
  FField := TAtlasInterfaceCostField.Create(Run, mRules);
  FField.SetHandler(Show);
end;

procedure TAtlasInterfaceCostFieldTests.TearDown;
begin
  FreeAndNil(FField);
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

function TAtlasInterfaceCostFieldTests.Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<TJSONValue>): Boolean;
begin
  Inc(FSent);
  Result := True;
end;

procedure TAtlasInterfaceCostFieldTests.Show(const AText, AHint: string);
begin
  Inc(FShown);
end;

procedure TAtlasInterfaceCostFieldTests.WithoutEditorNothingHappens;
begin
  FField.Update;
  FField.Hide;
  Assert.AreEqual(0, FSent, 'gesendet');
  Assert.AreEqual(0, FShown, 'gesetzt');
end;

end.

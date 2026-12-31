unit Atlas.IDE.Debugger.Debug.Internals.VisualizerFlow.Tests;

// Tests für die Entscheidungen der Debug-Visualisierer außerhalb von Erkennung und Text (#835, #1967):
// Ansichtsfenster, Optionen, neue Anmeldung, Art, Text und Atlas-Tooltip; ohne IDE.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasVisualizerFlowTests = class
  private
    /// <summary>Gefragte Ausdrücke, durch Komma getrennt.</summary>
    FAsked: string;
    /// <summary>Tooltip für „K“ vom Typ ATypeChain mit allen Arten außer AWithout.</summary>
    function Hover(const ATypeChain: TArray<string>; const AEvalResult: string; ACalls: Boolean;
      const AWithout: TAtlasVisualizerKinds): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ViewerOnlyForViewKinds;
    [Test]
    procedure OptionsFromSettings;
    [Test]
    procedure ReregisterOnSwitchOrKinds;
    [Test]
    procedure WantsAndShown;
    [Test]
    procedure HoverTextByKind;
    [Test]
    procedure HoverTextOfObjectWithoutKind;
    [Test]
    procedure HoverTextAsksClassNameOnlyWithCalls;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Debugger.Debug.Internals.Visualizers,
  Atlas.IDE.Debugger.Debug.Internals.VisualizerFlow;

const
  cNoKinds: TAtlasVisualizerKinds = [];
  cObject = '(FName:''Meier'')';
  cRect = '(Left:1; Top:2; Right:5; Bottom:7)';

{ TAtlasVisualizerFlowTests }

procedure TAtlasVisualizerFlowTests.Setup;
begin
  FAsked := '';
end;

procedure TAtlasVisualizerFlowTests.TearDown;
begin
  FAsked := '';
end;

function TAtlasVisualizerFlowTests.Hover(const ATypeChain: TArray<string>; const AEvalResult: string; ACalls: Boolean;
  const AWithout: TAtlasVisualizerKinds): string;
var
  mContext: TAtlasVisualizerContext;
  mOptions: TAtlasVisualizerOptions;
begin
  mOptions := TAtlasVisualizers.DefaultOptions;
  mOptions.Kinds := mOptions.Kinds - AWithout;
  mOptions.Evaluation := TAtlasVisualizerEvaluation.Properties;
  mContext := Default(TAtlasVisualizerContext);
  mContext.Eval :=
    function(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation; out AText: string): Boolean
    begin
      FAsked := FAsked + AExpression + ',';
      AText := '';
      if AExpression = '(K).ClassName' then
      begin
        AText := '''TKunde''';
      end
      else if AExpression = 'Pointer(K)' then
      begin
        AText := '$02A41F30';
      end
      else if AExpression = 'K.Name' then
      begin
        AText := '''Kunde1''';
      end;
      Result := AText <> '';
    end;
  Result := TAtlasVisualizerFlow.HoverText('K', ATypeChain, AEvalResult, ACalls, mOptions, mContext);
end;

procedure TAtlasVisualizerFlowTests.ViewerOnlyForViewKinds;
begin
  Assert.IsTrue(TAtlasVisualizerFlow.HasViewer(TAtlasVisualizerKind.Lists));
  Assert.IsTrue(TAtlasVisualizerFlow.HasViewer(TAtlasVisualizerKind.Graphics));
  Assert.IsFalse(TAtlasVisualizerFlow.HasViewer(TAtlasVisualizerKind.Guid));
  Assert.IsFalse(TAtlasVisualizerFlow.HasViewer(TAtlasVisualizerKind.Geometry));
  Assert.IsTrue(TAtlasVisualizerFlow.ValidType(0, 2));
  Assert.IsFalse(TAtlasVisualizerFlow.ValidType(2, 2));
  Assert.IsFalse(TAtlasVisualizerFlow.ValidType(-1, 2));
end;

procedure TAtlasVisualizerFlowTests.OptionsFromSettings;
var
  mSettings: TAtlasPluginSettings;
  mOptions: TAtlasVisualizerOptions;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.DebugVisualizerTypes := 'lists,json';
  mSettings.DebugVisualizerMaxLength := 77;
  PutSetting(mSettings, 'DebugVisualizerMaxImagePixels', 12345);
  mOptions := TAtlasVisualizerFlow.OptionsOf(mSettings);
  Assert.AreEqual(TAtlasVisualizerSettings.KindsText([TAtlasVisualizerKind.Lists, TAtlasVisualizerKind.Json]),
    TAtlasVisualizerSettings.KindsText(mOptions.Kinds));
  Assert.AreEqual(77, mOptions.MaxLength);
  Assert.AreEqual(12345, mOptions.MaxImagePixels);
  mOptions.NameFields := nil;
end;

procedure TAtlasVisualizerFlowTests.ReregisterOnSwitchOrKinds;
var
  mSettings: TAtlasPluginSettings;
  mOld: string;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mOld := TAtlasVisualizerFlow.Signature(mSettings);
  mSettings.DebugVisualizerMaxLength := mSettings.DebugVisualizerMaxLength + 1;
  Assert.AreEqual(mOld, TAtlasVisualizerFlow.Signature(mSettings));
  mSettings.DebugVisualizerTypes := 'json';
  Assert.AreNotEqual(mOld, TAtlasVisualizerFlow.Signature(mSettings));
  Assert.IsTrue(TAtlasVisualizerFlow.NeedsReregister(True, mOld, TAtlasVisualizerFlow.Signature(mSettings)));
  Assert.IsFalse(TAtlasVisualizerFlow.NeedsReregister(False, mOld, TAtlasVisualizerFlow.Signature(mSettings)));
  Assert.IsFalse(TAtlasVisualizerFlow.NeedsReregister(True, mOld, mOld));
end;

procedure TAtlasVisualizerFlowTests.WantsAndShown;
begin
  Assert.IsTrue(TAtlasVisualizerFlow.Wants(True, TAtlasVisualizerKind.Json, [TAtlasVisualizerKind.Json]));
  Assert.IsFalse(TAtlasVisualizerFlow.Wants(False, TAtlasVisualizerKind.Json, [TAtlasVisualizerKind.Json]));
  Assert.IsFalse(TAtlasVisualizerFlow.Wants(True, TAtlasVisualizerKind.Json, [TAtlasVisualizerKind.Lists]));
  Assert.AreEqual('3 Einträge', TAtlasVisualizerFlow.Shown('3 Einträge', '($1234)'));
  Assert.AreEqual('($1234)', TAtlasVisualizerFlow.Shown('', '($1234)'));
end;

procedure TAtlasVisualizerFlowTests.HoverTextByKind;
var
  mContext: TAtlasVisualizerContext;
begin
  mContext := Default(TAtlasVisualizerContext);
  Assert.AreEqual(TAtlasVisualizers.Replacement(TAtlasVisualizerKind.Geometry, 'K', 'TRect', cRect,
    TAtlasVisualizers.DefaultOptions, mContext), Hover(['TRect'], cRect, False, cNoKinds));
  Assert.AreNotEqual('', Hover(['TRect'], cRect, False, cNoKinds));
  Assert.AreEqual('', Hover(['TRect'], cRect, False, [TAtlasVisualizerKind.Geometry]), 'Art abgeschaltet');
end;

procedure TAtlasVisualizerFlowTests.HoverTextOfObjectWithoutKind;
begin
  Assert.AreEqual('TKunde · Kunde1', Hover(['Unit1.TKunde', 'TObject'], cObject, False, cNoKinds));
end;

procedure TAtlasVisualizerFlowTests.HoverTextAsksClassNameOnlyWithCalls;
begin
  Assert.AreEqual('', Hover(nil, cObject, False, cNoKinds));
  Assert.IsFalse(FAsked.Contains('ClassName'), FAsked);
  Assert.AreEqual('TKunde · Kunde1', Hover(nil, cObject, True, cNoKinds));
  Assert.IsTrue(FAsked.StartsWith('(K).ClassName,') or FAsked.Contains(',(K).ClassName,'), FAsked);
  FAsked := '';
  Assert.AreEqual('', Hover(nil, '42', True, cNoKinds));
  Assert.IsFalse(FAsked.Contains('ClassName'), 'Einfache Werte haben keine Klasse: ' + FAsked);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVisualizerFlowTests);

end.

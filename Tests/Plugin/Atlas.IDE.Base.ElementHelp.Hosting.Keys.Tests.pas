unit Atlas.IDE.Base.ElementHelp.Hosting.Keys.Tests;

// F1 in Atlas-Fenstern (#1886): AddKey hängt dem Besitzer eine Aktion mit F1 an, die nur gilt, solange ein Anbieter
// eine Seite kennt; ein Dockfenster bekommt sie beim Anlegen seines Frames. Nach der Freigabe der Hilfe bleiben die
// Aktionen der Fenster ohne Wirkung.

interface

uses
  System.Classes,
  Vcl.ActnList,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.IDE.Base.ElementHelp.Hosting.Keys,
  Atlas.ToolsApi.Windows.DockWindow;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasIdeHelpTests = class
  private
    FOwner: TForm;
    FDock: TAtlasIdeDockWindow;
    FHelp: TAtlasIdeHelp;
    /// <summary>Die F1-Aktion unter AOwner; nil ohne.</summary>
    function KeyOf(AOwner: TComponent): TAction;
    /// <summary>Meldet dem Dockfenster einen neuen Frame wie die IDE.</summary>
    function NewDockFrame: TCustomFrame;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KeyShowsTheTopicOfTheProvider;
    [Test]
    procedure KeyIsOffWithoutPage;
    [Test]
    procedure WithoutOwnerNothingHappens;
    [Test]
    procedure DockWindowGetsItsOwnTopic;
    [Test]
    procedure WindowTopicReplacesTheWindow;
    [Test]
    procedure KeysOutliveTheHelpWithoutEffect;
    [Test]
    procedure FreedHelpLeavesNewWindowsAlone;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.Vcl.Diagnostics.PluginFrame,
  Atlas.Tests.DockFake;

type
  /// <summary>Kennt genau die Kennung Known und merkt sich die gezeigte.</summary>
  TFakeProvider = class(TInterfacedObject, IAtlasHelpProvider)
  public
    Known: string;
    Shown: string;
    function HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
    function ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
  end;

var
  GProvider: TFakeProvider;
  /// <summary>Hält GProvider bis zum TearDown.</summary>
  GProviderRef: IInterface;

{ TFakeProvider }

function TFakeProvider.HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := ATopic.Id = Known;
end;

function TFakeProvider.ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
begin
  Shown := ATopic.Id;
  Result := True;
end;

/// <summary>Immer die Regel AId.</summary>
function RuleTopic(const AId: string): TAtlasHelpTopicFunc;
begin
  Result :=
    function(out ATopic: TAtlasHelpTopic): Boolean
    begin
      ATopic.Kind := TAtlasHelpKind.Rule;
      ATopic.Id := AId;
      Result := True;
    end;
end;

{ TAtlasIdeHelpTests }

function TAtlasIdeHelpTests.KeyOf(AOwner: TComponent): TAction;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AOwner.ComponentCount - 1 do
  begin
    if AOwner.Components[mIndex] is TActionList then
    begin
      Exit(TActionList(AOwner.Components[mIndex]).Actions[0] as TAction);
    end;
  end;
end;

function TAtlasIdeHelpTests.NewDockFrame: TCustomFrame;
begin
  Result := TAtlasDiagnosticsFrame.Create(FOwner);
  Result.Parent := FOwner;
  FDock.FrameCreated(Result);
end;

procedure TAtlasIdeHelpTests.Setup;
begin
  GProvider := TFakeProvider.Create;
  GProviderRef := GProvider;
  GProvider.Known := 'known';
  FOwner := TForm.CreateNew(nil);
  FDock := TAtlasIdeDockWindow.Create(TFakeDock.Create, False);
  FHelp := TAtlasIdeHelp.Create(
    function: TArray<IInterface>
    begin
      Result := TArray<IInterface>.Create(GProviderRef);
    end);
end;

procedure TAtlasIdeHelpTests.TearDown;
begin
  FreeAndNil(FHelp);
  // Gibt eine gemeldete Form mit frei.
  if FDock.Form <> nil then
  begin
    FOwner := nil;
  end;
  FreeAndNil(FDock);
  FreeAndNil(FOwner);
  GProvider := nil;
  GProviderRef := nil;
end;

procedure TAtlasIdeHelpTests.KeyShowsTheTopicOfTheProvider;
var
  mAction: TAction;
begin
  FHelp.AddKey(FOwner, RuleTopic('known'));
  mAction := KeyOf(FOwner);
  mAction.OnUpdate(mAction);
  Assert.IsTrue(mAction.Enabled);
  mAction.OnExecute(mAction);
  Assert.AreEqual('known', GProvider.Shown);
end;

procedure TAtlasIdeHelpTests.KeyIsOffWithoutPage;
var
  mAction: TAction;
begin
  FHelp.AddKey(FOwner, RuleTopic('unknown'));
  mAction := KeyOf(FOwner);
  mAction.OnUpdate(mAction);
  Assert.IsFalse(mAction.Enabled);
end;

procedure TAtlasIdeHelpTests.WithoutOwnerNothingHappens;
begin
  FHelp.AddKey(nil, RuleTopic('known'));
  Assert.IsNull(KeyOf(FOwner));
end;

procedure TAtlasIdeHelpTests.DockWindowGetsItsOwnTopic;
var
  mAction: TAction;
begin
  mAction := KeyOf(NewDockFrame);
  mAction.OnExecute(mAction);
  Assert.AreEqual(TFakeDock.cIdentifier, GProvider.Shown);
end;

procedure TAtlasIdeHelpTests.WindowTopicReplacesTheWindow;
var
  mAction: TAction;
begin
  mAction := KeyOf(NewDockFrame);
  // Auch für ein schon angelegtes Fenster.
  FHelp.SetWindowTopic(TFakeDock.cIdentifier, RuleTopic('known'));
  mAction.OnExecute(mAction);
  Assert.AreEqual('known', GProvider.Shown);
end;

procedure TAtlasIdeHelpTests.KeysOutliveTheHelpWithoutEffect;
var
  mAction: TAction;
begin
  FHelp.AddKey(FOwner, RuleTopic('known'));
  FreeAndNil(FHelp);
  mAction := KeyOf(FOwner);
  mAction.OnUpdate(mAction);
  Assert.IsFalse(mAction.Enabled);
  mAction.OnExecute(mAction);
  Assert.AreEqual('', GProvider.Shown);
end;

procedure TAtlasIdeHelpTests.FreedHelpLeavesNewWindowsAlone;
begin
  FreeAndNil(FHelp);
  Assert.IsNull(KeyOf(NewDockFrame));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeHelpTests);

end.

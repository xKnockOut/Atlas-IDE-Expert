unit Atlas.IDE.Base.Settings.Adapters.SectionHost.Tests;

// Bausteine eines Abschnitts über der Seite: Bindung je Art, eigene Elemente mit Punkt, Verhalten nach dem Schließen.

interface

uses
  System.Classes,
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasSettingsSectionHostTests = class
  private
    FControl: TComponent;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Elemente mit Schlüssel werden mit der Art ihres Werts an die Einstellung gebunden.</summary>
    [Test]
    procedure BindsByKind;
    /// <summary>Der Schalter des Moduls heißt wie im Katalog.</summary>
    [Test]
    procedure ModuleSwitchTakesCatalogCaption;
    /// <summary>Eigene Elemente bekommen einen Punkt, geteilte Schlüssel keinen.</summary>
    [Test]
    procedure OwnElementsAreMarked;
    /// <summary>Anzeige und Werte einer Auswahl müssen gleich lang sein.</summary>
    [Test]
    procedure ChoiceNeedsValuePerCaption;
    /// <summary>Nach dem Schließen der Seite entsteht nichts mehr.</summary>
    [Test]
    procedure ClosedPageAddsNothing;
    /// <summary>Zahl, Text und Auswahl eines Abschnitts bekommen ihren Punkt am Element der Seite.</summary>
    [Test]
    procedure OwnInputsAreMarkedOnTheirControl;
    /// <summary>Überschrift und Hinweis stehen ohne Einstellung auf der Seite.</summary>
    [Test]
    procedure TitleAndHintNeedNoSetting;
    /// <summary>Anhang, Sperre und Auffrischen erreichen die Seite mit den richtigen Elementen.</summary>
    [Test]
    procedure PageGetsRowAnchorAndLock;
    /// <summary>Auskünfte kommen von der Seite: Fenster bereit, Einstellung vorhanden, Sprung dorthin.</summary>
    [Test]
    procedure AnswersComeFromThePage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Base.Settings.Contract.SectionPage,
  Atlas.IDE.Base.Settings.Adapters.SectionHost;

type
  /// <summary>Seite, die ihre Aufrufe als Text festhält; jedes Element ist dasselbe.</summary>
  TFakePage = class(TInterfacedObject, IAtlasSettingsSectionPage)
  private
    FOpen: Boolean;
    FControl: TComponent;
    FLog: string;
    /// <summary>Hält AText fest und liefert das Element.</summary>
    function Added(const AText: string): TComponent;
    /// <summary>Name von AComponent im Protokoll; „Element“ für das der Seite.</summary>
    function NameIn(AComponent: TComponent): string;
  public
    /// <summary>Seite mit dem Element AControl; AOpen: Sie lebt noch.</summary>
    constructor Create(AControl: TComponent; AOpen: Boolean);
    /// <inheritdoc/>
    function IsOpen: Boolean;
    /// <inheritdoc/>
    procedure AddTitle(const ACaption: string);
    /// <inheritdoc/>
    function AddHint(const AText: string; AHeight: Integer): TComponent;
    /// <inheritdoc/>
    function AddCheck(const ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddNumber(const ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddText(const ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddChoice(const ACaption: string; const ACaptions: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddKey(const ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddRow(AHeight: Integer): TComponent;
    /// <inheritdoc/>
    function NameOf(const AKey: string): string;
    /// <inheritdoc/>
    function CaptionOf(const AName, AFallback: string): string;
    /// <inheritdoc/>
    procedure Bind(const AName: string; AControl: TComponent; AKind: TAtlasSettingsBindingKind;
      const AValues: TArray<string>);
    /// <inheritdoc/>
    procedure Mark(AControl: TComponent; const AKeys: TArray<string>; AMark: Boolean);
    /// <inheritdoc/>
    procedure Attach(ARow, AAnchor: TComponent);
    /// <inheritdoc/>
    procedure Changed;
    /// <inheritdoc/>
    procedure Allow(AControl: TComponent; AEnabled: Boolean);
    /// <inheritdoc/>
    function ListReady(AControl: TComponent): Boolean;
    /// <inheritdoc/>
    function Reveal(const AKey: string): Boolean;
    /// <inheritdoc/>
    function Shows(const AKey: string): Boolean;
    /// <summary>Aufrufe seit dem letzten Abruf.</summary>
    function TakeLog: string;
  end;

{ TFakePage }

constructor TFakePage.Create(AControl: TComponent; AOpen: Boolean);
begin
  inherited Create;
  FControl := AControl;
  FOpen := AOpen;
end;

function TFakePage.Added(const AText: string): TComponent;
begin
  FLog := FLog + AText + ';';
  Result := FControl;
end;

function TFakePage.NameIn(AComponent: TComponent): string;
begin
  Result := 'fremd';
  if AComponent = FControl then
  begin
    Result := 'Element';
  end
  else if AComponent = nil then
  begin
    Result := 'nichts';
  end;
end;

function TFakePage.IsOpen: Boolean;
begin
  Result := FOpen;
end;

procedure TFakePage.AddTitle(const ACaption: string);
begin
  Added('Titel ' + ACaption);
end;

function TFakePage.AddHint(const AText: string; AHeight: Integer): TComponent;
begin
  Result := Added('Hinweis ' + AText + ' ' + AHeight.ToString);
end;

function TFakePage.AddCheck(const ACaption: string): TComponent;
begin
  Result := Added('Haken ' + ACaption);
end;

function TFakePage.AddNumber(const ACaption: string): TComponent;
begin
  Result := Added('Zahl ' + ACaption);
end;

function TFakePage.AddText(const ACaption: string): TComponent;
begin
  Result := Added('Text ' + ACaption);
end;

function TFakePage.AddChoice(const ACaption: string; const ACaptions: TArray<string>): TComponent;
begin
  Result := Added('Auswahl ' + ACaption + ' ' + string.Join(',', ACaptions));
end;

function TFakePage.AddKey(const ACaption: string): TComponent;
begin
  Result := Added('Taste ' + ACaption);
end;

function TFakePage.AddRow(AHeight: Integer): TComponent;
begin
  Result := Added('Zeile ' + AHeight.ToString);
end;

function TFakePage.NameOf(const AKey: string): string;
begin
  Result := 'N' + AKey;
end;

function TFakePage.CaptionOf(const AName, AFallback: string): string;
begin
  Result := AFallback + ' zu ' + AName;
end;

procedure TFakePage.Bind(const AName: string; AControl: TComponent; AKind: TAtlasSettingsBindingKind;
  const AValues: TArray<string>);
begin
  Added(Format('Bindung %s %d %s', [AName, Ord(AKind), string.Join(',', AValues)]).TrimRight);
end;

procedure TFakePage.Mark(AControl: TComponent; const AKeys: TArray<string>; AMark: Boolean);
begin
  Added(Format('Punkt %s %d', [string.Join(',', AKeys), Ord(AMark)]));
  Assert.IsTrue(AControl = FControl, 'Punkt am Element der Seite');
end;

procedure TFakePage.Attach(ARow, AAnchor: TComponent);
begin
  Added('Anhang ' + NameIn(ARow) + ' an ' + NameIn(AAnchor));
end;

procedure TFakePage.Changed;
begin
  Added('neu');
end;

procedure TFakePage.Allow(AControl: TComponent; AEnabled: Boolean);
begin
  Added('Sperre ' + NameIn(AControl) + ' ' + BoolToStr(AEnabled, True));
end;

function TFakePage.ListReady(AControl: TComponent): Boolean;
begin
  Result := FOpen and (AControl = FControl);
end;

function TFakePage.Reveal(const AKey: string): Boolean;
begin
  Added('Sprung ' + AKey);
  Result := AKey = 'da';
end;

function TFakePage.Shows(const AKey: string): Boolean;
begin
  Result := AKey = 'da';
end;

function TFakePage.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

{ TAtlasSettingsSectionHostTests }

procedure TAtlasSettingsSectionHostTests.Setup;
begin
  FControl := TComponent.Create(nil);
end;

procedure TAtlasSettingsSectionHostTests.TearDown;
begin
  FreeAndNil(FControl);
end;

procedure TAtlasSettingsSectionHostTests.BindsByKind;
var
  mPage: TFakePage;
  mHost: IAtlasSettingsSectionHost;
begin
  mPage := TFakePage.Create(FControl, True);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  Assert.IsTrue(mHost.AddSwitch('a', 'A') = FControl);
  Assert.AreEqual('Haken A;Bindung Na 0;', mPage.TakeLog);
  mHost.AddNumber('b', 'B');
  Assert.AreEqual('Zahl B;Bindung Nb 1;', mPage.TakeLog);
  mHost.AddText('c', 'C');
  Assert.AreEqual('Text C;Bindung Nc 1;', mPage.TakeLog);
  mHost.AddKey('d', 'D');
  Assert.AreEqual('Taste D;Bindung Nd 2;', mPage.TakeLog);
  mHost.AddChoice('e', 'E', TArray<string>.Create('eins', 'zwei'), TArray<string>.Create('1', '2'));
  Assert.AreEqual('Auswahl E eins,zwei;Bindung Ne 3 1,2;', mPage.TakeLog);
end;

procedure TAtlasSettingsSectionHostTests.ModuleSwitchTakesCatalogCaption;
var
  mPage: TFakePage;
  mHost: IAtlasSettingsSectionHost;
begin
  mPage := TFakePage.Create(FControl, True);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  mHost.AddModuleSwitch('a');
  Assert.AreEqual('Haken a zu Na;Bindung Na 0;', mPage.TakeLog);
end;

procedure TAtlasSettingsSectionHostTests.OwnElementsAreMarked;
var
  mPage: TFakePage;
  mHost: IAtlasSettingsSectionHost;
  mKeys: TArray<string>;
begin
  mPage := TFakePage.Create(FControl, True);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  mKeys := TArray<string>.Create('x', 'y');
  mHost.AddOwnCheck('A', mKeys);
  Assert.AreEqual('Haken A;Punkt x,y 1;', mPage.TakeLog);
  mHost.AddRow(30, mKeys);
  Assert.AreEqual('Zeile 30;Punkt x,y 1;', mPage.TakeLog);
  mHost.ShareKeys(FControl, mKeys);
  Assert.AreEqual('Punkt x,y 0;', mPage.TakeLog);
end;

procedure TAtlasSettingsSectionHostTests.ChoiceNeedsValuePerCaption;
var
  mHost: IAtlasSettingsSectionHost;
begin
  mHost := TAtlasSettingsSectionHost.Create(TFakePage.Create(FControl, True) as IAtlasSettingsSectionPage);
  Assert.WillRaise(
    procedure
    begin
      mHost.AddChoice('e', 'E', TArray<string>.Create('eins', 'zwei'), TArray<string>.Create('1'));
    end, EAtlasSettingsKey);
end;

procedure TAtlasSettingsSectionHostTests.ClosedPageAddsNothing;
var
  mPage: TFakePage;
  mHost: IAtlasSettingsSectionHost;
begin
  mPage := TFakePage.Create(FControl, False);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  Assert.IsTrue(mHost.AddSwitch('a', 'A') = nil);
  Assert.IsTrue(mHost.AddModuleSwitch('a') = nil);
  Assert.IsTrue(mHost.AddChoice('e', 'E', TArray<string>.Create('eins'), nil) = nil);
  Assert.AreEqual('', mPage.TakeLog);
end;

procedure TAtlasSettingsSectionHostTests.OwnInputsAreMarkedOnTheirControl;
var
  mPage: TFakePage;
  mHost: IAtlasSettingsSectionHost;
  mKeys: TArray<string>;
begin
  mPage := TFakePage.Create(FControl, True);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  mKeys := TArray<string>.Create('x', 'y');
  Assert.IsTrue(mHost.AddOwnNumber('B', mKeys) = FControl);
  Assert.AreEqual('Zahl B;Punkt x,y 1;', mPage.TakeLog);
  Assert.IsTrue(mHost.AddOwnText('C', mKeys) = FControl);
  Assert.AreEqual('Text C;Punkt x,y 1;', mPage.TakeLog);
  Assert.IsTrue(mHost.AddOwnChoice('E', TArray<string>.Create('eins', 'zwei'), mKeys) = FControl);
  Assert.AreEqual('Auswahl E eins,zwei;Punkt x,y 1;', mPage.TakeLog, 'Anzeige und Schlüssel nicht vertauscht');
end;

procedure TAtlasSettingsSectionHostTests.TitleAndHintNeedNoSetting;
var
  mPage: TFakePage;
  mHost: IAtlasSettingsSectionHost;
begin
  mPage := TFakePage.Create(FControl, True);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  mHost.AddTitle('Farben');
  Assert.IsTrue(mHost.AddHint('Gilt sofort.', 40) = FControl);
  Assert.AreEqual('Titel Farben;Hinweis Gilt sofort. 40;', mPage.TakeLog);
end;

procedure TAtlasSettingsSectionHostTests.PageGetsRowAnchorAndLock;
var
  mPage: TFakePage;
  mHost: IAtlasSettingsSectionHost;
begin
  mPage := TFakePage.Create(FControl, True);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  mHost.Attach(FControl, nil);
  Assert.AreEqual('Anhang Element an nichts;', mPage.TakeLog);
  mHost.Attach(nil, FControl);
  Assert.AreEqual('Anhang nichts an Element;', mPage.TakeLog);
  mHost.Allow(FControl, False);
  Assert.AreEqual('Sperre Element False;', mPage.TakeLog);
  mHost.Allow(FControl, True);
  Assert.AreEqual('Sperre Element True;', mPage.TakeLog);
  mHost.Changed;
  Assert.AreEqual('neu;', mPage.TakeLog);
end;

procedure TAtlasSettingsSectionHostTests.AnswersComeFromThePage;
var
  mHost: IAtlasSettingsSectionHost;
  mPage: TFakePage;
  mClosed: IAtlasSettingsSectionHost;
begin
  mPage := TFakePage.Create(FControl, True);
  mHost := TAtlasSettingsSectionHost.Create(mPage);
  Assert.IsTrue(mHost.ListReady(FControl));
  Assert.IsFalse(mHost.ListReady(nil), 'fremdes Element');
  Assert.IsTrue(mHost.Shows('da'));
  Assert.IsFalse(mHost.Shows('fehlt'));
  Assert.AreEqual('', mPage.TakeLog, 'Nachfragen springt nicht');
  Assert.IsTrue(mHost.Reveal('da'));
  Assert.IsFalse(mHost.Reveal('fehlt'));
  Assert.AreEqual('Sprung da;Sprung fehlt;', mPage.TakeLog);
  mClosed := TAtlasSettingsSectionHost.Create(TFakePage.Create(FControl, False) as IAtlasSettingsSectionPage);
  Assert.IsFalse(mClosed.ListReady(FControl), 'Seite geschlossen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsSectionHostTests);

end.

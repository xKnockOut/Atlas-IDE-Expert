unit Atlas.IDE.Base.Adapters.ModuleContributions.Tests;

// Tests zu TAtlasModuleContributionsAdapter (#3093): Der Vertrag fragt bei jedem Aufruf die Registry der Shell,
// Beiträge kommen und gehen mit dem Modul.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TModuleContributionsAdapterTests = class
  public
    /// <summary>Befehle und First folgen dem angemeldeten Modul.</summary>
    [Test]
    procedure CommandsFollowTheRegistry;
    /// <summary>Liefert die Shell keine Registry, ist alles leer.</summary>
    [Test]
    procedure WithoutRegistryNothing;
    /// <summary>Ereignisse der IDE erreichen die Hörer des Moduls; ein Fehler eines Hörers steht im Ergebnis.
    /// </summary>
    [Test]
    procedure ListenersHearEveryEvent;
    /// <summary>Menüeinträge kommen je Ort; FindMenuEntry übergeht Einträge ohne Beschriftung.</summary>
    [Test]
    procedure MenuEntriesByPlace;
    /// <summary>IsVisible fragt die Bedingung des Befehls; ohne Bedingung ist er sichtbar.</summary>
    [Test]
    procedure IsVisibleAsksTheCommand;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ModuleContributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Adapters.ModuleContributions;

type
  TFakeModule = class(TInterfacedObject, IAtlasModule)
  public
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

  TFakeCommands = class(TInterfacedObject, IAtlasCommandSource)
  public
    function Commands: TArray<TAtlasModuleCommand>;
  end;

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := 'atlas.fake';
end;

procedure TFakeModule.Start;
begin
end;

procedure TFakeModule.Stop;
begin
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := True;
end;

function TFakeCommands.Commands: TArray<TAtlasModuleCommand>;
var
  mCommand: TAtlasModuleCommand;
begin
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := 'fake.run';
  mCommand.Caption := 'Fake';
  SetLength(Result, 1);
  Result[0] := mCommand;
end;

type
  TFakeListener = class(TInterfacedObject, IAtlasFollowsEditorView, IAtlasAppliesSettings, IAtlasFollowsTheme,
    IAtlasFollowsSaves)
  public
    Log: string;
    procedure EditorViewActivated;
    procedure ApplySettings;
    procedure ThemeChanged;
    procedure FileSaved(const AFileName: string);
  end;

  TFakeMenu = class(TInterfacedObject, IAtlasMenuSource)
  public
    function MenuEntries: TArray<TAtlasMenuEntry>;
  end;

procedure TFakeListener.EditorViewActivated;
begin
  Log := Log + 'view;';
end;

procedure TFakeListener.ApplySettings;
begin
  raise Exception.Create('Einstellung kaputt');
end;

procedure TFakeListener.ThemeChanged;
begin
  Log := Log + 'theme;';
end;

procedure TFakeListener.FileSaved(const AFileName: string);
begin
  Log := Log + 'saved:' + AFileName + ';';
end;

function MenuEntry(const AId, ACaption: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := AId;
  Result.Caption := ACaption;
  Result.Place := APlace;
end;

function TFakeMenu.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := [MenuEntry('fake.run', 'Run', TAtlasMenuPlace.AtlasMenu),
    MenuEntry('fake.context', 'Context', TAtlasMenuPlace.EditorContext),
    MenuEntry('fake.separator', '', TAtlasMenuPlace.AtlasMenu)];
end;

function RegistryOf(const ARegistry: IAtlasModuleRegistry): TFunc<IAtlasModuleRegistry>;
begin
  Result :=
    function: IAtlasModuleRegistry
    begin
      Result := ARegistry;
    end;
end;

procedure TModuleContributionsAdapterTests.CommandsFollowTheRegistry;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mSource: IInterface;
  mContributions: IAtlasModuleContributions;
  mCommand: TAtlasModuleCommand;
  mFirst: IAtlasCommandSource;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mContributions := TAtlasModuleContributionsAdapter.Create(RegistryOf(mRegistry));
  Assert.AreEqual(0, Integer(Length(mContributions.Commands)), 'vor der Anmeldung');
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mSource := TFakeCommands.Create as IAtlasCommandSource;
  mScope.Provide(IAtlasCommandSource, mSource);
  Assert.AreEqual(1, Integer(Length(mContributions.Commands)));
  Assert.IsTrue(mContributions.FindCommand('FAKE.RUN', mCommand), 'ohne Groß/klein');
  Assert.AreEqual('Fake', mCommand.Caption);
  Assert.IsTrue(mContributions.Offers('fake.run'));
  Assert.IsTrue(mContributions.First(IAtlasCommandSource, mFirst));
  Assert.IsTrue(mFirst = mSource as IAtlasCommandSource, 'derselbe Beitrag');
  mFirst := nil;
  mScope := nil;
  mRegistry.UnregisterModule('atlas.fake');
  Assert.AreEqual(0, Integer(Length(mContributions.Commands)), 'mit dem Modul weg');
  mSource := nil;
  mContributions := nil;
  mRegistry := nil;
end;

procedure TModuleContributionsAdapterTests.WithoutRegistryNothing;
var
  mContributions: IAtlasModuleContributions;
  mCommand: TAtlasModuleCommand;
begin
  mContributions := TAtlasModuleContributionsAdapter.Create(nil);
  Assert.AreEqual(0, Integer(Length(mContributions.Commands)));
  Assert.IsFalse(mContributions.FindCommand('fake.run', mCommand));
  Assert.AreEqual(0, Integer(Length(mContributions.Keys)));
  Assert.AreEqual('', mContributions.HoverValue('x', nil, ''));
  mContributions := TAtlasModuleContributionsAdapter.Create(RegistryOf(nil));
  Assert.AreEqual(0, Integer(Length(mContributions.MenuEntries(TAtlasMenuPlace.AtlasMenu))));
end;

procedure TModuleContributionsAdapterTests.ListenersHearEveryEvent;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mListener: TFakeListener;
  mItem: IInterface;
  mContributions: IAtlasModuleContributions;
  mErrors: TArray<string>;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mContributions := TAtlasModuleContributionsAdapter.Create(RegistryOf(mRegistry));
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mListener := TFakeListener.Create;
  mItem := mListener as IAtlasFollowsTheme;
  mScope.Provide(IAtlasFollowsEditorView, mItem);
  mScope.Provide(IAtlasAppliesSettings, mItem);
  mScope.Provide(IAtlasFollowsTheme, mItem);
  mScope.Provide(IAtlasFollowsSaves, mItem);
  Assert.AreEqual(1, Integer(Length(mContributions.Active(IAtlasFollowsSaves))), 'ein aktiver Hörer');
  Assert.AreEqual(0, Integer(Length(mContributions.EditorViewActivated)), 'Editor ohne Fehler');
  Assert.AreEqual(0, Integer(Length(mContributions.ThemeChanged)), 'Thema ohne Fehler');
  Assert.AreEqual(0, Integer(Length(mContributions.FileSaved('Kasse.pas'))), 'Speichern ohne Fehler');
  Assert.AreEqual('view;theme;saved:Kasse.pas;', mListener.Log);
  mErrors := mContributions.ApplySettings;
  Assert.AreEqual(1, Integer(Length(mErrors)), 'der Fehler des Hörers');
  Assert.IsTrue(mErrors[0].StartsWith('IAtlasAppliesSettings: Exception: '), mErrors[0]);
  Assert.IsTrue(mErrors[0].Contains('Einstellung kaputt'), mErrors[0]);
  mItem := nil;
  mScope := nil;
  mRegistry.UnregisterModule('atlas.fake');
  Assert.AreEqual(0, Integer(Length(mContributions.Active(IAtlasFollowsSaves))), 'mit dem Modul weg');
end;

procedure TModuleContributionsAdapterTests.MenuEntriesByPlace;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mContributions: IAtlasModuleContributions;
  mEntry: TAtlasMenuEntry;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mContributions := TAtlasModuleContributionsAdapter.Create(RegistryOf(mRegistry));
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mScope.Provide(IAtlasMenuSource, TFakeMenu.Create as IAtlasMenuSource);
  Assert.AreEqual(2, Integer(Length(mContributions.MenuEntries(TAtlasMenuPlace.AtlasMenu))), 'Atlas-Menü');
  Assert.AreEqual(1, Integer(Length(mContributions.MenuEntries(TAtlasMenuPlace.EditorContext))), 'Editor');
  Assert.AreEqual(0, Integer(Length(mContributions.MenuEntries(TAtlasMenuPlace.Gallery))), 'Galerie');
  Assert.IsTrue(mContributions.FindMenuEntry(TAtlasMenuPlace.AtlasMenu, 'FAKE.RUN', mEntry), 'ohne Groß/klein');
  Assert.AreEqual('Run', mEntry.Caption);
  Assert.IsFalse(mContributions.FindMenuEntry(TAtlasMenuPlace.AtlasMenu, 'fake.separator', mEntry),
    'ohne Beschriftung');
  Assert.AreEqual('', mEntry.CommandId, 'nicht gefunden: leerer Eintrag');
  Assert.IsFalse(mContributions.FindMenuEntry(TAtlasMenuPlace.AtlasMenu, 'fake.context', mEntry), 'anderer Ort');
  mScope := nil;
  mRegistry.UnregisterModule('atlas.fake');
end;

procedure TModuleContributionsAdapterTests.IsVisibleAsksTheCommand;
var
  mContributions: IAtlasModuleContributions;
  mCommand: TAtlasModuleCommand;
  mShown: Boolean;
begin
  mContributions := TAtlasModuleContributionsAdapter.Create(nil);
  mCommand := Default(TAtlasModuleCommand);
  Assert.IsTrue(mContributions.IsVisible(mCommand), 'ohne Bedingung');
  mShown := False;
  mCommand.Visible :=
    function: Boolean
    begin
      Result := mShown;
    end;
  Assert.IsFalse(mContributions.IsVisible(mCommand), 'Bedingung falsch');
  mShown := True;
  Assert.IsTrue(mContributions.IsVisible(mCommand), 'Bedingung wahr');
end;

initialization
  TDUnitX.RegisterTestFixture(TModuleContributionsAdapterTests);

end.

unit Atlas.IDE.Base.Adapters.ActivityBarSources.Tests;

// Beiträge der Leisten: Befehle und Einträge bei jedem Abruf neu, Einstellungen und Thema weitergegeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasActivityBarSourcesTests = class
  public
    /// <summary>Beschriftungen folgen der Sprache: jeder Abruf fragt neu.</summary>
    [Test]
    procedure ReadsCaptionsEachTime;
    /// <summary>Neue Einstellungen und ein anderes Thema erreichen die Leisten je einmal.</summary>
    [Test]
    procedure PassesSettingsAndTheme;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Adapters.ActivityBarSources;

{ TAtlasActivityBarSourcesTests }

procedure TAtlasActivityBarSourcesTests.ReadsCaptionsEachTime;
var
  mHooks: TAtlasActivityBarSourcesHooks;
  mCommands: IAtlasCommandSource;
  mMenu: IAtlasMenuSource;
  mCaption: string;
begin
  mHooks := Default(TAtlasActivityBarSourcesHooks);
  mHooks.Commands :=
    function: TArray<TAtlasModuleCommand>
    begin
      Result := nil;
      SetLength(Result, 1);
      Result[0].Caption := mCaption;
    end;
  mHooks.MenuEntries :=
    function: TArray<TAtlasMenuEntry>
    begin
      Result := nil;
      SetLength(Result, 1);
      Result[0].Caption := mCaption + '…';
    end;
  mCommands := TAtlasActivityBarSources.Create(mHooks);
  mMenu := mCommands as IAtlasMenuSource;
  mCaption := 'Leiste';
  Assert.AreEqual('Leiste', mCommands.Commands[0].Caption);
  Assert.AreEqual('Leiste…', mMenu.MenuEntries[0].Caption);
  mCaption := 'Bar';
  Assert.AreEqual('Bar', mCommands.Commands[0].Caption);
  Assert.AreEqual('Bar…', mMenu.MenuEntries[0].Caption);
end;

procedure TAtlasActivityBarSourcesTests.PassesSettingsAndTheme;
var
  mHooks: TAtlasActivityBarSourcesHooks;
  mSettings: IAtlasAppliesSettings;
  mLog: string;
begin
  mHooks := Default(TAtlasActivityBarSourcesHooks);
  mHooks.ApplySettings :=
    procedure
    begin
      mLog := mLog + 'E';
    end;
  mHooks.ThemeChanged :=
    procedure
    begin
      mLog := mLog + 'T';
    end;
  mSettings := TAtlasActivityBarSources.Create(mHooks);
  mSettings.ApplySettings;
  (mSettings as IAtlasFollowsTheme).ThemeChanged;
  Assert.AreEqual('ET', mLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityBarSourcesTests);

end.

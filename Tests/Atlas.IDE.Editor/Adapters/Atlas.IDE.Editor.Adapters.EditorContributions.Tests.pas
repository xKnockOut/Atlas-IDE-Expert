unit Atlas.IDE.Editor.Adapters.EditorContributions.Tests;

// Tests der Beiträge des Editors zu den Abläufen von Base (Atlas.IDE.Editor.Adapters.EditorContributions, #2935):
// der Adapter reicht Einstellungen, Thema und Befehle an die gesetzten Methodenreferenzen weiter und tut ohne sie
// nichts.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Adapters.EditorContributions;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorContributionsTests = class
  public
    /// <summary>Ohne Methodenreferenzen tut der Adapter nichts und liefert keine Befehle.</summary>
    [Test]
    procedure AdapterWithoutHooksDoesNothing;
    /// <summary>Einstellungen, Thema und Befehle kommen bei den Methodenreferenzen an.</summary>
    [Test]
    procedure AdapterCallsItsHooks;
    /// <summary>Base findet die Beiträge über die Schnittstellen des Moduls (Supports wie in
    /// Atlas.IDE.Base.Core.Modules.Contributions); der Aufruf über sie kommt bei denselben Methodenreferenzen an.
    /// </summary>
    [Test]
    procedure BaseReachesHooksThroughInterfaces;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Liste mit dem einen Befehl AId.</summary>
function OneCommand(const AId: string): TArray<TAtlasModuleCommand>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Id := AId;
  Result[0].Caption := 'X';
end;

procedure TAtlasEditorContributionsTests.AdapterWithoutHooksDoesNothing;
var
  mHooks: TAtlasEditorContributionHooks;
  mAdapter: TAtlasEditorContributionsAdapter;
begin
  mHooks := Default(TAtlasEditorContributionHooks);
  mAdapter := TAtlasEditorContributionsAdapter.Create(mHooks);
  try
    mAdapter.ApplySettings;
    mAdapter.ThemeChanged;
    Assert.AreEqual(0, Integer(Length(mAdapter.Commands)));
  finally
    mAdapter.Free;
  end;
end;

procedure TAtlasEditorContributionsTests.AdapterCallsItsHooks;
var
  mHooks: TAtlasEditorContributionHooks;
  mAdapter: TAtlasEditorContributionsAdapter;
  mSettings, mThemes, mAsked: Integer;
begin
  mSettings := 0;
  mThemes := 0;
  mAsked := 0;
  mHooks := Default(TAtlasEditorContributionHooks);
  mHooks.ApplySettings := procedure begin Inc(mSettings); end;
  mHooks.ThemeChanged := procedure begin Inc(mThemes); end;
  mHooks.Commands :=
    function: TArray<TAtlasModuleCommand>
    begin
      Inc(mAsked);
      Result := OneCommand('x');
    end;
  mAdapter := TAtlasEditorContributionsAdapter.Create(mHooks);
  try
    mAdapter.ApplySettings;
    mAdapter.ApplySettings;
    mAdapter.ThemeChanged;
    Assert.AreEqual(2, mSettings);
    Assert.AreEqual(1, mThemes);
    Assert.AreEqual(1, Integer(Length(mAdapter.Commands)));
    Assert.AreEqual(1, Integer(Length(mAdapter.Commands)));
    Assert.AreEqual(2, mAsked, 'bei jedem Aufruf neu gebaut');
  finally
    mAdapter.Free;
  end;
end;

procedure TAtlasEditorContributionsTests.BaseReachesHooksThroughInterfaces;
var
  mHooks: TAtlasEditorContributionHooks;
  mItem: IInterface;
  mSettings: IAtlasAppliesSettings;
  mTheme: IAtlasFollowsTheme;
  mCommands: IAtlasCommandSource;
  mCalls: string;
begin
  mCalls := '';
  mHooks := Default(TAtlasEditorContributionHooks);
  mHooks.ApplySettings := procedure begin mCalls := mCalls + 'settings;'; end;
  mHooks.ThemeChanged := procedure begin mCalls := mCalls + 'theme;'; end;
  mHooks.Commands :=
    function: TArray<TAtlasModuleCommand>
    begin
      mCalls := mCalls + 'commands;';
      Result := OneCommand('atlas.x');
    end;
  mItem := TAtlasEditorContributionsAdapter.Create(mHooks);
  Assert.IsTrue(Supports(mItem, IAtlasAppliesSettings, mSettings), 'Einstellungen');
  Assert.IsTrue(Supports(mItem, IAtlasFollowsTheme, mTheme), 'Thema');
  Assert.IsTrue(Supports(mItem, IAtlasCommandSource, mCommands), 'Befehle');
  mSettings.ApplySettings;
  mTheme.ThemeChanged;
  Assert.AreEqual('atlas.x', mCommands.Commands[0].Id);
  Assert.AreEqual('settings;theme;commands;', mCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorContributionsTests);

end.

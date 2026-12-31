unit Atlas.IDE.Editor.Adapters.EditorContributions.Tests;

// Tests der Beiträge des Editors zu den Abläufen von Base (Atlas.IDE.Editor.Adapters.EditorContributions, #2935):
// die Befehlsliste behält Reihenfolge, Kennung, Text und Sichtbarkeit; der Adapter reicht Einstellungen, Thema und
// Befehle an die gesetzten Methodenreferenzen weiter und tut ohne sie nichts.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Adapters.EditorContributions;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorContributionsTests = class
  public
    /// <summary>Befehle behalten ihre Reihenfolge; Text aus der Text-Kennung oder gegeben; sichtbar nur mit
    /// Bedingung.</summary>
    [Test]
    procedure CommandListKeepsOrderTextAndVisibility;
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
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.Modules;

procedure TAtlasEditorContributionsTests.CommandListKeepsOrderTextAndVisibility;
var
  mList: TAtlasEditorCommandList;
  mItems: TArray<TAtlasModuleCommand>;
  mRuns: Integer;
begin
  mRuns := 0;
  mList := Default(TAtlasEditorCommandList);
  Assert.AreEqual(0, Integer(Length(mList.Items)), 'leer');
  mList.AddText('a.one', 'Eins', procedure begin Inc(mRuns); end, nil);
  mList.AddText('a.two', 'Zwei', nil, function: Boolean begin Result := False; end);
  mList.Add('a.three', Low(TAtlasTextId), nil);
  mItems := mList.Items;
  Assert.AreEqual(3, Integer(Length(mItems)));
  Assert.AreEqual('a.one', mItems[0].Id);
  Assert.AreEqual('Eins', mItems[0].Caption);
  mItems[0].Run();
  Assert.AreEqual(1, mRuns, 'Befehl läuft');
  Assert.IsFalse(Assigned(mItems[0].Visible), 'ohne Bedingung immer sichtbar');
  Assert.AreEqual('a.two', mItems[1].Id);
  Assert.IsFalse(mItems[1].Visible(), 'Bedingung gilt');
  Assert.AreEqual('a.three', mItems[2].Id);
  Assert.AreEqual(TAtlasStrings.Text(Low(TAtlasTextId)), mItems[2].Caption, 'Text aus der Kennung');
  mItems := nil;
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
    var
      mList: TAtlasEditorCommandList;
    begin
      Inc(mAsked);
      mList := Default(TAtlasEditorCommandList);
      mList.AddText('x', 'X', nil, nil);
      Result := mList.Items;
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
    var
      mList: TAtlasEditorCommandList;
    begin
      mCalls := mCalls + 'commands;';
      mList := Default(TAtlasEditorCommandList);
      mList.AddText('atlas.x', 'X', nil, nil);
      Result := mList.Items;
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

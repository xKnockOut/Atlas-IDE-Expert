unit Atlas.IDE.Base.Commands.Hosting.IdeCommandNames.Tests;

// Zusätzliche Tasten für Befehle der IDE (#3759): welche Aktion eine bekommen
// darf, Kennzeichen der Zeilen, Speichern in keys.ideCommands, Belegung und
// Konflikt mit einem anderen Befehl der IDE.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tasten für Befehle der IDE.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasIdeCommandKeysTests = class
  public
    /// <summary>Gelten sollen die gespeicherten Tasten; abgeschaltet keine.</summary>
    [Test]
    procedure WantedFollowsSwitch;
    /// <summary>Je Name nur die erste Aktion, ohne Namen und abgeschaltet keine.</summary>
    [Test]
    procedure TakeNamesFirstActionOnly;
    /// <summary>Nur die Taste von Atlas ist Custom, nie die eingebaute; Zeilen anderer Herkunft bleiben.</summary>
    [Test]
    procedure MarkSeparatesOwnAndAssignedKey;
    /// <summary>Zuweisen schreibt keys.ideCommands und lässt keys.commands in Ruhe; 0 entfernt.</summary>
    [Test]
    procedure AssignWritesIdeCommands;
    /// <summary>Ersetzt wird die zusätzliche Taste, nicht die eingebaute der Zeile.</summary>
    [Test]
    procedure AssignedKeyIsAdditionalKey;
    /// <summary>Die eingebaute Taste desselben Befehls gilt als belegt, die zugewiesene als frei.</summary>
    [Test]
    procedure HoldersOfNamesBuiltInKeyOfSameCommand;
    /// <summary>Vergibt Atlas eine Taste der IDE ein zweites Mal, ist das ein Konflikt; sonst nicht.</summary>
    [Test]
    procedure AssignedKeyCollidesWithinIde;
    /// <summary>Eine Taste, die der Befehl schon selbst hat, ist keine zusätzliche; die von Atlas bleibt.</summary>
    [Test]
    procedure AdditionalKeyIgnoresOwnKeys;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Commands.CustomKeys,
  Atlas.Plugin.Commands.KeyMap,
  Atlas.IDE.Base.Commands.Hosting.IdeCommandNames;

const
  cF9 = $78;
  cCtrlAltS = $C053;
  cSaveDesktop = 'SaveDesktopCommand';
  cRun = 'RunRunCommand';

/// <summary>Zeile einer Aktion der IDE mit der Taste AKey.</summary>
function IdeRow(const AName: string; AKey: Word): TAtlasKeyItem;
begin
  Result := TAtlasKeyItem.Create(AKey, IntToStr(AKey), 'Befehl ' + AName, TAtlasKeyProvenance.Create(
    TAtlasKeyOrigin.Ide, TAtlasKeyMap.cIdeName, TAtlasKeyContext.Global, TAtlasKeySource.Action, AName, 1));
end;

/// <summary>Einstellungen mit den Tasten AKeys für Befehle der IDE.</summary>
function SettingsWith(const AKeys: string): TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  Result.IdeCommandKeys := AKeys;
end;

/// <summary>Gekennzeichnete Zeile der Aktion AName: eingebaute Taste AOwnKey, Taste der Zeile AKey.</summary>
function MarkedRow(const AName: string; AKey, AOwnKey: Word; const ASettings: TAtlasPluginSettings): TAtlasKeyItem;
var
  mNames: TAtlasIdeCommandNames;
begin
  Result := IdeRow(AName, AKey);
  mNames := TAtlasIdeCommandNames.Create(ASettings);
  try
    mNames.Mark(Result, mNames.Take(AName), AOwnKey);
  finally
    mNames.Free;
  end;
end;

{ TAtlasIdeCommandKeysTests }

procedure TAtlasIdeCommandKeysTests.WantedFollowsSwitch;
var
  mSettings: TAtlasPluginSettings;
  mKeys: TArray<TAtlasCommandKey>;
begin
  mSettings := SettingsWith(cSaveDesktop + '=49235;Kaputt');
  mKeys := TAtlasIdeCommandNames.Wanted(mSettings);
  Assert.AreEqual(1, Integer(Length(mKeys)));
  Assert.AreEqual(cSaveDesktop, mKeys[0].CommandId);
  Assert.AreEqual(cCtrlAltS, Integer(mKeys[0].Key));
  mSettings.AssignIdeCommands := False;
  Assert.AreEqual(0, Integer(Length(TAtlasIdeCommandNames.Wanted(mSettings))), 'abgeschaltet');
end;

procedure TAtlasIdeCommandKeysTests.TakeNamesFirstActionOnly;
var
  mNames: TAtlasIdeCommandNames;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := SettingsWith('');
  mNames := TAtlasIdeCommandNames.Create(mSettings);
  try
    Assert.AreEqual(cRun, mNames.Take(cRun));
    Assert.AreEqual('', mNames.Take(UpperCase(cRun)), 'gleicher Name eines anderen Besitzers');
    Assert.AreEqual('', mNames.Take(''), 'ohne Namen nicht wiederzufinden');
  finally
    mNames.Free;
  end;
  mSettings.AssignIdeCommands := False;
  mNames := TAtlasIdeCommandNames.Create(mSettings);
  try
    Assert.AreEqual('', mNames.Take(cRun), 'abgeschaltet');
  finally
    mNames.Free;
  end;
end;

procedure TAtlasIdeCommandKeysTests.MarkSeparatesOwnAndAssignedKey;
var
  mSettings: TAtlasPluginSettings;
  mItem: TAtlasKeyItem;
  mNames: TAtlasIdeCommandNames;
begin
  mSettings := SettingsWith(cRun + '=49235');
  mItem := MarkedRow(cRun, cF9, cF9, mSettings);
  Assert.AreEqual(cRun, mItem.IdeCommand);
  Assert.IsTrue(mItem.Assignable);
  Assert.IsFalse(mItem.Custom, 'eingebaute Taste');
  Assert.IsTrue(MarkedRow(cRun, cCtrlAltS, cF9, mSettings).Custom, 'Taste von Atlas');
  Assert.IsFalse(MarkedRow(cRun, cCtrlAltS, cCtrlAltS, mSettings).Custom, 'zugleich die eingebaute');
  Assert.IsFalse(MarkedRow(cSaveDesktop, 0, 0, mSettings).Custom, 'ohne Taste');
  Assert.IsTrue(MarkedRow(cSaveDesktop, 0, 0, mSettings).Assignable, 'ohne Taste zuweisbar');
  mNames := TAtlasIdeCommandNames.Create(mSettings);
  try
    mItem := IdeRow(cRun, cCtrlAltS);
    mItem.Origin := TAtlasKeyOrigin.Plugin;
    mNames.Mark(mItem, cRun, 0);
    Assert.IsFalse(mItem.Assignable, 'andere Erweiterung');
    mItem := IdeRow(cRun, cCtrlAltS);
    mNames.Mark(mItem, '', 0);
    Assert.IsFalse(mItem.Assignable, 'nicht zuweisbar');
  finally
    mNames.Free;
  end;
end;

procedure TAtlasIdeCommandKeysTests.AssignWritesIdeCommands;
var
  mSettings: TAtlasPluginSettings;
  mItem: TAtlasKeyItem;
  mBefore: string;
begin
  mSettings := SettingsWith('');
  mBefore := mSettings.CommandKeys;
  mItem := MarkedRow(cSaveDesktop, 0, 0, mSettings);
  TAtlasKeyMap.Assign(mItem, cCtrlAltS, mSettings);
  Assert.AreEqual(cSaveDesktop + '=49235', mSettings.IdeCommandKeys);
  Assert.AreEqual(mBefore, mSettings.CommandKeys, 'Palettenbefehle unverändert');
  TAtlasKeyMap.Assign(mItem, 0, mSettings);
  Assert.AreEqual('', mSettings.IdeCommandKeys, 'entfernt');
end;

procedure TAtlasIdeCommandKeysTests.AssignedKeyIsAdditionalKey;
var
  mSettings: TAtlasPluginSettings;
  mItem: TAtlasKeyItem;
begin
  mSettings := SettingsWith('');
  mItem := MarkedRow(cRun, cF9, cF9, mSettings);
  Assert.AreEqual(0, Integer(TAtlasKeyMap.AssignedKey(mItem, mSettings)), 'F9 ist eingebaut');
  mSettings := SettingsWith(cRun + '=49235');
  Assert.AreEqual(cCtrlAltS, Integer(TAtlasKeyMap.AssignedKey(mItem, mSettings)));
  Assert.AreEqual(cF9, Integer(TAtlasKeyMap.AssignedKey(IdeRow(cRun, cF9), mSettings)), 'ohne Kennzeichen');
end;

procedure TAtlasIdeCommandKeysTests.HoldersOfNamesBuiltInKeyOfSameCommand;
var
  mSettings: TAtlasPluginSettings;
  mItems: TArray<TAtlasKeyItem>;
begin
  mSettings := SettingsWith(cRun + '=49235');
  mItems := TArray<TAtlasKeyItem>.Create(MarkedRow(cRun, cF9, cF9, mSettings),
    MarkedRow(cRun, cCtrlAltS, cF9, mSettings), MarkedRow(cSaveDesktop, 0, 0, mSettings));
  Assert.AreEqual('Befehl ' + cRun + ' (IDE)', TAtlasKeyMap.HoldersOf(mItems, mItems[0], cF9), 'schon eingebaut');
  Assert.AreEqual('', TAtlasKeyMap.HoldersOf(mItems, mItems[0], cCtrlAltS), 'die Taste, die ersetzt wird');
  Assert.AreEqual('Befehl ' + cRun + ' (IDE)', TAtlasKeyMap.HoldersOf(mItems, mItems[2], cCtrlAltS),
    'von Atlas vergeben');
end;

procedure TAtlasIdeCommandKeysTests.AssignedKeyCollidesWithinIde;
var
  mItems: TArray<TAtlasKeyItem>;
begin
  mItems := TArray<TAtlasKeyItem>.Create(IdeRow(cRun, cF9), MarkedRow(cSaveDesktop, cF9, 0,
    SettingsWith(cSaveDesktop + '=120')));
  mItems[1].Order := 2;
  TAtlasKeyMap.Analyze(mItems);
  Assert.IsTrue(mItems[0].Conflict and mItems[1].Conflict, 'von Atlas ein zweites Mal vergeben');
  Assert.AreEqual(0, mItems[1].Winner, 'erste Aktion der Liste');
  mItems := TArray<TAtlasKeyItem>.Create(IdeRow(cRun, cF9), IdeRow(cSaveDesktop, cF9));
  TAtlasKeyMap.Analyze(mItems);
  Assert.IsFalse(mItems[0].Conflict, 'innerhalb der IDE ihre eigene Sache');
end;

procedure TAtlasIdeCommandKeysTests.AdditionalKeyIgnoresOwnKeys;
var
  mSettings: TAtlasPluginSettings;
  mItems: TArray<TAtlasKeyItem>;
begin
  mSettings := SettingsWith(cRun + '=49235');
  mItems := TArray<TAtlasKeyItem>.Create(MarkedRow(cRun, cF9, cF9, mSettings),
    MarkedRow(cRun, cCtrlAltS, cF9, mSettings), MarkedRow(cSaveDesktop, 0, 0, mSettings));
  Assert.AreEqual(0, Integer(TAtlasIdeCommandNames.AdditionalKey(mItems, mItems[1], cF9)), 'hat der Befehl schon');
  Assert.AreEqual(cCtrlAltS, Integer(TAtlasIdeCommandNames.AdditionalKey(mItems, mItems[0], cCtrlAltS)), 'von Atlas');
  Assert.AreEqual(cF9, Integer(TAtlasIdeCommandNames.AdditionalKey(mItems, mItems[2], cF9)), 'eines anderen Befehls');
  Assert.AreEqual(cF9, Integer(TAtlasIdeCommandNames.AdditionalKey(mItems, IdeRow(cRun, 0), cF9)), 'ohne Kennzeichen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeCommandKeysTests);

end.

unit Editing.Providers.Options.Tests;

// Werte der Abschnitte slashCommands, memberOrder und classCompletion für den Host.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TEditingOptionsProviderTests = class
  public
    /// <summary>usesCommand = false sperrt den Schnellbefehl "uses" zusätzlich (#254).</summary>
    [Test]
    procedure SlashCommandsHonourUsesCommand;
    [Test]
    procedure SlashSettingsAsText;
    [Test]
    procedure ReadsHeaderTemplateAndMemberOrder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.ClassCompletion.Settings,
  Atlas.Common.Semantics.Contract,
  Editing.Contract,
  Editing.Contract.CodeActions,
  Editing.Contract.Options,
  Editing.Internals.MemberOrder.Settings,
  Editing.Internals.SlashCommands.Settings,
  Editing.Providers.Options;

{ TEditingOptionsProviderTests }

procedure TEditingOptionsProviderTests.SlashCommandsHonourUsesCommand;
var
  mOptions: IEditingOptions;
  mSettings: TServerSettings;
  mSlash: TSlashCommandSettings;
  mDisabled: TArray<string>;
begin
  mOptions := TEditingOptionsProvider.Create;
  mSettings := TServerSettings.Default;
  mSettings.UsesCommand := False;
  mSlash := TSlashCommandSettings.From(mSettings);
  mSlash.Disabled := TArray<string>.Create('log');
  mSlash.StoreIn(mSettings);
  Assert.IsTrue(mOptions.SlashCommands(mSettings, mDisabled));
  Assert.AreEqual('log|uses', string.Join('|', mDisabled));
  mSettings.UsesCommand := True;
  mSlash.Enabled := False;
  mSlash.StoreIn(mSettings);
  Assert.IsFalse(mOptions.SlashCommands(mSettings, mDisabled));
  Assert.AreEqual('log', string.Join('|', mDisabled));
end;

procedure TEditingOptionsProviderTests.SlashSettingsAsText;
var
  mOptions: IEditingOptions;
  mSettings: TServerSettings;
  mSlash: TSlashCommandSettings;
  mCompletion: TClassCompletionSettings;
begin
  mOptions := TEditingOptionsProvider.Create;
  mSettings := TServerSettings.Default;
  mSettings.Formatting.MaxLineLength := 90;
  mSlash := TSlashCommandSettings.From(mSettings);
  mSlash.LogCall := 'Log.Info';
  mSlash.StoreIn(mSettings);
  mCompletion := TClassCompletionSection.From(mSettings);
  mCompletion.TypeComment := 'line';
  TClassCompletionSection.StoreIn(mSettings, mCompletion);
  Assert.AreEqual('Log.Info', mOptions.SlashSetting(mSettings, TSlashSettings.cLogCall));
  Assert.AreEqual('90', mOptions.SlashSetting(mSettings, TSlashSettings.cMaxLineLength));
  Assert.AreEqual('line', mOptions.SlashSetting(mSettings, TSlashSettings.cTypeComment));
  Assert.AreEqual('', mOptions.SlashSetting(mSettings, 'unbekannt'));
end;

procedure TEditingOptionsProviderTests.ReadsHeaderTemplateAndMemberOrder;
var
  mOptions: IEditingOptions;
  mSettings: TServerSettings;
  mSlash: TSlashCommandSettings;
  mOrder: TMemberOrderSettings;
begin
  mOptions := TEditingOptionsProvider.Create;
  mSettings := TServerSettings.Default;
  mSlash := TSlashCommandSettings.From(mSettings);
  mSlash.HeaderTemplate := '// Kopf';
  mSlash.StoreIn(mSettings);
  mOrder := TMemberOrderSection.From(mSettings);
  Assert.AreEqual('// Kopf', mOptions.HeaderTemplate(mSettings));
  Assert.AreEqual(string.Join('|', mOrder.Sections), string.Join('|', mOptions.MemberOrder(mSettings).Sections));
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingOptionsProviderTests);

end.

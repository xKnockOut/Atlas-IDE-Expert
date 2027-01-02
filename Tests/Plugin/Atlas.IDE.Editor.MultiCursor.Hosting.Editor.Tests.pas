/// <summary>Mehrere Einfügemarken (#589) ohne IDE: Befehle ohne Editor und ohne laufendes Feature, An- und
/// Abmelden.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht. Den Ablauf an den Marken prüft
/// Atlas.IDE.Editor.MultiCursor.Internals.Session.Tests.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Hosting.Editor.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Editor.MultiCursor.Contract;

type
  /// <summary>Befehle der Composition vor, während und nach dem Anmelden.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMultiCursorEditorTests = class
  private
    FSource: TAtlasSettingsSource;
    FActions: TAtlasMultiCursorActions;
    FStates: Integer;
    /// <summary>Alle Tasten gehen an die IDE, und keine Marke ist aktiv.</summary>
    procedure CheckNothingTaken(const AWhen: string);
  public
    /// <summary>Schaltet Mehrfachmarken und Rahmen ein und holt die Befehle.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Meldet ab und setzt die Quelle der Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Install und nach Uninstall liefern die Befehle False.</summary>
    [Test]
    procedure ActionsOutsideInstall;
    /// <summary>Angemeldet, aber ohne Editor bleibt jede Taste der IDE; das Statusfeld bleibt ohne Marken
    /// unberührt.</summary>
    [Test]
    procedure InstalledWithoutEditor;
    /// <summary>Gesperrt (Vervollständigung offen, Platzhalter-Modus) bleibt die Taste für das nächste Vorkommen bei Atlas, auch
    /// ohne Zusatzmarken (#4610).</summary>
    [Test]
    procedure NextKeyStaysWithAtlasWhileBusy;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.MultiCursor.Composition,
  Atlas.IDE.Editor.MultiCursor.Hosting.Box,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor;

/// <summary>Mehrfachmarken mit einem Puffer, den es nie gibt; AStatus zählt das Statusfeld.</summary>
procedure InstallWithoutEditor(const AStatus: TProc);
begin
  TAtlasMultiCursorComposition.Install(nil,
    procedure(const AText, AHint: string)
    begin
      AStatus();
    end,
    function(const AView: IOTAEditView): IAtlasEditSurface
    begin
      Result := nil;
    end);
end;

{ TAtlasMultiCursorEditorTests }

procedure TAtlasMultiCursorEditorTests.Setup;
var
  mSource: TAtlasSettingsSource;
  mSettings: TAtlasPluginSettings;
begin
  FSource := TAtlasSettings.Source;
  FStates := 0;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.Enabled := True;
  mSettings.MultiCursor := True;
  mSettings.MultiCursorBox := True;
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mSettings;
    end;
  TAtlasSettings.Use(mSource);
  FActions := TAtlasMultiCursorComposition.Actions;
end;

procedure TAtlasMultiCursorEditorTests.TearDown;
begin
  TAtlasMultiCursorComposition.UninstallWrap;
  TAtlasMultiCursorComposition.Uninstall;
  FActions := Default(TAtlasMultiCursorActions);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
end;

procedure TAtlasMultiCursorEditorTests.CheckNothingTaken(const AWhen: string);
begin
  Assert.IsFalse(FActions.TryNext(), AWhen + ': nächstes Vorkommen');
  Assert.IsFalse(FActions.TryLineEnds(), AWhen + ': Zeilenenden');
  Assert.IsFalse(FActions.RunVertical(True), AWhen + ': Zeile darüber');
  Assert.IsFalse(FActions.RunBox(TAtlasCaretMove.Down), AWhen + ': Rahmen');
  Assert.IsFalse(FActions.RunSequence, AWhen + ': fortlaufende Werte');
  Assert.IsFalse(TAtlasMultiCursorComposition.Active, AWhen + ': aktiv');
  FActions.Dismiss();
  FActions.Modified(nil);
end;

procedure TAtlasMultiCursorEditorTests.ActionsOutsideInstall;
begin
  CheckNothingTaken('vor Install');
  InstallWithoutEditor(
    procedure
    begin
      Inc(FStates);
    end);
  TAtlasMultiCursorComposition.Uninstall;
  CheckNothingTaken('nach Uninstall');
  Assert.AreEqual(0, FStates);
end;

procedure TAtlasMultiCursorEditorTests.InstalledWithoutEditor;
begin
  InstallWithoutEditor(
    procedure
    begin
      Inc(FStates);
    end);
  TAtlasMultiCursorComposition.InstallWrap(nil);
  // Nicht die Einstellung hält die Tasten zurück, sondern der fehlende Editor.
  Assert.IsTrue(TAtlasIdeMultiCursor.Enabled and TAtlasIdeCaretBox.Enabled);
  CheckNothingTaken('ohne Editor');
end;

procedure TAtlasMultiCursorEditorTests.NextKeyStaysWithAtlasWhileBusy;
begin
  TAtlasMultiCursorComposition.Install(
    function: Boolean
    begin
      Result := True;
    end, nil,
    function(const AView: IOTAEditView): IAtlasEditSurface
    begin
      Result := nil;
    end);
  Assert.IsTrue(FActions.TryNext(), 'Taste behandelt');
  Assert.IsFalse(TAtlasMultiCursorComposition.Active, 'keine Marke gesetzt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMultiCursorEditorTests);

end.

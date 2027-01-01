/// <summary>Composition der Tipphilfen ohne IDE: Befehle ohne Install, mehrfaches An- und Abmelden.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.Typing.Composition.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Editor.Typing.Contract.Actions,
  Atlas.IDE.Editor.Typing.Composition;

type
  /// <summary>Tipphilfen mit einer Anbieterliste für den Schattentext, die mitschreibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasTypingCompositionTests = class
  private
    FLocalAppData: string;
    FProviders: TArray<IAtlasGhostProvider>;
    FWatch: TAtlasGhostRemoving;
    FSaid: Integer;
    /// <summary>Host ohne Sitzung mit Anbieterliste; Meldungen zählt FSaid.</summary>
    function Host: TAtlasTypingHost;
    /// <summary>Ruft jeden Befehl und jedes Ereignis von AActions ohne Editoransicht.</summary>
    procedure RunAll(const AActions: TAtlasTypingActions);
  public
    /// <summary>Lenkt die lokalen Anwendungsdaten (Lernzähler) auf einen Ordner um, den es nicht gibt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Meldet ab und stellt die Umgebung wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Install tun alle Befehle nichts.</summary>
    [Test]
    procedure WithoutInstallNothingHappens;
    /// <summary>Zweimal anmelden ersetzt die erste Anmeldung; Abmelden löst alles, auch doppelt.</summary>
    [Test]
    procedure InstallTwiceReplaces;
    /// <summary>Vor dem Abmelden geholte Befehle tun danach nichts mehr.</summary>
    [Test]
    procedure ActionsOutliveUninstall;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.NewLine;

const
  cLocalAppData = 'LOCALAPPDATA';

{ TAtlasTypingCompositionTests }

procedure TAtlasTypingCompositionTests.Setup;
begin
  FLocalAppData := GetEnvironmentVariable(cLocalAppData);
  SetEnvironmentVariable(cLocalAppData, PChar(ExtractFilePath(ParamStr(0)) + 'AtlasTypingCompositionTests'));
  FSaid := 0;
end;

procedure TAtlasTypingCompositionTests.TearDown;
begin
  TAtlasTypingComposition.Uninstall;
  SetEnvironmentVariable(cLocalAppData, PChar(FLocalAppData));
  FLocalAppData := '';
  FProviders := nil;
  FWatch := nil;
end;

function TAtlasTypingCompositionTests.Host: TAtlasTypingHost;
begin
  Result := Default(TAtlasTypingHost);
  Result.Message :=
    procedure(AText: string)
    begin
      Inc(FSaid);
    end;
  Result.GhostProviders.Add :=
    procedure(const AProvider: IAtlasGhostProvider)
    begin
      SetLength(FProviders, Length(FProviders) + 1);
      FProviders[High(FProviders)] := AProvider;
    end;
  Result.GhostProviders.Remove :=
    procedure(const AProvider: IAtlasGhostProvider)
    var
      mIndex: Integer;
    begin
      for mIndex := High(FProviders) downto 0 do
      begin
        if FProviders[mIndex] = AProvider then
        begin
          Delete(FProviders, mIndex, 1);
        end;
      end;
    end;
  Result.GhostProviders.Watch :=
    procedure(const ARemoving: TAtlasGhostRemoving)
    begin
      FWatch := ARemoving;
    end;
end;

procedure TAtlasTypingCompositionTests.RunAll(const AActions: TAtlasTypingActions);
begin
  AActions.PatternDismiss();
  AActions.GhostDismiss();
  AActions.SmartPasteDismiss();
  AActions.PatternModified();
  AActions.EnterModified(nil);
  AActions.SmartIndentModified(nil);
  AActions.GhostModified();
  AActions.SmartPasteModified();
  AActions.ToggleBlockComment();
  AActions.CompleteStatement();
  AActions.RunNewLine(TAtlasNewLineDirection.Below);
  AActions.ShowLearned();
  AActions.PasteAs();
  Assert.IsFalse(AActions.TryUndoIndent());
end;

procedure TAtlasTypingCompositionTests.WithoutInstallNothingHappens;
begin
  RunAll(TAtlasTypingComposition.Actions);
  Assert.AreEqual(0, FSaid);
end;

procedure TAtlasTypingCompositionTests.InstallTwiceReplaces;
var
  mFirst: TArray<IAtlasGhostProvider>;
begin
  TAtlasTypingComposition.Install(Host);
  // Absicherung nach .Create (#3254) und gelernte Vorschläge (#1890).
  Assert.AreEqual(2, Integer(Length(FProviders)));
  mFirst := Copy(FProviders);
  TAtlasTypingComposition.Install(Host);
  Assert.AreEqual(2, Integer(Length(FProviders)));
  Assert.IsFalse(mFirst[0] = FProviders[0]);
  Assert.IsFalse(mFirst[1] = FProviders[1]);
  Assert.IsTrue(Assigned(FWatch));
  // Meldet sich ein fremder Anbieter ab, räumt der Schattentext nur auf.
  FWatch(mFirst[0]);
  TAtlasTypingComposition.Uninstall;
  Assert.AreEqual(0, Integer(Length(FProviders)));
  Assert.IsFalse(Assigned(FWatch));
  TAtlasTypingComposition.Uninstall;
  Assert.AreEqual(0, FSaid);
end;

procedure TAtlasTypingCompositionTests.ActionsOutliveUninstall;
var
  mActions: TAtlasTypingActions;
begin
  TAtlasTypingComposition.Install(Host);
  mActions := TAtlasTypingComposition.Actions;
  RunAll(mActions);
  // Ohne Server meldet nur „Gelernte Vorschläge anzeigen …“.
  Assert.AreEqual(1, FSaid);
  TAtlasTypingComposition.Uninstall;
  RunAll(mActions);
  Assert.AreEqual(1, FSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTypingCompositionTests);

end.

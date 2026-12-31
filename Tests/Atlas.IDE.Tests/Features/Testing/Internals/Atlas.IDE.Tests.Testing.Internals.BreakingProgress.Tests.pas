/// <summary>Tests von Testing.Internals.BreakingProgress: Statusfeld und Zeile im Fenster (#3932, #4003).
/// </summary>
unit Atlas.IDE.Tests.Testing.Internals.BreakingProgress.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Breaking.TestSupport,
  Atlas.IDE.Tests.Testing.Internals.BreakingProgress;

type
  /// <summary>Tests von TAtlasBreakingProgress.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBreakingProgressTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Unechte IDE.</summary>
    FStage: TBreakingStage;
    /// <summary>Geprüfter Fortschritt.</summary>
    FProgress: TAtlasBreakingProgress;
  public
    /// <summary>Deutsche Texte, Dienste der Bühne.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei und stellt die Sprache wieder her.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Beginn, neuer Schritt und Ende im Statusfeld und im Fenster; am Ende steht kein Takt mehr.</summary>
    [Test]
    procedure ShowsStepsAndLeavesNothing;
    /// <summary>Nur ein neuer Schritt zählt als neu; gleicher Text setzt das Feld nicht noch einmal.</summary>
    [Test]
    procedure SameStepIsNotNew;
    /// <summary>Klick auf das Feld bietet „Suche abbrechen“ an; bis zum Ende sagt das Feld, dass abgebrochen wird.
    /// </summary>
    [Test]
    procedure ClickOffersCancel;
    /// <summary>Freigeben während der Suche entfernt das Feld.</summary>
    [Test]
    procedure DestroyRemovesField;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host;

procedure TAtlasBreakingProgressTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FStage := TBreakingStage.Create;
  FStage.UseHost;
  FProgress := TAtlasBreakingProgress.Create(FStage.ProgressHooks,
    procedure
    begin
      FProgress.Cancelling;
    end);
end;

procedure TAtlasBreakingProgressTests.TearDown;
begin
  FreeAndNil(FProgress);
  TAtlasTestsHost.Use(Default(TAtlasTestsHostServices));
  FreeAndNil(FStage);
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasBreakingProgressTests.ShowsStepsAndLeavesNothing;
begin
  FProgress.Start('Test X');
  Assert.AreEqual('Test X', FStage.Hint);
  Assert.IsTrue(FProgress.Step(1, 5));
  Assert.IsTrue(Assigned(FStage.Tick));
  FProgress.Stop;
  Assert.StartsWith('Suche wird vorbereitet', FStage.Status[0]);
  Assert.StartsWith('Schritt 1 von etwa 5', FStage.Status[1]);
  Assert.AreEqual('-', FStage.Status[FStage.Status.Count - 1]);
  Assert.AreEqual(FStage.Status.Text, FStage.InWindow.Text);
  Assert.IsFalse(Assigned(FStage.Tick));
end;

procedure TAtlasBreakingProgressTests.SameStepIsNotNew;
begin
  FProgress.Start('');
  Assert.IsFalse(FProgress.Step(0, 5), 'noch kein Schritt');
  Assert.IsTrue(FProgress.Step(2, 5));
  FProgress.Cancelling;
  Assert.IsFalse(FProgress.Step(2, 6));
  FStage.Tick();
  Assert.AreEqual('Suche wird abgebrochen …', FStage.Status[FStage.Status.Count - 1]);
  Assert.AreEqual(1, FStage.Status.Count - FStage.Status.IndexOf('Suche wird abgebrochen …'), 'einmal gesetzt');
end;

procedure TAtlasBreakingProgressTests.ClickOffersCancel;
begin
  FProgress.Start('');
  FStage.ClickStatus();
  Assert.AreEqual('Menü: Suche abbrechen', Trim(FStage.Said.Text));
  Assert.AreEqual('Suche wird abgebrochen …', FStage.InWindow[FStage.InWindow.Count - 1]);
  FStage.Said.Clear;
  FStage.ClickStatus();
  Assert.AreEqual('Menü: Nicht auf das Aufräumen warten', Trim(FStage.Said.Text));
end;

procedure TAtlasBreakingProgressTests.DestroyRemovesField;
begin
  FProgress.Start('');
  FreeAndNil(FProgress);
  Assert.AreEqual('-', FStage.Status[FStage.Status.Count - 1]);
  Assert.IsFalse(Assigned(FStage.Tick));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakingProgressTests);

end.

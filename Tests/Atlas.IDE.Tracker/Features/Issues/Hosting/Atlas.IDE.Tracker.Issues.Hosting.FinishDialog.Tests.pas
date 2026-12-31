/// <summary>Tests: Dialog der Prüfung beim Beenden eines Issues.</summary>
/// <remarks>
/// Dialog „#1926 beenden“ (#2053): Abschnitte mit Zeichen und Punkten, eine Zeile bei „alles grün“, Knöpfe je Stand,
/// genau eine Antwort, Sprung zum Befund. Den Stand bewertet die echte Prüfung (TAtlasFinishCheck).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.FinishDialog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.IDE.Tracker.Issues.Hosting.FinishDialog;

type
  /// <summary>Tests des Dialogs.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerFinishDialogTests = class
  private
    FSaved: Integer;
    FDialog: TAtlasTrackerFinishDialog;
    /// <summary>Antworten in ihrer Reihenfolge, je eine Ziffer.</summary>
    FAnswers: string;
    FJumps: string;
    FRuns: Integer;
    /// <summary>Dialog mit AResult anlegen, seine Ereignisse landen in den Feldern.</summary>
    procedure Open(const AResult: TAtlasFinishResult; ACanRunTests: Boolean = True);
    /// <summary>Ereignisse, die in den Feldern landen; ACanRunTests: „Jetzt laufen lassen“ anbieten.</summary>
    function Events(ACanRunTests: Boolean): TAtlasFinishDialogEvents;
    /// <summary>Bewertung von AInput mit den Vorgaben.</summary>
    class function Rate(const AInput: TAtlasFinishInput): TAtlasFinishResult; static;
    /// <summary>Zwei offene Punkte, ein roter Test, ein Befund.</summary>
    class function Warnings: TAtlasFinishResult; static;
    /// <summary>Alles erledigt und grün.</summary>
    class function Passed: TAtlasFinishResult; static;
    /// <summary>Alles wird noch geprüft.</summary>
    class function Started: TAtlasFinishResult; static;
    /// <summary>Alles grün, dazu vermutet der KI-Anbieter eine Stelle zu einem von zwei Punkten.</summary>
    class function Guessed: TAtlasFinishResult; static;
  public
    /// <summary>Oberfläche auf Deutsch, kein Dialog.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Dialog freigeben, Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Solange die Prüfung läuft, geht nur Abbrechen und „Ohne Prüfung beenden“.</summary>
    [Test]
    procedure RunningLocksFinish;
    /// <summary>Warnungen: Zeichen, Stand und Punkte je Abschnitt, „Trotzdem beenden“ ohne Vorauswahl.</summary>
    [Test]
    procedure WarningsShowEverySection;
    /// <summary>Alles grün: eine Zeile, „Beenden“ ist vorausgewählt.</summary>
    [Test]
    procedure PassedIsOneLine;
    /// <summary>Grün, aber nicht alles geprüft: Die Abschnitte bleiben stehen, „Beenden“ ist vorausgewählt.</summary>
    [Test]
    procedure PartlyCheckedKeepsTheSections;
    /// <summary>Wird aus Grün wieder eine Warnung, ist „Abbrechen“ gewählt; weitere Antworten lassen den Fokus.
    /// </summary>
    [Test]
    procedure SelectionFollowsTheVerdict;
    /// <summary>Das Fenster folgt dem Inhalt; die Zeilen stehen untereinander, ohne sich zu überdecken.</summary>
    [Test]
    procedure HeightFollowsTheContent;
    /// <summary>Jeder Knopf antwortet einmal; Schließen ist Abbrechen.</summary>
    [Test]
    procedure EveryButtonAnswersOnce;
    /// <summary>Doppelklick und Enter springen zum gewählten Befund, der Dialog bleibt offen.</summary>
    [Test]
    procedure FindingJumps;
    /// <summary>Die Einschätzung steht zuletzt und mit „?“, auch wenn alles grün ist; „Beenden“ bleibt frei.</summary>
    [Test]
    procedure GuessChangesNothingElse;
    /// <summary>Eine Vermutung mit Stelle springt dorthin, eine ohne bleibt stehen.</summary>
    [Test]
    procedure GuessJumpsToItsPlace;
    /// <summary>Enter gehört in den Listen mit Stellen der Liste, nicht dem Default-Knopf „Beenden“; Esc bricht ab.
    /// </summary>
    [Test]
    procedure EnterBelongsToThePlaceLists;
    /// <summary>Unter langen Zeilen steht die waagerechte Bildlaufleiste, ohne die letzte zu verdecken.</summary>
    [Test]
    procedure LongLinesMakeRoomForTheScrollBar;
    /// <summary>„Jetzt laufen lassen“: nur mit dem Modul Tests und nur, wenn Tests rot sind oder fehlen.</summary>
    [Test]
    procedure RunTestsOnlyWhenUseful;
    /// <summary>Ein neuer Stand mit denselben Befunden lässt die Auswahl stehen.</summary>
    [Test]
    procedure SameFindingsKeepTheSelection;
    /// <summary>Über den Vertrag: Verwerfen antwortet nicht, danach wirkt nichts mehr.</summary>
    [Test]
    procedure DiscardedViewIsSilent;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings;

{ TAtlasTrackerFinishDialogTests }

procedure TAtlasTrackerFinishDialogTests.SetUp;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FDialog := nil;
  FAnswers := '';
  FJumps := '';
  FRuns := 0;
end;

procedure TAtlasTrackerFinishDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  FAnswers := '';
  FJumps := '';
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

function TAtlasTrackerFinishDialogTests.Events(ACanRunTests: Boolean): TAtlasFinishDialogEvents;
begin
  Result.RunTests := nil;
  if ACanRunTests then
  begin
    Result.RunTests :=
      procedure
      begin
        Inc(FRuns);
      end;
  end;
  Result.OpenPlace :=
    procedure(AFileName: string; ALine: Integer)
    begin
      FJumps := FJumps + AFileName + ':' + ALine.ToString + ';';
    end;
  Result.Closed :=
    procedure(ADecision: TAtlasFinishDecision)
    begin
      FAnswers := FAnswers + Ord(ADecision).ToString;
    end;
end;

procedure TAtlasTrackerFinishDialogTests.Open(const AResult: TAtlasFinishResult; ACanRunTests: Boolean);
begin
  FreeAndNil(FDialog);
  FDialog := TAtlasTrackerFinishDialog.CreateDialog(nil, AResult, Events(ACanRunTests));
end;

class function TAtlasTrackerFinishDialogTests.Rate(const AInput: TAtlasFinishInput): TAtlasFinishResult;
begin
  Result := TAtlasFinishCheck.Evaluate(AInput, TAtlasFinishOptions.Defaults);
end;

class function TAtlasTrackerFinishDialogTests.Warnings: TAtlasFinishResult;
begin
  Result := Rate(TAtlasFinishInput.Create('1926', '- [x] Code'#10'- [ ] Handtest'#10'- [ ] Delphi-Build',
    TAtlasFinishTests.Create(13, 1, 0, TArray<string>.Create('A.Tests')),
    TAtlasFinishFindings.Create(TArray<TAtlasFinishFinding>.Create(
      TAtlasFinishFinding.Create('dead-code', '', 'C:\Src\A.pas', 7),
      TAtlasFinishFinding.Create('metric-method-length', '70 Zeilen', 'C:\Src\B.pas', 212)))));
end;

class function TAtlasTrackerFinishDialogTests.Passed: TAtlasFinishResult;
begin
  Result := Rate(TAtlasFinishInput.Create('1926', '- [x] Code', TAtlasFinishTests.Create(14, 0, 0, nil),
    TAtlasFinishFindings.Create(nil)));
end;

class function TAtlasTrackerFinishDialogTests.Started: TAtlasFinishResult;
begin
  Result := Rate(TAtlasFinishInput.Started('1926'));
end;

class function TAtlasTrackerFinishDialogTests.Guessed: TAtlasFinishResult;
var
  mInput: TAtlasFinishInput;
begin
  mInput := TAtlasFinishInput.Create('1926', '- [x] Code'#10'- [x] Handtest', TAtlasFinishTests.Create(14, 0, 0, nil),
    TAtlasFinishFindings.Create(nil));
  mInput.Guess.Wanted := True;
  mInput.Guess.Progress := TAtlasFinishProgress.Done;
  mInput.Guess.Items := TArray<TAtlasFinishGuess>.Create(TAtlasFinishGuess.Create('Handtest'),
    TAtlasFinishGuess.Create('Code'));
  mInput.Guess.Items[1].FileName := 'C:\Src\Laden.pas';
  mInput.Guess.Items[1].Line := 212;
  Result := Rate(mInput);
end;

procedure TAtlasTrackerFinishDialogTests.RunningLocksFinish;
begin
  Open(Started);
  Assert.AreEqual('#1926 beenden', FDialog.Caption);
  Assert.IsFalse(FDialog.Parts.Finish.Enabled, 'Trotzdem beenden');
  Assert.IsTrue(FDialog.Parts.Skip.Visible and FDialog.Parts.Skip.Enabled, 'Ohne Prüfung beenden');
  Assert.IsTrue(FDialog.Parts.Cancel.Enabled and FDialog.Parts.Cancel.Cancel, 'Abbrechen');
  Assert.AreEqual('… Checkliste · wird geprüft …', string(FDialog.Parts.Checklist.Caption));
  Assert.IsFalse(FDialog.Parts.OpenItems.Visible, 'noch keine Punkte');
end;

procedure TAtlasTrackerFinishDialogTests.WarningsShowEverySection;
begin
  Open(Started);
  FDialog.ShowResult(Warnings);
  Assert.AreEqual('✗ Checkliste 1/3 · 2 offen', string(FDialog.Parts.Checklist.Caption));
  Assert.AreEqual('✗ Betroffene Tests · 13 von 14 grün · A.Tests', string(FDialog.Parts.Tests.Caption));
  Assert.AreEqual('✗ Atlas-Befunde in geänderten Zeilen · 2 neu', string(FDialog.Parts.Findings.Caption));
  Assert.AreEqual(2, Integer(FDialog.Parts.OpenItems.Items.Count));
  Assert.AreEqual('Handtest', FDialog.Parts.OpenItems.Items[0]);
  Assert.AreEqual('metric-method-length 70 Zeilen (B.pas:212)', FDialog.Parts.FindingList.Items[1]);
  Assert.IsTrue(FDialog.Parts.FindingList.Visible);
  Assert.AreEqual('Trotzdem beenden', string(FDialog.Parts.Finish.Caption));
  Assert.IsTrue(FDialog.Parts.Finish.Enabled);
  Assert.IsFalse(FDialog.Parts.Finish.Default, 'Enter in der Liste beendet nichts');
end;

procedure TAtlasTrackerFinishDialogTests.PassedIsOneLine;
begin
  Open(Warnings);
  FDialog.ShowResult(Passed);
  Assert.AreEqual('✓ Alles grün: Checkliste erledigt, Tests grün, keine neuen Befunde.',
    string(FDialog.Parts.Summary.Caption));
  Assert.IsTrue(FDialog.Parts.Summary.Parent.Visible);
  Assert.IsFalse(FDialog.Parts.Checklist.Parent.Visible, 'Checkliste');
  Assert.IsFalse(FDialog.Parts.Tests.Parent.Visible, 'Tests');
  Assert.IsFalse(FDialog.Parts.Findings.Parent.Visible, 'Befunde');
  Assert.IsFalse(FDialog.Parts.OpenItems.Visible or FDialog.Parts.FindingList.Visible, 'Listen');
  Assert.IsFalse(FDialog.Parts.Skip.Visible, 'Ohne Prüfung beenden');
  Assert.AreEqual('Beenden', string(FDialog.Parts.Finish.Caption));
  Assert.IsTrue(FDialog.Parts.Finish.Default);
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Parts.Finish, 'vorausgewählt');
end;

procedure TAtlasTrackerFinishDialogTests.PartlyCheckedKeepsTheSections;
var
  mInput: TAtlasFinishInput;
begin
  mInput := TAtlasFinishInput.Create('1926', '', TAtlasFinishTests.Create(14, 0, 0, nil),
    TAtlasFinishFindings.Create(nil));
  mInput.OnlyUncommitted := True;
  Open(Rate(mInput));
  Assert.AreEqual('✓ Alles Geprüfte ist grün.', string(FDialog.Parts.Summary.Caption));
  Assert.IsTrue(FDialog.Parts.Tests.Parent.Visible, 'Tests');
  Assert.AreEqual('✓ Atlas-Befunde in geänderten Zeilen · nur nicht Übertragenes · keine neuen',
    string(FDialog.Parts.Findings.Caption));
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Parts.Finish, 'vorausgewählt');
end;

procedure TAtlasTrackerFinishDialogTests.SelectionFollowsTheVerdict;
begin
  Open(Passed);
  FDialog.ShowResult(Warnings);
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Parts.Cancel, 'nicht mehr „Trotzdem beenden“');
  FDialog.ActiveControl := FDialog.Parts.FindingList;
  FDialog.ShowResult(Warnings);
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Parts.FindingList, 'Fokus bleibt');
end;

procedure TAtlasTrackerFinishDialogTests.HeightFollowsTheContent;
var
  mIndex, mBottom, mFull: Integer;
  mControl: TControl;
begin
  Open(Passed);
  mFull := FDialog.ClientHeight;
  FDialog.ShowResult(Warnings);
  Assert.IsTrue(FDialog.ClientHeight > mFull, 'mit Abschnitten höher');
  mFull := FDialog.ClientHeight;
  mBottom := 0;
  for mIndex := 0 to FDialog.ControlCount - 1 do
  begin
    mControl := FDialog.Controls[mIndex];
    if mControl.Visible then
    begin
      Assert.IsTrue(mControl.Top >= mBottom, Format('Zeile %d überdeckt die vorige', [mIndex]));
      mBottom := mControl.Top + mControl.Height;
    end;
  end;
  Assert.IsTrue(mBottom <= mFull, 'nichts abgeschnitten');
  FDialog.ShowResult(Passed);
  Assert.IsTrue(FDialog.ClientHeight < mFull, 'wieder flacher');
end;

procedure TAtlasTrackerFinishDialogTests.EveryButtonAnswersOnce;
var
  mDialogs: IAtlasFinishDialogs;
  mIndex: Integer;
  mView: IAtlasFinishDialog;
  mParts: TAtlasFinishDialogParts;
begin
  mDialogs := TAtlasFinishDialogs.Create;
  for mIndex := 0 to 3 do
  begin
    mView := mDialogs.Open(Warnings, Events(True));
    mParts := (mView as TAtlasFinishDialogView).Dialog.Parts;
    case mIndex of
      0:
        mParts.Cancel.Click;
      1:
        mParts.Finish.Click;
      2:
        mParts.Skip.Click;
    else
      (mView as TAtlasFinishDialogView).Dialog.Close;
    end;
    mView.Discard;
  end;
  Assert.AreEqual('0120', FAnswers);
end;

procedure TAtlasTrackerFinishDialogTests.FindingJumps;
var
  mKey: Word;
begin
  Open(Warnings);
  FDialog.Parts.FindingList.ItemIndex := -1;
  FDialog.Parts.FindingList.OnDblClick(FDialog.Parts.FindingList);
  Assert.AreEqual('', FJumps, 'nichts gewählt');
  FDialog.Parts.FindingList.ItemIndex := 0;
  FDialog.Parts.FindingList.OnDblClick(FDialog.Parts.FindingList);
  FDialog.Parts.FindingList.ItemIndex := 1;
  mKey := VK_RETURN;
  FDialog.Parts.FindingList.OnKeyDown(FDialog.Parts.FindingList, mKey, []);
  Assert.AreEqual('C:\Src\A.pas:7;C:\Src\B.pas:212;', FJumps);
  Assert.AreEqual(0, Integer(mKey), 'Taste verbraucht');
  Assert.AreEqual('', FAnswers, 'Dialog bleibt offen');
end;

procedure TAtlasTrackerFinishDialogTests.GuessChangesNothingElse;
begin
  Open(Passed);
  Assert.IsFalse(FDialog.Parts.Guess.Parent.Visible, 'ohne Anbieter kein Abschnitt');
  Assert.IsFalse(FDialog.Parts.GuessList.Visible);
  FDialog.ShowResult(Guessed);
  Assert.IsTrue(FDialog.Parts.Guess.Parent.Visible);
  Assert.AreEqual('? Einschätzung KI-Anbieter (Vermutung) · 1 von 2 Punkten vermutlich belegt',
    string(FDialog.Parts.Guess.Caption));
  Assert.AreEqual(2, Integer(FDialog.Parts.GuessList.Items.Count));
  Assert.IsTrue(FDialog.Parts.Guess.Parent.Top > FDialog.Parts.Summary.Parent.Top, 'unter dem Ergebnis');
  Assert.IsFalse(FDialog.Parts.Checklist.Parent.Visible, 'alles grün bleibt eine Zeile');
  Assert.AreEqual('Beenden', string(FDialog.Parts.Finish.Caption));
  Assert.IsTrue(FDialog.Parts.Finish.Default and FDialog.Parts.Finish.Enabled);
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Parts.Finish, 'Fokus bleibt');
end;

procedure TAtlasTrackerFinishDialogTests.GuessJumpsToItsPlace;
var
  mKey: Word;
begin
  Open(Guessed);
  FDialog.Parts.GuessList.ItemIndex := 0;
  FDialog.Parts.GuessList.OnDblClick(FDialog.Parts.GuessList);
  Assert.AreEqual('', FJumps, 'nicht erkennbar: keine Stelle');
  FDialog.Parts.GuessList.ItemIndex := 1;
  mKey := VK_RETURN;
  FDialog.Parts.GuessList.OnKeyDown(FDialog.Parts.GuessList, mKey, []);
  Assert.AreEqual('C:\Src\Laden.pas:212;', FJumps);
  Assert.AreEqual('', FAnswers, 'Dialog bleibt offen');
end;

procedure TAtlasTrackerFinishDialogTests.EnterBelongsToThePlaceLists;
begin
  Open(Guessed);
  Assert.IsTrue(FDialog.Parts.Finish.Default, 'Beenden ist vorausgewählt');
  Assert.AreEqual(1, Integer(FDialog.Parts.GuessList.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0)), 'Einschätzung');
  Assert.AreEqual(1, Integer(FDialog.Parts.FindingList.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0)), 'Befunde');
  Assert.AreEqual(0, Integer(FDialog.Parts.GuessList.Perform(CM_WANTSPECIALKEY, VK_ESCAPE, 0)), 'Esc');
  Assert.AreEqual(0, Integer(FDialog.Parts.OpenItems.Perform(CM_WANTSPECIALKEY, VK_RETURN, 0)), 'ohne Stellen');
end;

procedure TAtlasTrackerFinishDialogTests.LongLinesMakeRoomForTheScrollBar;
var
  mInput: TAtlasFinishInput;
  mShort: Integer;
begin
  mInput := TAtlasFinishInput.Create('1926', '- [ ] Handtest', TAtlasFinishTests.Create(14, 0, 0, nil),
    TAtlasFinishFindings.Create(nil));
  Open(Rate(mInput));
  mShort := FDialog.Parts.OpenItems.Height;
  mInput.Description := '- [ ] ' + StringOfChar(Char('W'), 200);
  FDialog.ShowResult(Rate(mInput));
  Assert.AreEqual(mShort + MulDiv(GetSystemMetrics(SM_CYHSCROLL), FDialog.CurrentPPI, Screen.PixelsPerInch),
    Integer(FDialog.Parts.OpenItems.Height));
  mInput.Description := '- [ ] Delphi-Build';
  FDialog.ShowResult(Rate(mInput));
  Assert.AreEqual(mShort, Integer(FDialog.Parts.OpenItems.Height), 'kurz: ohne Leiste');
end;

procedure TAtlasTrackerFinishDialogTests.RunTestsOnlyWhenUseful;
begin
  Open(Warnings, False);
  Assert.IsFalse(FDialog.Parts.Run.Visible, 'ohne Modul Tests');
  Open(Started);
  Assert.IsTrue(FDialog.Parts.Run.Visible);
  Assert.IsFalse(FDialog.Parts.Run.Enabled, 'Betroffene noch unbekannt');
  FDialog.ShowResult(Warnings);
  Assert.IsTrue(FDialog.Parts.Run.Enabled);
  FDialog.Parts.Run.Click;
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual('', FAnswers, 'Dialog bleibt offen');
end;

procedure TAtlasTrackerFinishDialogTests.SameFindingsKeepTheSelection;
begin
  Open(Warnings);
  FDialog.Parts.FindingList.ItemIndex := 1;
  FDialog.ShowResult(Warnings);
  Assert.AreEqual(1, FDialog.Parts.FindingList.ItemIndex);
end;

procedure TAtlasTrackerFinishDialogTests.DiscardedViewIsSilent;
var
  mDialogs: IAtlasFinishDialogs;
  mView: IAtlasFinishDialog;
begin
  mDialogs := TAtlasFinishDialogs.Create;
  mView := mDialogs.Open(Started, Events(True));
  Assert.IsTrue((mView as TAtlasFinishDialogView).Dialog.Visible, 'gleich gezeigt');
  mView.Discard;
  Assert.AreEqual('', FAnswers);
  Assert.IsNull((mView as TAtlasFinishDialogView).Dialog);
  mView.ShowResult(Warnings);
  mView.Discard;
  Assert.AreEqual('', FAnswers);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerFinishDialogTests);

end.

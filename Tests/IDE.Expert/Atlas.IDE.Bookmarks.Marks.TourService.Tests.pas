unit Atlas.IDE.Bookmarks.Marks.TourService.Tests;

// Code-Rundgänge (#2551), Ablauf: Aufnehmen und Stelle hinzufügen schreiben die Datei, Abspielen zeigt die Leiste
// Schritt für Schritt, Früher und Entfernen ändern den Rundgang auf der Platte, ✕ schließt die Leiste; ohne Projekt
// eine Meldung. IDE und Dienste von Base als Attrappe.

interface

uses
  System.SysUtils,
  System.Types,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  /// <summary>IDE-Attrappe: aktive Datei fest, Eingaben aus einer Liste, Palette wählt sofort den ersten Eintrag.
  /// </summary>
  TFakeTourIde = class(TInterfacedObject, IAtlasMarksIde)
  public
    FileName: string;
    Line: Integer;
    Answers: TArray<string>;
    Bar: TAtlasTourBarView;
    BarShown: Boolean;
    function ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
    function ActiveColumn: Integer;
    function AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
    function AskNote(const AFileName: string; ALine: Integer; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
    function Confirm(const AQuestion: string): Boolean;
    procedure ShowPalette(const APicks: TArray<TAtlasBookmarkPick>; const AOpen: TProc<string>);
    function IdeMarks: TArray<TAtlasIdeBookmarkPos>;
    procedure RemoveIdeMarks(const ANumbers: TArray<Integer>);
    procedure PrepareWindow;
    procedure ReleaseWindow;
    function WindowVisible: Boolean;
    function WindowOpen: Boolean;
    function ShowWindow: Boolean;
    procedure HideWindow;
    procedure ThemeWindow;
    procedure FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
      const APlace, ASelectId: string);
    procedure FocusWindow;
    function AskText(const ATitle: string; var AText: string): Boolean;
    procedure ShowTourBar(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
    procedure HideTourBar;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasTourServiceTests = class
  private
    FFolder: string;
    FProject: string;
    FFake: TFakeTourIde;
    FIde: IAtlasMarksIde;
    FMessages: string;
    FOpened: string;
    FLanguage: TAtlasLanguage;
    function UnitFile: string;
    procedure StartWith(const AProject: string);
    procedure RecordTwoSteps;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AddStepRecordsIntoFile;
    [Test]
    procedure PlayWalksThroughSteps;
    [Test]
    procedure EarlierAndRemoveChangeTheFile;
    [Test]
    procedure CloseHidesBar;
    [Test]
    procedure WithoutProjectSaysSo;
    [Test]
    procedure BarViewMarksLostSteps;
    [Test]
    procedure WithoutEditorSaysSo;
    [Test]
    procedure CancelledOrBlankInputRecordsNothing;
    [Test]
    procedure RecordWithoutProjectSaysSo;
    [Test]
    procedure RecordTourAnnouncesNameAndContinuesExisting;
    [Test]
    procedure PlayWithoutToursSaysSo;
    [Test]
    procedure PreviousGoesBackAndEarlierStopsAtFirst;
    [Test]
    procedure EditRenamesStepInFile;
    [Test]
    procedure RemovingLastStepEndsTheTour;
    [Test]
    procedure DeleteTourRemovesFileAndHidesBar;
    [Test]
    procedure AddStepWhilePlayingUpdatesBar;
    [Test]
    procedure PressWithoutPlayingHidesBar;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Bookmarks.Marks.Tours,
  Atlas.IDE.Bookmarks.Marks.TourService,
  Atlas.IDE.Bookmarks.Marks.Texts;

const
  cText = 'unit Kunde;'#13#10'interface'#13#10'implementation'#13#10'procedure Laden;'#13#10'begin'#13#10 +
    '  Pruefen;'#13#10'  Speichern;'#13#10'end;'#13#10'end.';

{ TFakeTourIde }

function TFakeTourIde.ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
begin
  AFileName := FileName;
  ALine := Line;
  Result := FileName <> '';
end;

function TFakeTourIde.ActiveColumn: Integer;
begin
  Result := 0;
end;

function TFakeTourIde.AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
begin
  Result := False;
end;

function TFakeTourIde.AskNote(const AFileName: string; ALine: Integer; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
begin
  Result := TAtlasNoteChoice.Cancel;
end;

function TFakeTourIde.Confirm(const AQuestion: string): Boolean;
begin
  Result := True;
end;

procedure TFakeTourIde.ShowPalette(const APicks: TArray<TAtlasBookmarkPick>; const AOpen: TProc<string>);
begin
  if Length(APicks) > 0 then
  begin
    AOpen(APicks[0].Id);
  end;
end;

function TFakeTourIde.IdeMarks: TArray<TAtlasIdeBookmarkPos>;
begin
  Result := nil;
end;

procedure TFakeTourIde.RemoveIdeMarks(const ANumbers: TArray<Integer>);
begin
end;

procedure TFakeTourIde.PrepareWindow;
begin
end;

procedure TFakeTourIde.ReleaseWindow;
begin
end;

function TFakeTourIde.WindowVisible: Boolean;
begin
  Result := False;
end;

function TFakeTourIde.WindowOpen: Boolean;
begin
  Result := False;
end;

function TFakeTourIde.ShowWindow: Boolean;
begin
  Result := False;
end;

procedure TFakeTourIde.HideWindow;
begin
end;

procedure TFakeTourIde.ThemeWindow;
begin
end;

procedure TFakeTourIde.FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
  const APlace, ASelectId: string);
begin
end;

procedure TFakeTourIde.FocusWindow;
begin
end;

function TFakeTourIde.AskText(const ATitle: string; var AText: string): Boolean;
begin
  Result := Length(Answers) > 0;
  if Result then
  begin
    AText := Answers[0];
    Answers := Copy(Answers, 1, MaxInt);
  end;
end;

procedure TFakeTourIde.ShowTourBar(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
begin
  Bar := AView;
  BarShown := True;
end;

procedure TFakeTourIde.HideTourBar;
begin
  BarShown := False;
end;

{ TAtlasTourServiceTests }

function TAtlasTourServiceTests.UnitFile: string;
begin
  Result := TPath.Combine(FFolder, 'Kunde.pas');
end;

procedure TAtlasTourServiceTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasTourService' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
  FProject := TPath.Combine(FFolder, 'Demo.dproj');
  FFake := TFakeTourIde.Create;
  FIde := FFake;
  FFake.FileName := UnitFile;
  FMessages := '';
  FOpened := '';
end;

procedure TAtlasTourServiceTests.TearDown;
begin
  TAtlasIdeTours.Release;
  FFake := nil;
  FIde := nil;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FProject := '';
  FMessages := '';
  FOpened := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTourServiceTests.StartWith(const AProject: string);
var
  mBase: TAtlasMarksBase;
begin
  mBase := Default(TAtlasMarksBase);
  mBase.CurrentText :=
    function(AFileName: string): string
    begin
      Result := cText;
    end;
  mBase.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + AText + '|';
    end;
  mBase.Open :=
    procedure(const AFileName: string; ALine: Integer)
    begin
      FOpened := FOpened + IntToStr(ALine) + ';';
    end;
  mBase.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := AProject;
    end;
  TAtlasIdeTours.Start(mBase, FIde);
end;

procedure TAtlasTourServiceTests.RecordTwoSteps;
begin
  FFake.Answers := TArray<string>.Create('Einstieg', 'Hier wird geprüft', 'Dann gespeichert');
  FFake.Line := 5;
  TAtlasIdeTours.AddStep;
  FFake.Line := 6;
  TAtlasIdeTours.AddStep;
end;

procedure TAtlasTourServiceTests.AddStepRecordsIntoFile;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  RecordTwoSteps;
  Assert.IsTrue(TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour), FMessages);
  Assert.AreEqual(2, Integer(mTour.Count));
  Assert.AreEqual('Hier wird geprüft', mTour.Steps.Bookmarks[0].Name);
  Assert.AreEqual(5, mTour.Steps.Bookmarks[0].Line);
  Assert.AreEqual(6, mTour.Steps.Bookmarks[1].Line);
  Assert.IsTrue(FMessages.Contains('Schritt 2 zu „Einstieg“ hinzugefügt.'), FMessages);
end;

procedure TAtlasTourServiceTests.PlayWalksThroughSteps;
begin
  StartWith(FProject);
  RecordTwoSteps;
  TAtlasIdeTours.PlayTour;
  Assert.IsTrue(FFake.BarShown);
  Assert.AreEqual('Rundgang „Einstieg“ · Schritt 1 von 2', FFake.Bar.Title);
  Assert.AreEqual('Hier wird geprüft', FFake.Bar.Text);
  Assert.IsFalse(FFake.Bar.CanPrevious);
  Assert.IsTrue(FFake.Bar.CanNext);
  TAtlasIdeTours.Press(TAtlasTourButton.Next);
  Assert.AreEqual('Rundgang „Einstieg“ · Schritt 2 von 2', FFake.Bar.Title);
  Assert.IsFalse(FFake.Bar.CanNext);
  TAtlasIdeTours.Press(TAtlasTourButton.Next);
  Assert.AreEqual('Rundgang „Einstieg“ · Schritt 2 von 2', FFake.Bar.Title, 'bleibt beim letzten');
  Assert.AreEqual('5;6;6;', FOpened, 'jeder Schritt springt an seine Zeile');
end;

procedure TAtlasTourServiceTests.EarlierAndRemoveChangeTheFile;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  RecordTwoSteps;
  TAtlasIdeTours.PlayTour;
  TAtlasIdeTours.Press(TAtlasTourButton.Next);
  TAtlasIdeTours.Press(TAtlasTourButton.Earlier);
  Assert.AreEqual('Rundgang „Einstieg“ · Schritt 1 von 2', FFake.Bar.Title, 'der Schritt wandert mit');
  Assert.AreEqual('Dann gespeichert', FFake.Bar.Text);
  TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour);
  Assert.AreEqual('Dann gespeichert', mTour.Steps.Bookmarks[0].Name);
  TAtlasIdeTours.Press(TAtlasTourButton.Remove);
  TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour);
  Assert.AreEqual(1, Integer(mTour.Count));
  Assert.AreEqual('Hier wird geprüft', mTour.Steps.Bookmarks[0].Name);
  Assert.AreEqual('Rundgang „Einstieg“ · Schritt 1 von 1', FFake.Bar.Title);
end;

procedure TAtlasTourServiceTests.CloseHidesBar;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  RecordTwoSteps;
  TAtlasIdeTours.PlayTour;
  TAtlasIdeTours.Press(TAtlasTourButton.Close);
  Assert.IsFalse(FFake.BarShown);
  Assert.AreEqual(-1, TAtlasIdeTours.Playing(mTour));
end;

procedure TAtlasTourServiceTests.WithoutProjectSaysSo;
begin
  StartWith('');
  TAtlasIdeTours.PlayTour;
  Assert.IsFalse(FFake.BarShown);
  Assert.IsTrue(FMessages.Contains('Kein Projekt geöffnet'), FMessages);
end;

procedure TAtlasTourServiceTests.BarViewMarksLostSteps;
var
  mTour: TAtlasTour;
  mView: TAtlasTourBarView;
begin
  mTour := TAtlasTours.New(FProject, 'Alt');
  mTour.Steps.Add(UnitFile, cText, 5, 'Prüfung', 0);
  mTour.Steps.LoseFile(UnitFile);
  mView := TAtlasIdeTours.BarView(mTour, 0);
  Assert.IsTrue(mView.Lost);
  Assert.AreEqual('nicht gefunden · Prüfung', mView.Text);
  Assert.AreEqual('', TAtlasIdeTours.BarView(TAtlasTours.New(FProject, 'Leer'), 0).Title, 'ohne Schritte');
end;

procedure TAtlasTourServiceTests.WithoutEditorSaysSo;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  FFake.FileName := '';
  TAtlasIdeTours.AddStep;
  Assert.IsTrue(FMessages.Contains(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourNoEditor)), FMessages);
  Assert.IsFalse(TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour),
    'nichts aufgenommen');
end;

procedure TAtlasTourServiceTests.CancelledOrBlankInputRecordsNothing;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  FFake.Line := 5;
  // Name abgebrochen: keine Aufnahme.
  TAtlasIdeTours.AddStep;
  Assert.IsFalse(TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour), 'ohne Name');
  // Name ohne gültige Zeichen: keine Aufnahme.
  FFake.Answers := TArray<string>.Create('   ');
  TAtlasIdeTours.AddStep;
  Assert.AreEqual('', FMessages, 'keine Meldung');
  // Name da, Schritttext leer: der Rundgang beginnt, aber ohne Schritt.
  FFake.Answers := TArray<string>.Create('Einstieg', '  ');
  TAtlasIdeTours.AddStep;
  Assert.IsFalse(FMessages.Contains(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourStepAdded, [1, 'Einstieg'])),
    'kein Schritt hinzugefügt: ' + FMessages);
end;

procedure TAtlasTourServiceTests.RecordWithoutProjectSaysSo;
begin
  StartWith('');
  FFake.Answers := TArray<string>.Create('Einstieg');
  FFake.Line := 5;
  TAtlasIdeTours.RecordTour;
  Assert.IsTrue(FMessages.Contains(TAtlasMarksTexts.Text(TAtlasMarksTextId.TourNoProject)), FMessages);
end;

procedure TAtlasTourServiceTests.RecordTourAnnouncesNameAndContinuesExisting;
var
  mPlaying: TAtlasTour;
begin
  StartWith(FProject);
  RecordTwoSteps;
  FMessages := '';
  FFake.Answers := TArray<string>.Create('Einstieg');
  TAtlasIdeTours.RecordTour;
  Assert.IsTrue(FMessages.Contains(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourRecording, ['Einstieg'])), FMessages);
  // Der bestehende Rundgang wird geladen: der nächste Schritt ist der dritte.
  FFake.Answers := TArray<string>.Create('Noch ein Schritt');
  FFake.Line := 7;
  TAtlasIdeTours.AddStep;
  Assert.IsTrue(FMessages.Contains(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourStepAdded, [3, 'Einstieg'])), FMessages);
  Assert.AreEqual(-1, TAtlasIdeTours.Playing(mPlaying), 'nichts läuft');
end;

procedure TAtlasTourServiceTests.PlayWithoutToursSaysSo;
begin
  StartWith(FProject);
  TAtlasIdeTours.PlayTour;
  Assert.IsFalse(FFake.BarShown);
  Assert.IsTrue(FMessages.Contains(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourNone, ['Demo.dproj'])), FMessages);
end;

procedure TAtlasTourServiceTests.PreviousGoesBackAndEarlierStopsAtFirst;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  RecordTwoSteps;
  TAtlasIdeTours.PlayTour;
  TAtlasIdeTours.Press(TAtlasTourButton.Next);
  TAtlasIdeTours.Press(TAtlasTourButton.Previous);
  Assert.AreEqual('Rundgang „Einstieg“ · Schritt 1 von 2', FFake.Bar.Title);
  Assert.AreEqual(0, TAtlasIdeTours.Playing(mTour), 'Schritt 0');
  TAtlasIdeTours.Press(TAtlasTourButton.Earlier);
  TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour);
  Assert.AreEqual('Hier wird geprüft', mTour.Steps.Bookmarks[0].Name, 'der erste Schritt bleibt vorn');
end;

procedure TAtlasTourServiceTests.EditRenamesStepInFile;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  RecordTwoSteps;
  TAtlasIdeTours.PlayTour;
  FFake.Answers := TArray<string>.Create('Neu formuliert');
  TAtlasIdeTours.Press(TAtlasTourButton.Edit);
  Assert.AreEqual('Neu formuliert', FFake.Bar.Text, 'die Leiste zeigt den neuen Text');
  TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour);
  Assert.AreEqual('Neu formuliert', mTour.Steps.Bookmarks[0].Name, 'in der Datei');
end;

procedure TAtlasTourServiceTests.RemovingLastStepEndsTheTour;
begin
  StartWith(FProject);
  FFake.Answers := TArray<string>.Create('Einstieg', 'Einziger Schritt');
  FFake.Line := 5;
  TAtlasIdeTours.AddStep;
  TAtlasIdeTours.PlayTour;
  Assert.IsTrue(FFake.BarShown);
  TAtlasIdeTours.Press(TAtlasTourButton.Remove);
  Assert.IsFalse(FFake.BarShown, 'Leiste weg');
  Assert.IsTrue(FMessages.Contains(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.TourEmpty, ['Einstieg'])), FMessages);
end;

procedure TAtlasTourServiceTests.DeleteTourRemovesFileAndHidesBar;
var
  mTour: TAtlasTour;
begin
  StartWith(FProject);
  RecordTwoSteps;
  TAtlasIdeTours.PlayTour;
  Assert.IsTrue(FFake.BarShown);
  TAtlasIdeTours.DeleteTour;
  Assert.IsFalse(FFake.BarShown, 'der laufende Rundgang ist weg');
  Assert.IsFalse(TAtlasTours.LoadTour(FProject, TAtlasTours.FileFor(FProject, 'Einstieg'), mTour), 'Datei gelöscht');
  Assert.AreEqual(-1, TAtlasIdeTours.Playing(mTour));
end;

procedure TAtlasTourServiceTests.AddStepWhilePlayingUpdatesBar;
begin
  StartWith(FProject);
  RecordTwoSteps;
  TAtlasIdeTours.PlayTour;
  FFake.Answers := TArray<string>.Create('Dritter Schritt');
  FFake.Line := 7;
  TAtlasIdeTours.AddStep;
  Assert.AreEqual('Rundgang „Einstieg“ · Schritt 1 von 3', FFake.Bar.Title, 'die Leiste kennt den neuen Schritt');
  Assert.IsTrue(FFake.Bar.CanNext);
end;

procedure TAtlasTourServiceTests.PressWithoutPlayingHidesBar;
begin
  StartWith(FProject);
  FFake.BarShown := True;
  TAtlasIdeTours.Press(TAtlasTourButton.Next);
  Assert.IsFalse(FFake.BarShown, 'ohne laufenden Rundgang geht die Leiste weg');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTourServiceTests);

end.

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
  end;

implementation

uses
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Bookmarks.Marks.Tours,
  Atlas.IDE.Bookmarks.Marks.TourService;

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
  Assert.AreEqual(2, mTour.Count);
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
  Assert.AreEqual(1, mTour.Count);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasTourServiceTests);

end.

unit Atlas.IDE.Build.ProjectChanges.Providers.Baseline.Tests;

// Stand vor den Projektänderungen (#561): letzter Commit, sonst der Stand beim Öffnen. IDE und Versionsverwaltung sind
// Fälschungen; der Hintergrundlauf wartet, bis der Test ihn beendet.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Build.ProjectChanges.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectBaselinesTests = class
  private
    FBaselines: IAtlasProjectBaselines;
    FProjects: TArray<string>;
    FText: string;
    FCommitted: string;
    FHasVcs: Boolean;
    FWork: TProc;
    FDone: TProc;
    FAnswers: Integer;
    FLast: TAtlasProjectBaseline;
    /// <summary>Zugriff der Fälschungen.</summary>
    function Access: TAtlasProjectBaselineAccess;
    /// <summary>Holt den Stand von AProject; die Antwort steht in FLast.</summary>
    procedure Load(const AProject: string);
    /// <summary>Beendet den Hintergrundlauf.</summary>
    procedure FinishBackground;
  public
    /// <summary>Ein offenes Projekt, keine Versionsverwaltung.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Versionsverwaltung gilt der erste gesehene Stand, spätere Texte ändern ihn nicht.</summary>
    [Test]
    procedure KeepsTheFirstSeenText;
    /// <summary>Ein Projekt, das nie offen war, hat keinen Stand davor.</summary>
    [Test]
    procedure UnknownProjectHasNoBaseline;
    /// <summary>Ein leerer Text wird nicht festgehalten; der nächste gilt.</summary>
    [Test]
    procedure EmptyTextIsNotKept;
    /// <summary>Der Commit geht vor, die Antwort kommt erst nach dem Hintergrundlauf.</summary>
    [Test]
    procedure CommitWinsAfterTheBackgroundRun;
    /// <summary>Kennt die Versionsverwaltung die Datei nicht oder nur leer, gilt der Stand beim Öffnen.</summary>
    [Test]
    procedure WithoutCommitTheOpenedTextCounts;
    /// <summary>Freigegeben, während der Hintergrund läuft: Die Antwort kommt trotzdem ohne Fehler.</summary>
    [Test]
    procedure AnswerAfterReleaseIsSafe;
  end;

implementation

uses
  Atlas.IDE.Build.ProjectChanges.Providers.Baseline,
  Atlas.IDE.Build.ProjectChanges.Providers.View;

const
  cProject = 'C:\P\App.dproj';

{ TAtlasProjectBaselinesTests }

procedure TAtlasProjectBaselinesTests.Setup;
var
  mLogic: IAtlasProjectChangesLogic;
begin
  FProjects := TArray<string>.Create(cProject);
  FText := '<Alt/>';
  FCommitted := '';
  FHasVcs := False;
  FAnswers := 0;
  FLast := Default(TAtlasProjectBaseline);
  mLogic := TAtlasProjectChangesReader.Create;
  FBaselines := TAtlasProjectBaselines.Create(mLogic, Access);
end;

procedure TAtlasProjectBaselinesTests.TearDown;
begin
  FBaselines := nil;
  FWork := nil;
  FDone := nil;
  FProjects := nil;
  FText := '';
  FCommitted := '';
  FLast := Default(TAtlasProjectBaseline);
end;

function TAtlasProjectBaselinesTests.Access: TAtlasProjectBaselineAccess;
begin
  Result.Projects :=
    function: TArray<string>
    begin
      Result := FProjects;
    end;
  Result.Text :=
    function(const AProject: string; out AText: string): Boolean
    begin
      AText := FText;
      Result := True;
    end;
  Result.Committed :=
    function(const AProject: string; out ABytes: TBytes): Boolean
    begin
      ABytes := TEncoding.UTF8.GetBytes(FCommitted);
      Result := FCommitted <> '-';
    end;
  Result.Background :=
    function(const AWork, ADone: TProc): Boolean
    begin
      if FHasVcs then
      begin
        FWork := AWork;
        FDone := ADone;
      end;
      Result := FHasVcs;
    end;
end;

procedure TAtlasProjectBaselinesTests.Load(const AProject: string);
begin
  FBaselines.Load(AProject,
    procedure(ABaseline: TAtlasProjectBaseline)
    begin
      Inc(FAnswers);
      FLast := ABaseline;
    end);
end;

procedure TAtlasProjectBaselinesTests.FinishBackground;
begin
  FWork();
  FDone();
  FWork := nil;
  FDone := nil;
end;

procedure TAtlasProjectBaselinesTests.KeepsTheFirstSeenText;
begin
  FBaselines.RememberOpened;
  FText := '<Neu/>';
  FBaselines.RememberOpened;
  Load(cProject);
  Assert.AreEqual(1, FAnswers);
  Assert.IsTrue(FLast.Found);
  Assert.AreEqual('<Alt/>', FLast.Text);
  Assert.AreEqual(Ord(TAtlasProjectBaselineSource.Opened), Ord(FLast.Source));
end;

procedure TAtlasProjectBaselinesTests.UnknownProjectHasNoBaseline;
begin
  FBaselines.RememberOpened;
  Load('C:\P\Andere.dproj');
  Assert.AreEqual(1, FAnswers);
  Assert.IsFalse(FLast.Found);
end;

procedure TAtlasProjectBaselinesTests.EmptyTextIsNotKept;
begin
  FText := '';
  FBaselines.RememberOpened;
  Load(cProject);
  Assert.IsFalse(FLast.Found);
  FText := '<Voll/>';
  FBaselines.RememberOpened;
  Load(cProject);
  Assert.AreEqual('<Voll/>', FLast.Text);
end;

procedure TAtlasProjectBaselinesTests.CommitWinsAfterTheBackgroundRun;
begin
  FHasVcs := True;
  FCommitted := '<Commit/>';
  FBaselines.RememberOpened;
  Load(cProject);
  Assert.AreEqual(0, FAnswers);
  FinishBackground;
  Assert.AreEqual(1, FAnswers);
  Assert.IsTrue(FLast.Found);
  Assert.AreEqual('<Commit/>', FLast.Text);
  Assert.AreEqual(Ord(TAtlasProjectBaselineSource.Commit), Ord(FLast.Source));
end;

procedure TAtlasProjectBaselinesTests.WithoutCommitTheOpenedTextCounts;
var
  mCommitted: string;
begin
  FHasVcs := True;
  FBaselines.RememberOpened;
  for mCommitted in TArray<string>.Create('-', '') do
  begin
    FCommitted := mCommitted;
    FLast := Default(TAtlasProjectBaseline);
    Load(cProject);
    FinishBackground;
    Assert.AreEqual('<Alt/>', FLast.Text);
    Assert.AreEqual(Ord(TAtlasProjectBaselineSource.Opened), Ord(FLast.Source));
  end;
end;

procedure TAtlasProjectBaselinesTests.AnswerAfterReleaseIsSafe;
begin
  FHasVcs := True;
  FCommitted := '-';
  FBaselines.RememberOpened;
  Load(cProject);
  FBaselines := nil;
  FinishBackground;
  Assert.AreEqual(1, FAnswers);
  Assert.AreEqual('<Alt/>', FLast.Text);
end;

end.

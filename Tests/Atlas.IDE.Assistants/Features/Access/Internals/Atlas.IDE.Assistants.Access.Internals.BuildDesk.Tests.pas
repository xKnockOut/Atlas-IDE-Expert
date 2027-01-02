unit Atlas.IDE.Assistants.Access.Internals.BuildDesk.Tests;

// Build-Auftrag eines KI-Assistenten vom Übernehmen bis zur Antwort (#4310, #4309): beschäftigt ohne Öffnen, Start
// abgelehnt, Schließen vor der Antwort, Fehler beim Schließen, Anhalten während des Auftrags.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Internals.Activity,
  Atlas.IDE.Assistants.Access.Internals.BuildDesk;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasBuildDeskTests = class
  private
    FFolder: string;
    FActivity: TAtlasAssistantsActivity;
    FDesk: TAtlasBuildDesk;
    FRequests: IAtlasBuildRequests;
    /// <summary>Was geschah, mit „;“ getrennt; beim Schließen mit Angabe, ob die Antwort schon da ist.</summary>
    FTrace: string;
    /// <summary>Das Schließen scheitert.</summary>
    FCloseFails: Boolean;
    /// <summary>Dienste, die Öffnen und Schließen mitschreiben.</summary>
    function Services: TAtlasAccessServices;
    /// <summary>Legt den Auftrag „a“ für ein nur vorübergehend geöffnetes Projekt an und bearbeitet ihn.</summary>
    procedure Process;
    /// <summary>Antwort auf den Auftrag; '' ohne.</summary>
    function Answer: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Baut oder debuggt der Benutzer, wird nichts geöffnet; der Server fragt später wieder.</summary>
    [Test]
    procedure BusyAnswersWithoutOpening;
    /// <summary>Pause für KI: ablehnen, ohne etwas zu öffnen.</summary>
    [Test]
    procedure PausedRefusesWithoutOpening;
    /// <summary>Der Läufer lehnt ab: Projekt wieder schließen und mit seinem Grund antworten.</summary>
    [Test]
    procedure RefusedStartClosesAndAnswers;
    /// <summary>Ohne Modul Build-Pipeline bleibt auch kein Projekt offen.</summary>
    [Test]
    procedure MissingPipelineClosesAndAnswers;
    /// <summary>Erst schließen, dann antworten: Der Server wechselt danach den Stand der Arbeitskopie.</summary>
    [Test]
    procedure ClosesBeforeTheAnswer;
    /// <summary>Ein Fehler beim Schließen hält die Antwort nicht auf.</summary>
    [Test]
    procedure FailingCloseDoesNotStopTheAnswer;
    /// <summary>Angehalten, während der Build noch auf Meldungen wartet: genau einmal geschlossen, mit Grund
    /// beantwortet; das späte Ergebnis ändert nichts (#4309).</summary>
    [Test]
    procedure ForgetClosesOnceAndAnswers;
    /// <summary>Nach einem beantworteten Auftrag hat Forget nichts mehr zu tun.</summary>
    [Test]
    procedure ForgetAfterTheAnswerChangesNothing;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Läufer der Build-Pipeline, der den Rückruf nur merkt.</summary>
  TFakeRequests = class(TInterfacedObject, IAtlasBuildRequests)
  private
    FObstacle: string;
    /// <summary>Grund, aus dem Start ablehnt; '' = startet.</summary>
    FRefusal: string;
    FDone: TAtlasBuildDoneProc;
    FForgotten: Integer;
  public
    function Busy: Boolean;
    function Obstacle: string;
    function Start(const ARequest: TAtlasBuildRequest; const ARequestedBy: string; const AOnDone: TAtlasBuildDoneProc;
      out AReason: string): Boolean;
    procedure Forget(const ARequestedBy: string);
  end;

function TFakeRequests.Busy: Boolean;
begin
  Result := False;
end;

function TFakeRequests.Obstacle: string;
begin
  Result := FObstacle;
end;

function TFakeRequests.Start(const ARequest: TAtlasBuildRequest; const ARequestedBy: string;
  const AOnDone: TAtlasBuildDoneProc; out AReason: string): Boolean;
begin
  AReason := FRefusal;
  Result := FRefusal = '';
  if Result then
  begin
    FDone := AOnDone;
  end;
end;

procedure TFakeRequests.Forget(const ARequestedBy: string);
begin
  Inc(FForgotten);
end;

{ TAtlasBuildDeskTests }

procedure TAtlasBuildDeskTests.Setup;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBuildDesk_' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  FTrace := '';
  FCloseFails := False;
  FActivity := TAtlasAssistantsActivity.Create;
  FRequests := TFakeRequests.Create;
  FDesk := TAtlasBuildDesk.Create(FFolder,
    function: IAtlasBuildRequests
    begin
      Result := FRequests;
    end, FActivity, nil, Services);
end;

procedure TAtlasBuildDeskTests.TearDown;
begin
  FreeAndNil(FDesk);
  FRequests := nil;
  FreeAndNil(FActivity);
  TDirectory.Delete(FFolder, True);
  FFolder := '';
  FTrace := '';
end;

function TAtlasBuildDeskTests.Services: TAtlasAccessServices;
begin
  Result := Default(TAtlasAccessServices);
  Result.OpenTemporary :=
    function(const AProject: string): TProc
    begin
      FTrace := FTrace + 'auf;';
      Result :=
        procedure
        begin
          FTrace := FTrace + 'zu;';
          if Answer <> '' then
          begin
            FTrace := FTrace + 'nach der Antwort;';
          end;
          if FCloseFails then
          begin
            raise EInvalidOpException.Create('klemmt');
          end;
        end;
    end;
end;

procedure TAtlasBuildDeskTests.Process;
var
  mFileName: string;
begin
  mFileName := TPath.Combine(FFolder, 'a.json');
  TFile.WriteAllText(mFileName, '{"project":"C:\\P\\Demo.dproj","mode":"make","temporary":true}');
  FDesk.Process(mFileName);
end;

function TAtlasBuildDeskTests.Answer: string;
var
  mFileName: string;
begin
  Result := '';
  mFileName := TPath.Combine(FFolder, 'a.result.json');
  if TFile.Exists(mFileName) then
  begin
    Result := TFile.ReadAllText(mFileName);
  end;
end;

procedure TAtlasBuildDeskTests.BusyAnswersWithoutOpening;
begin
  (FRequests as TFakeRequests).FObstacle := 'Der Benutzer debuggt';
  Process;
  Assert.AreEqual('', FTrace, 'nichts geöffnet');
  Assert.Contains(Answer, '"busy":true');
  Assert.Contains(Answer, 'Der Benutzer debuggt');
  Assert.IsFalse(FActivity.Building);
end;

procedure TAtlasBuildDeskTests.PausedRefusesWithoutOpening;
begin
  FActivity.Paused := True;
  Process;
  Assert.AreEqual('', FTrace);
  Assert.Contains(Answer, 'hat KI-Assistenten in der IDE angehalten');
end;

procedure TAtlasBuildDeskTests.RefusedStartClosesAndAnswers;
begin
  (FRequests as TFakeRequests).FRefusal := 'Projekt nicht geladen';
  Process;
  Assert.AreEqual('auf;zu;', FTrace);
  Assert.Contains(Answer, '"ok":false');
  Assert.Contains(Answer, 'Projekt nicht geladen');
  Assert.IsFalse(FActivity.Building);
end;

procedure TAtlasBuildDeskTests.MissingPipelineClosesAndAnswers;
begin
  FRequests := nil;
  Process;
  Assert.AreEqual('auf;zu;', FTrace);
  Assert.Contains(Answer, 'Build-Pipeline');
end;

procedure TAtlasBuildDeskTests.ClosesBeforeTheAnswer;
begin
  Process;
  Assert.AreEqual('auf;', FTrace, 'solange der Build läuft');
  Assert.AreEqual('', Answer);
  Assert.IsTrue(FActivity.Building);
  (FRequests as TFakeRequests).FDone(Default(TAtlasBuildReport), '');
  Assert.AreEqual('auf;zu;', FTrace, 'vor der Antwort');
  Assert.Contains(Answer, '"ok":true');
  Assert.IsFalse(FActivity.Building);
end;

procedure TAtlasBuildDeskTests.FailingCloseDoesNotStopTheAnswer;
begin
  FCloseFails := True;
  Process;
  (FRequests as TFakeRequests).FDone(Default(TAtlasBuildReport), '');
  Assert.Contains(Answer, '"ok":true');
end;

procedure TAtlasBuildDeskTests.ForgetClosesOnceAndAnswers;
var
  mAnswer: string;
begin
  Process;
  FDesk.Forget;
  Assert.AreEqual(1, (FRequests as TFakeRequests).FForgotten, 'Rückruf verworfen');
  Assert.AreEqual('auf;zu;', FTrace);
  mAnswer := Answer;
  Assert.Contains(mAnswer, '"ok":false');
  Assert.Contains(mAnswer, 'Modul beendet');
  Assert.IsFalse(FActivity.Building);
  (FRequests as TFakeRequests).FDone(Default(TAtlasBuildReport), '');
  Assert.AreEqual('auf;zu;', FTrace, 'genau einmal geschlossen');
  Assert.AreEqual(mAnswer, Answer, 'genau eine Antwort');
end;

procedure TAtlasBuildDeskTests.ForgetAfterTheAnswerChangesNothing;
var
  mAnswer: string;
begin
  Process;
  (FRequests as TFakeRequests).FDone(Default(TAtlasBuildReport), '');
  mAnswer := Answer;
  FDesk.Forget;
  Assert.AreEqual('auf;zu;', FTrace);
  Assert.AreEqual(mAnswer, Answer);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildDeskTests);

end.

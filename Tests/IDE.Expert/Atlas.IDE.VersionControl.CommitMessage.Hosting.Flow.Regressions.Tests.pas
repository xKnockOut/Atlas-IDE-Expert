/// <summary>Commit-Nachricht (#2587): Befehle und das Füllen durch den Takt verdrängen einander nicht.</summary>
unit Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow.Regressions.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow;

type
  /// <summary>Steht für den Commit-Dialog der IDE.</summary>
  TCommitMessageForm = class(TForm);

  /// <summary>TAtlasIdeCommitMessage mit einem Server, dessen Antworten warten, bis der Test sie liefert.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitMessageRunTests = class
  private
    FForm: TCommitMessageForm;
    FMemo: TMemo;
    FAi: IAtlasAiText;
    /// <summary>Offene Anfragen an den Server, älteste zuerst.</summary>
    FDone: TArray<TProc<string>>;
    /// <summary>So oft kam der Dialog „Verfeinern“.</summary>
    FRefined: Integer;
    FClipboard: string;
    /// <summary>Dienste für Install.</summary>
    function Services: TAtlasCommitMessageServices;
    /// <summary>Server und Ausgaben der Dienste.</summary>
    procedure AddOutside(var AServices: TAtlasCommitMessageServices);
    /// <summary>Beantwortet die Anfrage AIndex mit dem Vorschlag „Belege“.</summary>
    procedure Answer(AIndex: Integer);
    /// <summary>Öffnet einen leeren Commit-Dialog.</summary>
    procedure OpenDialog;
  public
    /// <summary>Ablauf mit eingeschaltetem Füllen, ohne Commit-Dialog.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Ablauf an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Während „Verfeinern“ auf den Server wartet, öffnet sich ein Commit-Dialog, und der Takt fragt für ihn:
    /// Beide Antworten zählen.</summary>
    [Test]
    procedure TickKeepsARunningRefine;
    /// <summary>„Vorschlagen“ füllt denselben Dialog selbst: Die Antwort für den Takt verfällt.</summary>
    [Test]
    procedure SuggestReplacesARunningFill;
    /// <summary>Zweimal „Verfeinern“: Nur die Antwort auf den letzten Befehl zählt.</summary>
    [Test]
    procedure LaterRefineReplacesTheFirst;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.VersionControl.CommitMessage.Providers.Plan;

type
  /// <summary>Eingerichteter KI-Anbieter, den hier niemand fragt.</summary>
  TIdleAiText = class(TInterfacedObject, IAtlasAiText)
  private
    { IAtlasAiText }
    function Ready: Boolean;
    function ProviderName: string;
    function Ask(const ARequest: TAtlasAiTextRequest; const ADone: TAtlasAiTextDone): Integer;
    procedure Cancel(ATicket: Integer);
  end;

{ TIdleAiText }

function TIdleAiText.Ready: Boolean;
begin
  Result := True;
end;

function TIdleAiText.ProviderName: string;
begin
  Result := 'Beispiel-API';
end;

function TIdleAiText.Ask(const ARequest: TAtlasAiTextRequest; const ADone: TAtlasAiTextDone): Integer;
begin
  Result := 1;
end;

procedure TIdleAiText.Cancel(ATicket: Integer);
begin
  // Es läuft nie eine Anfrage.
end;

{ TAtlasCommitMessageRunTests }

procedure TAtlasCommitMessageRunTests.Setup;
begin
  FForm := nil;
  FMemo := nil;
  FDone := nil;
  FRefined := 0;
  FClipboard := '';
  FAi := TIdleAiText.Create;
  TAtlasIdeCommitMessage.Install(Services);
end;

procedure TAtlasCommitMessageRunTests.TearDown;
begin
  TAtlasIdeCommitMessage.Uninstall;
  FDone := nil;
  FAi := nil;
  FMemo := nil;
  FreeAndNil(FForm);
  FClipboard := '';
end;

function TAtlasCommitMessageRunTests.Services: TAtlasCommitMessageServices;
begin
  Result := Default(TAtlasCommitMessageServices);
  Result.Plan := TAtlasCommitMessagePlan.Create;
  Result.FillDialog :=
    function: Boolean
    begin
      Result := True;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := 'C:\Kasse\Kasse.dproj';
    end;
  Result.Issue :=
    function(AProject: string): TAtlasCommitIssue
    begin
      Result := Default(TAtlasCommitIssue);
    end;
  Result.Front :=
    function: TCustomForm
    begin
      Result := FForm;
    end;
  Result.Field :=
    function: TCustomMemo
    begin
      Result := FMemo;
    end;
  AddOutside(Result);
end;

procedure TAtlasCommitMessageRunTests.AddOutside(var AServices: TAtlasCommitMessageServices);
begin
  AServices.Ask :=
    function(const AArguments: string; const AWanted: TFunc<Boolean>; const ADone: TProc<string>): Boolean
    begin
      SetLength(FDone, Length(FDone) + 1);
      FDone[High(FDone)] := ADone;
      Result := True;
    end;
  AServices.Ai :=
    function: IAtlasAiText
    begin
      Result := FAi;
    end;
  AServices.Refine :=
    function(const AAi: IAtlasAiText; const ARequest: TAtlasAiTextRequest; out AText: string): Boolean
    begin
      Inc(FRefined);
      AText := '';
      Result := False;
    end;
  AServices.Copy :=
    procedure(AText: string)
    begin
      FClipboard := AText;
    end;
  AServices.Report :=
    procedure(AText: string)
    begin
      // Die Meldungen prüft die Testunit des Ablaufs.
    end;
end;

procedure TAtlasCommitMessageRunTests.Answer(AIndex: Integer);
begin
  FDone[AIndex]('{"vcs": true, "text": "Belege", "files": ["C:/Kasse/Kasse.pas"]}');
end;

procedure TAtlasCommitMessageRunTests.OpenDialog;
begin
  FForm := TCommitMessageForm.CreateNew(nil);
  FMemo := TMemo.Create(FForm);
  FMemo.Parent := FForm;
  FMemo.HandleNeeded;
end;

procedure TAtlasCommitMessageRunTests.TickKeepsARunningRefine;
begin
  TAtlasIdeCommitMessage.Refine;
  OpenDialog;
  TAtlasIdeCommitMessage.Tick;
  Assert.AreEqual(2, Integer(Length(FDone)), 'der Takt fragt für den neuen Dialog');
  Answer(0);
  Assert.AreEqual(1, FRefined, 'der Befehl kommt an');
  Answer(1);
  Assert.AreEqual('Belege', string(FMemo.Text), 'die Füllung auch');
end;

procedure TAtlasCommitMessageRunTests.SuggestReplacesARunningFill;
begin
  OpenDialog;
  TAtlasIdeCommitMessage.Tick;
  TAtlasIdeCommitMessage.Suggest;
  Assert.AreEqual(2, Integer(Length(FDone)));
  Answer(0);
  Assert.AreEqual('', string(FMemo.Text), 'die Füllung verfällt');
  Answer(1);
  Assert.AreEqual('Belege', string(FMemo.Text));
  Assert.AreEqual('', FClipboard, 'nicht in die Zwischenablage');
end;

procedure TAtlasCommitMessageRunTests.LaterRefineReplacesTheFirst;
begin
  TAtlasIdeCommitMessage.Refine;
  TAtlasIdeCommitMessage.Refine;
  Answer(0);
  Assert.AreEqual(0, FRefined);
  Answer(1);
  Assert.AreEqual(1, FRefined);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommitMessageRunTests);

end.

/// <summary>Ablauf der Commit-Nachricht (#2587): eintragen nur in ein leeres Feld, sonst Zwischenablage; Antworten nach
/// dem Schließen oder Anhalten verfallen; Verfeinern ersetzt erst nach der Bestätigung.</summary>
unit Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow;

type
  /// <summary>Steht für den Commit-Dialog der IDE.</summary>
  TCommitMessageForm = class(TForm);

  /// <summary>TAtlasIdeCommitMessage mit einem nicht gezeigten Commit-Dialog und einem Server, der auf Answer wartet.
  /// </summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasIdeCommitMessageTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    FForm: TCommitMessageForm;
    FMemo: TMemo;
    /// <summary>vcs.commitMessage.fillDialog und das aktive Projekt.</summary>
    FFill: Boolean;
    FProject: string;
    /// <summary>Server läuft; ohne ihn liefert Ask False.</summary>
    FServer: Boolean;
    FArguments: string;
    FDone: TProc<string>;
    /// <summary>Wird die Antwort der offenen Anfrage noch gebraucht?</summary>
    FWanted: TFunc<Boolean>;
    FAi: IAtlasAiText;
    /// <summary>Anfrage des Dialogs „Verfeinern“ und die Antwort darauf ('' = Abbrechen).</summary>
    FRequest: TAtlasAiTextRequest;
    FRefined: string;
    FClipboard: string;
    FReport: string;
    /// <summary>Dienste für Install aus den Feldern des Tests.</summary>
    function Services: TAtlasCommitMessageServices;
    /// <summary>Server, KI-Anbieter und Ausgaben der Dienste.</summary>
    procedure AddOutside(var AServices: TAtlasCommitMessageServices);
    /// <summary>Beantwortet die offene Anfrage mit AJson.</summary>
    procedure Answer(const AJson: string);
    /// <summary>Beantwortet sie mit Titel und einer Zeile.</summary>
    procedure AnswerSuggestion;
    /// <summary>Commit-Dialog mit dem Text AText öffnen.</summary>
    procedure OpenDialog(const AText: string);
  public
    /// <summary>Deutsche Texte, Issue „#12: Belege“, Server an, kein Commit-Dialog.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Ablauf an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Commit-Dialog kommt der Vorschlag in die Zwischenablage; die erste Zeile kommt vom
    /// Issue.</summary>
    [Test]
    procedure SuggestCopiesWithoutDialog;
    /// <summary>Ein Feld, das nur das Präfix enthält, wird gefüllt; die Schreibmarke steht am Ende der ersten Zeile.
    /// </summary>
    [Test]
    procedure SuggestFillsPrefixedField;
    /// <summary>Eigener Text im Feld bleibt, der Vorschlag kommt in die Zwischenablage.</summary>
    [Test]
    procedure SuggestKeepsOwnText;
    /// <summary>Kein Projekt, kein Server, keine Arbeitskopie, keine Änderungen: Meldung, Zwischenablage unverändert.
    /// </summary>
    [Test]
    procedure SuggestReportsProblems;
    /// <summary>Der Takt füllt einen neuen Commit-Dialog einmal und nur mit der Einstellung.</summary>
    [Test]
    procedure TickFillsNewDialogOnce;
    /// <summary>Läuft der Server beim Öffnen noch nicht, füllt ein späterer Takt denselben Dialog.</summary>
    [Test]
    procedure TickRetriesWithoutServer;
    /// <summary>Getippt, geschlossen oder ein anderer Dialog, bevor die Antwort da ist: nichts wird eingetragen oder
    /// kopiert.</summary>
    [Test]
    procedure TickDropsLateAnswer;
    /// <summary>Nach dem Anhalten kommt keine Antwort mehr an.</summary>
    [Test]
    procedure UninstallDropsAnswer;
    /// <summary>Verfeinert wird der Text des Commit-Dialogs; ersetzt erst nach der Bestätigung.</summary>
    [Test]
    procedure RefineReplacesFieldAfterConfirmation;
    /// <summary>Ohne eigenen Text ist der Vorschlag des Servers die Vorlage.</summary>
    [Test]
    procedure RefineStartsFromSuggestion;
    /// <summary>Eigener Text geht nur hinaus, wenn der Server die geänderten Dateien nennen konnte.</summary>
    [Test]
    procedure RefineOwnTextNeedsFiles;
    /// <summary>Bis zur Antwort des Servers Getipptes ist die Vorlage, nicht der Vorschlag.</summary>
    [Test]
    procedure RefineTakesTextTypedMeanwhile;
    /// <summary>Ohne KI-Anbieter gibt es den Befehl nicht.</summary>
    [Test]
    procedure RefineNeedsProvider;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.VersionControl.CommitMessage.Providers.Plan;

type
  /// <summary>Eingerichteter KI-Anbieter, den hier niemand fragt.</summary>
  TReadyAiText = class(TInterfacedObject, IAtlasAiText)
  private
    { IAtlasAiText }
    function Ready: Boolean;
    function ProviderName: string;
    function Ask(const ARequest: TAtlasAiTextRequest; const ADone: TAtlasAiTextDone): Integer;
    procedure Cancel(ATicket: Integer);
    function Shareable(const AFileName: string): Boolean;
  end;

{ TReadyAiText }

function TReadyAiText.Ready: Boolean;
begin
  Result := True;
end;

function TReadyAiText.ProviderName: string;
begin
  Result := 'Beispiel-API';
end;

function TReadyAiText.Ask(const ARequest: TAtlasAiTextRequest; const ADone: TAtlasAiTextDone): Integer;
begin
  Result := 1;
end;

procedure TReadyAiText.Cancel(ATicket: Integer);
begin
  // Es läuft nie eine Anfrage.
end;

function TReadyAiText.Shareable(const AFileName: string): Boolean;
begin
  Result := True;
end;

{ TAtlasIdeCommitMessageTests }

procedure TAtlasIdeCommitMessageTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FForm := nil;
  FMemo := nil;
  FFill := False;
  FProject := 'C:\Kasse\Kasse.dproj';
  FServer := True;
  FArguments := '';
  FDone := nil;
  FWanted := nil;
  FAi := TReadyAiText.Create;
  FRequest := Default(TAtlasAiTextRequest);
  FRefined := '';
  FClipboard := '';
  FReport := '';
end;

procedure TAtlasIdeCommitMessageTests.TearDown;
begin
  TAtlasIdeCommitMessage.Uninstall;
  FDone := nil;
  FWanted := nil;
  FAi := nil;
  FMemo := nil;
  FreeAndNil(FForm);
  FProject := '';
  FArguments := '';
  FRequest := Default(TAtlasAiTextRequest);
  FRefined := '';
  FClipboard := '';
  FReport := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIdeCommitMessageTests.Services: TAtlasCommitMessageServices;
begin
  Result := Default(TAtlasCommitMessageServices);
  Result.Plan := TAtlasCommitMessagePlan.Create;
  Result.FillDialog :=
    function: Boolean
    begin
      Result := FFill;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  Result.Issue :=
    function(AProject: string): TAtlasCommitIssue
    begin
      Result.Key := '#12';
      Result.Title := 'Belege';
      Result.Prefix := '#12: ';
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

procedure TAtlasIdeCommitMessageTests.AddOutside(var AServices: TAtlasCommitMessageServices);
begin
  AServices.Ask :=
    function(const AArguments: string; const AWanted: TFunc<Boolean>; const ADone: TProc<string>): Boolean
    begin
      Result := FServer;
      FArguments := AArguments;
      FWanted := AWanted;
      FDone := ADone;
    end;
  AServices.Ai :=
    function: IAtlasAiText
    begin
      Result := FAi;
    end;
  AServices.Refine :=
    function(const AAi: IAtlasAiText; const ARequest: TAtlasAiTextRequest; out AText: string): Boolean
    begin
      FRequest := ARequest;
      AText := FRefined;
      Result := FRefined <> '';
    end;
  AServices.Copy :=
    procedure(AText: string)
    begin
      FClipboard := AText;
    end;
  AServices.Report :=
    procedure(AText: string)
    begin
      FReport := AText;
    end;
end;

procedure TAtlasIdeCommitMessageTests.Answer(const AJson: string);
var
  mDone: TProc<string>;
begin
  mDone := FDone;
  FDone := nil;
  mDone(AJson);
end;

procedure TAtlasIdeCommitMessageTests.AnswerSuggestion;
begin
  Answer('{"vcs": true, "text": "#12: Belege\n\n- Kasse: neu TBeleg", "files": ["C:/Kasse/Kasse.pas"]}');
end;

procedure TAtlasIdeCommitMessageTests.OpenDialog(const AText: string);
begin
  FMemo := nil;
  FreeAndNil(FForm);
  FForm := TCommitMessageForm.CreateNew(nil);
  FMemo := TMemo.Create(FForm);
  FMemo.Parent := FForm;
  FMemo.HandleNeeded;
  FMemo.Text := AText;
end;

procedure TAtlasIdeCommitMessageTests.SuggestCopiesWithoutDialog;
begin
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Suggest;
  Assert.IsTrue(FArguments.Contains('"title":"#12: Belege"'), 'erste Zeile: ' + FArguments);
  AnswerSuggestion;
  Assert.AreEqual('#12: Belege'#13#10#13#10'- Kasse: neu TBeleg', FClipboard);
  Assert.AreEqual('Atlas: Commit-Nachricht in die Zwischenablage kopiert.', FReport);
end;

procedure TAtlasIdeCommitMessageTests.SuggestFillsPrefixedField;
begin
  OpenDialog('#12: ');
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Suggest;
  AnswerSuggestion;
  Assert.AreEqual('#12: Belege'#13#10#13#10'- Kasse: neu TBeleg', FMemo.Text);
  Assert.AreEqual(Integer(Length('#12: Belege')), Integer(FMemo.SelStart), 'Schreibmarke');
  Assert.AreEqual('', FClipboard, 'Zwischenablage');
end;

procedure TAtlasIdeCommitMessageTests.SuggestKeepsOwnText;
begin
  OpenDialog('Eigener Text');
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Suggest;
  AnswerSuggestion;
  Assert.AreEqual('Eigener Text', FMemo.Text);
  Assert.IsTrue(FClipboard.StartsWith('#12: Belege'), 'Zwischenablage');
  Assert.IsTrue(FReport.Contains('steht schon Text'), FReport);
end;

procedure TAtlasIdeCommitMessageTests.SuggestReportsProblems;
begin
  FClipboard := 'vorher';
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Suggest;
  Answer('{"vcs": false, "message": "git fehlt"}');
  Assert.AreEqual('Atlas: Kein Vorschlag für die Commit-Nachricht: git fehlt', FReport);
  TAtlasIdeCommitMessage.Suggest;
  Answer('{"vcs": true, "text": "", "empty": true}');
  Assert.IsTrue(FReport.Contains('keine Änderungen'), FReport);
  TAtlasIdeCommitMessage.Suggest;
  Answer('');
  Assert.IsTrue(FReport.Contains('keinen Vorschlag'), FReport);
  FServer := False;
  TAtlasIdeCommitMessage.Suggest;
  Assert.IsTrue(FReport.Contains('Server nicht läuft'), FReport);
  FProject := '';
  TAtlasIdeCommitMessage.Suggest;
  Assert.IsTrue(FReport.Contains('keiner Arbeitskopie'), FReport);
  Assert.AreEqual('vorher', FClipboard);
end;

procedure TAtlasIdeCommitMessageTests.TickFillsNewDialogOnce;
begin
  OpenDialog('');
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Tick;
  Assert.IsFalse(Assigned(FDone), 'Einstellung aus');
  FFill := True;
  TAtlasIdeCommitMessage.ApplySettings;
  TAtlasIdeCommitMessage.Tick;
  AnswerSuggestion;
  Assert.IsTrue(string(FMemo.Text).StartsWith('#12: Belege'), 'gefüllt');
  FMemo.Text := '';
  TAtlasIdeCommitMessage.Tick;
  Assert.IsFalse(Assigned(FDone), 'nur einmal je Dialog');
  OpenDialog('Eigener Text');
  TAtlasIdeCommitMessage.Tick;
  Assert.IsFalse(Assigned(FDone), 'eigener Text');
end;

procedure TAtlasIdeCommitMessageTests.TickRetriesWithoutServer;
begin
  FFill := True;
  FServer := False;
  OpenDialog('');
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Tick;
  FServer := True;
  TAtlasIdeCommitMessage.Tick;
  AnswerSuggestion;
  Assert.IsTrue(string(FMemo.Text).StartsWith('#12: Belege'), 'gefüllt, sobald der Server läuft');
  Assert.AreEqual('', FReport, 'der Takt meldet nichts');
end;

procedure TAtlasIdeCommitMessageTests.TickDropsLateAnswer;
begin
  FFill := True;
  TAtlasIdeCommitMessage.Install(Services);
  OpenDialog('');
  TAtlasIdeCommitMessage.Tick;
  FMemo.Text := 'schon getippt';
  AnswerSuggestion;
  Assert.AreEqual('schon getippt', FMemo.Text);
  OpenDialog('');
  TAtlasIdeCommitMessage.Tick;
  OpenDialog('');
  AnswerSuggestion;
  Assert.AreEqual('', FMemo.Text, 'anderer Dialog');
  TAtlasIdeCommitMessage.Tick;
  FMemo := nil;
  FreeAndNil(FForm);
  AnswerSuggestion;
  Assert.AreEqual('', FClipboard, 'Dialog zu: nichts kopieren');
  Assert.AreEqual('', FReport, 'und nichts melden');
end;

procedure TAtlasIdeCommitMessageTests.UninstallDropsAnswer;
begin
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Suggest;
  Assert.IsTrue(FWanted(), 'der Server soll weiterrechnen');
  TAtlasIdeCommitMessage.Uninstall;
  Assert.IsFalse(FWanted(), 'der Server kann aufhören');
  AnswerSuggestion;
  Assert.AreEqual('', FClipboard);
  Assert.IsFalse(TAtlasIdeCommitMessage.CanRefine, 'angehalten');
end;

procedure TAtlasIdeCommitMessageTests.RefineReplacesFieldAfterConfirmation;
begin
  OpenDialog('Eigener Text');
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Refine;
  Assert.AreEqual('', FRequest.Task, 'erst die Dateien erfragen');
  AnswerSuggestion;
  Assert.AreEqual('Eigener Text', FRequest.Task, 'Vorlage');
  Assert.AreEqual('C:\Kasse\Kasse.dproj', FRequest.FileName, 'Projekt');
  Assert.AreEqual('C:/Kasse/Kasse.pas', string.Join('|', FRequest.Files), 'geänderte Dateien');
  Assert.AreEqual('Eigener Text', FMemo.Text, 'abgebrochen');
  FRefined := 'Besserer Text';
  TAtlasIdeCommitMessage.Refine;
  AnswerSuggestion;
  Assert.AreEqual('Besserer Text', FMemo.Text, 'bestätigt');
  Assert.AreEqual('', FClipboard, 'Zwischenablage');
end;

procedure TAtlasIdeCommitMessageTests.RefineStartsFromSuggestion;
begin
  FRefined := 'Besserer Text';
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Refine;
  AnswerSuggestion;
  Assert.AreEqual('#12: Belege'#13#10#13#10'- Kasse: neu TBeleg', FRequest.Task);
  Assert.AreEqual('C:/Kasse/Kasse.pas', string.Join('|', FRequest.Files), 'geänderte Dateien');
  Assert.AreEqual('Besserer Text', FClipboard);
end;

procedure TAtlasIdeCommitMessageTests.RefineOwnTextNeedsFiles;
begin
  OpenDialog('Eigener Text');
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Refine;
  Answer('{"vcs": false, "message": "git fehlt"}');
  Assert.AreEqual('', FRequest.Task, 'geänderte Dateien unbekannt');
  Assert.IsTrue(FReport.Contains('git fehlt'), FReport);
  TAtlasIdeCommitMessage.Refine;
  Answer('{"vcs": true, "text": "", "empty": true}');
  Assert.AreEqual('Eigener Text', FRequest.Task, 'keine Änderungen an Symbolen');
  FServer := False;
  FReport := '';
  TAtlasIdeCommitMessage.Refine;
  Assert.IsTrue(FReport.Contains('Server nicht läuft'), FReport);
end;

procedure TAtlasIdeCommitMessageTests.RefineTakesTextTypedMeanwhile;
begin
  OpenDialog('');
  TAtlasIdeCommitMessage.Install(Services);
  TAtlasIdeCommitMessage.Refine;
  FMemo.Text := 'schon getippt';
  AnswerSuggestion;
  Assert.AreEqual('schon getippt', FRequest.Task);
end;

procedure TAtlasIdeCommitMessageTests.RefineNeedsProvider;
begin
  TAtlasIdeCommitMessage.Install(Services);
  Assert.IsTrue(TAtlasIdeCommitMessage.CanRefine, 'eingerichtet');
  FAi := nil;
  Assert.IsFalse(TAtlasIdeCommitMessage.CanRefine, 'ohne Anbieter');
  TAtlasIdeCommitMessage.Refine;
  Assert.AreEqual('', FRequest.Task);
  Assert.IsTrue(FReport.Contains('KI-Anbieter'), FReport);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeCommitMessageTests);

end.

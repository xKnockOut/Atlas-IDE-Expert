/// <summary>Dialog „Commit-Nachricht verfeinern“ (#2587): gesendet wird erst auf Klick, übernommen nur ein Text, eine
/// laufende Anfrage endet mit dem Dialog.</summary>
unit Atlas.IDE.VersionControl.CommitMessage.Hosting.RefineDialog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.RefineDialog;

type
  /// <summary>KI-Anbieter, der erst auf Answer antwortet.</summary>
  TFakeAiText = class(TInterfacedObject, IAtlasAiText)
  private
    FRequests: TArray<TAtlasAiTextRequest>;
    FDone: TAtlasAiTextDone;
    FCancelled: Integer;
    { IAtlasAiText }
    function Ready: Boolean;
    function ProviderName: string;
    function Ask(const ARequest: TAtlasAiTextRequest; const ADone: TAtlasAiTextDone): Integer;
    procedure Cancel(ATicket: Integer);
    function Shareable(const AFileName: string): Boolean;
  public
    /// <summary>Beantwortet die letzte Anfrage.</summary>
    procedure Answer(AStatus: TAtlasAiTextStatus; const AText, AError: string);
    /// <summary>Gestellte Anfragen in ihrer Reihenfolge.</summary>
    property Requests: TArray<TAtlasAiTextRequest> read FRequests;
    /// <summary>Zuletzt abgebrochenes Ticket; 0 ohne.</summary>
    property Cancelled: Integer read FCancelled;
  end;

  /// <summary>TAtlasCommitRefineDialog, ohne ihn zu zeigen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitRefineDialogTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Anbieter des Tests; FKeep hält ihn.</summary>
    FAi: TFakeAiText;
    FKeep: IAtlasAiText;
    /// <summary>Dialog zur Vorlage „Titel“.</summary>
    FDialog: TAtlasCommitRefineDialog;
    /// <summary>Neuer Dialog zur Vorlage „Titel“ des Projekts Kasse.dproj mit der geänderten Datei Kasse.pas.</summary>
    function OpenDialog: TAtlasCommitRefineDialog;
  public
    /// <summary>Deutsche Texte, Anbieter und Dialog.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Dialog und Anbieter frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Öffnen sendet nichts; „Übernehmen“ ist ohne Text gesperrt, die Vorlage nur lesbar.</summary>
    [Test]
    procedure OpeningSendsNothing;
    /// <summary>„Verfeinern“ schickt Vorlage, Projekt und Dateien; bis zur Antwort sind beide Knöpfe
    /// gesperrt.</summary>
    [Test]
    procedure RefineSendsDraftOnce;
    /// <summary>Die Antwort steht im zweiten Feld und lässt sich übernehmen; die Vorlage bleibt.</summary>
    [Test]
    procedure AnswerCanBeAccepted;
    /// <summary>Ein Fehler steht als Fehler da, der Text von vorher bleibt.</summary>
    [Test]
    procedure FailureKeepsText;
    /// <summary>Eine Antwort ohne Text gilt als Fehler.</summary>
    [Test]
    procedure EmptyAnswerIsReported;
    /// <summary>Ohne laufende Anfrage bricht das Schließen nichts ab, sonst genau diese.</summary>
    [Test]
    procedure ClosingCancelsRequest;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.VersionControl.CommitMessage.Contract,
  Atlas.IDE.VersionControl.CommitMessage.Providers.Plan;

{ TFakeAiText }

function TFakeAiText.Ready: Boolean;
begin
  Result := True;
end;

function TFakeAiText.ProviderName: string;
begin
  Result := 'Beispiel-API';
end;

function TFakeAiText.Ask(const ARequest: TAtlasAiTextRequest; const ADone: TAtlasAiTextDone): Integer;
begin
  FRequests := FRequests + [ARequest];
  FDone := ADone;
  Result := Length(FRequests);
end;

procedure TFakeAiText.Cancel(ATicket: Integer);
begin
  FCancelled := ATicket;
  FDone := nil;
end;

function TFakeAiText.Shareable(const AFileName: string): Boolean;
begin
  Result := True;
end;

procedure TFakeAiText.Answer(AStatus: TAtlasAiTextStatus; const AText, AError: string);
var
  mDone: TAtlasAiTextDone;
  mResult: TAtlasAiTextResult;
begin
  mResult.Status := AStatus;
  mResult.Text := AText;
  mResult.Error := AError;
  mDone := FDone;
  FDone := nil;
  mDone(mResult);
end;

{ TAtlasCommitRefineDialogTests }

function TAtlasCommitRefineDialogTests.OpenDialog: TAtlasCommitRefineDialog;
var
  mPlan: IAtlasCommitMessagePlan;
begin
  mPlan := TAtlasCommitMessagePlan.Create;
  Result := TAtlasCommitRefineDialog.CreateDialog(nil, mPlan, FKeep,
    mPlan.RefineRequest('Titel', 'Kasse.dproj', TArray<string>.Create('Kasse.pas')));
end;

procedure TAtlasCommitRefineDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FAi := TFakeAiText.Create;
  FKeep := FAi;
  FDialog := OpenDialog;
end;

procedure TAtlasCommitRefineDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  FAi := nil;
  FKeep := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasCommitRefineDialogTests.OpeningSendsNothing;
begin
  Assert.AreEqual(0, Integer(Length(FAi.Requests)), 'keine Anfrage');
  Assert.IsFalse(FDialog.AcceptButton.Enabled, 'Übernehmen gesperrt');
  Assert.IsTrue(FDialog.RunButton.Enabled, 'Verfeinern frei');
  Assert.IsTrue(FDialog.DraftMemo.ReadOnly, 'Vorlage nur lesbar');
  Assert.AreEqual('Titel', FDialog.DraftMemo.Text);
end;

procedure TAtlasCommitRefineDialogTests.RefineSendsDraftOnce;
begin
  FDialog.Refine;
  FDialog.Refine;
  Assert.AreEqual(1, Integer(Length(FAi.Requests)), 'eine Anfrage');
  Assert.AreEqual('Titel', FAi.Requests[0].Task);
  Assert.AreEqual('Kasse.dproj', FAi.Requests[0].FileName);
  Assert.AreEqual('Kasse.pas', string.Join('|', FAi.Requests[0].Files), 'geänderte Dateien');
  Assert.IsFalse(FDialog.RunButton.Enabled, 'Verfeinern gesperrt');
  Assert.IsFalse(FDialog.AcceptButton.Enabled, 'Übernehmen gesperrt');
  Assert.AreEqual('Wird verfeinert …', FDialog.StatusLabel.Caption);
end;

procedure TAtlasCommitRefineDialogTests.AnswerCanBeAccepted;
begin
  FDialog.Refine;
  FAi.Answer(TAtlasAiTextStatus.Ok, 'Titel'#10#10'- Belege', '');
  Assert.AreEqual('Titel'#13#10#13#10'- Belege', FDialog.RefinedMemo.Text);
  Assert.AreEqual('Titel', FDialog.DraftMemo.Text, 'Vorlage bleibt');
  Assert.IsTrue(FDialog.AcceptButton.Enabled, 'Übernehmen frei');
  Assert.IsTrue(FDialog.RunButton.Enabled, 'noch einmal möglich');
  Assert.AreEqual('', FDialog.StatusLabel.Caption);
end;

procedure TAtlasCommitRefineDialogTests.FailureKeepsText;
begin
  FDialog.Refine;
  FAi.Answer(TAtlasAiTextStatus.Ok, 'Erster Text', '');
  FDialog.Refine;
  FAi.Answer(TAtlasAiTextStatus.Failed, '', 'Zeitlimit');
  Assert.AreEqual('Erster Text', FDialog.RefinedMemo.Text);
  Assert.AreEqual('Der KI-Anbieter meldet: Zeitlimit', FDialog.StatusLabel.Caption);
  Assert.IsTrue(FDialog.StatusLabel.Kind = TAtlasSignalKind.Error, 'als Fehler');
  Assert.IsTrue(FDialog.AcceptButton.Enabled, 'der erste Text gilt weiter');
end;

procedure TAtlasCommitRefineDialogTests.EmptyAnswerIsReported;
begin
  FDialog.Refine;
  FAi.Answer(TAtlasAiTextStatus.Ok, ' '#10, '');
  Assert.AreEqual('Der Anbieter hat keinen Text geliefert.', FDialog.StatusLabel.Caption);
  Assert.IsFalse(FDialog.AcceptButton.Enabled, 'nichts zu übernehmen');
end;

procedure TAtlasCommitRefineDialogTests.ClosingCancelsRequest;
begin
  FDialog.Refine;
  FAi.Answer(TAtlasAiTextStatus.Ok, 'Text', '');
  FreeAndNil(FDialog);
  Assert.AreEqual(0, FAi.Cancelled, 'nichts läuft');
  FDialog := OpenDialog;
  FDialog.Refine;
  FreeAndNil(FDialog);
  Assert.AreEqual(2, FAi.Cancelled, 'zweite Anfrage abgebrochen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommitRefineDialogTests);

end.

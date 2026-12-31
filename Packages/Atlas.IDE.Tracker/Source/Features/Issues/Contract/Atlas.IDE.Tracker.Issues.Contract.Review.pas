/// <summary>Vertrag von „Prüfen“ ohne VCL: Schritte, Stand, Ereignisse und Regeln des Dialogs, Dialog und Ende der
/// Tests.</summary>
/// <remarks>
/// „Prüfen“ (#2126) zwischen Steuerung (Atlas.IDE.Tracker.Issues.Internals.IdeReview) und Dialog, ohne VCL: Schritte
/// und
/// Stand einer Prüfung, Ereignisse und Regeln des Dialogs, der Dialog selbst (in der IDE aus
/// Atlas.IDE.Tracker.Issues.Hosting.ReviewDialog, ohne Fenster still) und das Ende der Testläufe (Modul Tests über
/// Atlas.IDE.Tracker.Adapters.Review).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Review;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
{$SCOPEDENUMS ON}
  /// <summary>Schritte des Prüfens in ihrer Reihenfolge.</summary>
  TAtlasReviewStep = (Saved, Switched, Build, Tests);
  /// <summary>Stand eines Schritts.</summary>
  TAtlasReviewMark = (Waiting, Running, Done, Failed, Skipped);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis des Builds: Plattform, Konfiguration und Zahl der Meldungen.</summary>
  TAtlasReviewBuild = record
    Platform: string;
    Configuration: string;
    Succeeded: Boolean;
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
  end;

  /// <summary>Stand einer Prüfung: Schritte, Branches, Build und Tests.</summary>
  TAtlasReviewState = record
    Marks: array[TAtlasReviewStep] of TAtlasReviewMark;
    /// <summary>Kennung des geprüften Issues.</summary>
    Key: string;
    /// <summary>Branch des Issues; '' noch nicht gewählt.</summary>
    Branch: string;
    /// <summary>Eigener Branch vor dem Wechsel; '' unbekannt (dann gibt es keinen Rückweg).</summary>
    OwnBranch: string;
    /// <summary>Eigenes aktuelles Issue vor dem Wechsel; '' ohne.</summary>
    OwnKey: string;
    /// <summary>Fehler beim Wechsel; '' ohne.</summary>
    SwitchError: string;
    Build: TAtlasReviewBuild;
    TestsPassed: Integer;
    TestsFailed: Integer;
    /// <summary>Alle Schritte warten; ohne AWithBuild sind Build und Tests ausgelassen.</summary>
    class function Create(const AKey: string; AWithBuild: Boolean): TAtlasReviewState; static;
    /// <summary>Läuft noch ein Schritt oder wartet einer?</summary>
    function Busy: Boolean;
    /// <summary>Gibt es einen Weg zurück auf den eigenen Branch?</summary>
    function CanReturn: Boolean;
    /// <summary>Build fertig: Marke und Ergebnis; ein gescheiterter Build lässt die Tests aus.</summary>
    procedure Built(const ABuild: TAtlasReviewBuild);
    /// <summary>Tests fertig: Marke und Zahlen; fehlgeschlagene Tests markieren den Schritt als gescheitert.
    /// </summary>
    procedure Tested(APassed, AFailed: Integer);
  end;

  /// <summary>AChange im Hintergrund schreiben und ADone im Hauptthread aufrufen (genau einmal). Eigener Typ:
  /// TAtlasTrackerSendEvent gilt nur für den Plan des Beenden-Dialogs (#2123).</summary>
  TAtlasReviewSendEvent = reference to procedure(const AChange: TAtlasTrackerWrite;
    const ADone: TAtlasTrackerSendDone);

  /// <summary>Ereignisse des Dialogs; nil = nichts.</summary>
  TAtlasReviewDialogEvents = record
    /// <summary>„Wechseln“ auf den gewählten Branch.</summary>
    Switch: TProc<string>;
    /// <summary>„Senden“: Änderung im Hintergrund schreiben, Ergebnis über das übergebene ADone.</summary>
    Send: TAtlasReviewSendEvent;
    /// <summary>Der Dialog schließt (nach Senden, „Später entscheiden“ oder X), genau einmal; AReturn: zurück auf
    /// den eigenen Stand.</summary>
    Closed: TProc<Boolean>;
  end;

  /// <summary>Was der Dialog von der Logik braucht: Texte zu Build und Tests (auch für {build} und {tests}),
  /// Kommentar aus der Vorlage, Änderung aus der Auswahl und Grund eines Schreibfehlers.</summary>
  IAtlasReviewRules = interface
    ['{6A2E91C4-3F57-4B0D-9E18-C7D45A0B3F62}']
    /// <summary>{build}: „Build Win64 Debug 0/0/0“, „Build ausgelassen“ …</summary>
    function BuildText(const AState: TAtlasReviewState): string;
    /// <summary>{tests}: „14 Tests bestanden“, „2 von 14 Tests fehlgeschlagen“ …</summary>
    function TestsText(const AState: TAtlasReviewState): string;
    /// <summary>Vorlage ATemplate mit {build}, {tests}, {branch} und {kennung} aus AState gefüllt.</summary>
    function Comment(const ATemplate: string; const AState: TAtlasReviewState): string;
    /// <summary>Änderung nach der Auswahl „Ergebnis“: AIndex Eintrag ab 0 hinter „Zustand nicht ändern“ (-1 = der),
    /// AChoice sein Text, unter ARules als Übergang.</summary>
    function Change(const ARules: TAtlasTrackerStateRules; AIndex: Integer; const AChoice,
      AComment: string): TAtlasTrackerWrite;
    /// <summary>Grund eines Fehlers beim Schreiben von AKey.</summary>
    function WriteError(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
  end;

  /// <summary>Was die Steuerung beim Öffnen mitgibt.</summary>
  TAtlasReviewAsk = record
    State: TAtlasReviewState;
    /// <summary>issues.reviewComment in der Sprache der IDE.</summary>
    Template: string;
    /// <summary>Kommentar-Editor (#1278) mit eigenem Entwurfsfeld; nil = einfaches Feld.</summary>
    Assist: IAtlasCommentAssist;
    /// <summary>Auswahl, wer den Kommentar sieht (#2436); nil = keine.</summary>
    Audience: IAtlasAudienceChoice;
    Rules: IAtlasReviewRules;
    /// <summary>Beim Öffnen gesperrte Teile (#2437); Änderungen kommen über IAtlasReviewDialog.SetLocks.</summary>
    Locks: TAtlasTrackerWriteLocks;
  end;

  /// <summary>Der offene Dialog „ATL-2052 prüfen“ (nicht modal); nach dem Schließen wirkungslos.</summary>
  IAtlasReviewDialog = interface
    ['{0D7B35E8-91A2-4C6F-B4E3-58F2C9A71D04}']
    /// <summary>Dialog zeigen bzw. nach vorn holen.</summary>
    procedure Show;
    /// <summary>Ereignisse des Dialogs setzen.</summary>
    procedure SetEvents(const AEvents: TAtlasReviewDialogEvents);
    /// <summary>Neuer Stand der Schritte: Zeilen, Kommentarvorlage und Rückweg nachziehen.</summary>
    procedure ShowState(const AState: TAtlasReviewState);
    /// <summary>Branch wählen lassen: AChoices in der Klappliste, ANone = kein Branch trägt die Kennung.</summary>
    procedure AskBranch(const AChoices: TArray<string>; ANone: Boolean);
    /// <summary>Zustände und Regeln vom Tracker: Einträge der Klappliste „Ergebnis“.</summary>
    procedure SetStates(const AStates: TArray<string>; const ARules: TAtlasTrackerStateRules);
    /// <summary>Hinweis- oder Fehlerzeile.</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Teile nach geänderten Rechten sperren bzw. freigeben (#2437).</summary>
    procedure SetLocks(const ALocks: TAtlasTrackerWriteLocks);
    /// <summary>Ohne Ereignisse schließen und freigeben (Stop): Closed ruft nicht mehr zurück.</summary>
    procedure Discard;
  end;

  /// <summary>Dialog „Prüfen“; ohne Fenster die stille Fassung (Open liefert nil).</summary>
  IAtlasReviewDialogs = interface
    /// <summary>Dialog für AAsk öffnen; nil ohne Fenster.</summary>
    ['{B85C1F27-6D40-4A93-8E7B-2F1C6D0A9E35}']
    function Open(const AAsk: TAtlasReviewAsk): IAtlasReviewDialog;
  end;

  /// <summary>Ende der betroffenen Tests (Modul Tests) an die laufende Prüfung.</summary>
  IAtlasReviewTests = interface
    /// <summary>Die Tests sind gelaufen: APassed bestanden, AFailed fehlgeschlagen.</summary>
    ['{4C1A8E93-27F5-4D6B-A0C9-E3B71F5D2864}']
    procedure TestsFinished(APassed, AFailed: Integer);
  end;

implementation

{ TAtlasReviewState }

class function TAtlasReviewState.Create(const AKey: string; AWithBuild: Boolean): TAtlasReviewState;
var
  mStep: TAtlasReviewStep;
begin
  Result := Default(TAtlasReviewState);
  Result.Key := AKey;
  for mStep := Low(TAtlasReviewStep) to High(TAtlasReviewStep) do
  begin
    Result.Marks[mStep] := TAtlasReviewMark.Waiting;
  end;
  if not AWithBuild then
  begin
    Result.Marks[TAtlasReviewStep.Build] := TAtlasReviewMark.Skipped;
    Result.Marks[TAtlasReviewStep.Tests] := TAtlasReviewMark.Skipped;
  end;
end;

function TAtlasReviewState.Busy: Boolean;
var
  mMark: TAtlasReviewMark;
begin
  Result := False;
  for mMark in Marks do
  begin
    if (mMark = TAtlasReviewMark.Waiting) or (mMark = TAtlasReviewMark.Running) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasReviewState.CanReturn: Boolean;
begin
  Result := (OwnBranch <> '') and (Marks[TAtlasReviewStep.Switched] = TAtlasReviewMark.Done) and
    not SameText(OwnBranch, Branch);
end;

procedure TAtlasReviewState.Built(const ABuild: TAtlasReviewBuild);
begin
  Build := ABuild;
  if ABuild.Succeeded then
  begin
    Marks[TAtlasReviewStep.Build] := TAtlasReviewMark.Done;
  end
  else
  begin
    Marks[TAtlasReviewStep.Build] := TAtlasReviewMark.Failed;
    Marks[TAtlasReviewStep.Tests] := TAtlasReviewMark.Skipped;
  end;
end;

procedure TAtlasReviewState.Tested(APassed, AFailed: Integer);
begin
  TestsPassed := APassed;
  TestsFailed := AFailed;
  if AFailed > 0 then
  begin
    Marks[TAtlasReviewStep.Tests] := TAtlasReviewMark.Failed;
  end
  else
  begin
    Marks[TAtlasReviewStep.Tests] := TAtlasReviewMark.Done;
  end;
end;

end.

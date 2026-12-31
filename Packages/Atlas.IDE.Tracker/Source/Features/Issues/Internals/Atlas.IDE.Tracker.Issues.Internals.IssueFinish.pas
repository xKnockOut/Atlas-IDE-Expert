/// <summary>Ablauf der Prüfung beim Beenden eines Issues: Dialog öffnen, Stand zeigen, nach der Entscheidung
/// beenden.</summary>
/// <remarks>
/// Prüfung beim Beenden eines Issues (#2053), ohne VCL und Open Tools API: Check öffnet den nicht modalen Dialog und
/// startet die Prüfung (Atlas.IDE.Tracker.Issues.Internals.FinishRun); jede Antwort steht gleich im Dialog. „Beenden“,
/// „Trotzdem beenden“ und „Ohne Prüfung beenden“ rufen das eigentliche Beenden, Abbrechen lässt alles, wie es ist.
/// Offen ist höchstens ein Dialog: Ein neues „Beenden“ ersetzt ihn, auch beim selben Issue, damit er den Stand von
/// jetzt zeigt. Nach Stop erreicht kein Rückruf mehr den Ablauf (Regel 3). Fenster und Befehle reicht
/// TAtlasIdeIssueFinish herein (Atlas.IDE.Tracker.Issues.Internals.IdeFinish). TAtlasIssueEndFlow entscheidet zwischen
/// Prüfung und Beenden: ob noch gefragt wird und ob das geprüfte Issue noch das begonnene ist; das Beenden selbst liegt
/// bei TAtlasIdeIssueStart (Atlas.IDE.Tracker.Issues.Internals.IssueStart). Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueFinish;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.FinishRun,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

type
  /// <summary>Umgebung einer Prüfung.</summary>
  TAtlasIssueFinishHooks = record
    /// <summary>Quellen der Prüfung; Changed setzt der Ablauf selbst.</summary>
    Sources: TAtlasFinishRunHooks;
    /// <summary>Dialoge der Prüfung.</summary>
    Dialogs: IAtlasFinishDialogs;
    /// <summary>Dem Benutzer sagen, warum die Tests nicht laufen.</summary>
    Notice: TProc<string>;
    /// <summary>Zu einer Stelle springen: voller Pfad und Zeile ab 1.</summary>
    OpenPlace: TProc<string, Integer>;
  end;

  /// <summary>Beenden nach der Entscheidung. Der Dialog ist nicht modal: Inzwischen kann ein anderes Issue begonnen
  /// sein.</summary>
  TAtlasFinishEnding = record
    /// <summary>Ist das geprüfte Issue noch das begonnene?</summary>
    Still: TFunc<Boolean>;
    /// <summary>Beendet das Issue.</summary>
    Finish: TProc;
    /// <summary>Sagt, dass es nichts mehr zu beenden gibt.</summary>
    Gone: TProc;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Wie das Beenden weitergeht: Dialog „… beenden“ des Trackers, Rückfrage oder ohne weitere Frage.</summary>
  TAtlasIssueEndStep = (Tracker, Confirm, Direct);
{$SCOPEDENUMS OFF}

  /// <summary>Umgebung von TAtlasIssueEndFlow, für ein Projekt.</summary>
  TAtlasIssueEndHooks = record
    /// <summary>Kennung des begonnenen Issues; '' ohne.</summary>
    Current: TFunc<string>;
    /// <summary>Prüfung des Issues mit Dialog beginnen, der danach beendet; False = keine Prüfung.</summary>
    Check: TFunc<string, TAtlasFinishEnding, Boolean>;
    /// <summary>Beendet das begonnene Issue; True = der Dialog der Prüfung hat schon gefragt.</summary>
    Finish: TProc<Boolean>;
    /// <summary>Sagt, dass das geprüfte Issue nicht mehr das begonnene ist.</summary>
    Gone: TProc<string>;
  end;

  /// <summary>Entscheidungen zwischen Prüfung und Beenden.</summary>
  TAtlasIssueEndFlow = class
  public
    /// <summary>„Beenden“: prüfen, ohne Prüfung gleich beenden; ohne begonnenes Issue nichts.</summary>
    class procedure Run(const AHooks: TAtlasIssueEndHooks); static;
    /// <summary>Beenden nach der Prüfung des Issues AKey, nur solange es das begonnene ist.</summary>
    class function AfterCheck(const AKey: string; const AHooks: TAtlasIssueEndHooks): TAtlasFinishEnding; static;
    /// <summary>Nächster Schritt; AChecked: Der Dialog der Prüfung hat schon gefragt, ASync: Der Tracker wird
    /// nachgeführt.</summary>
    class function StepOf(AChecked, ASync: Boolean): TAtlasIssueEndStep; static;
  end;

  /// <summary>Ablauf beim Beenden.</summary>
  IAtlasIssueFinish = interface
    ['{5C0E6E0B-6D6B-4C55-9D0F-0B6B7B1E2A53}']
    /// <summary>Prüfung von ASubject mit Dialog beginnen; ein noch offener schließt ohne Entscheidung. AEnding beendet
    /// das Issue, wenn der Benutzer es will. False = keine Prüfung (abgeschaltet, kein Fenster, angehalten): Der
    /// Aufrufer beendet wie bisher.</summary>
    function Check(const ASubject: TAtlasFinishSubject; const AOptions: TAtlasFinishOptions;
      const AHooks: TAtlasIssueFinishHooks; const AEnding: TAtlasFinishEnding): Boolean;
    /// <summary>Ein Testlauf ist zu Ende: Stand der betroffenen Tests neu zeigen.</summary>
    procedure TestsFinished;
    /// <summary>Dialog verwerfen und anhalten; danach wirkungslos.</summary>
    procedure Stop;
  end;

  /// <summary>Ablauf beim Beenden mit höchstens einem offenen Dialog.</summary>
  TAtlasIssueFinish = class(TInterfacedObject, IAtlasIssueFinish)
  private
    FHooks: TAtlasIssueFinishHooks;
    /// <summary>Offener Dialog; nil ohne.</summary>
    FDialog: IAtlasFinishDialog;
    /// <summary>Laufende Prüfung zu FDialog.</summary>
    FRun: IAtlasFinishRun;
    /// <summary>Beendet das Issue nach der Entscheidung.</summary>
    FEnding: TAtlasFinishEnding;
    /// <summary>Nummer der Prüfung; Rückrufe einer früheren zählen nicht.</summary>
    FSerial: Integer;
    FStopped: Boolean;
    /// <summary>Gehört ASerial zur Prüfung mit dem offenen Dialog?</summary>
    function Current(ASerial: Integer): Boolean;
    /// <summary>Quellen von FHooks; jede Antwort zeigt den neuen Stand.</summary>
    function Sources: TAtlasFinishRunHooks;
    /// <summary>Ereignisse des Dialogs; sie halten das Objekt, bis der Dialog sie löst.</summary>
    function DialogEvents: TAtlasFinishDialogEvents;
    /// <summary>„Jetzt laufen lassen“: die gezählten Tests ausführen; geht es nicht, den Grund nennen.</summary>
    procedure RunTests;
    /// <summary>Entscheidung ADecision: Prüfung vergessen, außer bei Abbrechen das Issue beenden.</summary>
    procedure Closed(ADecision: TAtlasFinishDecision);
    /// <summary>Prüfung anhalten und mit dem Dialog vergessen.</summary>
    procedure Forget;
    /// <summary>Offenen Dialog ohne Entscheidung schließen.</summary>
    procedure CloseDialog;
  public
    /// <inheritdoc/>
    function Check(const ASubject: TAtlasFinishSubject; const AOptions: TAtlasFinishOptions;
      const AHooks: TAtlasIssueFinishHooks; const AEnding: TAtlasFinishEnding): Boolean;
    /// <inheritdoc/>
    procedure TestsFinished;
    /// <inheritdoc/>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIssueEndFlow }

class procedure TAtlasIssueEndFlow.Run(const AHooks: TAtlasIssueEndHooks);
var
  mKey: string;
begin
  mKey := AHooks.Current();
  if (mKey <> '') and not AHooks.Check(mKey, AfterCheck(mKey, AHooks)) then
  begin
    AHooks.Finish(False);
  end;
end;

class function TAtlasIssueEndFlow.AfterCheck(const AKey: string; const AHooks: TAtlasIssueEndHooks):
  TAtlasFinishEnding;
var
  mKey: string;
  mHooks: TAtlasIssueEndHooks;
begin
  mKey := AKey;
  mHooks := AHooks;
  Result.Still :=
    function: Boolean
    begin
      Result := SameText(mHooks.Current(), mKey);
    end;
  Result.Finish :=
    procedure
    begin
      mHooks.Finish(True);
    end;
  Result.Gone :=
    procedure
    begin
      mHooks.Gone(mKey);
    end;
end;

class function TAtlasIssueEndFlow.StepOf(AChecked, ASync: Boolean): TAtlasIssueEndStep;
begin
  Result := TAtlasIssueEndStep.Confirm;
  if ASync then
  begin
    Result := TAtlasIssueEndStep.Tracker;
  end
  else if AChecked then
  begin
    Result := TAtlasIssueEndStep.Direct;
  end;
end;

{ TAtlasIssueFinish }

function TAtlasIssueFinish.Current(ASerial: Integer): Boolean;
begin
  Result := (FDialog <> nil) and (FSerial = ASerial);
end;

function TAtlasIssueFinish.Sources: TAtlasFinishRunHooks;
var
  mKeep: IAtlasIssueFinish;
  mOwner: TAtlasIssueFinish;
  mSerial: Integer;
begin
  mKeep := Self;
  mOwner := Self;
  mSerial := FSerial;
  Result := FHooks.Sources;
  Result.Changed :=
    procedure
    begin
      if (mKeep <> nil) and mOwner.Current(mSerial) then
      begin
        mOwner.FDialog.ShowResult(mOwner.FRun.Outcome);
      end;
    end;
end;

function TAtlasIssueFinish.DialogEvents: TAtlasFinishDialogEvents;
var
  mKeep: IAtlasIssueFinish;
  mOwner: TAtlasIssueFinish;
  mSerial: Integer;
begin
  mKeep := Self;
  mOwner := Self;
  mSerial := FSerial;
  Result.RunTests := nil;
  if FHooks.Sources.Tests.Tests <> nil then
  begin
    Result.RunTests :=
      procedure
      begin
        if (mKeep <> nil) and mOwner.Current(mSerial) then
        begin
          mOwner.RunTests;
        end;
      end;
  end;
  Result.OpenPlace :=
    procedure(AFileName: string; ALine: Integer)
    begin
      if (mKeep <> nil) and mOwner.Current(mSerial) and Assigned(mOwner.FHooks.OpenPlace) then
      begin
        mOwner.FHooks.OpenPlace(AFileName, ALine);
      end;
    end;
  Result.Closed :=
    procedure(ADecision: TAtlasFinishDecision)
    begin
      if (mKeep <> nil) and mOwner.Current(mSerial) then
      begin
        mOwner.Closed(ADecision);
      end;
    end;
end;

procedure TAtlasIssueFinish.RunTests;
var
  mReason: string;
begin
  if not FRun.RunTests(mReason) and (mReason <> '') and Assigned(FHooks.Notice) then
  begin
    FHooks.Notice(mReason);
  end;
end;

procedure TAtlasIssueFinish.Closed(ADecision: TAtlasFinishDecision);
var
  mEnding: TAtlasFinishEnding;
begin
  mEnding := FEnding;
  // Der Dialog gibt sich selbst frei.
  Forget;
  if ADecision = TAtlasFinishDecision.Cancel then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      if mEnding.Still() then
      begin
        mEnding.Finish();
      end
      else
      begin
        mEnding.Gone();
      end;
    end);
end;

procedure TAtlasIssueFinish.Forget;
begin
  if FRun <> nil then
  begin
    FRun.Stop;
  end;
  FRun := nil;
  FDialog := nil;
  FEnding := Default(TAtlasFinishEnding);
  FHooks := Default(TAtlasIssueFinishHooks);
end;

procedure TAtlasIssueFinish.CloseDialog;
var
  mDialog: IAtlasFinishDialog;
begin
  mDialog := FDialog;
  Forget;
  if mDialog <> nil then
  begin
    mDialog.Discard;
  end;
end;

function TAtlasIssueFinish.Check(const ASubject: TAtlasFinishSubject; const AOptions: TAtlasFinishOptions;
  const AHooks: TAtlasIssueFinishHooks; const AEnding: TAtlasFinishEnding): Boolean;
var
  mRun: IAtlasFinishRun;
begin
  Result := False;
  if FStopped or not AOptions.Enabled then
  begin
    Exit;
  end;
  // Wer noch einmal beendet, will den Stand von jetzt sehen, nicht den des alten Dialogs.
  CloseDialog;
  FHooks := AHooks;
  FEnding := AEnding;
  Inc(FSerial);
  mRun := TAtlasFinishRun.Create(ASubject, AOptions, Sources);
  FRun := mRun;
  FDialog := AHooks.Dialogs.Open(mRun.Outcome, DialogEvents);
  if FDialog = nil then
  begin
    Forget;
    Exit;
  end;
  mRun.Start;
  Result := True;
end;

procedure TAtlasIssueFinish.TestsFinished;
begin
  if FRun <> nil then
  begin
    FRun.TestsFinished;
  end;
end;

procedure TAtlasIssueFinish.Stop;
begin
  FStopped := True;
  CloseDialog;
end;

end.

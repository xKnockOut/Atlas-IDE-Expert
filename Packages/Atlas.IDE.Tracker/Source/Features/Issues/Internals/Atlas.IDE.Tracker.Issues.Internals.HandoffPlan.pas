/// <summary>Notiz an ein Issue weitergeben: Entwurf, Ort und Auswahl aus der Notiz, offene Weitergaben.</summary>
/// <remarks>
/// Notiz an ein Issue weitergeben (#3336), ohne IDE und VCL:
/// - TAtlasHandoffPlan: Eingabe für die Texte (Atlas.Text.Notes.Handoff), Ort der Notiz für „Kennung eintragen“,
///   bekannte Issues zur Auswahl, Text im Kommentarfeld mit dem Entwurf dahinter.
/// - TAtlasHandoffJobs: offene Weitergaben. Ein neues Issue meldet Finish. Ein Kommentar wartet mit seinem Entwurf,
///   bis das Kommentarfeld sein Issue zeigt (TakeDraft), und gilt als weitergegeben, wenn ein danach gesendeter
///   Kommentar mindestens eine Zeile des Entwurfs enthält (Sent): Wer den Entwurf verwirft und etwas anderes schreibt,
///   behält seine Notiz. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.HandoffPlan;

interface

uses
  System.SysUtils,
  Atlas.Text.Notes.Handoff,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>Reine Teile der Übergabe: Texte, Ort und Auswahl.</summary>
  TAtlasHandoffPlan = class
  public
    /// <summary>Eingabe für die Texte aus ANote, den Arbeitsbereichen ARoots, Branch und Commit, in der Sprache der
    /// Oberfläche.</summary>
    class function InputOf(const ANote: TAtlasIssueHandoffNote; const ARoots: TArray<string>;
      const ABranch, ACommit: string): TNoteHandoffInput; static;
    /// <summary>Codezeile der Notiz für „Kennung eintragen“ nach dem Anlegen; ungültig ohne bekannte Zeile.
    /// </summary>
    class function PlaceOf(const ANote: TAtlasIssueHandoffNote): TAtlasNewIssuePlace; static;
    /// <summary>Issues aus ALists nacheinander, jedes einmal, ohne die ohne Kennung.</summary>
    class function KnownIssues(const ALists: TArray<TArray<TAtlasTrackerIssue>>): TArray<TAtlasIssueHandoffIssue>;
      static;
    /// <summary>Text des Kommentarfelds AText mit ADraft als eigenem Absatz dahinter; bei leerem Feld nur ADraft,
    /// unverändert, wenn ADraft schon darin steht.</summary>
    class function WithDraft(const AText, ADraft: string): string; static;
  end;

  /// <summary>Weitergegebene Notizen, deren Rückmeldung noch aussteht.</summary>
  TAtlasHandoffJobs = class
  private type
    /// <summary>Eine weitergegebene Notiz.</summary>
    TJob = record
      /// <summary>Laufende Nummer der Weitergabe.</summary>
      Id: Integer;
      /// <summary>Schlüssel des Trackers; leer bei einem neuen Issue.</summary>
      Tracker: string;
      /// <summary>Kennung des Issues; leer bei einem neuen Issue.</summary>
      Key: string;
      /// <summary>Entwurf aus der Notiz.</summary>
      Draft: string;
      /// <summary>Der Entwurf steht im Kommentarfeld bzw. stand dort.</summary>
      Taken: Boolean;
      /// <summary>Rückmeldung an den Absender nach dem Senden.</summary>
      Done: TProc;
      /// <summary>Weitergabe an Issue AKey im Tracker ATracker?</summary>
      function IsFor(const ATracker, AKey: string): Boolean;
    end;
  private
    /// <summary>Offene Weitergaben in der Reihenfolge ihres Eingangs.</summary>
    FJobs: TArray<TJob>;
    /// <summary>Zuletzt vergebene Nummer.</summary>
    FLastId: Integer;
  public
    /// <summary>Neue Weitergabe mit Rückmeldung ADone; liefert ihre Nummer. Kommentar: ATracker (Schlüssel des
    /// Trackers), AKey und ADraft; neues Issue: alle leer.</summary>
    function Add(const ATracker, AKey, ADraft: string; const ADone: TProc): Integer;
    /// <summary>Weitergabe AId ist zu Ende: vergessen und bei ASucceeded melden; ohne sie nichts.</summary>
    procedure Finish(AId: Integer; ASucceeded: Boolean);
    /// <summary>Wartende Entwürfe zu AKey, jeder nur einmal; '' ohne.</summary>
    function TakeDraft(const ATracker, AKey: string): string;
    /// <summary>Kommentar AText an AKey ist gesendet: enthaltene Entwürfe melden und vergessen.</summary>
    procedure Sent(const ATracker, AKey, AText: string);
    /// <summary>Issue AKey heißt jetzt ANewKey (Projektwechsel): Weitergaben daran gelten dort weiter.</summary>
    procedure Move(const ATracker, AKey, ANewTracker, ANewKey: string);
    /// <summary>Rückmeldungen vergessen (Modulregel 3); wartende Entwürfe bleiben.</summary>
    procedure Forget;
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Localization.Strings;

/// <summary>Zeilen von AText ohne Leerraum außen, ohne leere.</summary>
function FilledLines(const AText: string): TArray<string>;
var
  mLine: string;
begin
  Result := nil;
  for mLine in AText.Replace(#13, #10).Split([#10]) do
  begin
    if mLine.Trim <> '' then
    begin
      Result := Result + [mLine.Trim];
    end;
  end;
end;

/// <summary>Enthält AText mindestens eine Zeile von ADraft?</summary>
function ContainsLineOf(const AText, ADraft: string): Boolean;
var
  mSent, mWanted: string;
  mDraft: TArray<string>;
begin
  Result := False;
  mDraft := FilledLines(ADraft);
  for mSent in FilledLines(AText) do
  begin
    for mWanted in mDraft do
    begin
      if mSent = mWanted then
      begin
        Exit(True);
      end;
    end;
  end;
end;

{ TAtlasHandoffPlan }

class function TAtlasHandoffPlan.InputOf(const ANote: TAtlasIssueHandoffNote; const ARoots: TArray<string>;
  const ABranch, ACommit: string): TNoteHandoffInput;
begin
  Result := Default(TNoteHandoffInput);
  Result.Text := ANote.Text;
  Result.FileName := ANote.FileName;
  Result.Line := ANote.Line;
  Result.Method := ANote.Method;
  Result.Roots := ARoots;
  Result.Branch := ABranch;
  Result.Commit := ACommit;
  Result.English := TAtlasStrings.Language = TAtlasLanguage.English;
end;

class function TAtlasHandoffPlan.PlaceOf(const ANote: TAtlasIssueHandoffNote): TAtlasNewIssuePlace;
begin
  Result := TAtlasNewIssuePlace.None;
  if ANote.Line >= 0 then
  begin
    Result.Valid := True;
    Result.FileName := ANote.FileName;
    Result.Line := ANote.Line + 1;
    Result.LineText := ANote.LineText;
  end;
end;

class function TAtlasHandoffPlan.KnownIssues(
  const ALists: TArray<TArray<TAtlasTrackerIssue>>): TArray<TAtlasIssueHandoffIssue>;
var
  mList: TArray<TAtlasTrackerIssue>;
  mIssue: TAtlasTrackerIssue;
  mKnown, mNew: TAtlasIssueHandoffIssue;
  mListed: Boolean;
begin
  Result := nil;
  for mList in ALists do
  begin
    for mIssue in mList do
    begin
      mListed := mIssue.Key = '';
      for mKnown in Result do
      begin
        mListed := mListed or SameText(mKnown.Key, mIssue.Key);
      end;
      if not mListed then
      begin
        mNew.Key := mIssue.Key;
        mNew.Title := mIssue.Title;
        Result := Result + [mNew];
      end;
    end;
  end;
end;

class function TAtlasHandoffPlan.WithDraft(const AText, ADraft: string): string;
begin
  if AText.Replace(#13#10, #10).Contains(ADraft.Replace(#13#10, #10).Trim) then
  begin
    Exit(AText);
  end;
  Result := ADraft;
  if AText.Trim <> '' then
  begin
    Result := AText.TrimRight + #13#10#13#10 + ADraft;
  end;
end;

{ TAtlasHandoffJobs.TJob }

function TAtlasHandoffJobs.TJob.IsFor(const ATracker, AKey: string): Boolean;
begin
  Result := (Key <> '') and SameText(Key, AKey) and SameText(Tracker, ATracker);
end;

{ TAtlasHandoffJobs }

function TAtlasHandoffJobs.Add(const ATracker, AKey, ADraft: string; const ADone: TProc): Integer;
var
  mJob: TJob;
begin
  Inc(FLastId);
  mJob := Default(TJob);
  mJob.Id := FLastId;
  mJob.Tracker := ATracker;
  mJob.Key := AKey;
  mJob.Draft := ADraft;
  mJob.Done := ADone;
  FJobs := FJobs + [mJob];
  Result := FLastId;
end;

procedure TAtlasHandoffJobs.Move(const ATracker, AKey, ANewTracker, ANewKey: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FJobs) do
  begin
    if FJobs[mIndex].IsFor(ATracker, AKey) then
    begin
      FJobs[mIndex].Tracker := ANewTracker;
      FJobs[mIndex].Key := ANewKey;
    end;
  end;
end;

procedure TAtlasHandoffJobs.Finish(AId: Integer; ASucceeded: Boolean);
var
  mIndex: Integer;
  mDone: TProc;
begin
  for mIndex := High(FJobs) downto 0 do
  begin
    if FJobs[mIndex].Id = AId then
    begin
      // Erst vergessen, dann melden: Die Rückmeldung darf eine neue Weitergabe beginnen.
      mDone := FJobs[mIndex].Done;
      Delete(FJobs, mIndex, 1);
      if ASucceeded then
      begin
        TAtlasCalls.Call(mDone);
      end;
      Exit;
    end;
  end;
end;

function TAtlasHandoffJobs.TakeDraft(const ATracker, AKey: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(FJobs) do
  begin
    if FJobs[mIndex].IsFor(ATracker, AKey) and not FJobs[mIndex].Taken then
    begin
      FJobs[mIndex].Taken := True;
      Result := TAtlasHandoffPlan.WithDraft(Result, FJobs[mIndex].Draft);
    end;
  end;
end;

procedure TAtlasHandoffJobs.Sent(const ATracker, AKey, AText: string);
var
  mJob: TJob;
  mJobs: TArray<TJob>;
begin
  // Kopie: Finish ändert die Liste.
  mJobs := Copy(FJobs);
  for mJob in mJobs do
  begin
    if mJob.Taken and mJob.IsFor(ATracker, AKey) then
    begin
      Finish(mJob.Id, ContainsLineOf(AText, mJob.Draft));
    end;
  end;
end;

procedure TAtlasHandoffJobs.Forget;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FJobs) do
  begin
    FJobs[mIndex].Done := nil;
  end;
end;

end.

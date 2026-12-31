/// <summary>Übergänge einer Zustandsmaschine und ihre Zuordnung zu Zuständen (Board, Beginnen, Beenden,
/// Statusfeld).</summary>
/// <remarks>
/// Übergänge einer Zustandsmaschine (#1569, #2122), gemeinsam für Board,
/// Beginnen, Beenden und Statusfeld.
/// - Ein Übergang führt in einen Zustand, wenn seine Kennung oder sein Name
///   dem Zustand gleicht (ohne Groß- und Kleinschreibung, '-' und '_' wie
///   Leerzeichen). Benannte Ereignisse ("Beginnen") verraten ihr Ziel nicht.
/// - Into: erster Übergang in einen von mehreren Werten (Spalte des Boards).
/// - Preferred: Übergang in den ersten erreichbaren Wunschzustand
///   (issues.startState, issues.endStates; Reihenfolge = Vorliebe).
/// - TargetOf: bekanntes Ziel eines Übergangs unter bekannten Zuständen
///   („Zur Prüfung geben → Zur Prüfung“).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Transitions;

interface

type
  /// <summary>Übergang einer Zustandsmaschine (Workflow von YouTrack, #1569, #2122): Ereignis mit Kennung und
  /// Anzeigename.</summary>
  TAtlasTrackerTransition = record
  private
    /// <summary>Vergleichsform: klein, ohne Rand, '-' und '_' als Leerzeichen.</summary>
    class function Plain(const AText: string): string; static;
  public
    /// <summary>Kennung des Ereignisses ("in-progress"); '' = kein Übergang.</summary>
    Id: string;
    /// <summary>Anzeigename ("In Progress", "Beginnen").</summary>
    Name: string;
    /// <summary>Übergang mit Kennung AId und Namen AName.</summary>
    class function Create(const AId, AName: string): TAtlasTrackerTransition; static;
    /// <summary>Anzeigename, ohne Namen die Kennung.</summary>
    function Caption: string;
    /// <summary>Der Übergang führt nach Kennung oder Name in einen der Werte AValues.</summary>
    function LeadsTo(const AValues: TArray<string>): Boolean;
    /// <summary>Zustand aus AStates, in den der Übergang nach Kennung oder Name führt; '' unbekannt.</summary>
    function TargetOf(const AStates: TArray<string>): string;
    /// <summary>Eintrag einer Klappliste: Anzeigename, mit bekanntem Ziel aus AStates „Name → Ziel“ (das Ziel
    /// entfällt, wenn es dem Namen gleicht).</summary>
    function ChoiceText(const AStates: TArray<string>): string;
  end;

  /// <summary>Regeln des Zustandsfeldes eines Issues (#1569, #2122). Steuert eine Zustandsmaschine das Feld
  /// (YouTrack „StateMachineIssueCustomField“), sind ab dem aktuellen Wert nur die Übergänge in Transitions
  /// erlaubt.</summary>
  TAtlasTrackerStateRules = record
    /// <summary>Das Feld steht unter einer Zustandsmaschine.</summary>
    StateMachine: Boolean;
    /// <summary>ID des Feldes am Issue ("82-11"), um einen Übergang auszulösen; '' unbekannt.</summary>
    FieldId: string;
    /// <summary>Aktueller Wert des Feldes; '' unbekannt.</summary>
    Current: string;
    /// <summary>Übergänge ab dem aktuellen Wert.</summary>
    Transitions: TArray<TAtlasTrackerTransition>;
    /// <summary>Erster Übergang, der in einen der Werte AValues führt; -1 ohne.</summary>
    function Into(const AValues: TArray<string>): Integer;
    /// <summary>Übergang in den ersten Wunschzustand von AWanted, der erreichbar ist; -1 ohne.</summary>
    function Preferred(const AWanted: TArray<string>): Integer;
    /// <summary>Der aktuelle Wert ist AState (ohne Groß- und Kleinschreibung).</summary>
    function IsAt(const AState: string): Boolean;
    /// <summary>Anzeigenamen der Übergänge.</summary>
    function Captions: TArray<string>;
    /// <summary>Anzeigenamen der Übergänge mit ", " verbunden; '' ohne.</summary>
    function Names: string;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTrackerTransition }

class function TAtlasTrackerTransition.Create(const AId, AName: string): TAtlasTrackerTransition;
begin
  Result.Id := AId;
  Result.Name := AName;
end;

function TAtlasTrackerTransition.Caption: string;
begin
  Result := Name;
  if Result = '' then
  begin
    Result := Id;
  end;
end;

class function TAtlasTrackerTransition.Plain(const AText: string): string;
begin
  Result := LowerCase(Trim(StringReplace(StringReplace(AText, '-', ' ', [rfReplaceAll]), '_', ' ',
    [rfReplaceAll])));
end;

function TAtlasTrackerTransition.LeadsTo(const AValues: TArray<string>): Boolean;
var
  mValue, mPlain: string;
begin
  Result := False;
  for mValue in AValues do
  begin
    mPlain := Plain(mValue);
    if (mPlain <> '') and ((mPlain = Plain(Name)) or (mPlain = Plain(Id))) then
    begin
      Result := True;
    end;
  end;
end;

function TAtlasTrackerTransition.TargetOf(const AStates: TArray<string>): string;
var
  mState: string;
begin
  Result := '';
  for mState in AStates do
  begin
    if LeadsTo(TArray<string>.Create(mState)) then
    begin
      Exit(Trim(mState));
    end;
  end;
end;

function TAtlasTrackerTransition.ChoiceText(const AStates: TArray<string>): string;
var
  mTarget: string;
begin
  Result := Caption;
  mTarget := TargetOf(AStates);
  if (mTarget <> '') and (Plain(mTarget) <> Plain(Result)) then
  begin
    Result := Result + ' → ' + mTarget;
  end;
end;

{ TAtlasTrackerStateRules }

function TAtlasTrackerStateRules.Into(const AValues: TArray<string>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := High(Transitions) downto 0 do
  begin
    if Transitions[mIndex].LeadsTo(AValues) then
    begin
      Result := mIndex;
    end;
  end;
end;

function TAtlasTrackerStateRules.Preferred(const AWanted: TArray<string>): Integer;
var
  mWanted: string;
begin
  Result := -1;
  for mWanted in AWanted do
  begin
    Result := Into(TArray<string>.Create(mWanted));
    if Result >= 0 then
    begin
      Exit;
    end;
  end;
end;

function TAtlasTrackerStateRules.IsAt(const AState: string): Boolean;
begin
  Result := (Trim(AState) <> '') and SameText(Trim(Current), Trim(AState));
end;

function TAtlasTrackerStateRules.Captions: TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(Transitions));
  for mIndex := 0 to High(Transitions) do
  begin
    Result[mIndex] := Transitions[mIndex].Caption;
  end;
end;

function TAtlasTrackerStateRules.Names: string;
begin
  Result := string.Join(', ', Captions);
end;

end.
